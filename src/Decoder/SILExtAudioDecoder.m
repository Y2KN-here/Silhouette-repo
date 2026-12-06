#import "SILExtAudioDecoder.h"
#import <AudioToolbox/AudioToolbox.h>

@interface SILExtAudioDecoder () {
    ExtAudioFileRef _extFile;
}
@property (copy, nonatomic) NSString *filePath;
@property (assign, nonatomic) double sourceSampleRate;
@property (assign, nonatomic) double outputSampleRate;
@property (assign, nonatomic) BOOL eofReached;
@end

@implementation SILExtAudioDecoder

- (void)dealloc {
    [self close];
}

- (BOOL)openFileAtPath:(NSString *)path outputSampleRate:(double)outputSampleRate error:(NSError **)outError {
    [self close];
    self.filePath = path;
    self.outputSampleRate = (outputSampleRate > 0) ? outputSampleRate : 44100.0;
    self.eofReached = NO;

    NSURL *url = [NSURL fileURLWithPath:path];
    OSStatus st = ExtAudioFileOpenURL((__bridge CFURLRef)url, &_extFile);
    if (st != noErr || !_extFile) {
        if (outError) {
            *outError = [NSError errorWithDomain:NSOSStatusErrorDomain code:st userInfo:@{
                NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Failed to open audio file (%d)", (int)st]
            }];
        }
        return NO;
    }

    AudioStreamBasicDescription fileFmt = {0};
    UInt32 propSize = sizeof(fileFmt);
    st = ExtAudioFileGetProperty(_extFile, kExtAudioFileProperty_FileDataFormat, &propSize, &fileFmt);
    self.sourceSampleRate = (st == noErr && fileFmt.mSampleRate > 0) ? fileFmt.mSampleRate : 44100.0;

    AudioStreamBasicDescription clientFmt = {0};
    clientFmt.mSampleRate = self.outputSampleRate;
    clientFmt.mFormatID = kAudioFormatLinearPCM;
    clientFmt.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked | kAudioFormatFlagIsNonInterleaved;
    clientFmt.mFramesPerPacket = 1;
    clientFmt.mChannelsPerFrame = 2;
    clientFmt.mBitsPerChannel = 32;
    clientFmt.mBytesPerPacket = sizeof(Float32);
    clientFmt.mBytesPerFrame = sizeof(Float32);

    st = ExtAudioFileSetProperty(_extFile, kExtAudioFileProperty_ClientDataFormat, sizeof(clientFmt), &clientFmt);
    if (st != noErr) {
        [self close];
        if (outError) {
            *outError = [NSError errorWithDomain:NSOSStatusErrorDomain code:st userInfo:@{
                NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Failed to set client PCM format (%d)", (int)st]
            }];
        }
        return NO;
    }
    return YES;
}

- (void)close {
    if (_extFile) {
        ExtAudioFileDispose(_extFile);
        _extFile = NULL;
    }
}

- (uint32_t)decodeLeftBuffer:(float *)leftOut rightBuffer:(float *)rightOut maxOutputFrames:(uint32_t)maxOutputFrames {
    if (!_extFile || !leftOut || !rightOut || maxOutputFrames == 0 || self.eofReached) {
        return 0;
    }

    uint8_t ablStorage[sizeof(AudioBufferList) + sizeof(AudioBuffer)];
    AudioBufferList *abl = (AudioBufferList *)ablStorage;
    abl->mNumberBuffers = 2;
    abl->mBuffers[0].mNumberChannels = 1;
    abl->mBuffers[0].mDataByteSize = maxOutputFrames * sizeof(Float32);
    abl->mBuffers[0].mData = leftOut;
    abl->mBuffers[1].mNumberChannels = 1;
    abl->mBuffers[1].mDataByteSize = maxOutputFrames * sizeof(Float32);
    abl->mBuffers[1].mData = rightOut;

    UInt32 ioFrames = maxOutputFrames;
    OSStatus st = ExtAudioFileRead(_extFile, &ioFrames, abl);
    if (st != noErr || ioFrames == 0) {
        self.eofReached = YES;
        return 0;
    }
    return (uint32_t)ioFrames;
}

- (BOOL)seekToTimeSeconds:(NSTimeInterval)seconds {
    if (!_extFile || self.sourceSampleRate <= 0) return NO;
    SInt64 targetFrame = (SInt64)(MAX(0.0, seconds) * self.sourceSampleRate);
    self.eofReached = NO;
    OSStatus st = ExtAudioFileSeek(_extFile, targetFrame);
    return (st == noErr);
}

@end
