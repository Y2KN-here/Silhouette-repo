#import "SILWiFiUploadServer.h"
#import "Metadata/SILFLACMetadataReader.h"
#import <arpa/inet.h>
#import <ifaddrs.h>
#import <netinet/in.h>
#import <sys/socket.h>
#import <unistd.h>

@implementation SILWiFiUploadBatch
@end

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
                    NSRange semi = [boundary rangeOfString:@";"];
                    if (semi.location != NSNotFound) {
                        boundary = [boundary substringToIndex:semi.location];
                    }
                    boundary = [boundary stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"\" \t"]];
                }
            } else if ([k isEqualToString:@"expect"] && [[v lowercaseString] rangeOfString:@"100-continue"].location != NSNotFound) {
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
        SILWiFiUploadBatch *batch = [self streamMultipartUploadFromFD:fd
                                                          initialData:initialBody
                                                        contentLength:contentLength
                                                             boundary:boundary];

        NSString *json = [NSString stringWithFormat:@"{\"saved\":%lu,\"mode\":\"%@\"}",
                          (unsigned long)batch.savedAudioPaths.count,
                          batch.mode ?: @"tracks"];
        [self sendHTTPResponse:fd status:@"200 OK" contentType:@"application/json" body:[json dataUsingEncoding:NSUTF8StringEncoding]];

        if ((batch.savedAudioPaths.count > 0 || batch.coverFilePath.length > 0) && self.onBatchUploaded) {
            dispatch_async(dispatch_get_main_queue(), ^{
                self.onBatchUploaded(batch);
            });
        }
        return;
    }

    [self sendHTTPResponse:fd status:@"404 Not Found" contentType:@"text/plain" body:[@"Not Found" dataUsingEncoding:NSUTF8StringEncoding]];
}

- (NSString *)sanitizeFileName:(NSString *)raw {
    NSString *slash = [raw stringByReplacingOccurrencesOfString:@"\\" withString:@"/"];
    NSString *base = [slash lastPathComponent];
    return [base stringByReplacingOccurrencesOfString:@".." withString:@"_"];
}

