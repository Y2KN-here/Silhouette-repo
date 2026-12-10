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
@property (strong, nonatomic) UIButton *alwaysOnButton;

@property (strong, nonatomic) UIImageView *ambientAuraView;
@property (strong, nonatomic) UIView *artworkFrame;
@property (strong, nonatomic) UIImageView *artworkView;
@property (strong, nonatomic) CAGradientLayer *artworkGlassLayer;
@property (strong, nonatomic) UIImageView *reflectionView;
@property (strong, nonatomic) UIView *controlsContainer;

// Recessed Smoked-Glass LCD Readout
@property (strong, nonatomic) UIView *lcdBezel;
@property (strong, nonatomic) CAGradientLayer *lcdGradient;
@property (strong, nonatomic) UIView *statusLED;
@property (strong, nonatomic) UILabel *formatBadge;
@property (strong, nonatomic) UIView *ratingBar;
@property (strong, nonatomic) NSArray<UIButton *> *starButtons;
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *artistAlbumLabel;
@property (strong, nonatomic) UISlider *scrubber;
@property (strong, nonatomic) UILabel *elapsedLabel;
@property (strong, nonatomic) UILabel *remainingLabel;

// Sculpted Machined-Metal Transport Dock
@property (strong, nonatomic) UIView *transportDock;
@property (strong, nonatomic) CAGradientLayer *dockGradient;
@property (strong, nonatomic) UIButton *shuffleButton;
@property (strong, nonatomic) UIButton *prevButton;
@property (strong, nonatomic) UIButton *playPauseButton;
@property (strong, nonatomic) UIButton *nextButton;
@property (strong, nonatomic) UIButton *repeatButton;

// Recessed Volume Well & Utility Rockers
@property (strong, nonatomic) UIView *volumeWell;
@property (strong, nonatomic) MPVolumeView *volumeView;
@property (strong, nonatomic) UIButton *eqButton;
@property (strong, nonatomic) UIButton *queueButton;

@property (strong, nonatomic) NSArray<NSLayoutConstraint *> *portraitConstraints;
@property (strong, nonatomic) NSArray<NSLayoutConstraint *> *landscapeConstraints;
@property (strong, nonatomic) SILAmbientPalette *currentPalette;
@property (copy, nonatomic) NSString *lastArtworkCacheKey;
@property (assign, nonatomic) BOOL isScrubbing;
@end

@implementation SILNowPlayingViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [SILTheme steelTextureColor];
    self.currentPalette = [SILAmbientColor defaultSilverPalette];

    _bgGradient = [CAGradientLayer layer];
    _bgGradient.colors = @[
        (id)[UIColor colorWithWhite:1.0 alpha:0.35].CGColor,
        (id)[self.currentPalette.softGlowColor colorWithAlphaComponent:0.55].CGColor,
        (id)[self.currentPalette.deepAmbientColor colorWithAlphaComponent:0.72].CGColor
    ];
    _bgGradient.locations = @[@0.0, @0.55, @1.0];
    [self.view.layer insertSublayer:_bgGradient atIndex:0];

    [self buildUI];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshState) name:SILPlaybackStateDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshTimeLabels) name:SILPlaybackTimeDidChangeNotification object:nil];
    [self refreshState];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshState];
}

#pragma mark - Skeuomorphic Hardware Graphics

- (UIImage *)radialAuraImageWithColor:(UIColor *)color size:(CGFloat)size {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(size, size), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    UIColor *c0 = [color colorWithAlphaComponent:0.42];
    UIColor *c1 = [color colorWithAlphaComponent:0.14];
    UIColor *c2 = [color colorWithAlphaComponent:0.0];
    NSArray *colors = @[(id)c0.CGColor, (id)c1.CGColor, (id)c2.CGColor];
    CGFloat locs[3] = {0.0, 0.48, 1.0};
    CGGradientRef grad = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, locs);
    CGPoint center = CGPointMake(size * 0.5, size * 0.5);
    CGContextDrawRadialGradient(ctx, grad, center, 0.0, center, size * 0.5, 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

- (UIImage *)scrubberTrackImageWithTint:(UIColor *)tintColor filled:(BOOL)filled {
    CGFloat h = 8.0;
    CGFloat w = 24.0;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGRect rect = CGRectMake(0, 1.0, w, h - 2.0);
    UIBezierPath *pill = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:3.0];

    if (filled) {
        [pill addClip];
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        UIColor *top = [tintColor colorWithAlphaComponent:0.95];
        UIColor *bot = [tintColor colorWithAlphaComponent:0.65];
        CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)@[(id)top.CGColor, (id)bot.CGColor], NULL);
        CGContextDrawLinearGradient(ctx, g, CGPointZero, CGPointMake(0, h), 0);
        CGGradientRelease(g);
        CGColorSpaceRelease(cs);
    } else {
        [[UIColor colorWithRed:0.06 green:0.07 blue:0.09 alpha:0.92] setFill];
        [pill fill];
        [[UIColor colorWithWhite:1.0 alpha:0.14] setStroke];
        pill.lineWidth = 0.8;
        [pill stroke];
    }

    UIImage *img = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsMake(0, 5, 0, 5)];
    UIGraphicsEndImageContext();
    return img;
}

