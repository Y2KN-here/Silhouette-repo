#import "SILAudioEngine.h"
#import "SILRingBuffer.h"
#import "Decoder/SILAudioDecoding.h"
#import "Decoder/SILFLACDecoder.h"
#import "Decoder/SILExtAudioDecoder.h"
#import "Library/SILModels.h"

#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreAudio/CoreAudioTypes.h>
#import <MediaPlayer/MediaPlayer.h>
#import <libkern/OSAtomic.h>

static const uint32_t kSILRingCapacityFrames = 131072; // ~2.97s @ 44.1 kHz
static const uint32_t kSILDecodeChunkFrames = 4096;

typedef struct {
    SILRingBuffer ringBuffer;
    volatile int32_t playing;
    volatile int32_t decoderEOF;
    volatile int32_t trackEnded;
    volatile int32_t gaplessArmed;
    volatile int32_t gaplessFired;
    volatile uint64_t gaplessBoundaryFrame;
    volatile uint64_t playedOutputFrames;
    double outputSampleRate;
} SILRenderContext;

static OSStatus SILAudioRenderCallback(void *inRefCon,
                                       AudioUnitRenderActionFlags *ioActionFlags,
                                       const AudioTimeStamp *inTimeStamp,
                                       UInt32 inBusNumber,
                                       UInt32 inNumberFrames,
                                       AudioBufferList *ioData) {
    SILRenderContext *ctx = (SILRenderContext *)inRefCon;
    if (ioData->mNumberBuffers < 2) {
        return noErr;
    }

    float *outL = (float *)ioData->mBuffers[0].mData;
    float *outR = (float *)ioData->mBuffers[1].mData;

    if (!ctx->playing) {
        memset(outL, 0, inNumberFrames * sizeof(float));
        memset(outR, 0, inNumberFrames * sizeof(float));
        return noErr;
    }

    uint32_t got = SILRingBufferRead(&ctx->ringBuffer, outL, outR, inNumberFrames);
    if (got < inNumberFrames) {
        uint32_t rem = inNumberFrames - got;
        memset(outL + got, 0, rem * sizeof(float));
        memset(outR + got, 0, rem * sizeof(float));
        if (ctx->decoderEOF && !ctx->gaplessArmed && SILRingBufferAvailableRead(&ctx->ringBuffer) == 0) {
            ctx->trackEnded = 1;
        }
    }

    uint64_t newPlayed = ctx->playedOutputFrames + got;
    if (ctx->gaplessArmed && newPlayed >= ctx->gaplessBoundaryFrame) {
        newPlayed -= ctx->gaplessBoundaryFrame;
        ctx->gaplessArmed = 0;
        ctx->gaplessFired = 1;
        OSMemoryBarrier();
    }
    ctx->playedOutputFrames = newPlayed;
    return noErr;
}

@interface SILAudioEngine () {
    SILRenderContext _renderCtx;
    AUGraph _audioGraph;
    AudioUnit _eqUnit;
    AudioUnit _ioUnit;

    float *_decodeScratchL;
    float *_decodeScratchR;
}

@property (strong, nonatomic) id<SILAudioDecoding> activeDecoder;
@property (strong, nonatomic) NSThread *decodeThread;
@property (strong, nonatomic) NSCondition *decodeCondition;
@property (assign, nonatomic) BOOL decodeShouldStop;
@property (assign, nonatomic) BOOL seekRequested;
@property (assign, nonatomic) NSTimeInterval pendingSeekSeconds;
@property (assign, nonatomic) uint64_t seekBaseOutputFrames;

@property (strong, nonatomic) SILTrack *queuedNextTrack;
@property (strong, nonatomic) UIImage *queuedNextArtwork;
@property (strong, nonatomic) SILTrack *pendingGaplessTrack;
@property (strong, nonatomic) UIImage *pendingGaplessArtwork;
@property (assign, nonatomic) BOOL gaplessPreloadedForCurrentTrack;

@property (strong, nonatomic) NSTimer *uiTickTimer;
@property (strong, nonatomic) SILTrack *currentTrack;
@property (strong, nonatomic) UIImage *currentArtwork;
@property (assign, nonatomic) BOOL isPlaying;
@property (assign, nonatomic) double outputSampleRate;
@property (assign, nonatomic) BOOL wasPlayingBeforeInterruption;
@property (assign, nonatomic) BOOL graphReady;
@property (assign, nonatomic) BOOL eqEnabled;
@property (strong, nonatomic) NSArray<NSNumber *> *eqGains;
@end

