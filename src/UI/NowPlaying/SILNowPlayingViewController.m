#import "SILNowPlayingViewController.h"
#import "App/SILTheme.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"
#import <MediaPlayer/MediaPlayer.h>

@interface SILNowPlayingViewController ()
@property (strong, nonatomic) CAGradientLayer *bgGradient;
@property (strong, nonatomic) UIButton *dismissButton;
@property (strong, nonatomic) UIView *artworkFrame;
@property (strong, nonatomic) UIImageView *artworkView;
@property (strong, nonatomic) UIView *controlsContainer;

@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *artistAlbumLabel;
@property (strong, nonatomic) UILabel *formatBadge;

@property (strong, nonatomic) UISlider *scrubber;
@property (strong, nonatomic) UILabel *elapsedLabel;
@property (strong, nonatomic) UILabel *remainingLabel;

@property (strong, nonatomic) UIButton *shuffleButton;
@property (strong, nonatomic) UIButton *prevButton;
@property (strong, nonatomic) UIButton *playPauseButton;
@property (strong, nonatomic) UIButton *nextButton;
@property (strong, nonatomic) UIButton *repeatButton;

@property (strong, nonatomic) MPVolumeView *volumeView;
@property (strong, nonatomic) UIButton *eqButton;
@property (strong, nonatomic) UIButton *queueButton;

@property (strong, nonatomic) NSArray<NSLayoutConstraint *> *portraitConstraints;
@property (strong, nonatomic) NSArray<NSLayoutConstraint *> *landscapeConstraints;
@end

@implementation SILNowPlayingViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [SILTheme canvasBackgroundColor];

    _bgGradient = [CAGradientLayer layer];
    _bgGradient.colors = @[
        (id)[UIColor colorWithRed:0.985 green:0.988 blue:0.994 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.910 green:0.922 blue:0.941 alpha:1.0].CGColor
    ];
    [self.view.layer insertSublayer:_bgGradient atIndex:0];

    [self buildUI];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshState) name:SILPlaybackStateDidChangeNotification object:nil];
    [self refreshState];
}

