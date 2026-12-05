#import "SILSpikeViewController.h"
#import "SILTheme.h"

#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreAudio/CoreAudioTypes.h>
#import <MediaPlayer/MediaPlayer.h>
#import <math.h>
#import <sys/utsname.h>

#ifdef SIL_HAS_LIBFLAC
#import <FLAC/format.h>
#endif

typedef struct {
    double phase;
    double phaseIncrement;
    double sampleRate;
    BOOL playing;
} SILToneGeneratorState;

static OSStatus SILToneRenderCallback(void *inRefCon,
                                      AudioUnitRenderActionFlags *ioActionFlags,
                                      const AudioTimeStamp *inTimeStamp,
                                      UInt32 inBusNumber,
                                      UInt32 inNumberFrames,
                                      AudioBufferList *ioData) {
    SILToneGeneratorState *state = (SILToneGeneratorState *)inRefCon;
    for (UInt32 bufIdx = 0; bufIdx < ioData->mNumberBuffers; bufIdx++) {
        Float32 *out = (Float32 *)ioData->mBuffers[bufIdx].mData;
        if (!state->playing) {
            memset(out, 0, inNumberFrames * sizeof(Float32));
        }
    }
    if (!state->playing) {
        return noErr;
    }

    double phase = state->phase;
    double inc = state->phaseIncrement;
    for (UInt32 frame = 0; frame < inNumberFrames; frame++) {
        Float32 sample = (Float32)(0.12 * sin(phase));
        for (UInt32 bufIdx = 0; bufIdx < ioData->mNumberBuffers; bufIdx++) {
            Float32 *out = (Float32 *)ioData->mBuffers[bufIdx].mData;
            out[frame] = sample;
        }
        phase += inc;
        if (phase >= 2.0 * M_PI) {
            phase -= 2.0 * M_PI;
        }
    }
    state->phase = phase;
    return noErr;
}

@interface SILSpikeViewController ()
@property (strong, nonatomic) UIView *heroCard;
@property (strong, nonatomic) CAGradientLayer *heroGradient;
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *subtitleLabel;
@property (strong, nonatomic) UITextView *diagnosticsTextView;
@property (strong, nonatomic) UIButton *audioTestButton;

@property (assign, nonatomic) AUGraph audioGraph;
@property (assign, nonatomic) AudioUnit eqUnit;
@property (assign, nonatomic) SILToneGeneratorState toneState;
@property (assign, nonatomic) BOOL audioConfigured;
@end

@implementation SILSpikeViewController

- (void)dealloc {
    [self teardownAudioGraph];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Silhouette — Phase 1 Probe";
    self.view.backgroundColor = [SILTheme canvasBackgroundColor];

    [self buildUI];
    [self refreshDiagnostics];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.heroGradient) {
        self.heroGradient.frame = self.heroCard.bounds;
    }
}

