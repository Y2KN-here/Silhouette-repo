#import <Foundation/Foundation.h>

@interface SILWiFiUploadBatch : NSObject
@property (copy, nonatomic) NSString *mode; // "tracks", "album", "playlist"
@property (copy, nonatomic) NSString *albumName;
@property (copy, nonatomic) NSString *artistName;
@property (copy, nonatomic) NSString *playlistName;
@property (assign, nonatomic) NSInteger year;
@property (assign, nonatomic) NSInteger rating;
@property (strong, nonatomic) NSArray<NSString *> *savedAudioPaths;
@property (copy, nonatomic) NSString *coverFilePath;
@property (copy, nonatomic) NSString *m3uFilePath;
@end

@interface SILWiFiUploadServer : NSObject

@property (readonly, assign, nonatomic) BOOL running;
@property (readonly, assign, nonatomic) uint16_t port;
@property (readonly, copy, nonatomic) NSString *serverURLString;
@property (copy, nonatomic) void (^onBatchUploaded)(SILWiFiUploadBatch *batch);

- (BOOL)startWithUploadDirectory:(NSString *)uploadDir error:(NSError **)outError;
- (void)stop;

@end