- (void)buildUI {
    _dismissButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _dismissButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_dismissButton setTitle:@"▾  Done" forState:UIControlStateNormal];
    _dismissButton.titleLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
    _dismissButton.tintColor = [SILTheme accentColor];
    [_dismissButton addTarget:self action:@selector(onDismiss:) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_dismissButton];

    _artworkFrame = [[UIView alloc] init];
    _artworkFrame.translatesAutoresizingMaskIntoConstraints = NO;
    [SILTheme applyArtworkFrameStyleToView:_artworkFrame cornerRadius:14.0];
    [self.view addSubview:_artworkFrame];

    _artworkView = [[UIImageView alloc] init];
    _artworkView.translatesAutoresizingMaskIntoConstraints = NO;
    _artworkView.contentMode = UIViewContentModeScaleAspectFill;
    _artworkView.clipsToBounds = YES;
    _artworkView.layer.cornerRadius = 14.0;
    [_artworkFrame addSubview:_artworkView];

    _controlsContainer = [[UIView alloc] init];
    _controlsContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_controlsContainer];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _titleLabel.font = [UIFont systemFontOfSize:24.0 weight:UIFontWeightSemibold];
    _titleLabel.textColor = [SILTheme primaryTextColor];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    [_controlsContainer addSubview:_titleLabel];

    _artistAlbumLabel = [[UILabel alloc] init];
    _artistAlbumLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _artistAlbumLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightRegular];
    _artistAlbumLabel.textColor = [SILTheme secondaryTextColor];
    _artistAlbumLabel.textAlignment = NSTextAlignmentCenter;
    [_controlsContainer addSubview:_artistAlbumLabel];

    _formatBadge = [[UILabel alloc] init];
    _formatBadge.translatesAutoresizingMaskIntoConstraints = NO;
    _formatBadge.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightSemibold];
    _formatBadge.textColor = [SILTheme secondaryTextColor];
    _formatBadge.backgroundColor = [SILTheme elevatedSilverColor];
    _formatBadge.textAlignment = NSTextAlignmentCenter;
    _formatBadge.layer.cornerRadius = 6.0;
    _formatBadge.layer.masksToBounds = YES;
    _formatBadge.layer.borderWidth = 1.0;
    _formatBadge.layer.borderColor = [SILTheme hairlineBorderColor].CGColor;
    [_controlsContainer addSubview:_formatBadge];

    _scrubber = [[UISlider alloc] init];
    _scrubber.translatesAutoresizingMaskIntoConstraints = NO;
    _scrubber.tintColor = [SILTheme accentColor];
    [_scrubber addTarget:self action:@selector(onScrubChanged:) forControlEvents:UIControlEventValueChanged];
    [_controlsContainer addSubview:_scrubber];

    _elapsedLabel = [[UILabel alloc] init];
    _elapsedLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _elapsedLabel.font = [UIFont systemFontOfSize:12.0];
    _elapsedLabel.textColor = [SILTheme secondaryTextColor];
    [_controlsContainer addSubview:_elapsedLabel];

    _remainingLabel = [[UILabel alloc] init];
    _remainingLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _remainingLabel.font = [UIFont systemFontOfSize:12.0];
    _remainingLabel.textColor = [SILTheme secondaryTextColor];
    _remainingLabel.textAlignment = NSTextAlignmentRight;
    [_controlsContainer addSubview:_remainingLabel];

    _shuffleButton = [self makeIconButton:@"⇄" size:17.0 action:@selector(onToggleShuffle:)];
    _prevButton = [self makeIconButton:@"◀◀" size:22.0 action:@selector(onPrev:)];
    _playPauseButton = [self makeIconButton:@"▶" size:32.0 action:@selector(onPlayPause:)];
    _playPauseButton.backgroundColor = [SILTheme surfaceColor];
    _playPauseButton.layer.cornerRadius = 34.0;
    _playPauseButton.layer.borderWidth = 1.0;
    _playPauseButton.layer.borderColor = [SILTheme hairlineBorderColor].CGColor;
    _nextButton = [self makeIconButton:@"▶▶" size:22.0 action:@selector(onNext:)];
    _repeatButton = [self makeIconButton:@"↻" size:18.0 action:@selector(onToggleRepeat:)];

    [_controlsContainer addSubview:_shuffleButton];
    [_controlsContainer addSubview:_prevButton];
    [_controlsContainer addSubview:_playPauseButton];
    [_controlsContainer addSubview:_nextButton];
    [_controlsContainer addSubview:_repeatButton];

    _volumeView = [[MPVolumeView alloc] init];
    _volumeView.translatesAutoresizingMaskIntoConstraints = NO;
    _volumeView.showsRouteButton = YES;
    _volumeView.tintColor = [SILTheme accentColor];
    [_controlsContainer addSubview:_volumeView];

    _eqButton = [self makePillButton:@"Equaliser" action:@selector(onOpenEQ:)];
    _queueButton = [self makePillButton:@"Up Next Queue" action:@selector(onOpenQueueTap:)];
    [_controlsContainer addSubview:_eqButton];
    [_controlsContainer addSubview:_queueButton];

    [NSLayoutConstraint activateConstraints:@[
        [_dismissButton.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor constant:12.0],
        [_dismissButton.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24.0],

        [_artworkView.topAnchor constraintEqualToAnchor:_artworkFrame.topAnchor],
        [_artworkView.leadingAnchor constraintEqualToAnchor:_artworkFrame.leadingAnchor],
        [_artworkView.trailingAnchor constraintEqualToAnchor:_artworkFrame.trailingAnchor],
        [_artworkView.bottomAnchor constraintEqualToAnchor:_artworkFrame.bottomAnchor],
        [_artworkFrame.widthAnchor constraintEqualToAnchor:_artworkFrame.heightAnchor],

        [_titleLabel.topAnchor constraintEqualToAnchor:_controlsContainer.topAnchor],
        [_titleLabel.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_titleLabel.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],

        [_artistAlbumLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:6.0],
        [_artistAlbumLabel.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_artistAlbumLabel.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],

        [_formatBadge.topAnchor constraintEqualToAnchor:_artistAlbumLabel.bottomAnchor constant:10.0],
        [_formatBadge.centerXAnchor constraintEqualToAnchor:_controlsContainer.centerXAnchor],
        [_formatBadge.widthAnchor constraintGreaterThanOrEqualToConstant:88.0],
        [_formatBadge.heightAnchor constraintEqualToConstant:24.0],

        [_scrubber.topAnchor constraintEqualToAnchor:_formatBadge.bottomAnchor constant:22.0],
        [_scrubber.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_scrubber.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],

        [_elapsedLabel.topAnchor constraintEqualToAnchor:_scrubber.bottomAnchor constant:4.0],
        [_elapsedLabel.leadingAnchor constraintEqualToAnchor:_scrubber.leadingAnchor],
        [_remainingLabel.topAnchor constraintEqualToAnchor:_scrubber.bottomAnchor constant:4.0],
        [_remainingLabel.trailingAnchor constraintEqualToAnchor:_scrubber.trailingAnchor],

        [_playPauseButton.topAnchor constraintEqualToAnchor:_elapsedLabel.bottomAnchor constant:20.0],
        [_playPauseButton.centerXAnchor constraintEqualToAnchor:_controlsContainer.centerXAnchor],
        [_playPauseButton.widthAnchor constraintEqualToConstant:68.0],
        [_playPauseButton.heightAnchor constraintEqualToConstant:68.0],

        [_prevButton.centerYAnchor constraintEqualToAnchor:_playPauseButton.centerYAnchor],
        [_prevButton.trailingAnchor constraintEqualToAnchor:_playPauseButton.leadingAnchor constant:-28.0],
        [_prevButton.widthAnchor constraintEqualToConstant:48.0],
        [_prevButton.heightAnchor constraintEqualToConstant:48.0],

        [_nextButton.centerYAnchor constraintEqualToAnchor:_playPauseButton.centerYAnchor],
        [_nextButton.leadingAnchor constraintEqualToAnchor:_playPauseButton.trailingAnchor constant:28.0],
        [_nextButton.widthAnchor constraintEqualToConstant:48.0],
        [_nextButton.heightAnchor constraintEqualToConstant:48.0],

        [_shuffleButton.centerYAnchor constraintEqualToAnchor:_playPauseButton.centerYAnchor],
        [_shuffleButton.trailingAnchor constraintEqualToAnchor:_prevButton.leadingAnchor constant:-22.0],
        [_shuffleButton.widthAnchor constraintEqualToConstant:40.0],
        [_shuffleButton.heightAnchor constraintEqualToConstant:40.0],

        [_repeatButton.centerYAnchor constraintEqualToAnchor:_playPauseButton.centerYAnchor],
        [_repeatButton.leadingAnchor constraintEqualToAnchor:_nextButton.trailingAnchor constant:22.0],
        [_repeatButton.widthAnchor constraintEqualToConstant:40.0],
        [_repeatButton.heightAnchor constraintEqualToConstant:40.0],

        [_volumeView.topAnchor constraintEqualToAnchor:_playPauseButton.bottomAnchor constant:24.0],
        [_volumeView.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_volumeView.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],
        [_volumeView.heightAnchor constraintEqualToConstant:34.0],

        [_eqButton.topAnchor constraintEqualToAnchor:_volumeView.bottomAnchor constant:16.0],
        [_eqButton.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_eqButton.widthAnchor constraintEqualToAnchor:_controlsContainer.widthAnchor multiplier:0.48],
        [_eqButton.heightAnchor constraintEqualToConstant:40.0],
        [_eqButton.bottomAnchor constraintEqualToAnchor:_controlsContainer.bottomAnchor],

        [_queueButton.topAnchor constraintEqualToAnchor:_volumeView.bottomAnchor constant:16.0],
        [_queueButton.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],
        [_queueButton.widthAnchor constraintEqualToAnchor:_controlsContainer.widthAnchor multiplier:0.48],
        [_queueButton.heightAnchor constraintEqualToConstant:40.0]
    ]];

    self.portraitConstraints = @[
        [_artworkFrame.topAnchor constraintEqualToAnchor:_dismissButton.bottomAnchor constant:18.0],
        [_artworkFrame.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_artworkFrame.widthAnchor constraintLessThanOrEqualToConstant:420.0],
        [_artworkFrame.widthAnchor constraintEqualToAnchor:self.view.widthAnchor multiplier:0.56],

        [_controlsContainer.topAnchor constraintEqualToAnchor:_artworkFrame.bottomAnchor constant:28.0],
        [_controlsContainer.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_controlsContainer.widthAnchor constraintEqualToConstant:520.0]
    ];

    self.landscapeConstraints = @[
        [_artworkFrame.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:8.0],
        [_artworkFrame.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:56.0],
        [_artworkFrame.widthAnchor constraintEqualToConstant:390.0],

        [_controlsContainer.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:8.0],
        [_controlsContainer.leadingAnchor constraintEqualToAnchor:_artworkFrame.trailingAnchor constant:48.0],
        [_controlsContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-56.0]
    ];

    [self updateOrientationConstraints];
}

