#import <Foundation/Foundation.h>

@protocol SILAudioDecoding <NSObject>
@property (readonly, copy, nonatomic) NSString *filePath;
@property (readonly, assign, nonatomic) double sourceSampleRate;
@property (readonly, assign, nonatomic) double outputSampleRate;
@property (readonly, assign, nonatomic) BOOL eofReached;

- (BOOL)openFileAtPath:(NSString *)path outputSampleRate:(double)outputSampleRate error:(NSError **)outError;
- (void)close;
- (uint32_t)decodeLeftBuffer:(float *)leftOut rightBuffer:(float *)rightOut maxOutputFrames:(uint32_t)maxOutputFrames;
- (BOOL)seekToTimeSeconds:(NSTimeInterval)seconds;
@end