- (void)buildUI {
    self.heroCard = [[UIView alloc] init];
    self.heroCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SILTheme applySilverCardStyleToView:self.heroCard cornerRadius:14.0];
    self.heroGradient = [SILTheme silverHeaderGradientWithBounds:CGRectZero];
    self.heroGradient.cornerRadius = 14.0;
    [self.heroCard.layer insertSublayer:self.heroGradient atIndex:0];
    [self.view addSubview:self.heroCard];

    self.titleLabel = [[UILabel alloc] init];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.titleLabel.text = @"Silhouette Audio & Toolchain Probe";
    self.titleLabel.font = [UIFont systemFontOfSize:24.0 weight:UIFontWeightSemibold];
    self.titleLabel.textColor = [SILTheme primaryTextColor];
    [self.heroCard addSubview:self.titleLabel];

    self.subtitleLabel = [[UILabel alloc] init];
    self.subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.subtitleLabel.text = @"Standalone /Applications/Silhouette.app • ARMv7 • iOS 9.3.5 Target";
    self.subtitleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightRegular];
    self.subtitleLabel.textColor = [SILTheme secondaryTextColor];
    self.subtitleLabel.numberOfLines = 0;
    [self.heroCard addSubview:self.subtitleLabel];

    self.audioTestButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.audioTestButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.audioTestButton setTitle:@"Start 440 Hz AUGraph + NBandEQ Test" forState:UIControlStateNormal];
    self.audioTestButton.titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightMedium];
    self.audioTestButton.backgroundColor = [SILTheme surfaceColor];
    self.audioTestButton.layer.cornerRadius = 10.0;
    self.audioTestButton.layer.borderWidth = 1.0;
    self.audioTestButton.layer.borderColor = [SILTheme hairlineBorderColor].CGColor;
    [self.audioTestButton addTarget:self action:@selector(toggleAudioTest:) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.audioTestButton];

    self.diagnosticsTextView = [[UITextView alloc] init];
    self.diagnosticsTextView.translatesAutoresizingMaskIntoConstraints = NO;
    self.diagnosticsTextView.editable = NO;
    self.diagnosticsTextView.font = [UIFont fontWithName:@"Menlo" size:13.0] ?: [UIFont systemFontOfSize:13.0];
    self.diagnosticsTextView.textColor = [SILTheme primaryTextColor];
    self.diagnosticsTextView.textContainerInset = UIEdgeInsetsMake(16.0, 16.0, 16.0, 16.0);
    [SILTheme applySilverCardStyleToView:self.diagnosticsTextView cornerRadius:12.0];
    [self.view addSubview:self.diagnosticsTextView];

    // iOS 9 compatible Auto Layout using topLayoutGuide / bottomLayoutGuide
    [NSLayoutConstraint activateConstraints:@[
        [self.heroCard.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor constant:20.0],
        [self.heroCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24.0],
        [self.heroCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24.0],

        [self.titleLabel.topAnchor constraintEqualToAnchor:self.heroCard.topAnchor constant:20.0],
        [self.titleLabel.leadingAnchor constraintEqualToAnchor:self.heroCard.leadingAnchor constant:20.0],
        [self.titleLabel.trailingAnchor constraintEqualToAnchor:self.heroCard.trailingAnchor constant:-20.0],

        [self.subtitleLabel.topAnchor constraintEqualToAnchor:self.titleLabel.bottomAnchor constant:6.0],
        [self.subtitleLabel.leadingAnchor constraintEqualToAnchor:self.heroCard.leadingAnchor constant:20.0],
        [self.subtitleLabel.trailingAnchor constraintEqualToAnchor:self.heroCard.trailingAnchor constant:-20.0],
        [self.subtitleLabel.bottomAnchor constraintEqualToAnchor:self.heroCard.bottomAnchor constant:-20.0],

        [self.audioTestButton.topAnchor constraintEqualToAnchor:self.heroCard.bottomAnchor constant:16.0],
        [self.audioTestButton.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24.0],
        [self.audioTestButton.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24.0],
        [self.audioTestButton.heightAnchor constraintEqualToConstant:48.0],

        [self.diagnosticsTextView.topAnchor constraintEqualToAnchor:self.audioTestButton.bottomAnchor constant:16.0],
        [self.diagnosticsTextView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24.0],
        [self.diagnosticsTextView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24.0],
        [self.diagnosticsTextView.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor constant:-20.0]
    ]];
}

- (void)refreshDiagnostics {
    struct utsname sysInfo;
    uname(&sysInfo);
    NSString *machine = [NSString stringWithUTF8String:sysInfo.machine];

    UIDevice *device = [UIDevice currentDevice];
    NSProcessInfo *proc = [NSProcessInfo processInfo];
    NSString *docsPath = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *mediaMusicPath = @"/var/mobile/Media/Silhouette/Music";
    BOOL mediaDirExists = [[NSFileManager defaultManager] fileExistsAtPath:mediaMusicPath];

    AVAudioSession *session = [AVAudioSession sharedInstance];
    double hwRate = session.sampleRate;

#ifdef SIL_HAS_LIBFLAC
    NSString *flacStatus = [NSString stringWithFormat:@"Linked statically (libFLAC %s)", FLAC__VERSION_STRING];
#else
    NSString *flacStatus = @"Not linked yet (run scripts/build_libflac_armv7.sh)";
#endif

    NSString *pointerBits = (sizeof(void *) == 4) ? @"32-bit (ARMv7)" : @"64-bit";

    NSMutableString *report = [NSMutableString string];
    [report appendFormat:@"Hardware Machine : %@\n", machine];
    [report appendFormat:@"System Version   : %@ %@\n", device.systemName, device.systemVersion];
    [report appendFormat:@"Pointer Width    : %@\n", pointerBits];
    [report appendFormat:@"Physical RAM     : %.1f MB\n", (double)proc.physicalMemory / (1024.0 * 1024.0)];
    [report appendFormat:@"Bundle Path      : %@\n", [NSBundle mainBundle].bundlePath];
    [report appendFormat:@"Documents Path   : %@\n", docsPath];
    [report appendFormat:@"USB Media Path   : %@ (%@)\n", mediaMusicPath, mediaDirExists ? @"ready" : @"missing"];
    [report appendFormat:@"Hardware Rate    : %.0f Hz\n", hwRate];
    [report appendFormat:@"libFLAC Status   : %@\n", flacStatus];
    [report appendFormat:@"AUGraph Status   : %@\n", self.audioConfigured ? @"Running (RemoteIO + NBandEQ)" : @"Idle (tap button to verify)"];

    self.diagnosticsTextView.text = report;
}