- (UIButton *)makeIconButton:(NSString *)title size:(CGFloat)size action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setTitle:title forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:size weight:UIFontWeightSemibold];
    btn.tintColor = [SILTheme primaryTextColor];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (UIButton *)makePillButton:(NSString *)title action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setTitle:title forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
    btn.tintColor = [SILTheme accentColor];
    btn.backgroundColor = [SILTheme surfaceColor];
    btn.layer.cornerRadius = 9.0;
    btn.layer.borderWidth = 1.0;
    btn.layer.borderColor = [SILTheme hairlineBorderColor].CGColor;
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.bgGradient.frame = self.view.bounds;
    [self updateOrientationConstraints];
    self.artworkFrame.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.artworkFrame.bounds cornerRadius:14.0].CGPath;
}

- (void)updateOrientationConstraints {
    BOOL landscape = CGRectGetWidth(self.view.bounds) > CGRectGetHeight(self.view.bounds);
    if (landscape) {
        [NSLayoutConstraint deactivateConstraints:self.portraitConstraints];
        [NSLayoutConstraint activateConstraints:self.landscapeConstraints];
    } else {
        [NSLayoutConstraint deactivateConstraints:self.landscapeConstraints];
        [NSLayoutConstraint activateConstraints:self.portraitConstraints];
    }
}