- (NSString *)sanitizeFolderName:(NSString *)raw {
    NSString *cleaned = [[raw componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"/\\:*?\"<>|"]] componentsJoinedByString:@"_"];
    return [cleaned stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

- (BOOL)isSupportedUploadImageExtension:(NSString *)ext {
    NSString *low = [ext lowercaseString];
    return [low isEqualToString:@"jpg"] || [low isEqualToString:@"jpeg"] || [low isEqualToString:@"png"];
}

- (SILWiFiUploadBatch *)streamMultipartUploadFromFD:(int)fd
                                        initialData:(NSData *)initialData
                                      contentLength:(long long)contentLength
                                           boundary:(NSString *)boundary {
    NSData *delim = [[NSString stringWithFormat:@"--%@", boundary] dataUsingEncoding:NSISOLatin1StringEncoding];
    NSData *crlfDelim = [[NSString stringWithFormat:@"\r\n--%@", boundary] dataUsingEncoding:NSISOLatin1StringEncoding];
    NSData *crlf2 = [@"\r\n\r\n" dataUsingEncoding:NSISOLatin1StringEncoding];

    NSMutableData *buf = [NSMutableData dataWithData:initialData];
    long long totalRead = (long long)initialData.length;
    uint8_t recvBuf[65536];

    NSMutableDictionary<NSString *, NSString *> *fields = [NSMutableDictionary dictionary];
    NSMutableArray<NSString *> *savedAudio = [NSMutableArray array];
    NSString *savedCover = nil;
    NSString *savedM3U = nil;

    NSString *batchSubdir = [NSString stringWithFormat:@"Batch-%ld", (long)[[NSDate date] timeIntervalSince1970]];
    NSString *batchDir = [self.uploadDirectory stringByAppendingPathComponent:batchSubdir];
    [[NSFileManager defaultManager] createDirectoryAtPath:batchDir withIntermediateDirectories:YES attributes:nil error:nil];

    BOOL inPartBody = NO;
    BOOL isTextField = NO;
    NSString *currentFieldName = nil;
    NSMutableData *textFieldBuf = nil;
    NSFileHandle *activeFile = nil;
    NSString *activeDestPath = nil;
    BOOL activeIsAudio = NO;
    BOOL activeIsCover = NO;
    BOOL activeIsM3U = NO;

    while (true) {
        if (!inPartBody) {
            NSRange bpos = [buf rangeOfData:delim options:0 range:NSMakeRange(0, buf.length)];
            if (bpos.location != NSNotFound) {
                NSUInteger afterBoundary = bpos.location + bpos.length;
                if (afterBoundary + 2 <= buf.length) {
                    const uint8_t *bytes = (const uint8_t *)buf.bytes;
                    if (bytes[afterBoundary] == '-' && bytes[afterBoundary + 1] == '-') {
                        break; // Closing --boundary--
                    }
                    NSRange hdrEnd = [buf rangeOfData:crlf2 options:0 range:NSMakeRange(afterBoundary, buf.length - afterBoundary)];
                    if (hdrEnd.location != NSNotFound) {
                        NSString *partHdr = [[NSString alloc] initWithBytes:(const uint8_t *)buf.bytes + afterBoundary
                                                                     length:hdrEnd.location - afterBoundary
                                                                   encoding:NSUTF8StringEncoding];
                        [buf replaceBytesInRange:NSMakeRange(0, hdrEnd.location + hdrEnd.length) withBytes:NULL length:0];

                        currentFieldName = [self extractParam:@"name" fromPartHeader:partHdr];
                        NSString *filename = [self extractParam:@"filename" fromPartHeader:partHdr];

                        activeFile = nil;
                        activeDestPath = nil;
                        activeIsAudio = NO;
                        activeIsCover = NO;
                        activeIsM3U = NO;
                        isTextField = (filename == nil);

                        if (isTextField) {
                            textFieldBuf = [NSMutableData dataWithCapacity:256];
                        } else if (filename.length > 0) {
                            NSString *safeName = [self sanitizeFileName:filename];
                            NSString *ext = [safeName.pathExtension lowercaseString];
                            BOOL isAudio = [SILFLACMetadataReader isSupportedAudioExtension:ext];
                            BOOL isCover = [self isSupportedUploadImageExtension:ext];
                            BOOL isM3U = ([ext isEqualToString:@"m3u"] || [ext isEqualToString:@"m3u8"]);

                            if (isAudio || isCover || isM3U) {
                                NSString *destPath = [batchDir stringByAppendingPathComponent:safeName];
                                if ([[NSFileManager defaultManager] createFileAtPath:destPath contents:nil attributes:nil]) {
                                    activeFile = [NSFileHandle fileHandleForWritingAtPath:destPath];
                                    if (activeFile) {
                                        activeDestPath = destPath;
                                        activeIsAudio = isAudio;
                                        activeIsCover = isCover;
                                        activeIsM3U = isM3U;
                                    }
                                }
                            }
                        }
                        inPartBody = YES;
                        continue;
                    }
                }
            }
        } else {
            NSRange nextBoundary = [buf rangeOfData:crlfDelim options:0 range:NSMakeRange(0, buf.length)];
            if (nextBoundary.location != NSNotFound) {
                if (isTextField) {
                    if (nextBoundary.location > 0) {
                        [textFieldBuf appendBytes:buf.bytes length:nextBoundary.location];
                    }
                    if (currentFieldName.length > 0) {
                        NSString *val = [[NSString alloc] initWithData:textFieldBuf encoding:NSUTF8StringEncoding];
                        if (val) fields[currentFieldName] = val;
                    }
                    textFieldBuf = nil;
                } else if (activeFile) {
                    if (nextBoundary.location > 0) {
                        [activeFile writeData:[buf subdataWithRange:NSMakeRange(0, nextBoundary.location)]];
                    }
                    [activeFile synchronizeFile];
                    [activeFile closeFile];
                    activeFile = nil;
                    if (activeIsAudio && activeDestPath) [savedAudio addObject:activeDestPath];
                    else if (activeIsCover && activeDestPath && !savedCover) savedCover = activeDestPath;
                    else if (activeIsM3U && activeDestPath && !savedM3U) savedM3U = activeDestPath;
                }

                [buf replaceBytesInRange:NSMakeRange(0, nextBoundary.location + 2) withBytes:NULL length:0];
                inPartBody = NO;
                continue;
            } else if (buf.length > crlfDelim.length + 16) {
                NSUInteger flushLen = buf.length - (crlfDelim.length + 16);
                if (isTextField) {
                    if (textFieldBuf.length < 16384) {
                        [textFieldBuf appendBytes:buf.bytes length:flushLen];
                    }
                } else if (activeFile) {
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
        [activeFile synchronizeFile];
        [activeFile closeFile];
    }

    SILWiFiUploadBatch *batch = [[SILWiFiUploadBatch alloc] init];
    batch.mode = fields[@"mode"] ?: @"tracks";
    batch.albumName = fields[@"album"];
    batch.artistName = fields[@"artist"];
    batch.playlistName = fields[@"playlistName"];
    batch.year = [fields[@"year"] integerValue];
    batch.rating = [fields[@"rating"] integerValue];
    batch.coverFilePath = savedCover;
    batch.m3uFilePath = savedM3U;

    // Move batch directory into clean named Album/Playlist folder if user specified one
    NSString *folderLabel = nil;
    if ([batch.mode isEqualToString:@"album"] && batch.albumName.length > 0) {
        folderLabel = [self sanitizeFolderName:batch.albumName];
    } else if ([batch.mode isEqualToString:@"playlist"] && batch.playlistName.length > 0) {
        folderLabel = [self sanitizeFolderName:batch.playlistName];
    }

    if (folderLabel.length > 0 && savedAudio.count > 0) {
        NSString *targetDir = [self.uploadDirectory stringByAppendingPathComponent:folderLabel];
        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:targetDir withIntermediateDirectories:YES attributes:nil error:nil];
        NSMutableArray<NSString *> *relocated = [NSMutableArray array];
        for (NSString *src in savedAudio) {
            NSString *dst = [targetDir stringByAppendingPathComponent:[src lastPathComponent]];
            if ([fm fileExistsAtPath:dst]) [fm removeItemAtPath:dst error:nil];
            if ([fm moveItemAtPath:src toPath:dst error:nil]) [relocated addObject:dst];
            else [relocated addObject:src];
        }
        if (batch.coverFilePath.length > 0) {
            NSString *dst = [targetDir stringByAppendingPathComponent:[batch.coverFilePath lastPathComponent]];
            if ([fm fileExistsAtPath:dst]) [fm removeItemAtPath:dst error:nil];
            if ([fm moveItemAtPath:batch.coverFilePath toPath:dst error:nil]) batch.coverFilePath = dst;
        }
        [fm removeItemAtPath:batchDir error:nil];
        batch.savedAudioPaths = relocated;
    } else {
        batch.savedAudioPaths = savedAudio;
    }

    return batch;
}

- (NSString *)extractParam:(NSString *)paramName fromPartHeader:(NSString *)header {
    NSString *needle = [NSString stringWithFormat:@"%@=\"", paramName];
    NSRange r = [header rangeOfString:needle options:NSCaseInsensitiveSearch];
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
        @"*{box-sizing:border-box;}"
        @"body{font-family:'Helvetica Neue',Helvetica,Arial,sans-serif;background:#d8dce2;margin:0;padding:24px;color:#1c1f25;}"
        @".card{max-width:640px;margin:16px auto;background:#f9fafc;border:1px solid #8a919b;border-radius:12px;overflow:hidden;box-shadow:0 4px 14px rgba(0,0,0,0.16);}"
        @".bar{background:linear-gradient(#f5f7fa,#cfd5de);border-bottom:1px solid #8a919b;padding:14px 18px;font-weight:bold;font-size:18px;text-shadow:0 1px 0 #fff;}"
        @".tabs{display:flex;background:#e6e9ef;border-bottom:1px solid #a8aeb8;}"
        @".tab{flex:1;padding:11px 8px;text-align:center;font-weight:bold;font-size:14px;cursor:pointer;border-right:1px solid #b8bec8;color:#3c434f;}"
        @".tab:last-child{border-right:none;}"
        @".tab.active{background:#f9fafc;color:#1456b8;}"
        @".body{padding:20px;}"
        @"label{display:block;font-size:12.5px;font-weight:bold;color:#4a515d;margin-top:12px;margin-bottom:4px;}"
        @"input[type=text],input[type=number],select{width:100%;padding:8px 10px;border:1px solid #aeb4be;border-radius:6px;font-size:14px;background:#fff;}"
        @"input[type=file]{display:block;margin:8px 0 4px;width:100%;}"
        @".row2{display:flex;gap:12px;}"
        @".row2>div{flex:1;}"
        @"button{margin-top:16px;background:linear-gradient(#4a8bf5,#1a5fd0);color:#fff;border:1px solid #154ca8;border-radius:8px;padding:11px 20px;font-weight:bold;font-size:15px;cursor:pointer;}"
        @"#status{margin-top:14px;padding:10px 12px;background:#eef1f6;border:1px solid #c3c8d0;border-radius:6px;font-size:13.5px;color:#2c323d;}"
        @".hidden{display:none;}"
        @"</style></head><body>"
        @"<div class='card'><div class='bar'>Silhouette Wi-Fi Import (FLAC / ALAC / AAC / MP3 / WAV)</div>"
        @"<div class='tabs'>"
        @"<div class='tab active' onclick=\"setMode('tracks',this)\">Import Tracks</div>"
        @"<div class='tab' onclick=\"setMode('album',this)\">Import Album</div>"
        @"<div class='tab' onclick=\"setMode('playlist',this)\">Import Playlist</div>"
        @"</div><div class='body'>"
        @"<div id='albumFields' class='hidden'>"
        @"<label>Album Name (optional override)</label><input id='album' type='text' placeholder='e.g. Kind of Blue'>"
        @"<div class='row2'><div><label>Author / Artist</label><input id='artist' type='text' placeholder='e.g. Miles Davis'></div>"
        @"<div><label>Year</label><input id='year' type='number' placeholder='1959'></div></div>"
        @"</div>"
        @"<div id='playlistFields' class='hidden'>"
        @"<label>Playlist Name</label><input id='playlistName' type='text' placeholder='e.g. Late Night Mix'>"
        @"<label>Author / Curator (optional)</label><input id='plArtist' type='text' placeholder='Optional'>"
        @"</div>"
        @"<div id='ratingField' class='hidden'>"
        @"<label>Rating</label><select id='rating'><option value='0'>Unrated</option><option value='5'>5 Stars</option><option value='4'>4 Stars</option><option value='3'>3 Stars</option><option value='2'>2 Stars</option><option value='1'>1 Star</option></select>"
        @"<label>Album / Playlist Cover Art (optional .jpg / .png)</label><input id='cover' type='file' accept='.jpg,.jpeg,.png'>"
        @"</div>"
        @"<label id='filesLabel'>Select Audio Files (.flac, .mp3, .aac, .m4a, .alac, .wav)</label>"
        @"<input id='files' type='file' multiple accept='.flac,.mp3,.aac,.m4a,.alac,.wav'>"
        @"<div id='folderWrap' class='hidden'><label>Or Select an Entire Folder (Tracks + Cover Art in one go)</label>"
        @"<input id='folderFiles' type='file' webkitdirectory directory multiple></div>"
        @"<button onclick='upload()'>Upload to iPad 2</button>"
        @"<div id='status'>Ready.</div></div></div>"
        @"<script>"
        @"var mode='tracks';"
        @"function setMode(m,el){mode=m;var tabs=document.querySelectorAll('.tab');for(var i=0;i<tabs.length;i++)tabs[i].classList.remove('active');el.classList.add('active');"
        @"document.getElementById('albumFields').className=(m==='album')?'':'hidden';"
        @"document.getElementById('playlistFields').className=(m==='playlist')?'':'hidden';"
        @"document.getElementById('ratingField').className=(m==='tracks')?'hidden':'';"
        @"document.getElementById('folderWrap').className=(m==='tracks')?'hidden':'';}"
        @"function upload(){"
        @"var f1=document.getElementById('files').files,f2=document.getElementById('folderFiles').files;"
        @"var list=(f2&&f2.length)?f2:f1;if(!list||!list.length){alert('Choose audio files or a folder first');return;}"
        @"var fd=new FormData();fd.append('mode',mode);"
        @"if(mode==='album'){fd.append('album',document.getElementById('album').value);fd.append('artist',document.getElementById('artist').value);fd.append('year',document.getElementById('year').value);fd.append('rating',document.getElementById('rating').value);}"
        @"if(mode==='playlist'){fd.append('playlistName',document.getElementById('playlistName').value);fd.append('artist',document.getElementById('plArtist').value);fd.append('rating',document.getElementById('rating').value);}"
        @"var cov=document.getElementById('cover').files;if(cov&&cov.length){fd.append('cover',cov[0]);}"
        @"for(var i=0;i<list.length;i++){fd.append('files',list[i]);}"
        @"var st=document.getElementById('status');st.textContent='Uploading...';"
        @"var xhr=new XMLHttpRequest();xhr.open('POST','/upload',true);"
        @"xhr.upload.onprogress=function(e){if(e.lengthComputable){st.textContent='Uploading: '+Math.round((e.loaded/e.total)*100)+'%';}};"
        @"xhr.onload=function(){if(xhr.status===200){var r=JSON.parse(xhr.responseText);st.textContent='Saved '+r.saved+' track(s) ['+r.mode+'] and indexed on iPad 2.';}else{st.textContent='Upload failed ('+xhr.status+')';}};"
        @"xhr.onerror=function(){st.textContent='Connection interrupted.';};xhr.send(fd);}"
        @"</script></body></html>";
}

@end
