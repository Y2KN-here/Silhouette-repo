#import "SILEqualizerViewController.h"
#import "App/SILTheme.h"
#import "AudioEngine/SILAudioEngine.h"

@interface SILEqualizerViewController ()
@property (strong, nonatomic) UIView *topCard;
@property (strong, nonatomic) UISwitch *enableSwitch;
@property (strong, nonatomic) UISegmentedControl *presetControl;
@property (strong, nonatomic) UIView *bandsCard;
@property (strong, nonatomic) NSMutableArray<UISlider *> *bandSliders;
@property (strong, nonatomic) NSMutableArray<UILabel *> *bandGainLabels;
@property (strong, nonatomic) NSArray<NSString *> *bandNames;
@end

@implementation SILEqualizerViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Equaliser";
    self.view.backgroundColor = [SILTheme steelTextureColor];
    self.bandNames = @[@"31", @"62", @"125", @"250", @"500", @"1K", @"2K", @"4K", @"8K", @"16K"];
    self.bandSliders = [NSMutableArray array];
    self.bandGainLabels = [NSMutableArray array];

    [self buildUI];
    [self applyPresetIndex:0];
}

- (void)buildUI {
    _topCard = [[UIView alloc] init];
    _topCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SILTheme applySilverCardStyleToView:_topCard cornerRadius:12.0];
    [self.view addSubview:_topCard];

    UILabel *eqLbl = [[UILabel alloc] init];
    eqLbl.translatesAutoresizingMaskIntoConstraints = NO;
    eqLbl.text = @"10-Band Equaliser (AudioUnit NBandEQ)";
    eqLbl.font = [UIFont systemFontOfSize:16.5 weight:UIFontWeightSemibold];
    eqLbl.textColor = [SILTheme primaryTextColor];
    [_topCard addSubview:eqLbl];

    _enableSwitch = [[UISwitch alloc] init];
    _enableSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    _enableSwitch.on = YES;
    _enableSwitch.onTintColor = [SILTheme accentColor];
    [_enableSwitch addTarget:self action:@selector(onToggleEnable:) forControlEvents:UIControlEventValueChanged];
    [_topCard addSubview:_enableSwitch];

    _presetControl = [[UISegmentedControl alloc] initWithItems:@[@"Flat", @"Acoustic", @"Bass", @"Jazz", @"Rock", @"Vocal"]];
    _presetControl.translatesAutoresizingMaskIntoConstraints = NO;
    _presetControl.selectedSegmentIndex = 0;
    _presetControl.tintColor = [SILTheme accentColor];
    [_presetControl addTarget:self action:@selector(onPresetChanged:) forControlEvents:UIControlEventValueChanged];
    [_topCard addSubview:_presetControl];

    _bandsCard = [[UIView alloc] init];
    _bandsCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SILTheme applySilverCardStyleToView:_bandsCard cornerRadius:14.0];
    [self.view addSubview:_bandsCard];

    [NSLayoutConstraint activateConstraints:@[
        [_topCard.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor constant:16.0],
        [_topCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24.0],
        [_topCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24.0],

        [eqLbl.topAnchor constraintEqualToAnchor:_topCard.topAnchor constant:16.0],
        [eqLbl.leadingAnchor constraintEqualToAnchor:_topCard.leadingAnchor constant:18.0],

        [_enableSwitch.centerYAnchor constraintEqualToAnchor:eqLbl.centerYAnchor],
        [_enableSwitch.trailingAnchor constraintEqualToAnchor:_topCard.trailingAnchor constant:-18.0],

        [_presetControl.topAnchor constraintEqualToAnchor:eqLbl.bottomAnchor constant:14.0],
        [_presetControl.leadingAnchor constraintEqualToAnchor:_topCard.leadingAnchor constant:18.0],
        [_presetControl.trailingAnchor constraintEqualToAnchor:_topCard.trailingAnchor constant:-18.0],
        [_presetControl.bottomAnchor constraintEqualToAnchor:_topCard.bottomAnchor constant:-16.0],

        [_bandsCard.topAnchor constraintEqualToAnchor:_topCard.bottomAnchor constant:16.0],
        [_bandsCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24.0],
        [_bandsCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24.0],
        [_bandsCard.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor constant:-88.0]
    ]];

    for (NSInteger i = 0; i < (NSInteger)self.bandNames.count; i++) {
        UILabel *gainLbl = [[UILabel alloc] init];
        gainLbl.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold];
        gainLbl.textColor = [SILTheme secondaryTextColor];
        gainLbl.textAlignment = NSTextAlignmentCenter;
        gainLbl.text = @"0 dB";
        [_bandsCard addSubview:gainLbl];
        [self.bandGainLabels addObject:gainLbl];

        UISlider *slider = [[UISlider alloc] init];
        slider.minimumValue = -12.0f;
        slider.maximumValue = 12.0f;
        slider.value = 0.0f;
        slider.tag = i;
        slider.tintColor = [SILTheme accentColor];
        slider.transform = CGAffineTransformMakeRotation((CGFloat)(-M_PI_2));
        [slider addTarget:self action:@selector(onSliderChanged:) forControlEvents:UIControlEventValueChanged];
        [_bandsCard addSubview:slider];
        [self.bandSliders addObject:slider];

        UILabel *freqLbl = [[UILabel alloc] init];
        freqLbl.tag = 1000 + i;
        freqLbl.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
        freqLbl.textColor = [SILTheme primaryTextColor];
        freqLbl.textAlignment = NSTextAlignmentCenter;
        freqLbl.text = self.bandNames[i];
        [_bandsCard addSubview:freqLbl];
    }
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect b = self.bandsCard.bounds;
    if (CGRectIsEmpty(b)) return;

    NSInteger count = self.bandSliders.count;
    CGFloat colWidth = (CGRectGetWidth(b) - 24.0) / (CGFloat)count;
    CGFloat sliderLength = MAX(100.0, CGRectGetHeight(b) - 86.0);

    for (NSInteger i = 0; i < count; i++) {
        CGFloat cx = 12.0 + colWidth * ((CGFloat)i + 0.5);
        UILabel *gainLbl = self.bandGainLabels[i];
        gainLbl.frame = CGRectMake(cx - colWidth * 0.5, 14.0, colWidth, 18.0);

        UISlider *slider = self.bandSliders[i];
        slider.bounds = CGRectMake(0.0, 0.0, sliderLength, 32.0);
        slider.center = CGPointMake(cx, 38.0 + sliderLength * 0.5);

        UILabel *freqLbl = (UILabel *)[self.bandsCard viewWithTag:1000 + i];
        freqLbl.frame = CGRectMake(cx - colWidth * 0.5, CGRectGetHeight(b) - 34.0, colWidth, 20.0);
    }
}