- (void)refreshState {
    SILLibraryService *svc = [SILLibraryService sharedService];
    SILTrack *t = [svc currentTrack];
    if (t) {
        self.titleLabel.text = t.title;
        self.artistAlbumLabel.text = [NSString stringWithFormat:@"%@ — %@", t.artist ?: @"Unknown", t.album ?: @"Unknown"];
        self.formatBadge.text = [NSString stringWithFormat:@"  %@  ", [t audioFormatBadge]];
        self.artworkView.image = [svc artworkForHash:t.artworkHash title:t.album size:CGSizeMake(420, 420)];
        CGFloat ratio = (t.duration > 0) ? (CGFloat)(svc.currentTime / t.duration) : 0.0f;
        self.scrubber.value = MAX(0.0f, MIN(1.0f, ratio));
        self.elapsedLabel.text = [self formatSeconds:svc.currentTime];
        self.remainingLabel.text = [NSString stringWithFormat:@"-%@", [self formatSeconds:MAX(0.0, t.duration - svc.currentTime)]];
    } else {
        self.titleLabel.text = @"Silhouette";
        self.artistAlbumLabel.text = @"Select an album to begin playback";
        self.formatBadge.text = @"  FLAC  ";
        self.artworkView.image = [SILTheme placeholderArtworkForTitle:@"♪" size:CGSizeMake(420, 420)];
        self.scrubber.value = 0.0f;
        self.elapsedLabel.text = @"0:00";
        self.remainingLabel.text = @"-0:00";
    }

    [self.playPauseButton setTitle:(svc.isPlaying ? @"❚❚" : @"▶") forState:UIControlStateNormal];
    self.shuffleButton.tintColor = svc.shuffleEnabled ? [SILTheme accentColor] : [SILTheme secondaryTextColor];
    self.repeatButton.tintColor = (svc.repeatMode > 0) ? [SILTheme accentColor] : [SILTheme secondaryTextColor];
}

- (NSString *)formatSeconds:(NSTimeInterval)sec {
    NSInteger s = (NSInteger)llround(MAX(0.0, sec));
    return [NSString stringWithFormat:@"%ld:%02ld", (long)(s / 60), (long)(s % 60)];
}

- (void)onDismiss:(id)sender { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)onPlayPause:(id)sender { [[SILLibraryService sharedService] togglePlayPause]; }
- (void)onPrev:(id)sender { [[SILLibraryService sharedService] previousTrack]; }
- (void)onNext:(id)sender { [[SILLibraryService sharedService] nextTrack]; }

- (void)onToggleShuffle:(id)sender {
    [SILLibraryService sharedService].shuffleEnabled = ![SILLibraryService sharedService].shuffleEnabled;
    [self refreshState];
}

- (void)onToggleRepeat:(id)sender {
    [SILLibraryService sharedService].repeatMode = ([SILLibraryService sharedService].repeatMode + 1) % 3;
    [self refreshState];
}

- (void)onScrubChanged:(UISlider *)slider {
    SILLibraryService *svc = [SILLibraryService sharedService];
    SILTrack *t = [svc currentTrack];
    if (t && t.duration > 0) {
        svc.currentTime = t.duration * slider.value;
        [self refreshState];
    }
}

- (void)onOpenEQ:(id)sender {
    [self dismissViewControllerAnimated:YES completion:^{
        if (self.onOpenEqualizer) self.onOpenEqualizer();
    }];
}

- (void)onOpenQueueTap:(id)sender {
    [self dismissViewControllerAnimated:YES completion:^{
        if (self.onOpenQueue) self.onOpenQueue();
    }];
}

@end