- (UIImage *)metallicKnobImageWithDiameter:(CGFloat)d {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGRect outer = CGRectInset(CGRectMake(0, 0, d, d), 1.5, 1.5);
    UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:outer];

    CGContextSaveGState(ctx);
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, 1.2), 2.0, [UIColor colorWithWhite:0.0 alpha:0.55].CGColor);
    [[UIColor colorWithWhite:0.85 alpha:1.0] setFill];
    [circle fill];
    CGContextRestoreGState(ctx);

    CGContextSaveGState(ctx);
    [circle addClip];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = @[
        (id)[UIColor colorWithWhite:0.99 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.82 green:0.84 blue:0.88 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.64 green:0.67 blue:0.72 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.86 green:0.88 blue:0.92 alpha:1.0].CGColor
    ];
    CGFloat locs[4] = {0.0, 0.45, 0.82, 1.0};
    CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, locs);
    CGContextDrawLinearGradient(ctx, g, CGPointMake(0, outer.origin.y), CGPointMake(0, CGRectGetMaxY(outer)), 0);
    CGGradientRelease(g);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(ctx);

    [[SILTheme darkSteelBorderColor] setStroke];
    circle.lineWidth = 1.0;
    [circle stroke];

    CGRect dimple = CGRectInset(outer, d * 0.27, d * 0.27);
    UIBezierPath *inner = [UIBezierPath bezierPathWithOvalInRect:dimple];
    [[UIColor colorWithWhite:0.55 alpha:0.35] setFill];
    [inner fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

- (UIImage *)domeButtonBackgroundWithDiameter:(CGFloat)d ringColor:(UIColor *)ringColor recessed:(BOOL)recessed {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGRect outer = CGRectInset(CGRectMake(0, 0, d, d), 2.0, 2.0);
    UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:outer];

    if (!recessed) {
        CGContextSaveGState(ctx);
        CGContextSetShadowWithColor(ctx, CGSizeMake(0, 2.0), 3.5, [UIColor colorWithWhite:0.0 alpha:0.28].CGColor);
        [[UIColor whiteColor] setFill];
        [circle fill];
        CGContextRestoreGState(ctx);
    }

    CGContextSaveGState(ctx);
    [circle addClip];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = recessed ? @[
        (id)[UIColor colorWithRed:0.74 green:0.77 blue:0.81 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.86 green:0.88 blue:0.91 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.93 green:0.95 blue:0.97 alpha:1.0].CGColor
    ] : @[
        (id)[UIColor colorWithRed:0.99 green:0.99 blue:1.00 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.90 green:0.92 blue:0.95 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.78 green:0.81 blue:0.86 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.89 green:0.91 blue:0.94 alpha:1.0].CGColor
    ];
    CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, NULL);
    CGContextDrawLinearGradient(ctx, g, CGPointMake(0, outer.origin.y), CGPointMake(0, CGRectGetMaxY(outer)), 0);
    CGGradientRelease(g);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(ctx);

    [(ringColor ?: [SILTheme darkSteelBorderColor]) setStroke];
    circle.lineWidth = ringColor ? 1.8 : 1.1;
    [circle stroke];

    CGRect innerBevel = CGRectInset(outer, 1.5, 1.5);
    UIBezierPath *bevel = [UIBezierPath bezierPathWithOvalInRect:innerBevel];
    [[UIColor colorWithWhite:1.0 alpha:(recessed ? 0.40 : 0.80)] setStroke];
    bevel.lineWidth = 0.9;
    [bevel stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

#pragma mark - UI Construction

- (void)buildUI {
    _topAwningBar = [[SILSilverChromeView alloc] init];
    _topAwningBar.translatesAutoresizingMaskIntoConstraints = NO;
    _topAwningBar.showsTopBorder = NO;
    [self.view addSubview:_topAwningBar];

    _navTitleLabel = [[UILabel alloc] init];
    _navTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _navTitleLabel.text = @"Now Playing";
    _navTitleLabel.font = [SILTheme boldFontOfSize:17.5];
    _navTitleLabel.textColor = [SILTheme primaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_navTitleLabel];
    [_topAwningBar addSubview:_navTitleLabel];

    _dismissButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _dismissButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_dismissButton setImage:[SILIcons icon:SILIconChevronDown size:14.0 color:[SILTheme primaryTextColor]] forState:UIControlStateNormal];
    [_dismissButton setTitle:@"  Done" forState:UIControlStateNormal];
    _dismissButton.titleLabel.font = [SILTheme boldFontOfSize:13.5];
    _dismissButton.tintColor = [SILTheme primaryTextColor];
    [SILTheme applyGlossySilverButton:_dismissButton cornerRadius:7.0];
    [_dismissButton addTarget:self action:@selector(onDismiss:) forControlEvents:UIControlEventTouchUpInside];
    [_topAwningBar addSubview:_dismissButton];

    _alwaysOnButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _alwaysOnButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_alwaysOnButton setTitle:@"Always On" forState:UIControlStateNormal];
    _alwaysOnButton.titleLabel.font = [SILTheme boldFontOfSize:12.5];
    [SILTheme applyGlossySilverButton:_alwaysOnButton cornerRadius:7.0];
    [_alwaysOnButton addTarget:self action:@selector(onToggleAlwaysOn:) forControlEvents:UIControlEventTouchUpInside];
    [_topAwningBar addSubview:_alwaysOnButton];

    _ambientAuraView = [[UIImageView alloc] init];
    _ambientAuraView.translatesAutoresizingMaskIntoConstraints = NO;
    _ambientAuraView.contentMode = UIViewContentModeScaleToFill;
    [self.view addSubview:_ambientAuraView];

    _artworkFrame = [[UIView alloc] init];
    _artworkFrame.translatesAutoresizingMaskIntoConstraints = NO;
    _artworkFrame.backgroundColor = [SILTheme elevatedSilverColor];
    _artworkFrame.layer.cornerRadius = 11.0;
    _artworkFrame.layer.borderWidth = 1.5;
    _artworkFrame.layer.borderColor = [SILTheme darkSteelBorderColor].CGColor;
    _artworkFrame.layer.shadowColor = [UIColor blackColor].CGColor;
    _artworkFrame.layer.shadowOpacity = 0.42f;
    _artworkFrame.layer.shadowRadius = 16.0f;
    _artworkFrame.layer.shadowOffset = CGSizeMake(0.0f, 8.0f);
    [self.view addSubview:_artworkFrame];

    _artworkView = [[UIImageView alloc] init];
    _artworkView.translatesAutoresizingMaskIntoConstraints = NO;
    _artworkView.contentMode = UIViewContentModeScaleAspectFill;
    _artworkView.clipsToBounds = YES;
    _artworkView.layer.cornerRadius = 9.0;
    _artworkView.layer.borderWidth = 1.0;
    _artworkView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.65].CGColor;
    [_artworkFrame addSubview:_artworkView];

    _artworkGlassLayer = [CAGradientLayer layer];
    _artworkGlassLayer.colors = @[
        (id)[UIColor colorWithWhite:1.0 alpha:0.24].CGColor,
        (id)[UIColor colorWithWhite:1.0 alpha:0.06].CGColor,
        (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor
    ];
    _artworkGlassLayer.locations = @[@0.0, @0.42, @0.55];
    _artworkGlassLayer.startPoint = CGPointMake(0.0, 0.0);
    _artworkGlassLayer.endPoint = CGPointMake(0.85, 0.85);
    [_artworkView.layer addSublayer:_artworkGlassLayer];

    _reflectionView = [[UIImageView alloc] init];
    _reflectionView.translatesAutoresizingMaskIntoConstraints = NO;
    _reflectionView.contentMode = UIViewContentModeScaleToFill;
    _reflectionView.clipsToBounds = YES;
    [self.view addSubview:_reflectionView];

    _controlsContainer = [[UIView alloc] init];
    _controlsContainer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_controlsContainer];

    // Recessed Smoked-Glass LCD Readout
    _lcdBezel = [[UIView alloc] init];
    _lcdBezel.translatesAutoresizingMaskIntoConstraints = NO;
    _lcdBezel.backgroundColor = [UIColor colorWithRed:0.11 green:0.13 blue:0.16 alpha:1.0];
    _lcdBezel.layer.cornerRadius = 12.0;
    _lcdBezel.layer.borderWidth = 1.5;
    _lcdBezel.layer.borderColor = [SILTheme darkSteelBorderColor].CGColor;
    _lcdBezel.layer.shadowColor = [UIColor whiteColor].CGColor;
    _lcdBezel.layer.shadowOpacity = 0.70f;
    _lcdBezel.layer.shadowRadius = 0.5f;
    _lcdBezel.layer.shadowOffset = CGSizeMake(0.0f, 1.0f);
    _lcdBezel.clipsToBounds = YES;
    [_controlsContainer addSubview:_lcdBezel];

    _lcdGradient = [CAGradientLayer layer];
    _lcdGradient.colors = @[
        (id)[UIColor colorWithRed:0.16 green:0.18 blue:0.22 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.10 green:0.11 blue:0.14 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.13 green:0.15 blue:0.18 alpha:1.0].CGColor
    ];
    _lcdGradient.locations = @[@0.0, @0.55, @1.0];
    [_lcdBezel.layer insertSublayer:_lcdGradient atIndex:0];

    _statusLED = [[UIView alloc] init];
    _statusLED.translatesAutoresizingMaskIntoConstraints = NO;
    _statusLED.layer.cornerRadius = 4.0;
    _statusLED.backgroundColor = [UIColor colorWithRed:0.30 green:0.85 blue:0.48 alpha:1.0];
    _statusLED.layer.shadowColor = _statusLED.backgroundColor.CGColor;
    _statusLED.layer.shadowRadius = 4.0;
    _statusLED.layer.shadowOpacity = 0.85;
    _statusLED.layer.shadowOffset = CGSizeZero;
    [_lcdBezel addSubview:_statusLED];

    _formatBadge = [[UILabel alloc] init];
    _formatBadge.translatesAutoresizingMaskIntoConstraints = NO;
    _formatBadge.font = [SILTheme boldFontOfSize:11.0];
    _formatBadge.textColor = [UIColor colorWithRed:0.73 green:0.79 blue:0.87 alpha:1.0];
    [_lcdBezel addSubview:_formatBadge];

    _ratingBar = [[UIView alloc] init];
    _ratingBar.translatesAutoresizingMaskIntoConstraints = NO;
    [_lcdBezel addSubview:_ratingBar];

    NSMutableArray<UIButton *> *stars = [NSMutableArray arrayWithCapacity:5];
    for (NSInteger i = 1; i <= 5; i++) {
        UIButton *sb = [UIButton buttonWithType:UIButtonTypeSystem];
        sb.translatesAutoresizingMaskIntoConstraints = NO;
        sb.tag = i;
        [sb setImage:[SILIcons icon:SILIconStarEmpty size:15.0 color:[UIColor colorWithWhite:0.65 alpha:1.0]] forState:UIControlStateNormal];
        sb.tintColor = [UIColor colorWithWhite:0.65 alpha:1.0];
        [sb addTarget:self action:@selector(onTapStar:) forControlEvents:UIControlEventTouchUpInside];
        [_ratingBar addSubview:sb];
        [stars addObject:sb];
    }
    _starButtons = [stars copy];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _titleLabel.font = [SILTheme boldFontOfSize:21.5];
    _titleLabel.textColor = [UIColor colorWithRed:0.96 green:0.97 blue:0.99 alpha:1.0];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    _titleLabel.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.65];
    _titleLabel.shadowOffset = CGSizeMake(0.0, -1.0);
    [_lcdBezel addSubview:_titleLabel];

    _artistAlbumLabel = [[UILabel alloc] init];
    _artistAlbumLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _artistAlbumLabel.font = [SILTheme mediumFontOfSize:14.5];
    _artistAlbumLabel.textColor = [UIColor colorWithRed:0.70 green:0.75 blue:0.82 alpha:1.0];
    _artistAlbumLabel.textAlignment = NSTextAlignmentCenter;
    [_lcdBezel addSubview:_artistAlbumLabel];

    _scrubber = [[UISlider alloc] init];
    _scrubber.translatesAutoresizingMaskIntoConstraints = NO;
    [_scrubber setMinimumTrackImage:[self scrubberTrackImageWithTint:[SILTheme accentColor] filled:YES] forState:UIControlStateNormal];
    [_scrubber setMaximumTrackImage:[self scrubberTrackImageWithTint:[SILTheme accentColor] filled:NO] forState:UIControlStateNormal];
    [_scrubber setThumbImage:[self metallicKnobImageWithDiameter:22.0] forState:UIControlStateNormal];
    [_scrubber addTarget:self action:@selector(onScrubStart:) forControlEvents:UIControlEventTouchDown];
    [_scrubber addTarget:self action:@selector(onScrubChanged:) forControlEvents:UIControlEventValueChanged];
    [_scrubber addTarget:self action:@selector(onScrubEnd:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [_lcdBezel addSubview:_scrubber];

    UIFont *digitFont = [SILTheme boldFontOfSize:11.5];
    _elapsedLabel = [[UILabel alloc] init];
    _elapsedLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _elapsedLabel.font = digitFont;
    _elapsedLabel.textColor = [UIColor colorWithRed:0.78 green:0.83 blue:0.90 alpha:1.0];
    [_lcdBezel addSubview:_elapsedLabel];

    _remainingLabel = [[UILabel alloc] init];
    _remainingLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _remainingLabel.font = digitFont;
    _remainingLabel.textColor = [UIColor colorWithRed:0.78 green:0.83 blue:0.90 alpha:1.0];
    _remainingLabel.textAlignment = NSTextAlignmentRight;
    [_lcdBezel addSubview:_remainingLabel];

    // Sculpted Brushed-Aluminum Transport Console
    _transportDock = [[UIView alloc] init];
    _transportDock.translatesAutoresizingMaskIntoConstraints = NO;
    [SILTheme applySilverCardStyleToView:_transportDock cornerRadius:18.0];
    _transportDock.layer.borderColor = [SILTheme darkSteelBorderColor].CGColor;
    _dockGradient = [SILTheme silverHeaderGradientWithBounds:CGRectZero];
    _dockGradient.cornerRadius = 18.0;
    [_transportDock.layer insertSublayer:_dockGradient atIndex:0];
    [_controlsContainer addSubview:_transportDock];

    _shuffleButton = [self makeDomeButton:SILIconShuffle iconSize:18.0 diameter:38.0 recessed:YES action:@selector(onToggleShuffle:)];
    _prevButton = [self makeDomeButton:SILIconPrevious iconSize:20.0 diameter:48.0 recessed:NO action:@selector(onPrev:)];
    _playPauseButton = [self makeDomeButton:SILIconPlay iconSize:24.0 diameter:64.0 recessed:NO action:@selector(onPlayPause:)];
    _nextButton = [self makeDomeButton:SILIconNext iconSize:20.0 diameter:48.0 recessed:NO action:@selector(onNext:)];
    _repeatButton = [self makeDomeButton:SILIconRepeat iconSize:18.0 diameter:38.0 recessed:YES action:@selector(onToggleRepeat:)];

    [_transportDock addSubview:_shuffleButton];
    [_transportDock addSubview:_prevButton];
    [_transportDock addSubview:_playPauseButton];
    [_transportDock addSubview:_nextButton];
    [_transportDock addSubview:_repeatButton];

    // Recessed Aluminum Volume Well
    _volumeWell = [[UIView alloc] init];
    _volumeWell.translatesAutoresizingMaskIntoConstraints = NO;
    [SILTheme applyRecessedWellStyleToView:_volumeWell cornerRadius:10.0];
    [_controlsContainer addSubview:_volumeWell];

    _volumeView = [[MPVolumeView alloc] init];
    _volumeView.translatesAutoresizingMaskIntoConstraints = NO;
    _volumeView.showsRouteButton = YES;
    _volumeView.tintColor = [SILTheme accentColor];
    [_volumeView setVolumeThumbImage:[self metallicKnobImageWithDiameter:20.0] forState:UIControlStateNormal];
    [_volumeWell addSubview:_volumeView];

    _eqButton = [self makePillButton:@"Equaliser" icon:SILIconEqualizer action:@selector(onOpenEQ:)];
    _queueButton = [self makePillButton:@"Up Next Queue" icon:SILIconQueue action:@selector(onOpenQueueTap:)];
    [_controlsContainer addSubview:_eqButton];
    [_controlsContainer addSubview:_queueButton];

    [NSLayoutConstraint activateConstraints:@[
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

        [_alwaysOnButton.centerYAnchor constraintEqualToAnchor:_topAwningBar.centerYAnchor],
        [_alwaysOnButton.trailingAnchor constraintEqualToAnchor:_topAwningBar.trailingAnchor constant:-16.0],
        [_alwaysOnButton.widthAnchor constraintEqualToConstant:104.0],
        [_alwaysOnButton.heightAnchor constraintEqualToConstant:32.0],

        [_ambientAuraView.centerXAnchor constraintEqualToAnchor:_artworkFrame.centerXAnchor],
        [_ambientAuraView.centerYAnchor constraintEqualToAnchor:_artworkFrame.centerYAnchor],
        [_ambientAuraView.widthAnchor constraintEqualToAnchor:_artworkFrame.widthAnchor multiplier:1.45],
        [_ambientAuraView.heightAnchor constraintEqualToAnchor:_artworkFrame.heightAnchor multiplier:1.45],

        [_artworkView.topAnchor constraintEqualToAnchor:_artworkFrame.topAnchor constant:4.0],
        [_artworkView.leadingAnchor constraintEqualToAnchor:_artworkFrame.leadingAnchor constant:4.0],
        [_artworkView.trailingAnchor constraintEqualToAnchor:_artworkFrame.trailingAnchor constant:-4.0],
        [_artworkView.bottomAnchor constraintEqualToAnchor:_artworkFrame.bottomAnchor constant:-4.0],
        [_artworkFrame.widthAnchor constraintEqualToAnchor:_artworkFrame.heightAnchor],

        [_reflectionView.topAnchor constraintEqualToAnchor:_artworkFrame.bottomAnchor constant:3.0],
        [_reflectionView.leadingAnchor constraintEqualToAnchor:_artworkFrame.leadingAnchor],
        [_reflectionView.trailingAnchor constraintEqualToAnchor:_artworkFrame.trailingAnchor],
        [_reflectionView.heightAnchor constraintEqualToAnchor:_artworkFrame.heightAnchor multiplier:0.20],

        [_lcdBezel.topAnchor constraintEqualToAnchor:_controlsContainer.topAnchor],
        [_lcdBezel.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_lcdBezel.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],
        [_lcdBezel.heightAnchor constraintEqualToConstant:162.0],

        [_statusLED.leadingAnchor constraintEqualToAnchor:_lcdBezel.leadingAnchor constant:14.0],
        [_statusLED.topAnchor constraintEqualToAnchor:_lcdBezel.topAnchor constant:15.0],
        [_statusLED.widthAnchor constraintEqualToConstant:8.0],
        [_statusLED.heightAnchor constraintEqualToConstant:8.0],

        [_formatBadge.leadingAnchor constraintEqualToAnchor:_statusLED.trailingAnchor constant:8.0],
        [_formatBadge.centerYAnchor constraintEqualToAnchor:_statusLED.centerYAnchor],
        [_formatBadge.trailingAnchor constraintLessThanOrEqualToAnchor:_ratingBar.leadingAnchor constant:-8.0],

        [_ratingBar.trailingAnchor constraintEqualToAnchor:_lcdBezel.trailingAnchor constant:-12.0],
        [_ratingBar.centerYAnchor constraintEqualToAnchor:_statusLED.centerYAnchor],
        [_ratingBar.widthAnchor constraintEqualToConstant:132.0],
        [_ratingBar.heightAnchor constraintEqualToConstant:24.0],

        [_starButtons[0].leadingAnchor constraintEqualToAnchor:_ratingBar.leadingAnchor],
        [_starButtons[0].centerYAnchor constraintEqualToAnchor:_ratingBar.centerYAnchor],
        [_starButtons[0].widthAnchor constraintEqualToConstant:24.0],
        [_starButtons[0].heightAnchor constraintEqualToConstant:24.0],

        [_starButtons[1].leadingAnchor constraintEqualToAnchor:_starButtons[0].trailingAnchor constant:3.0],
        [_starButtons[1].centerYAnchor constraintEqualToAnchor:_ratingBar.centerYAnchor],
        [_starButtons[1].widthAnchor constraintEqualToConstant:24.0],
        [_starButtons[1].heightAnchor constraintEqualToConstant:24.0],

        [_starButtons[2].leadingAnchor constraintEqualToAnchor:_starButtons[1].trailingAnchor constant:3.0],
        [_starButtons[2].centerYAnchor constraintEqualToAnchor:_ratingBar.centerYAnchor],
        [_starButtons[2].widthAnchor constraintEqualToConstant:24.0],
        [_starButtons[2].heightAnchor constraintEqualToConstant:24.0],

        [_starButtons[3].leadingAnchor constraintEqualToAnchor:_starButtons[2].trailingAnchor constant:3.0],
        [_starButtons[3].centerYAnchor constraintEqualToAnchor:_ratingBar.centerYAnchor],
        [_starButtons[3].widthAnchor constraintEqualToConstant:24.0],
        [_starButtons[3].heightAnchor constraintEqualToConstant:24.0],

        [_starButtons[4].leadingAnchor constraintEqualToAnchor:_starButtons[3].trailingAnchor constant:3.0],
        [_starButtons[4].centerYAnchor constraintEqualToAnchor:_ratingBar.centerYAnchor],
        [_starButtons[4].widthAnchor constraintEqualToConstant:24.0],
        [_starButtons[4].heightAnchor constraintEqualToConstant:24.0],

        [_titleLabel.topAnchor constraintEqualToAnchor:_statusLED.bottomAnchor constant:12.0],
        [_titleLabel.leadingAnchor constraintEqualToAnchor:_lcdBezel.leadingAnchor constant:14.0],
        [_titleLabel.trailingAnchor constraintEqualToAnchor:_lcdBezel.trailingAnchor constant:-14.0],

        [_artistAlbumLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:4.0],
        [_artistAlbumLabel.leadingAnchor constraintEqualToAnchor:_lcdBezel.leadingAnchor constant:14.0],
        [_artistAlbumLabel.trailingAnchor constraintEqualToAnchor:_lcdBezel.trailingAnchor constant:-14.0],

        [_scrubber.topAnchor constraintEqualToAnchor:_artistAlbumLabel.bottomAnchor constant:14.0],
        [_scrubber.leadingAnchor constraintEqualToAnchor:_lcdBezel.leadingAnchor constant:16.0],
        [_scrubber.trailingAnchor constraintEqualToAnchor:_lcdBezel.trailingAnchor constant:-16.0],

        [_elapsedLabel.topAnchor constraintEqualToAnchor:_scrubber.bottomAnchor constant:3.0],
        [_elapsedLabel.leadingAnchor constraintEqualToAnchor:_scrubber.leadingAnchor],
        [_remainingLabel.topAnchor constraintEqualToAnchor:_scrubber.bottomAnchor constant:3.0],
        [_remainingLabel.trailingAnchor constraintEqualToAnchor:_scrubber.trailingAnchor],

        [_transportDock.topAnchor constraintEqualToAnchor:_lcdBezel.bottomAnchor constant:14.0],
        [_transportDock.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_transportDock.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],
        [_transportDock.heightAnchor constraintEqualToConstant:86.0],

        [_playPauseButton.centerYAnchor constraintEqualToAnchor:_transportDock.centerYAnchor],
        [_playPauseButton.centerXAnchor constraintEqualToAnchor:_transportDock.centerXAnchor],
        [_playPauseButton.widthAnchor constraintEqualToConstant:64.0],
        [_playPauseButton.heightAnchor constraintEqualToConstant:64.0],

        [_prevButton.centerYAnchor constraintEqualToAnchor:_transportDock.centerYAnchor],
        [_prevButton.trailingAnchor constraintEqualToAnchor:_playPauseButton.leadingAnchor constant:-26.0],
        [_prevButton.widthAnchor constraintEqualToConstant:48.0],
        [_prevButton.heightAnchor constraintEqualToConstant:48.0],

        [_nextButton.centerYAnchor constraintEqualToAnchor:_transportDock.centerYAnchor],
        [_nextButton.leadingAnchor constraintEqualToAnchor:_playPauseButton.trailingAnchor constant:26.0],
        [_nextButton.widthAnchor constraintEqualToConstant:48.0],
        [_nextButton.heightAnchor constraintEqualToConstant:48.0],

        [_shuffleButton.centerYAnchor constraintEqualToAnchor:_transportDock.centerYAnchor],
        [_shuffleButton.trailingAnchor constraintEqualToAnchor:_prevButton.leadingAnchor constant:-26.0],
        [_shuffleButton.widthAnchor constraintEqualToConstant:38.0],
        [_shuffleButton.heightAnchor constraintEqualToConstant:38.0],

        [_repeatButton.centerYAnchor constraintEqualToAnchor:_transportDock.centerYAnchor],
        [_repeatButton.leadingAnchor constraintEqualToAnchor:_nextButton.trailingAnchor constant:26.0],
        [_repeatButton.widthAnchor constraintEqualToConstant:38.0],
        [_repeatButton.heightAnchor constraintEqualToConstant:38.0],

        [_volumeWell.topAnchor constraintEqualToAnchor:_transportDock.bottomAnchor constant:14.0],
        [_volumeWell.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_volumeWell.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],
        [_volumeWell.heightAnchor constraintEqualToConstant:42.0],

        [_volumeView.centerYAnchor constraintEqualToAnchor:_volumeWell.centerYAnchor constant:2.0],
        [_volumeView.leadingAnchor constraintEqualToAnchor:_volumeWell.leadingAnchor constant:14.0],
        [_volumeView.trailingAnchor constraintEqualToAnchor:_volumeWell.trailingAnchor constant:-14.0],
        [_volumeView.heightAnchor constraintEqualToConstant:28.0],

        [_eqButton.topAnchor constraintEqualToAnchor:_volumeWell.bottomAnchor constant:12.0],
        [_eqButton.leadingAnchor constraintEqualToAnchor:_controlsContainer.leadingAnchor],
        [_eqButton.widthAnchor constraintEqualToAnchor:_controlsContainer.widthAnchor multiplier:0.48],
        [_eqButton.heightAnchor constraintEqualToConstant:42.0],
        [_eqButton.bottomAnchor constraintEqualToAnchor:_controlsContainer.bottomAnchor],

        [_queueButton.topAnchor constraintEqualToAnchor:_volumeWell.bottomAnchor constant:12.0],
        [_queueButton.trailingAnchor constraintEqualToAnchor:_controlsContainer.trailingAnchor],
        [_queueButton.widthAnchor constraintEqualToAnchor:_controlsContainer.widthAnchor multiplier:0.48],
        [_queueButton.heightAnchor constraintEqualToConstant:42.0]
    ]];

    self.portraitConstraints = @[
        [_artworkFrame.topAnchor constraintEqualToAnchor:_topAwningBar.bottomAnchor constant:16.0],
        [_artworkFrame.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_artworkFrame.widthAnchor constraintLessThanOrEqualToConstant:330.0],
        [_artworkFrame.widthAnchor constraintEqualToAnchor:self.view.widthAnchor multiplier:0.43],

        [_controlsContainer.topAnchor constraintEqualToAnchor:_artworkFrame.bottomAnchor constant:56.0],
        [_controlsContainer.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_controlsContainer.widthAnchor constraintEqualToConstant:540.0]
    ];

    self.landscapeConstraints = @[
        [_artworkFrame.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-12.0],
        [_artworkFrame.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:44.0],
        [_artworkFrame.widthAnchor constraintEqualToConstant:340.0],

        [_controlsContainer.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:18.0],
        [_controlsContainer.leadingAnchor constraintEqualToAnchor:_artworkFrame.trailingAnchor constant:36.0],
        [_controlsContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-40.0]
    ];
}

- (UIButton *)makeDomeButton:(SILIconType)type iconSize:(CGFloat)iconSize diameter:(CGFloat)diameter recessed:(BOOL)recessed action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setBackgroundImage:[self domeButtonBackgroundWithDiameter:diameter ringColor:nil recessed:recessed] forState:UIControlStateNormal];
    [btn setImage:[SILIcons icon:type size:iconSize color:[SILTheme primaryTextColor]] forState:UIControlStateNormal];
    btn.tintColor = [SILTheme primaryTextColor];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (UIButton *)makePillButton:(NSString *)title icon:(SILIconType)icon action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setImage:[SILIcons icon:icon size:15.0 color:[SILTheme accentColor]] forState:UIControlStateNormal];
    [btn setTitle:[NSString stringWithFormat:@"  %@", title] forState:UIControlStateNormal];
    btn.titleLabel.font = [SILTheme boldFontOfSize:13.5];
    btn.tintColor = [SILTheme accentColor];
    [SILTheme applyGlossySilverButton:btn cornerRadius:10.0];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.bgGradient.frame = self.view.bounds;
    self.dockGradient.frame = self.transportDock.bounds;
    self.lcdGradient.frame = self.lcdBezel.bounds;
    self.artworkGlassLayer.frame = self.artworkView.bounds;
    [self updateOrientationConstraints];
    self.artworkFrame.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.artworkFrame.bounds cornerRadius:11.0].CGPath;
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
    NSString *artKey = t
        ? [NSString stringWithFormat:@"%lld|%@|%@", t.trackId, t.artworkHash ?: @"", t.album ?: @""]
        : @"__idle__";

    SILAmbientPalette *palette = self.currentPalette ?: [SILAmbientColor defaultSilverPalette];
    if (![artKey isEqualToString:self.lastArtworkCacheKey]) {
        self.lastArtworkCacheKey = artKey;
        UIImage *art = t
            ? [svc artworkForHash:t.artworkHash title:t.album size:CGSizeMake(380, 380)]
            : [SILTheme placeholderArtworkForTitle:@"Idle" size:CGSizeMake(380, 380)];

        self.artworkView.image = art;
        self.reflectionView.image = [SILTheme reflectionImageForImage:art heightRatio:0.20];

        palette = t ? [SILAmbientColor paletteForImage:art] : [SILAmbientColor defaultSilverPalette];
        self.currentPalette = palette;

        self.ambientAuraView.image = [self radialAuraImageWithColor:palette.primaryTint size:480.0];

        CABasicAnimation *colorAnim = [CABasicAnimation animationWithKeyPath:@"colors"];
        colorAnim.duration = 0.55;
        NSArray *newColors = @[
            (id)[UIColor colorWithWhite:1.0 alpha:0.30].CGColor,
            (id)[palette.softGlowColor colorWithAlphaComponent:0.55].CGColor,
            (id)[palette.deepAmbientColor colorWithAlphaComponent:0.75].CGColor
        ];
        colorAnim.fromValue = self.bgGradient.colors;
        colorAnim.toValue = newColors;
        self.bgGradient.colors = newColors;
        [self.bgGradient addAnimation:colorAnim forKey:@"ambientBg"];

        [self.scrubber setMinimumTrackImage:[self scrubberTrackImageWithTint:palette.primaryTint filled:YES] forState:UIControlStateNormal];
    }

    if (t) {
        self.titleLabel.text = t.title;
        self.artistAlbumLabel.text = [NSString stringWithFormat:@"%@  —  %@", t.artist ?: @"Unknown", t.album ?: @"Unknown"];
        self.formatBadge.text = [t audioFormatBadge];
        CGFloat ratio = (t.duration > 0) ? (CGFloat)(svc.currentTime / t.duration) : 0.0f;
        self.scrubber.value = MAX(0.0f, MIN(1.0f, ratio));
        self.elapsedLabel.text = [self formatSeconds:svc.currentTime];
        self.remainingLabel.text = [NSString stringWithFormat:@"-%@", [self formatSeconds:MAX(0.0, t.duration - svc.currentTime)]];
    } else {
        self.titleLabel.text = @"Silhouette";
        self.artistAlbumLabel.text = @"Select an album to begin playback";
        self.formatBadge.text = @"READY  ·  LOSSLESS DECK";
        self.scrubber.value = 0.0f;
        self.elapsedLabel.text = @"0:00";
        self.remainingLabel.text = @"-0:00";
    }

    self.statusLED.backgroundColor = svc.isPlaying
        ? [UIColor colorWithRed:0.32 green:0.88 blue:0.52 alpha:1.0]
        : [UIColor colorWithRed:0.88 green:0.65 blue:0.25 alpha:1.0];
    self.statusLED.layer.shadowColor = self.statusLED.backgroundColor.CGColor;

    UIImage *ppImg = [SILIcons icon:(svc.isPlaying ? SILIconPause : SILIconPlay) size:24.0 color:palette.primaryTint];
    [self.playPauseButton setImage:ppImg forState:UIControlStateNormal];
    [self.playPauseButton setBackgroundImage:[self domeButtonBackgroundWithDiameter:64.0 ringColor:(svc.isPlaying ? palette.primaryTint : nil) recessed:NO] forState:UIControlStateNormal];
    self.playPauseButton.tintColor = palette.primaryTint;

    self.volumeView.tintColor = palette.primaryTint;
    self.eqButton.tintColor = palette.primaryTint;
    self.queueButton.tintColor = palette.primaryTint;

    self.shuffleButton.tintColor = svc.shuffleEnabled ? palette.primaryTint : [SILTheme secondaryTextColor];
    [self.shuffleButton setBackgroundImage:[self domeButtonBackgroundWithDiameter:38.0 ringColor:(svc.shuffleEnabled ? palette.primaryTint : nil) recessed:YES] forState:UIControlStateNormal];

    self.repeatButton.tintColor = (svc.repeatMode > 0) ? palette.primaryTint : [SILTheme secondaryTextColor];
    [self.repeatButton setBackgroundImage:[self domeButtonBackgroundWithDiameter:38.0 ringColor:(svc.repeatMode > 0 ? palette.primaryTint : nil) recessed:YES] forState:UIControlStateNormal];

    if (svc.alwaysOnScreen) {
        [SILTheme applyGlossyAccentButton:self.alwaysOnButton accentColor:palette.primaryTint cornerRadius:7.0];
        [self.alwaysOnButton setTitle:@"Always On" forState:UIControlStateNormal];
    } else {
        [SILTheme applyGlossySilverButton:self.alwaysOnButton cornerRadius:7.0];
        self.alwaysOnButton.tintColor = [SILTheme secondaryTextColor];
        [self.alwaysOnButton setTitleColor:[SILTheme secondaryTextColor] forState:UIControlStateNormal];
        [self.alwaysOnButton setTitle:@"Auto-Lock" forState:UIControlStateNormal];
    }

    NSInteger currentRating = t ? t.rating : 0;
    UIImage *filledStar = [SILIcons icon:SILIconStarFilled size:15.0 color:palette.primaryTint];
    UIImage *emptyStar = [SILIcons icon:SILIconStarEmpty size:15.0 color:[UIColor colorWithWhite:0.55 alpha:1.0]];
    for (UIButton *sb in self.starButtons) {
        BOOL active = (sb.tag <= currentRating);
        [sb setImage:(active ? filledStar : emptyStar) forState:UIControlStateNormal];
        sb.tintColor = active ? palette.primaryTint : [UIColor colorWithWhite:0.55 alpha:1.0];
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

- (void)onToggleAlwaysOn:(id)sender {
    SILLibraryService *svc = [SILLibraryService sharedService];
    svc.alwaysOnScreen = !svc.alwaysOnScreen;
}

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
