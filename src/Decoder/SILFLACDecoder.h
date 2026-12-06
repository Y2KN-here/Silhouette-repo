#import <Foundation/Foundation.h>
#import "Decoder/SILAudioDecoding.h"

@interface SILFLACDecoder : NSObject <SILAudioDecoding>

@property (readonly, copy, nonatomic) NSString *filePath;
@property (readonly, assign, nonatomic) double sourceSampleRate;
@property (readonly, assign, nonatomic) double outputSampleRate;
@property (readonly, assign, nonatomic) NSInteger bitsPerSample;
@property (readonly, assign, nonatomic) NSInteger channels;
@property (readonly, assign, nonatomic) uint64_t totalSourceFrames;
@property (readonly, assign, nonatomic) uint64_t decodedSourceFrames;
@property (readonly, assign, nonatomic) BOOL eofReached;

- (BOOL)openFileAtPath:(NSString *)path outputSampleRate:(double)outputSampleRate error:(NSError **)outError;
- (void)close;

// Decodes up to maxOutputFrames into non-interleaved stereo Float32 buffers (resampled if needed).
- (uint32_t)decodeLeftBuffer:(float *)leftOut rightBuffer:(float *)rightOut maxOutputFrames:(uint32_t)maxOutputFrames;
- (BOOL)seekToTimeSeconds:(NSTimeInterval)seconds;

@end
