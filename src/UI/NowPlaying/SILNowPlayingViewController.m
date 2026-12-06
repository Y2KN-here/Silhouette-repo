#import "SILNowPlayingViewController.h"
#import "App/SILTheme.h"
#import "App/SILIcons.h"
#import "App/SILAmbientColor.h"
#import "UI/Common/SILSilverChromeView.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"
#import <MediaPlayer/MediaPlayer.h>

@interface SILNowPlayingViewController ()
@property (strong, nonatomic) CAGradientLayer *bgGradient;
@property (strong, nonatomic) SILSilverChromeView *topAwningBar;
@property (strong, nonatomic) UILabel *navTitleLabel;
@property (strong, nonatomic) UIButton *dismissButton;
@property (strong, nonatomic) UIView *artworkFrame;
@property (strong, nonatomic) UIImageView *artworkView;
@property (strong, nonatomic) UIImageView *reflectionView;
@property (strong, nonatomic) UIView *controlsContainer;

@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *artistAlbumLabel;
@property (strong, nonatomic) UILabel *formatBadge;
@property (strong, nonatomic) UIView *ratingBar;
@property (strong, nonatomic) NSArray<UIButton *> *starButtons;

@property (strong, nonatomic) UISlider *scrubber;
@property (strong, nonatomic) UILabel *elapsedLabel;
@property (strong, nonatomic) UILabel *remainingLabel;

@property (strong, nonatomic) UIView *transportDock;
@property (strong, nonatomic) CAGradientLayer *dockGradient;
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
@property (strong, nonatomic) SILAmbientPalette *currentPalette;
@property (assign, nonatomic) BOOL isScrubbing;
@end

@implementation SILNowPlayingViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [SILTheme canvasBackgroundColor];
    self.currentPalette = [SILAmbientColor defaultSilverPalette];

    _bgGradient = [CAGradientLayer layer];
    _bgGradient.colors = @[
        (id)[SILTheme surfaceColor].CGColor,
        (id)self.currentPalette.softGlowColor.CGColor,
        (id)self.currentPalette.deepAmbientColor.CGColor
    ];
    _bgGradient.locations = @[@0.0, @0.55, @1.0];
    [self.view.layer insertSublayer:_bgGradient atIndex:0];

    [self buildUI];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshState) name:SILPlaybackStateDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshTimeLabels) name:SILPlaybackTimeDidChangeNotification object:nil];
    [self refreshState];
}

