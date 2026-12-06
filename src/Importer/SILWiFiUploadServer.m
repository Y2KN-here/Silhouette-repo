#import "SILWiFiUploadServer.h"
#import <arpa/inet.h>
#import <ifaddrs.h>
#import <netinet/in.h>
#import <sys/socket.h>
#import <unistd.h>

@interface SILWiFiUploadServer () {
    int _listenFD;
}
@property (assign, nonatomic) BOOL running;
@property (assign, nonatomic) uint16_t port;
@property (copy, nonatomic) NSString *uploadDirectory;
@property (strong, nonatomic) dispatch_queue_t serverQueue;
@end

@implementation SILWiFiUploadServer

- (instancetype)init {
    self = [super init];
    if (self) {
        _listenFD = -1;
        _serverQueue = dispatch_queue_create("com.silhouette.wifi.http", DISPATCH_QUEUE_CONCURRENT);
    }
    return self;
}

- (void)dealloc {
    [self stop];
}

+ (NSString *)localWiFiIPAddress {
    NSString *address = nil;
    struct ifaddrs *interfaces = NULL;
    if (getifaddrs(&interfaces) == 0) {
        for (struct ifaddrs *addr = interfaces; addr != NULL; addr = addr->ifa_next) {
            if (!addr->ifa_addr || addr->ifa_addr->sa_family != AF_INET) continue;
            NSString *name = [NSString stringWithUTF8String:addr->ifa_name];
            if ([name isEqualToString:@"en0"] || [name hasPrefix:@"en"]) {
                char buf[INET_ADDRSTRLEN] = {0};
                struct sockaddr_in *sin = (struct sockaddr_in *)addr->ifa_addr;
                if (inet_ntop(AF_INET, &sin->sin_addr, buf, sizeof(buf))) {
                    address = [NSString stringWithUTF8String:buf];
                    if ([name isEqualToString:@"en0"]) break;
                }
            }
        }
        freeifaddrs(interfaces);
    }
    return address ?: @"127.0.0.1";
}

- (NSString *)serverURLString {
    if (!self.running) return nil;
    return [NSString stringWithFormat:@"http://%@:%u/", [SILWiFiUploadServer localWiFiIPAddress], self.port];
}

- (BOOL)startWithUploadDirectory:(NSString *)uploadDir error:(NSError **)outError {
    if (self.running) return YES;
    self.uploadDirectory = uploadDir;
    [[NSFileManager defaultManager] createDirectoryAtPath:uploadDir withIntermediateDirectories:YES attributes:nil error:nil];

    uint16_t candidatePorts[2] = {8080, 8088};
    int fd = -1;
    uint16_t boundPort = 0;

    for (int i = 0; i < 2; i++) {
        fd = socket(AF_INET, SOCK_STREAM, 0);
        if (fd < 0) continue;

        int yes = 1;
        setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof(yes));

        struct sockaddr_in addr = {0};
        addr.sin_family = AF_INET;
        addr.sin_addr.s_addr = htonl(INADDR_ANY);
        addr.sin_port = htons(candidatePorts[i]);

        if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) == 0 && listen(fd, 8) == 0) {
            boundPort = candidatePorts[i];
            break;
        }
        close(fd);
        fd = -1;
    }

    if (fd < 0) {
        if (outError) {
            *outError = [NSError errorWithDomain:NSPOSIXErrorDomain code:errno userInfo:@{
                NSLocalizedDescriptionKey: @"Could not bind HTTP server on port 8080 or 8088."
            }];
        }
        return NO;
    }

    _listenFD = fd;
    self.port = boundPort;
    self.running = YES;

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        [self acceptLoop];
    });
    return YES;
}

- (void)stop {
    self.running = NO;
    if (_listenFD >= 0) {
        shutdown(_listenFD, SHUT_RDWR);
        close(_listenFD);
        _listenFD = -1;
    }
}

- (void)acceptLoop {
    while (self.running && _listenFD >= 0) {
        struct sockaddr_in clientAddr;
        socklen_t len = sizeof(clientAddr);
        int clientFD = accept(_listenFD, (struct sockaddr *)&clientAddr, &len);
        if (clientFD < 0) {
            if (!self.running) break;
            continue;
        }
        int yes = 1;
        setsockopt(clientFD, SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof(yes));

        dispatch_async(self.serverQueue, ^{
            @autoreleasepool {
                [self handleClientFD:clientFD];
            }
            close(clientFD);
        });
    }
}

