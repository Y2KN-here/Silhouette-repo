#import "SILFLACDecoder.h"
#import <AudioToolbox/AudioToolbox.h>

#ifdef SIL_HAS_LIBFLAC
#import <FLAC/stream_decoder.h>
#endif

static const uint32_t kSILStagingCapacity = 16384;

@interface SILFLACDecoder () {
#ifdef SIL_HAS_LIBFLAC
    FLAC__StreamDecoder *_decoder;
#endif
    AudioConverterRef _resampler;
    float *_stageLeft;
    float *_stageRight;
    uint32_t _stageRead;
    uint32_t _stageCount;
    BOOL _sourceEOF;
}
@property (copy, nonatomic) NSString *filePath;
@property (assign, nonatomic) double sourceSampleRate;
@property (assign, nonatomic) double outputSampleRate;
@property (assign, nonatomic) NSInteger bitsPerSample;
@property (assign, nonatomic) NSInteger channels;
@property (assign, nonatomic) uint64_t totalSourceFrames;
@property (assign, nonatomic) uint64_t decodedSourceFrames;
@property (assign, nonatomic) BOOL eofReached;

- (void)configureStreamInfoSampleRate:(uint32_t)sr
                        bitsPerSample:(uint32_t)bps
                             channels:(uint32_t)ch
                         totalSamples:(uint64_t)total;
- (void)handleDecodedFrame:(const void *)rawFrame buffers:(const int32_t *const *)buffer;
- (OSStatus)provideResamplerInputFrames:(UInt32 *)ioPackets bufferList:(AudioBufferList *)ioData;
@end

#ifdef SIL_HAS_LIBFLAC
static FLAC__StreamDecoderWriteStatus SILFLACWriteCallback(const FLAC__StreamDecoder *decoder,
                                                           const FLAC__Frame *frame,
                                                           const FLAC__int32 *const buffer[],
                                                           void *client_data) {
    SILFLACDecoder *self = (__bridge SILFLACDecoder *)client_data;
    [self handleDecodedFrame:frame buffers:buffer];
    return FLAC__STREAM_DECODER_WRITE_STATUS_CONTINUE;
}

static void SILFLACMetadataCallback(const FLAC__StreamDecoder *decoder,
                                    const FLAC__StreamMetadata *metadata,
                                    void *client_data) {
    if (metadata->type == FLAC__METADATA_TYPE_STREAMINFO) {
        SILFLACDecoder *self = (__bridge SILFLACDecoder *)client_data;
        const FLAC__StreamMetadata_StreamInfo *si = &metadata->data.stream_info;
        [self configureStreamInfoSampleRate:si->sample_rate
                              bitsPerSample:si->bits_per_sample
                                   channels:si->channels
                               totalSamples:si->total_samples];
    }
}

static void SILFLACErrorCallback(const FLAC__StreamDecoder *decoder,
                                 FLAC__StreamDecoderErrorStatus status,
                                 void *client_data) {
    // Stream decoder continues cleanly across minor frame sync errors
}
#endif

static OSStatus SILResamplerInputProc(AudioConverterRef inAudioConverter,
                                      UInt32 *ioNumberDataPackets,
                                      AudioBufferList *ioData,
                                      AudioStreamPacketDescription **outDataPacketDescription,
                                      void *inUserData) {
    SILFLACDecoder *self = (__bridge SILFLACDecoder *)inUserData;
    return [self provideResamplerInputFrames:ioNumberDataPackets bufferList:ioData];
}

@implementation SILFLACDecoder

- (instancetype)init {
    self = [super init];
    if (self) {
        _stageLeft = (float *)calloc(kSILStagingCapacity, sizeof(float));
        _stageRight = (float *)calloc(kSILStagingCapacity, sizeof(float));
    }
    return self;
}

- (void)dealloc {
    [self close];
    free(_stageLeft);
    free(_stageRight);
}

- (void)configureStreamInfoSampleRate:(uint32_t)sr
                        bitsPerSample:(uint32_t)bps
                             channels:(uint32_t)ch
                         totalSamples:(uint64_t)total {
    self.sourceSampleRate = (sr > 0) ? (double)sr : 44100.0;
    self.bitsPerSample = (bps > 0) ? (NSInteger)bps : 16;
    self.channels = (ch > 0) ? (NSInteger)ch : 2;
    self.totalSourceFrames = total;
}