- (void)buildUI {
    _topAwningBar = [[SILSilverChromeView alloc] init];
    _topAwningBar.translatesAutoresizingMaskIntoConstraints = NO;
    _topAwningBar.showsTopBorder = NO;
    [self.view addSubview:_topAwningBar];

    _navTitleLabel = [[UILabel alloc] init];
    _navTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _navTitleLabel.text = @"Now Playing";
    _navTitleLabel.font = [UIFont boldSystemFontOfSize:17.5];
    _navTitleLabel.textColor = [SILTheme primaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_navTitleLabel];
    [_topAwningBar addSubview:_navTitleLabel];

    _dismissButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _dismissButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_dismissButton setImage:[SILIcons icon:SILIconChevronDown size:15.0 color:[SILTheme primaryTextColor]] forState:UIControlStateNormal];
    [_dismissButton setTitle:@"  Done" forState:UIControlStateNormal];
    _dismissButton.titleLabel.font = [UIFont boldSystemFontOfSize:14.0];
    _dismissButton.tintColor = [SILTheme primaryTextColor];
    [SILTheme applyGlossySilverButton:_dismissButton cornerRadius:7.0];
    [_dismissButton addTarget:self action:@selector(onDismiss:) forControlEvents:UIControlEventTouchUpInside];
    [_topAwningBar addSubview:_dismissButton];

    _artworkFrame = [[UIView alloc] init];
    _artworkFrame.translatesAutoresizingMaskIntoConstraints = NO;
    [SILTheme applyArtworkFrameStyleToView:_artworkFrame cornerRadius:10.0];
    [self.view addSubview:_artworkFrame];

    _artworkView = [[UIImageView alloc] init];
    _artworkView.translatesAutoresizingMaskIntoConstraints = NO;
    _artworkView.contentMode = UIViewContentModeScaleAspectFill;
    _artworkView.clipsToBounds = YES;
    _artworkView.layer.cornerRadius = 10.0;
    [_artworkFrame addSubview:_artworkView];

    _reflectionView = [[UIImageView alloc] init];
    _reflectionView.translatesAutoresizingMaskIntoConstraints = NO;
    _reflectionView.contentMode = UIViewContentModeScaleToFill;
    _reflectionView.clipsToBounds = YES;
    [self.view addSubview:_reflectionView];

    _controlsContainer = [[UIView alloc] init];
    _controlsContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_controlsContainer];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _titleLabel.font = [UIFont boldSystemFontOfSize:24.0];
    _titleLabel.textColor = [SILTheme primaryTextColor];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    [SILTheme applyEmbossedLabelStyle:_titleLabel];
    [_controlsContainer addSubview:_titleLabel];

    _artistAlbumLabel = [[UILabel alloc] init];
    _artistAlbumLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _artistAlbumLabel.font = [UIFont systemFontOfSize:15.5];
    _artistAlbumLabel.textColor = [SILTheme secondaryTextColor];
    _artistAlbumLabel.textAlignment = NSTextAlignmentCenter;
    [SILTheme applyEmbossedLabelStyle:_artistAlbumLabel];
    [_controlsContainer addSubview:_artistAlbumLabel];

    _formatBadge = [[UILabel alloc] init];
    _formatBadge.translatesAutoresizingMaskIntoConstraints = NO;
    _formatBadge.font = [UIFont boldSystemFontOfSize:11.5];
    _formatBadge.textColor = [SILTheme secondaryTextColor];
    _formatBadge.backgroundColor = [SILTheme surfaceColor];
    _formatBadge.textAlignment = NSTextAlignmentCenter;
    _formatBadge.layer.cornerRadius = 6.0;
    _formatBadge.layer.masksToBounds = YES;
    _formatBadge.layer.borderWidth = 1.0;
    _formatBadge.layer.borderColor = [SILTheme darkSteelBorderColor].CGColor;
    [_controlsContainer addSubview:_formatBadge];

    _ratingBar = [[UIView alloc] init];
    _ratingBar.translatesAutoresizingMaskIntoConstraints = NO;
    [_controlsContainer addSubview:_ratingBar];

    NSMutableArray<UIButton *> *stars = [NSMutableArray arrayWithCapacity:5];
    for (NSInteger i = 1; i <= 5; i++) {
        UIButton *sb = [UIButton buttonWithType:UIButtonTypeSystem];
        sb.translatesAutoresizingMaskIntoConstraints = NO;
        sb.tag = i;
        [sb setImage:[SILIcons icon:SILIconStarEmpty size:16.0 color:[SILTheme secondaryTextColor]] forState:UIControlStateNormal];
        sb.tintColor = [SILTheme secondaryTextColor];
        [sb addTarget:self action:@selector(onTapStar:) forControlEvents:UIControlEventTouchUpInside];
        [_ratingBar addSubview:sb];
        [stars addObject:sb];
    }
    _starButtons = [stars copy];

    _scrubber = [[UISlider alloc] init];
    _scrubber.translatesAutoresizingMaskIntoConstraints = NO;
    _scrubber.tintColor = [SILTheme accentColor];
    [_scrubber addTarget:self action:@selector(onScrubStart:) forControlEvents:UIControlEventTouchDown];
    [_scrubber addTarget:self action:@selector(onScrubChanged:) forControlEvents:UIControlEventValueChanged];
    [_scrubber addTarget:self action:@selector(onScrubEnd:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [_controlsContainer addSubview:_scrubber];

    _elapsedLabel = [[UILabel alloc] init];
    _elapsedLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _elapsedLabel.font = [UIFont boldSystemFontOfSize:12.0];
    _elapsedLabel.textColor = [SILTheme secondaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_elapsedLabel];
    [_controlsContainer addSubview:_elapsedLabel];

    _remainingLabel = [[UILabel alloc] init];
    _remainingLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _remainingLabel.font = [UIFont boldSystemFontOfSize:12.0];
    _remainingLabel.textColor = [SILTheme secondaryTextColor];
    _remainingLabel.textAlignment = NSTextAlignmentRight;
    [SILTheme applyEmbossedLabelStyle:_remainingLabel];
    [_controlsContainer addSubview:_remainingLabel];

    // Brushed metallic transport dock
    _transportDock = [[UIView alloc] init];
    _transportDock.translatesAutoresizingMaskIntoConstraints = NO;
    [SILTheme applySilverCardStyleToView:_transportDock cornerRadius:16.0];
    _dockGradient = [SILTheme silverHeaderGradientWithBounds:CGRectZero];
    _dockGradient.cornerRadius = 16.0;
    [_transportDock.layer insertSublayer:_dockGradient atIndex:0];
    [_controlsContainer addSubview:_transportDock];

    _shuffleButton = [self makeIconButton:SILIconShuffle size:20.0 action:@selector(onToggleShuffle:)];
    _prevButton = [self makeIconButton:SILIconPrevious size:24.0 action:@selector(onPrev:)];
    _playPauseButton = [self makeIconButton:SILIconPlay size:28.0 action:@selector(onPlayPause:)];
    [SILTheme applyGlossySilverButton:_playPauseButton cornerRadius:28.0];
    _nextButton = [self makeIconButton:SILIconNext size:24.0 action:@selector(onNext:)];
    _repeatButton = [self makeIconButton:SILIconRepeat size:20.0 action:@selector(onToggleRepeat:)];

    [_transportDock addSubview:_shuffleButton];
    [_transportDock addSubview:_prevButton];
    [_transportDock addSubview:_playPauseButton];
    [_transportDock addSubview:_nextButton];
    [_transportDock addSubview:_repeatButton];

    _volumeView = [[MPVolumeView alloc] init];
    _volumeView.translatesAutoresizingMaskIntoConstraints = NO;
    _volumeView.showsRouteButton = YES;
    _volumeView.tintColor = [SILTheme accentColor];
    [_controlsContainer addSubview:_volumeView];

    _eqButton = [self makePillButton:@"Equaliser" icon:SILIconEqualizer action:@selector(onOpenEQ:)];
    _queueButton = [self makePillButton:@"Up Next Queue" icon:SILIconQueue action:@selector(onOpenQueueTap:)];
    [_controlsContainer addSubview:_eqButton];
    [_controlsContainer addSubview:_queueButton];

    [NSLayoutConstraint activateConstraints:@[
        [_starButtons[0].leadingAnchor constraintEqualToAnchor:_ratingBar.leadingAnchor],
        [_starButtons[0].centerYAnchor constraintEqualToAnchor:_ratingBar.centerYAnchor],
        [_starButtons[0].widthAnchor constraintEqualToConstant:28.0],
        [_starButtons[0].heightAnchor constraintEqualToConstant:26.0],

        [_starButtons[1].leadingAnchor constraintEqualToAnchor:_starButtons[0].trailingAnchor constant:3.0],
        [_starButtons[1].centerYAnchor constraintEqualToAnchor:_ratingBar.centerYAnchor],
        [_starButtons[1].widthAnchor constraintEqualToConstant:28.0],
        [_starButtons[1].heightAnchor constraintEqualToConstant:26.0],

        [_starButtons[2].leadingAnchor constraintEqualToAnchor:_starButtons[1].trailingAnchor constant:3.0],
        [_starButtons[2].centerYAnchor constraintEqualToAnchor:_ratingBar.centerYAnchor],
        [_starButtons[2].widthAnchor constraintEqualToConstant:28.0],
        [_starButtons[2].heightAnchor constraintEqualToConstant:26.0],

        [_starButtons[3].leadingAnchor constraintEqualToAnchor:_starButtons[2].trailingAnchor constant:3.0],
        [_starButtons[3].centerYAnchor constraintEqualToAnchor:_ratingBar.centerYAnchor],
        [_starButtons[3].widthAnchor constraintEqualToConstant:28.0],
        [_starButtons[3].heightAnchor constraintEqualToConstant:26.0],

        [_starButtons[4].leadingAnchor constraintEqualToAnchor:_starButtons[3].trailingAnchor constant:3.0],
        [_starButtons[4].centerYAnchor constraintEqualToAnchor:_ratingBar.centerYAnchor],
        [_starButtons[4].widthAnchor constraintEqualToConstant:28.0],
        [_starButtons[4].heightAnchor constraintEqualToConstant:26.0],

        [_topAwningBar.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [_topAwningBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_topAwningBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_topAwningBar.heightAnchor constraintEqualToConstant:48.0],

        [_navTitleLabel.centerXAnchor constraintEqualToAnchor:_topAwningBar.centerXAnchor],
        [_navTitleLabel.centerYAnchor constraintEqualToAnchor:_topAwningBar.centerYAnchor],

        [_dismissButton.centerYAnchor constraintEqualToAnchor:_topAwningBar.centerYAnchor],
        [_dismissButton.leadingAnchor constraintEqualToAnchor:_topAwningBar.leadingAnchor constant:16.0],
        [_dismissButton.widthAnchor constraintEqualToConstant:86.0],
        [_dismissButton.heightAnchor constraintEqualToConstant:32.0],

        [_artworkView.topAnchor constraintEqualToAnchor:_artworkFrame.topAnchor],
        [_artworkView.leadingAnchor constraintEqualToAnchor:_artworkFrame.leadingAnchor],
        [_artworkView.trailingAnchor constraintEqualToAnchor:_artworkFrame.trailingAnchor],
        [_artworkView.bottomAnchor constraintEqualToAnchor:_artworkFrame.bottomAnchor],
        [_artworkFrame.widthAnchor constraintEqualToAnchor:_artworkFrame.heightAnchor],

        [_reflectionView.topAnchor constraintEqualToAnchor:_artworkFrame.bottomAnchor constant:3.0],
        [_reflectionView.leadingAnchor constraintEqualToAnchor:_artworkFrame.leadingAnchor],
        [_reflectionView.trailingAnchor constraintEqualToAnchor:_artworkFrame.trailingAnchor],
        [_reflectionView.heightAnchor constraintEqualToAnchor:_artworkFrame.heightAnchor multiplier:0.24],

        [_titleLabel.topAnchor constraintEqualToAnchor:_controlsContainer.topAnchor],
        [_titleLabel.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_titleLabel.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],

        [_artistAlbumLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:6.0],
        [_artistAlbumLabel.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_artistAlbumLabel.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],

        [_formatBadge.topAnchor constraintEqualToAnchor:_artistAlbumLabel.bottomAnchor constant:8.0],
        [_formatBadge.centerXAnchor constraintEqualToAnchor:_controlsContainer.centerXAnchor],
        [_formatBadge.widthAnchor constraintGreaterThanOrEqualToConstant:88.0],
        [_formatBadge.heightAnchor constraintEqualToConstant:24.0],

        [_ratingBar.topAnchor constraintEqualToAnchor:_formatBadge.bottomAnchor constant:8.0],
        [_ratingBar.centerXAnchor constraintEqualToAnchor:_controlsContainer.centerXAnchor],
        [_ratingBar.widthAnchor constraintEqualToConstant:152.0],
        [_ratingBar.heightAnchor constraintEqualToConstant:26.0],

        [_scrubber.topAnchor constraintEqualToAnchor:_ratingBar.bottomAnchor constant:12.0],
        [_scrubber.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_scrubber.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],

        [_elapsedLabel.topAnchor constraintEqualToAnchor:_scrubber.bottomAnchor constant:4.0],
        [_elapsedLabel.leadingAnchor constraintEqualToAnchor:_scrubber.leadingAnchor],
        [_remainingLabel.topAnchor constraintEqualToAnchor:_scrubber.bottomAnchor constant:4.0],
        [_remainingLabel.trailingAnchor constraintEqualToAnchor:_scrubber.trailingAnchor],

        [_transportDock.topAnchor constraintEqualToAnchor:_elapsedLabel.bottomAnchor constant:14.0],
        [_transportDock.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_transportDock.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],
        [_transportDock.heightAnchor constraintEqualToConstant:76.0],

        [_playPauseButton.centerYAnchor constraintEqualToAnchor:_transportDock.centerYAnchor],
        [_playPauseButton.centerXAnchor constraintEqualToAnchor:_transportDock.centerXAnchor],
        [_playPauseButton.widthAnchor constraintEqualToConstant:56.0],
        [_playPauseButton.heightAnchor constraintEqualToConstant:56.0],

        [_prevButton.centerYAnchor constraintEqualToAnchor:_transportDock.centerYAnchor],
        [_prevButton.trailingAnchor constraintEqualToAnchor:_playPauseButton.leadingAnchor constant:-28.0],
        [_prevButton.widthAnchor constraintEqualToConstant:44.0],
        [_prevButton.heightAnchor constraintEqualToConstant:44.0],

        [_nextButton.centerYAnchor constraintEqualToAnchor:_transportDock.centerYAnchor],
        [_nextButton.leadingAnchor constraintEqualToAnchor:_playPauseButton.trailingAnchor constant:28.0],
        [_nextButton.widthAnchor constraintEqualToConstant:44.0],
        [_nextButton.heightAnchor constraintEqualToConstant:44.0],

        [_shuffleButton.centerYAnchor constraintEqualToAnchor:_transportDock.centerYAnchor],
        [_shuffleButton.trailingAnchor constraintEqualToAnchor:_prevButton.leadingAnchor constant:-24.0],
        [_shuffleButton.widthAnchor constraintEqualToConstant:36.0],
        [_shuffleButton.heightAnchor constraintEqualToConstant:36.0],

        [_repeatButton.centerYAnchor constraintEqualToAnchor:_transportDock.centerYAnchor],
        [_repeatButton.leadingAnchor constraintEqualToAnchor:_nextButton.trailingAnchor constant:24.0],
        [_repeatButton.widthAnchor constraintEqualToConstant:36.0],
        [_repeatButton.heightAnchor constraintEqualToConstant:36.0],

        [_volumeView.topAnchor constraintEqualToAnchor:_transportDock.bottomAnchor constant:16.0],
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
        [_artworkFrame.topAnchor constraintEqualToAnchor:_topAwningBar.bottomAnchor constant:20.0],
        [_artworkFrame.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_artworkFrame.widthAnchor constraintLessThanOrEqualToConstant:360.0],
        [_artworkFrame.widthAnchor constraintEqualToAnchor:self.view.widthAnchor multiplier:0.48],

        [_controlsContainer.topAnchor constraintEqualToAnchor:_artworkFrame.bottomAnchor constant:78.0],
        [_controlsContainer.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_controlsContainer.widthAnchor constraintEqualToConstant:520.0]
    ];

    self.landscapeConstraints = @[
        [_artworkFrame.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-22.0],
        [_artworkFrame.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:54.0],
        [_artworkFrame.widthAnchor constraintEqualToConstant:360.0],

        [_controlsContainer.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:10.0],
        [_controlsContainer.leadingAnchor constraintEqualToAnchor:_artworkFrame.trailingAnchor constant:44.0],
        [_controlsContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-54.0]
    ];

    [self updateOrientationConstraints];
}

- (UIButton *)makeIconButton:(SILIconType)type size:(CGFloat)size action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setImage:[SILIcons icon:type size:size color:[SILTheme primaryTextColor]] forState:UIControlStateNormal];
    btn.tintColor = [SILTheme primaryTextColor];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (UIButton *)makePillButton:(NSString *)title icon:(SILIconType)icon action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setImage:[SILIcons icon:icon size:15.0 color:[SILTheme accentColor]] forState:UIControlStateNormal];
    [btn setTitle:[NSString stringWithFormat:@"  %@", title] forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:13.5];
    btn.tintColor = [SILTheme accentColor];
    [SILTheme applyGlossySilverButton:btn cornerRadius:9.0];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.bgGradient.frame = self.view.bounds;
    self.dockGradient.frame = self.transportDock.bounds;
    [self updateOrientationConstraints];
    self.artworkFrame.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.artworkFrame.bounds cornerRadius:10.0].CGPath;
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
    UIImage *art = t
        ? [svc artworkForHash:t.artworkHash title:t.album size:CGSizeMake(380, 380)]
        : [SILTheme placeholderArtworkForTitle:@"Idle" size:CGSizeMake(380, 380)];

    self.artworkView.image = art;
    self.reflectionView.image = [SILTheme reflectionImageForImage:art heightRatio:0.24];

    SILAmbientPalette *palette = t ? [SILAmbientColor paletteForImage:art] : [SILAmbientColor defaultSilverPalette];
    self.currentPalette = palette;

    CABasicAnimation *colorAnim = [CABasicAnimation animationWithKeyPath:@"colors"];
    colorAnim.duration = 0.55;
    NSArray *newColors = @[
        (id)[SILTheme surfaceColor].CGColor,
        (id)palette.softGlowColor.CGColor,
        (id)palette.deepAmbientColor.CGColor
    ];
    colorAnim.fromValue = self.bgGradient.colors;
    colorAnim.toValue = newColors;
    self.bgGradient.colors = newColors;
    [self.bgGradient addAnimation:colorAnim forKey:@"ambientBg"];

    if (t) {
        self.titleLabel.text = t.title;
        self.artistAlbumLabel.text = [NSString stringWithFormat:@"%@ - %@", t.artist ?: @"Unknown", t.album ?: @"Unknown"];
        self.formatBadge.text = [NSString stringWithFormat:@"  %@  ", [t audioFormatBadge]];
        CGFloat ratio = (t.duration > 0) ? (CGFloat)(svc.currentTime / t.duration) : 0.0f;
        self.scrubber.value = MAX(0.0f, MIN(1.0f, ratio));
        self.elapsedLabel.text = [self formatSeconds:svc.currentTime];
        self.remainingLabel.text = [NSString stringWithFormat:@"-%@", [self formatSeconds:MAX(0.0, t.duration - svc.currentTime)]];
    } else {
        self.titleLabel.text = @"Silhouette";
        self.artistAlbumLabel.text = @"Select an album to begin playback";
        self.formatBadge.text = @"  FLAC  ";
        self.scrubber.value = 0.0f;
        self.elapsedLabel.text = @"0:00";
        self.remainingLabel.text = @"-0:00";
    }

    UIImage *ppImg = [SILIcons icon:(svc.isPlaying ? SILIconPause : SILIconPlay) size:24.0 color:palette.primaryTint];
    [self.playPauseButton setImage:ppImg forState:UIControlStateNormal];
    self.playPauseButton.tintColor = palette.primaryTint;
    self.scrubber.tintColor = palette.primaryTint;
    self.volumeView.tintColor = palette.primaryTint;
    self.eqButton.tintColor = palette.primaryTint;
    self.queueButton.tintColor = palette.primaryTint;

    self.shuffleButton.tintColor = svc.shuffleEnabled ? palette.primaryTint : [SILTheme secondaryTextColor];
    self.repeatButton.tintColor = (svc.repeatMode > 0) ? palette.primaryTint : [SILTheme secondaryTextColor];

    NSInteger currentRating = t ? t.rating : 0;
    UIImage *filledStar = [SILIcons icon:SILIconStarFilled size:16.0 color:palette.primaryTint];
    UIImage *emptyStar = [SILIcons icon:SILIconStarEmpty size:16.0 color:[SILTheme secondaryTextColor]];
    for (UIButton *sb in self.starButtons) {
        BOOL active = (sb.tag <= currentRating);
        [sb setImage:(active ? filledStar : emptyStar) forState:UIControlStateNormal];
        sb.tintColor = active ? palette.primaryTint : [SILTheme secondaryTextColor];
        sb.enabled = (t != nil);
    }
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