@implementation SILAudioEngine

+ (instancetype)sharedEngine {
    static SILAudioEngine *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SILAudioEngine alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _decodeCondition = [[NSCondition alloc] init];
        _decodeScratchL = (float *)calloc(kSILDecodeChunkFrames, sizeof(float));
        _decodeScratchR = (float *)calloc(kSILDecodeChunkFrames, sizeof(float));
        SILRingBufferInit(&_renderCtx.ringBuffer, kSILRingCapacityFrames);
        _eqEnabled = YES;
        _eqGains = @[@0, @0, @0, @0, @0, @0, @0, @0, @0, @0];

        [self registerSessionNotifications];
        [self setupRemoteCommands];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [self stop];
    [self teardownAudioGraph];
    SILRingBufferFree(&_renderCtx.ringBuffer);
    free(_decodeScratchL);
    free(_decodeScratchR);
}

#pragma mark - Audio Session & Notifications

- (void)registerSessionNotifications {
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self
           selector:@selector(handleAudioInterruption:)
               name:AVAudioSessionInterruptionNotification
             object:[AVAudioSession sharedInstance]];
    [nc addObserver:self
           selector:@selector(handleRouteChange:)
               name:AVAudioSessionRouteChangeNotification
             object:[AVAudioSession sharedInstance]];
    [nc addObserver:self
           selector:@selector(handleMediaServicesReset:)
               name:AVAudioSessionMediaServicesWereResetNotification
             object:[AVAudioSession sharedInstance]];
}

- (BOOL)activateAudioSession:(NSError **)outError {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    if (![session setCategory:AVAudioSessionCategoryPlayback error:outError]) {
        return NO;
    }
    if (![session setActive:YES error:outError]) {
        return NO;
    }
    self.outputSampleRate = (session.sampleRate > 0) ? session.sampleRate : 44100.0;
    _renderCtx.outputSampleRate = self.outputSampleRate;
    return YES;
}

- (void)handleAudioInterruption:(NSNotification *)note {
    NSNumber *typeNum = note.userInfo[AVAudioSessionInterruptionTypeKey];
    if (!typeNum) return;

    AVAudioSessionInterruptionType type = (AVAudioSessionInterruptionType)typeNum.unsignedIntegerValue;
    if (type == AVAudioSessionInterruptionTypeBegan) {
        self.wasPlayingBeforeInterruption = self.isPlaying;
        if (self.isPlaying) {
            [self pause];
        }
    } else if (type == AVAudioSessionInterruptionTypeEnded) {
        NSNumber *optNum = note.userInfo[AVAudioSessionInterruptionOptionKey];
        if (optNum && (optNum.unsignedIntegerValue & AVAudioSessionInterruptionOptionShouldResume) && self.wasPlayingBeforeInterruption) {
            [self activateAudioSession:nil];
            [self resume];
        }
        self.wasPlayingBeforeInterruption = NO;
    }
}

- (void)handleRouteChange:(NSNotification *)note {
    NSNumber *reasonNum = note.userInfo[AVAudioSessionRouteChangeReasonKey];
    if (!reasonNum) return;

    AVAudioSessionRouteChangeReason reason = (AVAudioSessionRouteChangeReason)reasonNum.unsignedIntegerValue;
    if (reason == AVAudioSessionRouteChangeReasonOldDeviceUnavailable) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.isPlaying) {
                [self pause];
            }
        });
    }
}

- (void)handleMediaServicesReset:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL wasPlaying = self.isPlaying;
        SILTrack *track = self.currentTrack;
        UIImage *art = self.currentArtwork;
        [self teardownAudioGraph];
        if (wasPlaying && track) {
            [self playTrack:track artwork:art error:nil];
        }
    });
}

#pragma mark - AUGraph Setup