- (void)toggleAudioTest:(id)sender {
    if (!self.audioConfigured) {
        NSError *err = nil;
        if (![self setupAndStartAudioGraph:&err]) {
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Audio Probe Failed"
                                                                       message:err.localizedDescription ?: @"Unknown CoreAudio error"
                                                                preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:alert animated:YES completion:nil];
            return;
        }
    }

    _toneState.playing = !_toneState.playing;
    NSString *btnTitle = _toneState.playing
        ? @"Stop 440 Hz AUGraph + NBandEQ Test"
        : @"Start 440 Hz AUGraph + NBandEQ Test";
    [self.audioTestButton setTitle:btnTitle forState:UIControlStateNormal];
    [self refreshDiagnostics];
}

- (BOOL)setupAndStartAudioGraph:(NSError **)outError {
    NSError *sessionErr = nil;
    AVAudioSession *session = [AVAudioSession sharedInstance];
    if (![session setCategory:AVAudioSessionCategoryPlayback error:&sessionErr] ||
        ![session setActive:YES error:&sessionErr]) {
        if (outError) *outError = sessionErr;
        return NO;
    }

    double sampleRate = session.sampleRate > 0 ? session.sampleRate : 44100.0;
    self.toneState = (SILToneGeneratorState){
        .phase = 0.0,
        .phaseIncrement = (2.0 * M_PI * 440.0) / sampleRate,
        .sampleRate = sampleRate,
        .playing = NO
    };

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

    AudioUnit ioUnit = NULL;
    status = AUGraphNodeInfo(_audioGraph, ioNode, NULL, &ioUnit);
    if (status != noErr) goto fail;
    status = AUGraphNodeInfo(_audioGraph, eqNode, NULL, &_eqUnit);
    if (status != noErr) goto fail;

    AudioStreamBasicDescription floatNonInterleaved = {0};
    floatNonInterleaved.mSampleRate = sampleRate;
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
    status = AudioUnitSetProperty(ioUnit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &floatNonInterleaved, sizeof(floatNonInterleaved));
    if (status != noErr) goto fail;

    // Configure 10 bands on NBandEQ to verify EQ unit capability on iOS 9.3.5
    UInt32 numBands = 10;
    status = AudioUnitSetProperty(_eqUnit, kAUNBandEQProperty_NumberOfBands, kAudioUnitScope_Global, 0, &numBands, sizeof(numBands));
    if (status != noErr) goto fail;

    AURenderCallbackStruct cb = { .inputProc = SILToneRenderCallback, .inputProcRefCon = &_toneState };
    status = AUGraphSetNodeInputCallback(_audioGraph, eqNode, 0, &cb);
    if (status != noErr) goto fail;

    status = AUGraphConnectNodeInput(_audioGraph, eqNode, 0, ioNode, 0);
    if (status != noErr) goto fail;

    status = AUGraphInitialize(_audioGraph);
    if (status != noErr) goto fail;

    status = AUGraphStart(_audioGraph);
    if (status != noErr) goto fail;

    self.audioConfigured = YES;
    return YES;

fail:
    [self teardownAudioGraph];
    if (outError) {
        *outError = [NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:@{
            NSLocalizedDescriptionKey: [NSString stringWithFormat:@"AUGraph/AudioUnit failed with OSStatus %d", (int)status]
        }];
    }
    return NO;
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
    self.audioConfigured = NO;
}

@end