- (void)onToggleEnable:(UISwitch *)sw {
    for (UISlider *s in self.bandSliders) {
        s.enabled = sw.isOn;
        s.alpha = sw.isOn ? 1.0f : 0.45f;
    }
    [self pushGainsToAudioEngine];
}

- (void)onPresetChanged:(UISegmentedControl *)seg {
    [self applyPresetIndex:seg.selectedSegmentIndex];
}

- (void)applyPresetIndex:(NSInteger)index {
    NSArray<NSArray<NSNumber *> *> *presets = @[
        @[@0, @0, @0, @0, @0, @0, @0, @0, @0, @0],             // Flat
        @[@3, @3, @2, @0, @1, @1, @2, @3, @3, @2],             // Acoustic
        @[@6, @5, @4, @2, @0, @0, @0, @0, @0, @0],             // Bass
        @[@3, @2, @1, @2, @-1, @-1, @0, @2, @3, @3],           // Jazz
        @[@4, @3, @1, @-1, @-2, @0, @2, @3, @4, @4],           // Rock
        @[@-2, @-1, @0, @2, @4, @4, @3, @1, @0, @-1]           // Vocal
    ];
    NSArray<NSNumber *> *gains = presets[MAX(0, MIN((NSInteger)presets.count - 1, index))];
    for (NSInteger i = 0; i < (NSInteger)self.bandSliders.count; i++) {
        float val = gains[i].floatValue;
        self.bandSliders[i].value = val;
        [self updateGainLabelAtIndex:i value:val];
    }
    [self pushGainsToAudioEngine];
}

- (void)onSliderChanged:(UISlider *)slider {
    [self updateGainLabelAtIndex:slider.tag value:slider.value];
    [self pushGainsToAudioEngine];
}

- (void)pushGainsToAudioEngine {
    NSMutableArray<NSNumber *> *gains = [NSMutableArray arrayWithCapacity:self.bandSliders.count];
    for (UISlider *s in self.bandSliders) {
        [gains addObject:@(s.value)];
    }
    [[SILAudioEngine sharedEngine] setEqualizerEnabled:self.enableSwitch.isOn bandGains:gains];
}

- (void)updateGainLabelAtIndex:(NSInteger)idx value:(float)val {
    if (idx < 0 || idx >= (NSInteger)self.bandGainLabels.count) return;
    self.bandGainLabels[idx].text = [NSString stringWithFormat:@"%+.0f dB", val];
}

@end