- (BOOL)ensureAudioGraphReady:(NSError **)outError {
    if (![self activateAudioSession:outError]) {
        return NO;
    }
    if (self.graphReady) {
        return YES;
    }

    OSStatus status = NewAUGraph(&_audioGraph);
    if (status != noErr) goto fail;

    AudioComponentDescription ioDesc = {
        .componentType = kAudioUnitType_Output,
        .componentSubType = kAudioUnitSubType_RemoteIO,
        .componentManufacturer = kAudioUnitManufacturer_Apple
    };
    AudioComponentDescription eqDesc = {
        .componentType = kAudioUnitType_Effect,
        .componentSubType = kAudioUnitSubType_NBandEQ,
        .componentManufacturer = kAudioUnitManufacturer_Apple
    };

    AUNode ioNode = 0, eqNode = 0;
    status = AUGraphAddNode(_audioGraph, &ioDesc, &ioNode);
    if (status != noErr) goto fail;
    status = AUGraphAddNode(_audioGraph, &eqDesc, &eqNode);
    if (status != noErr) goto fail;

    status = AUGraphOpen(_audioGraph);
    if (status != noErr) goto fail;

    status = AUGraphNodeInfo(_audioGraph, ioNode, NULL, &_ioUnit);
    if (status != noErr) goto fail;
    status = AUGraphNodeInfo(_audioGraph, eqNode, NULL, &_eqUnit);
    if (status != noErr) goto fail;

    AudioStreamBasicDescription floatNonInterleaved = {0};
    floatNonInterleaved.mSampleRate = self.outputSampleRate;
    floatNonInterleaved.mFormatID = kAudioFormatLinearPCM;
    floatNonInterleaved.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked | kAudioFormatFlagIsNonInterleaved;
    floatNonInterleaved.mFramesPerPacket = 1;
    floatNonInterleaved.mChannelsPerFrame = 2;
    floatNonInterleaved.mBitsPerChannel = 32;
    floatNonInterleaved.mBytesPerPacket = sizeof(Float32);
    floatNonInterleaved.mBytesPerFrame = sizeof(Float32);

    status = AudioUnitSetProperty(_eqUnit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &floatNonInterleaved, sizeof(floatNonInterleaved));
    if (status != noErr) goto fail;
    status = AudioUnitSetProperty(_eqUnit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 0, &floatNonInterleaved, sizeof(floatNonInterleaved));
    if (status != noErr) goto fail;
    status = AudioUnitSetProperty(_ioUnit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &floatNonInterleaved, sizeof(floatNonInterleaved));
    if (status != noErr) goto fail;

    // Allow up to 4096 frames per render slice so iOS screen-lock power-saving buffer sizes
    // do not trigger kAudioUnitErr_TooManyFramesToProcess (-10874) on AUNBandEQ / RemoteIO.
    UInt32 maxFramesPerSlice = 4096;
    AudioUnitSetProperty(_eqUnit, kAudioUnitProperty_MaximumFramesPerSlice, kAudioUnitScope_Global, 0, &maxFramesPerSlice, sizeof(maxFramesPerSlice));
    AudioUnitSetProperty(_ioUnit, kAudioUnitProperty_MaximumFramesPerSlice, kAudioUnitScope_Global, 0, &maxFramesPerSlice, sizeof(maxFramesPerSlice));

    [self configureNBandEQBands];

    AURenderCallbackStruct cb = { .inputProc = SILAudioRenderCallback, .inputProcRefCon = &_renderCtx };
    status = AUGraphSetNodeInputCallback(_audioGraph, eqNode, 0, &cb);
    if (status != noErr) goto fail;

    status = AUGraphConnectNodeInput(_audioGraph, eqNode, 0, ioNode, 0);
    if (status != noErr) goto fail;

    status = AUGraphInitialize(_audioGraph);
    if (status != noErr) goto fail;

    status = AUGraphStart(_audioGraph);
    if (status != noErr) goto fail;

    self.graphReady = YES;
    [self applyEQParametersToUnit];
    return YES;

fail:
    [self teardownAudioGraph];
    if (outError) {
        *outError = [NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:@{
            NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Core Audio AUGraph setup failed (%d)", (int)status]
        }];
    }
    return NO;
}