- (void)handleDecodedFrame:(const void *)rawFrame buffers:(const int32_t *const *)buffer {
#ifdef SIL_HAS_LIBFLAC
    const FLAC__Frame *frame = (const FLAC__Frame *)rawFrame;
    uint32_t nFrames = frame->header.blocksize;
    uint32_t bps = frame->header.bits_per_sample;
    uint32_t ch = frame->header.channels;
    if (nFrames == 0 || !buffer || ch == 0) return;

    // Compact remaining unread staging samples to front if needed
    if (_stageRead > 0 && _stageCount > _stageRead) {
        uint32_t rem = _stageCount - _stageRead;
        memmove(_stageLeft, _stageLeft + _stageRead, rem * sizeof(float));
        memmove(_stageRight, _stageRight + _stageRead, rem * sizeof(float));
        _stageCount = rem;
        _stageRead = 0;
    } else if (_stageRead >= _stageCount) {
        _stageCount = 0;
        _stageRead = 0;
    }

    uint32_t space = kSILStagingCapacity - _stageCount;
    if (nFrames > space) nFrames = space;

    double scale = 1.0 / (double)(1ULL << (bps - 1));
    const int32_t *ch0 = buffer[0];
    const int32_t *ch1 = (ch >= 2) ? buffer[1] : buffer[0];

    float *dstL = _stageLeft + _stageCount;
    float *dstR = _stageRight + _stageCount;
    for (uint32_t i = 0; i < nFrames; i++) {
        dstL[i] = (float)((double)ch0[i] * scale);
        dstR[i] = (float)((double)ch1[i] * scale);
    }
    _stageCount += nFrames;
    self.decodedSourceFrames += nFrames;
#endif
}

- (BOOL)openFileAtPath:(NSString *)path outputSampleRate:(double)outputSampleRate error:(NSError **)outError {
    [self close];
    self.filePath = path;
    self.outputSampleRate = (outputSampleRate > 0) ? outputSampleRate : 44100.0;
    self.eofReached = NO;
    self.decodedSourceFrames = 0;
    _sourceEOF = NO;
    _stageRead = 0;
    _stageCount = 0;

#ifdef SIL_HAS_LIBFLAC
    _decoder = FLAC__stream_decoder_new();
    if (!_decoder) {
        if (outError) {
            *outError = [NSError errorWithDomain:@"SILFLACDecoder" code:-1 userInfo:@{NSLocalizedDescriptionKey: @"Failed to allocate FLAC decoder"}];
        }
        return NO;
    }

    FLAC__StreamDecoderInitStatus initStatus = FLAC__stream_decoder_init_file(
        _decoder,
        path.fileSystemRepresentation,
        SILFLACWriteCallback,
        SILFLACMetadataCallback,
        SILFLACErrorCallback,
        (__bridge void *)self
    );
    if (initStatus != FLAC__STREAM_DECODER_INIT_STATUS_OK) {
        [self close];
        if (outError) {
            *outError = [NSError errorWithDomain:@"SILFLACDecoder" code:initStatus userInfo:@{NSLocalizedDescriptionKey: @"Failed to open FLAC file"}];
        }
        return NO;
    }

    if (!FLAC__stream_decoder_process_until_end_of_metadata(_decoder)) {
        [self close];
        if (outError) {
            *outError = [NSError errorWithDomain:@"SILFLACDecoder" code:-2 userInfo:@{NSLocalizedDescriptionKey: @"Failed to read FLAC metadata"}];
        }
        return NO;
    }

    if (fabs(self.sourceSampleRate - self.outputSampleRate) > 1.0) {
        AudioStreamBasicDescription inFmt = {0};
        inFmt.mSampleRate = self.sourceSampleRate;
        inFmt.mFormatID = kAudioFormatLinearPCM;
        inFmt.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked | kAudioFormatFlagIsNonInterleaved;
        inFmt.mFramesPerPacket = 1;
        inFmt.mChannelsPerFrame = 2;
        inFmt.mBitsPerChannel = 32;
        inFmt.mBytesPerPacket = sizeof(Float32);
        inFmt.mBytesPerFrame = sizeof(Float32);

        AudioStreamBasicDescription outFmt = inFmt;
        outFmt.mSampleRate = self.outputSampleRate;

        OSStatus st = AudioConverterNew(&inFmt, &outFmt, &_resampler);
        if (st != noErr) {
            _resampler = NULL;
        }
    }
    return YES;
#else
    if (outError) {
        *outError = [NSError errorWithDomain:@"SILFLACDecoder" code:-3 userInfo:@{NSLocalizedDescriptionKey: @"libFLAC is not linked"}];
    }
    return NO;
#endif
}

- (void)close {
    if (_resampler) {
        AudioConverterDispose(_resampler);
        _resampler = NULL;
    }
#ifdef SIL_HAS_LIBFLAC
    if (_decoder) {
        FLAC__stream_decoder_finish(_decoder);
        FLAC__stream_decoder_delete(_decoder);
        _decoder = NULL;
    }
#endif
    _stageRead = 0;
    _stageCount = 0;
    _sourceEOF = NO;
}