- (void)onTapStar:(UIButton *)sender {
    SILTrack *t = [[SILLibraryService sharedService] currentTrack];
    if (!t) return;
    NSInteger nextRating = (t.rating == sender.tag) ? 0 : sender.tag;
    [[SILLibraryService sharedService] setRating:nextRating forTrack:t];
}

- (void)refreshTimeLabels {
    if (self.isScrubbing) return;
    SILLibraryService *svc = [SILLibraryService sharedService];
    SILTrack *t = [svc currentTrack];
    if (t && t.duration > 0) {
        CGFloat ratio = (CGFloat)(svc.currentTime / t.duration);
        self.scrubber.value = MAX(0.0f, MIN(1.0f, ratio));
        self.elapsedLabel.text = [self formatSeconds:svc.currentTime];
        self.remainingLabel.text = [NSString stringWithFormat:@"-%@", [self formatSeconds:MAX(0.0, t.duration - svc.currentTime)]];
    }
}

- (void)onScrubStart:(UISlider *)slider {
    self.isScrubbing = YES;
}

- (void)onScrubChanged:(UISlider *)slider {
    SILLibraryService *svc = [SILLibraryService sharedService];
    SILTrack *t = [svc currentTrack];
    if (t && t.duration > 0) {
        NSTimeInterval preview = t.duration * slider.value;
        self.elapsedLabel.text = [self formatSeconds:preview];
        self.remainingLabel.text = [NSString stringWithFormat:@"-%@", [self formatSeconds:MAX(0.0, t.duration - preview)]];
    }
}

- (void)onScrubEnd:(UISlider *)slider {
    self.isScrubbing = NO;
    SILLibraryService *svc = [SILLibraryService sharedService];
    SILTrack *t = [svc currentTrack];
    if (t && t.duration > 0) {
        [svc seekToTime:(t.duration * slider.value)];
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