- (void)configureNBandEQBands {
    if (!_eqUnit) return;
    UInt32 numBands = 10;
    AudioUnitSetProperty(_eqUnit, kAUNBandEQProperty_NumberOfBands, kAudioUnitScope_Global, 0, &numBands, sizeof(numBands));

    static const float freqs[10] = {31.25f, 62.5f, 125.0f, 250.0f, 500.0f, 1000.0f, 2000.0f, 4000.0f, 8000.0f, 16000.0f};
    for (UInt32 i = 0; i < 10; i++) {
        AudioUnitSetParameter(_eqUnit, kAUNBandEQParam_FilterType + i, kAudioUnitScope_Global, 0, kAUNBandEQFilterType_Parametric, 0);
        AudioUnitSetParameter(_eqUnit, kAUNBandEQParam_Frequency + i, kAudioUnitScope_Global, 0, freqs[i], 0);
        AudioUnitSetParameter(_eqUnit, kAUNBandEQParam_Bandwidth + i, kAudioUnitScope_Global, 0, 1.0f, 0);
        AudioUnitSetParameter(_eqUnit, kAUNBandEQParam_BypassBand + i, kAudioUnitScope_Global, 0, 0.0f, 0);
        AudioUnitSetParameter(_eqUnit, kAUNBandEQParam_Gain + i, kAudioUnitScope_Global, 0, 0.0f, 0);
    }
}

- (void)setEqualizerEnabled:(BOOL)enabled bandGains:(NSArray<NSNumber *> *)gains {
    self.eqEnabled = enabled;
    if (gains.count == 10) {
        self.eqGains = [gains copy];
    }
    [self applyEQParametersToUnit];
}

- (void)applyEQParametersToUnit {
    if (!_eqUnit) return;
    UInt32 bypass = self.eqEnabled ? 0 : 1;
    AudioUnitSetProperty(_eqUnit, kAudioUnitProperty_BypassEffect, kAudioUnitScope_Global, 0, &bypass, sizeof(bypass));
    for (UInt32 i = 0; i < 10 && i < (UInt32)self.eqGains.count; i++) {
        float g = MAX(-12.0f, MIN(12.0f, self.eqGains[i].floatValue));
        AudioUnitSetParameter(_eqUnit, kAUNBandEQParam_Gain + i, kAudioUnitScope_Global, 0, g, 0);
    }
}

- (void)teardownAudioGraph {
    if (_audioGraph) {
        AUGraphStop(_audioGraph);
        AUGraphUninitialize(_audioGraph);
        AUGraphClose(_audioGraph);
        DisposeAUGraph(_audioGraph);
        _audioGraph = NULL;
    }
    _eqUnit = NULL;
    _ioUnit = NULL;
    self.graphReady = NO;
}

#pragma mark - Transport Controls

- (id<SILAudioDecoding>)createDecoderForPath:(NSString *)path {
    NSString *ext = [path.pathExtension lowercaseString];
    if ([ext isEqualToString:@"flac"]) {
        return [[SILFLACDecoder alloc] init];
    }
    return [[SILExtAudioDecoder alloc] init];
}

- (BOOL)playTrack:(SILTrack *)track artwork:(UIImage *)artwork error:(NSError **)outError {
    if (!track || track.filePath.length == 0) return NO;
    if (![self ensureAudioGraphReady:outError]) return NO;

    [self stopDecodeThread];

    id<SILAudioDecoding> decoder = [self createDecoderForPath:track.filePath];
    if (![decoder openFileAtPath:track.filePath outputSampleRate:self.outputSampleRate error:outError]) {
        return NO;
    }

    _renderCtx.playing = 0;
    OSMemoryBarrier();
    SILRingBufferReset(&_renderCtx.ringBuffer);
    _renderCtx.decoderEOF = 0;
    _renderCtx.trackEnded = 0;
    _renderCtx.gaplessArmed = 0;
    _renderCtx.gaplessFired = 0;
    _renderCtx.gaplessBoundaryFrame = 0;
    _renderCtx.playedOutputFrames = 0;
    self.seekBaseOutputFrames = 0;
    self.seekRequested = NO;

    [_decodeCondition lock];
    self.pendingGaplessTrack = nil;
    self.pendingGaplessArtwork = nil;
    self.gaplessPreloadedForCurrentTrack = NO;
    [_decodeCondition unlock];

    self.activeDecoder = decoder;
    self.currentTrack = track;
    self.currentArtwork = artwork;
    self.isPlaying = YES;
    _renderCtx.playing = 1;
    OSMemoryBarrier();

    [self startDecodeThread];
    [self startUITickTimer];
    [self updateNowPlayingInfo];
    [self.delegate audioEngineDidChangePlayingState:YES];
    return YES;
}

- (void)setNextGaplessTrack:(SILTrack *)track artwork:(UIImage *)artwork {
    [_decodeCondition lock];
    self.queuedNextTrack = track;
    self.queuedNextArtwork = artwork;
    [_decodeCondition signal];
    [_decodeCondition unlock];
}