- (BOOL)decodeNextSourceFrame {
#ifdef SIL_HAS_LIBFLAC
    if (!_decoder || _sourceEOF) return NO;
    while (_stageRead >= _stageCount) {
        FLAC__StreamDecoderState st = FLAC__stream_decoder_get_state(_decoder);
        if (st == FLAC__STREAM_DECODER_END_OF_STREAM || st == FLAC__STREAM_DECODER_ABORTED) {
            _sourceEOF = YES;
            return NO;
        }
        if (!FLAC__stream_decoder_process_single(_decoder)) {
            _sourceEOF = YES;
            return NO;
        }
        if (FLAC__stream_decoder_get_state(_decoder) == FLAC__STREAM_DECODER_END_OF_STREAM && _stageRead >= _stageCount) {
            _sourceEOF = YES;
            return NO;
        }
    }
    return YES;
#else
    return NO;
#endif
}

- (OSStatus)provideResamplerInputFrames:(UInt32 *)ioPackets bufferList:(AudioBufferList *)ioData {
    if (_stageRead >= _stageCount) {
        if (![self decodeNextSourceFrame]) {
            *ioPackets = 0;
            ioData->mBuffers[0].mData = NULL;
            ioData->mBuffers[0].mDataByteSize = 0;
            ioData->mBuffers[1].mData = NULL;
            ioData->mBuffers[1].mDataByteSize = 0;
            return noErr;
        }
    }

    uint32_t avail = _stageCount - _stageRead;
    uint32_t take = MIN(avail, *ioPackets);
    *ioPackets = take;
    ioData->mBuffers[0].mData = _stageLeft + _stageRead;
    ioData->mBuffers[0].mDataByteSize = take * sizeof(Float32);
    ioData->mBuffers[1].mData = _stageRight + _stageRead;
    ioData->mBuffers[1].mDataByteSize = take * sizeof(Float32);
    _stageRead += take;
    return noErr;
}

- (uint32_t)decodeLeftBuffer:(float *)leftOut rightBuffer:(float *)rightOut maxOutputFrames:(uint32_t)maxOutputFrames {
    if (!leftOut || !rightOut || maxOutputFrames == 0) return 0;

    if (_resampler) {
        UInt32 ioPackets = maxOutputFrames;
        // Allocate small stack-friendly AudioBufferList for 2 non-interleaved channels
        uint8_t ablStorage[sizeof(AudioBufferList) + sizeof(AudioBuffer)];
        AudioBufferList *abl = (AudioBufferList *)ablStorage;
        abl->mNumberBuffers = 2;
        abl->mBuffers[0].mNumberChannels = 1;
        abl->mBuffers[0].mDataByteSize = maxOutputFrames * sizeof(Float32);
        abl->mBuffers[0].mData = leftOut;
        abl->mBuffers[1].mNumberChannels = 1;
        abl->mBuffers[1].mDataByteSize = maxOutputFrames * sizeof(Float32);
        abl->mBuffers[1].mData = rightOut;

        OSStatus st = AudioConverterFillComplexBuffer(_resampler,
                                                      SILResamplerInputProc,
                                                      (__bridge void *)self,
                                                      &ioPackets,
                                                      abl,
                                                      NULL);
        if (st != noErr || ioPackets == 0) {
            if (_sourceEOF && _stageRead >= _stageCount) {
                self.eofReached = YES;
            }
            return 0;
        }
        return ioPackets;
    }

    uint32_t totalWritten = 0;
    while (totalWritten < maxOutputFrames) {
        if (_stageRead >= _stageCount) {
            if (![self decodeNextSourceFrame]) {
                self.eofReached = YES;
                break;
            }
        }
        uint32_t avail = _stageCount - _stageRead;
        uint32_t take = MIN(avail, maxOutputFrames - totalWritten);
        memcpy(leftOut + totalWritten, _stageLeft + _stageRead, take * sizeof(float));
        memcpy(rightOut + totalWritten, _stageRight + _stageRead, take * sizeof(float));
        _stageRead += take;
        totalWritten += take;
    }
    return totalWritten;
}

- (BOOL)seekToTimeSeconds:(NSTimeInterval)seconds {
#ifdef SIL_HAS_LIBFLAC
    if (!_decoder || self.sourceSampleRate <= 0) return NO;
    double clamped = MAX(0.0, seconds);
    uint64_t targetSample = (uint64_t)(clamped * self.sourceSampleRate);
    if (self.totalSourceFrames > 0 && targetSample >= self.totalSourceFrames) {
        targetSample = self.totalSourceFrames - 1;
    }
    _stageRead = 0;
    _stageCount = 0;
    _sourceEOF = NO;
    self.eofReached = NO;
    if (_resampler) {
        AudioConverterReset(_resampler);
    }
    BOOL ok = FLAC__stream_decoder_seek_absolute(_decoder, targetSample);
    if (!ok) {
        FLAC__stream_decoder_flush(_decoder);
    }
    self.decodedSourceFrames = targetSample;
    return ok;
#else
    return NO;
#endif
}

@end