- (void)sendHTTPResponse:(int)fd status:(NSString *)status contentType:(NSString *)type body:(NSData *)body {
    NSString *header = [NSString stringWithFormat:
        @"HTTP/1.1 %@\r\nContent-Type: %@\r\nContent-Length: %lu\r\nConnection: close\r\n\r\n",
        status, type, (unsigned long)body.length];
    NSData *hdrData = [header dataUsingEncoding:NSUTF8StringEncoding];
    send(fd, hdrData.bytes, hdrData.length, 0);
    if (body.length > 0) {
        const uint8_t *ptr = (const uint8_t *)body.bytes;
        size_t sent = 0;
        while (sent < body.length) {
            ssize_t n = send(fd, ptr + sent, body.length - sent, 0);
            if (n <= 0) break;
            sent += (size_t)n;
        }
    }
}

- (void)handleClientFD:(int)fd {
    NSMutableData *headerBuf = [NSMutableData dataWithCapacity:4096];
    uint8_t tmp[4096];
    NSRange headerEnd = NSMakeRange(NSNotFound, 0);
    NSData *crlf2 = [@"\r\n\r\n" dataUsingEncoding:NSUTF8StringEncoding];

    while (headerBuf.length < 32768) {
        ssize_t n = recv(fd, tmp, sizeof(tmp), 0);
        if (n <= 0) return;
        [headerBuf appendBytes:tmp length:(NSUInteger)n];
        headerEnd = [headerBuf rangeOfData:crlf2 options:0 range:NSMakeRange(0, headerBuf.length)];
        if (headerEnd.location != NSNotFound) break;
    }

    if (headerEnd.location == NSNotFound) {
        [self sendHTTPResponse:fd status:@"400 Bad Request" contentType:@"text/plain" body:[@"Bad Request" dataUsingEncoding:NSUTF8StringEncoding]];
        return;
    }

    NSUInteger bodyStart = headerEnd.location + headerEnd.length;
    NSString *headerStr = [[NSString alloc] initWithBytes:headerBuf.bytes length:headerEnd.location encoding:NSISOLatin1StringEncoding];
    NSArray<NSString *> *lines = [headerStr componentsSeparatedByString:@"\r\n"];
    if (lines.count == 0) return;

    NSArray<NSString *> *reqParts = [lines[0] componentsSeparatedByString:@" "];
    if (reqParts.count < 2) return;
    NSString *method = [reqParts[0] uppercaseString];
    NSString *path = reqParts[1];

    if ([method isEqualToString:@"GET"] && [path isEqualToString:@"/"]) {
        NSData *html = [[self uploadHTMLPage] dataUsingEncoding:NSUTF8StringEncoding];
        [self sendHTTPResponse:fd status:@"200 OK" contentType:@"text/html; charset=utf-8" body:html];
        return;
    }

    if ([method isEqualToString:@"POST"] && [path isEqualToString:@"/upload"]) {
        long long contentLength = 0;
        NSString *boundary = nil;
        BOOL expectContinue = NO;

        for (NSString *line in lines) {
            NSRange colon = [line rangeOfString:@":"];
            if (colon.location == NSNotFound) continue;
            NSString *k = [[line substringToIndex:colon.location] lowercaseString];
            NSString *v = [[line substringFromIndex:colon.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if ([k isEqualToString:@"content-length"]) {
                contentLength = [v longLongValue];
            } else if ([k isEqualToString:@"content-type"]) {
                NSRange bRange = [v rangeOfString:@"boundary="];
                if (bRange.location != NSNotFound) {
                    boundary = [v substringFromIndex:bRange.location + bRange.length];
                    boundary = [boundary stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"\""]];
                }
            } else if ([k isEqualToString:@"expect"] && [[v lowercaseString] containsString:@"100-continue"]) {
                expectContinue = YES;
            }
        }

        if (expectContinue) {
            const char *cont = "HTTP/1.1 100 Continue\r\n\r\n";
            send(fd, cont, strlen(cont), 0);
        }

        if (boundary.length == 0 || contentLength <= 0) {
            [self sendHTTPResponse:fd status:@"400 Bad Request" contentType:@"text/plain" body:[@"Missing multipart boundary" dataUsingEncoding:NSUTF8StringEncoding]];
            return;
        }

        NSData *initialBody = [headerBuf subdataWithRange:NSMakeRange(bodyStart, headerBuf.length - bodyStart)];
        NSInteger saved = [self streamMultipartUploadFromFD:fd
                                                initialData:initialBody
                                              contentLength:contentLength
                                                   boundary:boundary];

        NSString *json = [NSString stringWithFormat:@"{\"saved\":%ld}", (long)saved];
        [self sendHTTPResponse:fd status:@"200 OK" contentType:@"application/json" body:[json dataUsingEncoding:NSUTF8StringEncoding]];

        if (saved > 0 && self.onUploadCompleted) {
            dispatch_async(dispatch_get_main_queue(), ^{
                self.onUploadCompleted(saved);
            });
        }
        return;
    }

    [self sendHTTPResponse:fd status:@"404 Not Found" contentType:@"text/plain" body:[@"Not Found" dataUsingEncoding:NSUTF8StringEncoding]];
}

- (NSInteger)streamMultipartUploadFromFD:(int)fd
                             initialData:(NSData *)initialData
                           contentLength:(long long)contentLength
                                boundary:(NSString *)boundary {
    NSData *delim = [[NSString stringWithFormat:@"--%@", boundary] dataUsingEncoding:NSISOLatin1StringEncoding];
    NSData *crlfDelim = [[NSString stringWithFormat:@"\r\n--%@", boundary] dataUsingEncoding:NSISOLatin1StringEncoding];
    NSData *crlf2 = [@"\r\n\r\n" dataUsingEncoding:NSISOLatin1StringEncoding];

    NSMutableData *buf = [NSMutableData dataWithData:initialData];
    long long totalRead = (long long)initialData.length;
    uint8_t recvBuf[65536];

    BOOL inPartBody = NO;
    NSFileHandle *activeFile = nil;
    NSInteger savedCount = 0;

    while (true) {
        if (!inPartBody) {
            // Find opening boundary
            NSRange bpos = [buf rangeOfData:delim options:0 range:NSMakeRange(0, buf.length)];
            if (bpos.location != NSNotFound) {
                NSUInteger afterBoundary = bpos.location + bpos.length;
                if (afterBoundary + 2 <= buf.length) {
                    const uint8_t *bytes = (const uint8_t *)buf.bytes;
                    if (bytes[afterBoundary] == '-' && bytes[afterBoundary + 1] == '-') {
                        break; // Closing boundary reached
                    }
                }
                NSRange hdrEnd = [buf rangeOfData:crlf2 options:0 range:NSMakeRange(afterBoundary, buf.length - afterBoundary)];
                if (hdrEnd.location != NSNotFound) {
                    NSString *partHdr = [[NSString alloc] initWithBytes:(const uint8_t *)buf.bytes + afterBoundary
                                                                 length:hdrEnd.location - afterBoundary
                                                               encoding:NSUTF8StringEncoding];
                    NSString *filename = [self extractFilenameFromPartHeader:partHdr];
                    [buf replaceBytesInRange:NSMakeRange(0, hdrEnd.location + hdrEnd.length) withBytes:NULL length:0];

                    if (filename.length > 0 && [[filename.pathExtension lowercaseString] isEqualToString:@"flac"]) {
                        NSString *safeName = [filename lastPathComponent];
                        NSString *destPath = [self.uploadDirectory stringByAppendingPathComponent:safeName];
                        [[NSFileManager defaultManager] createFileAtPath:destPath contents:nil attributes:nil];
                        activeFile = [NSFileHandle fileHandleForWritingAtPath:destPath];
                    } else {
                        activeFile = nil;
                    }
                    inPartBody = YES;
                    continue;
                }
            }
        } else {
            NSRange nextBoundary = [buf rangeOfData:crlfDelim options:0 range:NSMakeRange(0, buf.length)];
            if (nextBoundary.location != NSNotFound) {
                if (activeFile && nextBoundary.location > 0) {
                    [activeFile writeData:[buf subdataWithRange:NSMakeRange(0, nextBoundary.location)]];
                }
                if (activeFile) {
                    [activeFile closeFile];
                    activeFile = nil;
                    savedCount += 1;
                }
                // Keep "\r\n--boundary" from index + 2 so delim matches next iteration cleanly
                [buf replaceBytesInRange:NSMakeRange(0, nextBoundary.location + 2) withBytes:NULL length:0];
                inPartBody = NO;
                continue;
            } else if (buf.length > crlfDelim.length + 16) {
                NSUInteger flushLen = buf.length - (crlfDelim.length + 16);
                if (activeFile) {
                    [activeFile writeData:[buf subdataWithRange:NSMakeRange(0, flushLen)]];
                }
                [buf replaceBytesInRange:NSMakeRange(0, flushLen) withBytes:NULL length:0];
            }
        }

        if (totalRead >= contentLength) break;
        ssize_t n = recv(fd, recvBuf, sizeof(recvBuf), 0);
        if (n <= 0) break;
        [buf appendBytes:recvBuf length:(NSUInteger)n];
        totalRead += n;
    }

    if (activeFile) {
        [activeFile closeFile];
    }
    return savedCount;
}

- (NSString *)extractFilenameFromPartHeader:(NSString *)header {
    NSRange r = [header rangeOfString:@"filename=\""];
    if (r.location == NSNotFound) return nil;
    NSUInteger start = r.location + r.length;
    NSRange end = [header rangeOfString:@"\"" options:0 range:NSMakeRange(start, header.length - start)];
    if (end.location == NSNotFound) return nil;
    return [header substringWithRange:NSMakeRange(start, end.location - start)];
}

- (NSString *)uploadHTMLPage {
    return
        @"<!DOCTYPE html><html><head><meta charset='utf-8'>"
        @"<meta name='viewport' content='width=device-width,initial-scale=1'>"
        @"<title>Silhouette Wi-Fi Import</title>"
        @"<style>"
        @"body{font-family:-apple-system,Helvetica Neue,Arial,sans-serif;background:#dfe3e8;margin:0;padding:24px;color:#1c1f25;}"
        @".card{max-width:560px;margin:20px auto;background:#f9fafc;border:1px solid #9aa1ac;border-radius:12px;overflow:hidden;box-shadow:0 3px 10px rgba(0,0,0,0.14);}"
        @".bar{background:linear-gradient(#f3f5f8,#cfd5de);border-bottom:1px solid #8a919b;padding:14px 18px;font-weight:bold;font-size:18px;}"
        @".body{padding:20px;}"
        @"input[type=file]{display:block;margin:14px 0;width:100%;}"
        @"button{background:linear-gradient(#4a8bf5,#1a5fd0);color:#fff;border:1px solid #154ca8;border-radius:8px;padding:10px 18px;font-weight:bold;font-size:15px;cursor:pointer;}"
        @"#status{margin-top:14px;font-size:14px;color:#3f4754;}"
        @"</style></head><body>"
        @"<div class='card'><div class='bar'>Silhouette Wi-Fi FLAC Import</div>"
        @"<div class='body'><p>Select one or more <strong>.flac</strong> files from your Windows PC to stream directly to your iPad 2:</p>"
        @"<input id='files' type='file' multiple accept='.flac'>"
        @"<button onclick='upload()'>Upload to iPad 2</button>"
        @"<div id='status'>Ready.</div></div></div>"
        @"<script>"
        @"function upload(){"
        @"var inp=document.getElementById('files');if(!inp.files.length){alert('Choose .flac files first');return;}"
        @"var fd=new FormData();for(var i=0;i<inp.files.length;i++){fd.append('files',inp.files[i]);}"
        @"var xhr=new XMLHttpRequest();xhr.open('POST','/upload',true);"
        @"xhr.upload.onprogress=function(e){if(e.lengthComputable){var p=Math.round((e.loaded/e.total)*100);document.getElementById('status').textContent='Uploading: '+p+'%';}};"
        @"xhr.onload=function(){if(xhr.status===200){var r=JSON.parse(xhr.responseText);document.getElementById('status').textContent='Saved '+r.saved+' FLAC file(s) and indexed library.';}else{document.getElementById('status').textContent='Upload failed ('+xhr.status+')';}};"
        @"xhr.send(fd);}"
        @"</script></body></html>";
}

@end