- (void)pause {
    _renderCtx.playing = 0;
    OSMemoryBarrier();
    self.isPlaying = NO;
    [self stopUITickTimer];
    [self updateNowPlayingInfo];
    [self.delegate audioEngineDidChangePlayingState:NO];
}

- (void)resume {
    if (!self.activeDecoder) return;
    [self activateAudioSession:nil];
    _renderCtx.playing = 1;
    OSMemoryBarrier();
    self.isPlaying = YES;
    [_decodeCondition lock];
    [_decodeCondition signal];
    [_decodeCondition unlock];
    [self startUITickTimer];
    [self updateNowPlayingInfo];
    [self.delegate audioEngineDidChangePlayingState:YES];
}

- (void)stop {
    _renderCtx.playing = 0;
    OSMemoryBarrier();
    self.isPlaying = NO;
    [self stopUITickTimer];
    [self stopDecodeThread];
    [self.activeDecoder close];
    self.activeDecoder = nil;
    self.currentTrack = nil;
    [_decodeCondition lock];
    self.queuedNextTrack = nil;
    self.queuedNextArtwork = nil;
    self.pendingGaplessTrack = nil;
    self.pendingGaplessArtwork = nil;
    [_decodeCondition unlock];
    SILRingBufferReset(&_renderCtx.ringBuffer);
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = nil;
    [self.delegate audioEngineDidChangePlayingState:NO];
}

- (void)seekToTime:(NSTimeInterval)seconds {
    if (!self.activeDecoder) return;
    NSTimeInterval clamped = MAX(0.0, seconds);
    if (self.currentTrack.duration > 0) {
        clamped = MIN(clamped, self.currentTrack.duration);
    }

    [_decodeCondition lock];
    self.pendingSeekSeconds = clamped;
    self.seekRequested = YES;
    [_decodeCondition signal];
    [_decodeCondition unlock];

    [self updateNowPlayingInfoWithElapsed:clamped];
}

- (NSTimeInterval)currentTime {
    if (self.outputSampleRate <= 0) return 0.0;
    uint64_t frames = self.seekBaseOutputFrames + _renderCtx.playedOutputFrames;
    NSTimeInterval t = (double)frames / self.outputSampleRate;
    if (self.currentTrack && self.currentTrack.duration > 0) {
        t = MIN(t, self.currentTrack.duration);
    }
    return t;
}

#pragma mark - Background Streaming Decode Thread (with Gapless Pre-Buffering)

- (void)startDecodeThread {
    self.decodeShouldStop = NO;
    self.decodeThread = [[NSThread alloc] initWithTarget:self selector:@selector(decodeLoop) object:nil];
    self.decodeThread.name = @"com.silhouette.flac.decode";
    self.decodeThread.threadPriority = 0.85;
    [self.decodeThread start];
}

- (void)stopDecodeThread {
    if (!self.decodeThread) return;
    [_decodeCondition lock];
    self.decodeShouldStop = YES;
    [_decodeCondition signal];
    [_decodeCondition unlock];

    while (!self.decodeThread.isFinished) {
        [NSThread sleepForTimeInterval:0.005];
    }
    self.decodeThread = nil;
}

