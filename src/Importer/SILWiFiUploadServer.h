#import <Foundation/Foundation.h>

@interface SILWiFiUploadServer : NSObject

@property (readonly, assign, nonatomic) BOOL running;
@property (readonly, assign, nonatomic) uint16_t port;
@property (readonly, copy, nonatomic) NSString *serverURLString;
@property (copy, nonatomic) void (^onUploadCompleted)(NSInteger filesSaved);

- (BOOL)startWithUploadDirectory:(NSString *)uploadDir error:(NSError **)outError;
- (void)stop;

@end