- (void)decodeLoop {
    @autoreleasepool {
        uint64_t decodedOutputFramesThisTrack = 0;

        while (true) {
            [_decodeCondition lock];
            if (self.decodeShouldStop) {
                [_decodeCondition unlock];
                break;
            }
            if (self.seekRequested) {
                NSTimeInterval targetSec = self.pendingSeekSeconds;
                self.seekRequested = NO;
                BOOL hadPendingGapless = self.gaplessPreloadedForCurrentTrack;
                SILTrack *curTrack = self.currentTrack;
                self.pendingGaplessTrack = nil;
                self.pendingGaplessArtwork = nil;
                self.gaplessPreloadedForCurrentTrack = NO;
                [_decodeCondition unlock];

                int32_t wasPlaying = _renderCtx.playing;
                _renderCtx.playing = 0;
                OSMemoryBarrier();
                SILRingBufferReset(&_renderCtx.ringBuffer);
                _renderCtx.decoderEOF = 0;
                _renderCtx.trackEnded = 0;
                _renderCtx.gaplessArmed = 0;
                _renderCtx.gaplessFired = 0;
                _renderCtx.gaplessBoundaryFrame = 0;
                _renderCtx.playedOutputFrames = 0;

                if (hadPendingGapless && curTrack.filePath.length > 0) {
                    id<SILAudioDecoding> reopened = [self createDecoderForPath:curTrack.filePath];
                    if ([reopened openFileAtPath:curTrack.filePath outputSampleRate:self.outputSampleRate error:nil]) {
                        [self.activeDecoder close];
                        self.activeDecoder = reopened;
                    }
                }

                self.seekBaseOutputFrames = (uint64_t)(targetSec * self.outputSampleRate);
                decodedOutputFramesThisTrack = 0;
                [self.activeDecoder seekToTimeSeconds:targetSec];
                _renderCtx.playing = wasPlaying;
                OSMemoryBarrier();
                continue;
            }
            [_decodeCondition unlock];

            if (self.activeDecoder.eofReached) {
                [_decodeCondition lock];
                SILTrack *nextTrack = (!self.gaplessPreloadedForCurrentTrack) ? self.queuedNextTrack : nil;
                UIImage *nextArt = self.queuedNextArtwork;
                [_decodeCondition unlock];

                if (nextTrack && nextTrack.filePath.length > 0) {
                    id<SILAudioDecoding> nextDec = [self createDecoderForPath:nextTrack.filePath];
                    if ([nextDec openFileAtPath:nextTrack.filePath outputSampleRate:self.outputSampleRate error:nil]) {
                        uint64_t boundary = decodedOutputFramesThisTrack;
                        _renderCtx.gaplessBoundaryFrame = boundary;
                        OSMemoryBarrier();
                        _renderCtx.gaplessArmed = 1;
                        _renderCtx.decoderEOF = 0;
                        OSMemoryBarrier();

                        [self.activeDecoder close];
                        self.activeDecoder = nextDec;
                        decodedOutputFramesThisTrack = 0;

                        [_decodeCondition lock];
                        self.pendingGaplessTrack = nextTrack;
                        self.pendingGaplessArtwork = nextArt;
                        self.queuedNextTrack = nil;
                        self.queuedNextArtwork = nil;
                        self.gaplessPreloadedForCurrentTrack = YES;
                        [_decodeCondition unlock];
                        continue;
                    }
                }

                _renderCtx.decoderEOF = 1;
                OSMemoryBarrier();
                if (_renderCtx.gaplessFired || _renderCtx.trackEnded) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        [self handleEngineEvents];
                    });
                }
                [_decodeCondition lock];
                if (!self.decodeShouldStop && !self.seekRequested) {
                    [_decodeCondition waitUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.20]];
                }
                [_decodeCondition unlock];
                continue;
            }

            if (_renderCtx.gaplessFired || _renderCtx.trackEnded) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [self handleEngineEvents];
                });
            }

            // Sleep until resumed when paused (zero CPU wakeups while paused)
            if (!_renderCtx.playing) {
                [_decodeCondition lock];
                if (!self.decodeShouldStop && !self.seekRequested && !_renderCtx.playing) {
                    [_decodeCondition wait];
                }
                [_decodeCondition unlock];
                continue;
            }

            uint32_t freeSpace = SILRingBufferAvailableWrite(&_renderCtx.ringBuffer);
            if (freeSpace < kSILDecodeChunkFrames) {
                [_decodeCondition lock];
                if (!self.decodeShouldStop && !self.seekRequested) {
                    [_decodeCondition waitUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.20]];
                }
                [_decodeCondition unlock];
                continue;
            }

            uint32_t decoded = [self.activeDecoder decodeLeftBuffer:_decodeScratchL
                                                         rightBuffer:_decodeScratchR
                                                     maxOutputFrames:kSILDecodeChunkFrames];
            if (decoded > 0) {
                SILRingBufferWrite(&_renderCtx.ringBuffer, _decodeScratchL, _decodeScratchR, decoded);
                decodedOutputFramesThisTrack += decoded;
            }
        }
    }
}

#pragma mark - UI Timer, Gapless Boundary & Track End Detection

- (void)startUITickTimer {
    [self stopUITickTimer];
    self.uiTickTimer = [NSTimer timerWithTimeInterval:0.50
                                               target:self
                                             selector:@selector(onUITick:)
                                             userInfo:nil
                                              repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:self.uiTickTimer forMode:NSRunLoopCommonModes];
}

- (void)stopUITickTimer {
    [self.uiTickTimer invalidate];
    self.uiTickTimer = nil;
}

- (void)handleEngineEvents {
    if (_renderCtx.gaplessFired) {
        _renderCtx.gaplessFired = 0;
        OSMemoryBarrier();

        [_decodeCondition lock];
        SILTrack *newTrack = self.pendingGaplessTrack;
        UIImage *newArt = self.pendingGaplessArtwork;
        self.pendingGaplessTrack = nil;
        self.pendingGaplessArtwork = nil;
        self.gaplessPreloadedForCurrentTrack = NO;
        [_decodeCondition unlock];

        if (newTrack) {
            self.seekBaseOutputFrames = 0;
            self.currentTrack = newTrack;
            self.currentArtwork = newArt;
            [self updateNowPlayingInfo];
            [self.delegate audioEngineDidTransitionGaplesslyToTrack:newTrack];
        }
    }

    if (_renderCtx.trackEnded) {
        _renderCtx.trackEnded = 0;
        _renderCtx.playing = 0;
        OSMemoryBarrier();
        [self.delegate audioEngineDidFinishCurrentTrack];
    }
}

- (void)onUITick:(NSTimer *)timer {
    [self handleEngineEvents];
    if (self.isPlaying) {
        [self.delegate audioEngineDidUpdatePlaybackTime:[self currentTime]];
    }
}

#pragma mark - Lock Screen & Remote Commands

- (void)setupRemoteCommands {
    if (!NSClassFromString(@"MPRemoteCommandCenter")) {
        return;
    }
    MPRemoteCommandCenter *cc = [MPRemoteCommandCenter sharedCommandCenter];

    cc.playCommand.enabled = YES;
    [cc.playCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
        [self resume];
        return MPRemoteCommandHandlerStatusSuccess;
    }];

    cc.pauseCommand.enabled = YES;
    [cc.pauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
        [self pause];
        return MPRemoteCommandHandlerStatusSuccess;
    }];

    cc.togglePlayPauseCommand.enabled = YES;
    [cc.togglePlayPauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
        if (self.isPlaying) [self pause];
        else [self resume];
        return MPRemoteCommandHandlerStatusSuccess;
    }];

    cc.nextTrackCommand.enabled = YES;
    [cc.nextTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
        [self.delegate audioEngineDidRequestNextTrack];
        return MPRemoteCommandHandlerStatusSuccess;
    }];

    cc.previousTrackCommand.enabled = YES;
    [cc.previousTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
        [self.delegate audioEngineDidRequestPreviousTrack];
        return MPRemoteCommandHandlerStatusSuccess;
    }];

    if ([cc respondsToSelector:@selector(changePlaybackPositionCommand)]) {
        cc.changePlaybackPositionCommand.enabled = YES;
        [cc.changePlaybackPositionCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
            MPChangePlaybackPositionCommandEvent *posEvent = (MPChangePlaybackPositionCommandEvent *)event;
            [self seekToTime:posEvent.positionTime];
            return MPRemoteCommandHandlerStatusSuccess;
        }];
    }
}

- (void)updateNowPlayingInfo {
    [self updateNowPlayingInfoWithElapsed:[self currentTime]];
}

- (void)updateNowPlayingInfoWithElapsed:(NSTimeInterval)elapsed {
    if (!self.currentTrack) return;
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    info[MPMediaItemPropertyTitle] = self.currentTrack.title ?: @"Unknown Track";
    info[MPMediaItemPropertyArtist] = self.currentTrack.artist ?: @"Unknown Artist";
    info[MPMediaItemPropertyAlbumTitle] = self.currentTrack.album ?: @"Unknown Album";
    info[MPMediaItemPropertyPlaybackDuration] = @(MAX(0.0, self.currentTrack.duration));
    info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(MAX(0.0, elapsed));
    info[MPNowPlayingInfoPropertyPlaybackRate] = @(self.isPlaying ? 1.0 : 0.0);

    if (self.currentArtwork) {
        MPMediaItemArtwork *mpArt = [[MPMediaItemArtwork alloc] initWithImage:self.currentArtwork];
        if (mpArt) {
            info[MPMediaItemPropertyArtwork] = mpArt;
        }
    }
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = info;
}

@end
