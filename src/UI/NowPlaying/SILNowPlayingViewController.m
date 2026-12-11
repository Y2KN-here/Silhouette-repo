#import "SILNowPlayingViewController.h"
#import "App/SILTheme.h"
#import "App/SILIcons.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"
#import <MediaPlayer/MediaPlayer.h>
#import <QuartzCore/QuartzCore.h>

@interface SILNowPlayingViewController ()
@property (strong, nonatomic) CAGradientLayer *stageGradient;

// Top Glossy Black Bar
@property (strong, nonatomic) UIView *topBar;
@property (strong, nonatomic) CAGradientLayer *topBarGradient;
@property (strong, nonatomic) UIView *topBarBottomBorder;
@property (strong, nonatomic) UIButton *dismissButton;
@property (strong, nonatomic) UILabel *artistLabel;
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *albumLabel;
@property (strong, nonatomic) UIButton *alwaysOnButton;
@property (strong, nonatomic) UIButton *eqButton;
@property (strong, nonatomic) UIButton *queueButton;

// Classic iOS 6 Scrubber & Rating Strip
@property (strong, nonatomic) UIView *scrubberStrip;
@property (strong, nonatomic) UIView *scrubberStripBorder;
@property (strong, nonatomic) UILabel *elapsedLabel;
@property (strong, nonatomic) UISlider *scrubber;
@property (strong, nonatomic) UILabel *remainingLabel;
@property (strong, nonatomic) UIButton *shuffleButton;
@property (strong, nonatomic) NSArray<UIButton *> *starButtons;
@property (strong, nonatomic) UIButton *repeatButton;
@property (strong, nonatomic) UILabel *formatLabel;

// Square Album Art + Classic Floor Reflection
@property (strong, nonatomic) UIImageView *artworkView;
@property (strong, nonatomic) UIImageView *reflectionView;

// Bottom Glossy Black Transport & Volume Dock
@property (strong, nonatomic) UIView *bottomDock;
@property (strong, nonatomic) CAGradientLayer *bottomDockGradient;
@property (strong, nonatomic) UIView *bottomDockTopBorder;
@property (strong, nonatomic) UIView *bottomDockTopHighlight;
@property (strong, nonatomic) UIButton *prevButton;
@property (strong, nonatomic) UIButton *playPauseButton;
@property (strong, nonatomic) UIButton *nextButton;
@property (strong, nonatomic) MPVolumeView *volumeView;

@property (copy, nonatomic) NSString *lastArtworkCacheKey;
@property (assign, nonatomic) BOOL isScrubbing;
@end

@implementation SILNowPlayingViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)toInterfaceOrientation {
    return YES;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return UIInterfaceOrientationMaskAll;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];

    _stageGradient = [CAGradientLayer layer];
    _stageGradient.colors = @[
        (id)[UIColor colorWithRed:0.06 green:0.06 blue:0.07 alpha:1.0].CGColor,
        (id)[UIColor blackColor].CGColor,
        (id)[UIColor colorWithRed:0.04 green:0.04 blue:0.05 alpha:1.0].CGColor
    ];
    _stageGradient.locations = @[@0.0, @0.55, @1.0];
    [self.view.layer insertSublayer:_stageGradient atIndex:0];

    [self buildUI];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshState) name:SILPlaybackStateDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshTimeLabels) name:SILPlaybackTimeDidChangeNotification object:nil];
    [self refreshState];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshState];
}

#pragma mark - Classic iOS 6 Graphics

- (UIImage *)classicScrubberTrackFilled:(BOOL)filled {
    CGFloat h = 9.0;
    CGFloat w = 24.0;
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGRect rect = CGRectMake(0, 1.0, w, h - 2.0);
    UIBezierPath *pill = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:3.5];

    if (filled) {
        [pill addClip];
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        NSArray *colors = @[
            (id)[UIColor colorWithRed:0.42 green:0.70 blue:0.98 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.15 green:0.45 blue:0.84 alpha:1.0].CGColor
        ];
        CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, NULL);
        CGContextDrawLinearGradient(ctx, g, CGPointZero, CGPointMake(0, h), 0);
        CGGradientRelease(g);
        CGColorSpaceRelease(cs);
    } else {
        [[UIColor colorWithRed:0.10 green:0.11 blue:0.12 alpha:1.0] setFill];
        [pill fill];
        [[UIColor colorWithWhite:1.0 alpha:0.22] setStroke];
        pill.lineWidth = 0.8;
        [pill stroke];
    }

    UIImage *img = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsMake(0, 5, 0, 5)];
    UIGraphicsEndImageContext();
    return img;
}

- (UIImage *)classicChromeKnobImageWithDiameter:(CGFloat)d {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGRect outer = CGRectInset(CGRectMake(0, 0, d, d), 1.5, 1.5);
    UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:outer];

    CGContextSaveGState(ctx);
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, 1.0), 2.0, [UIColor colorWithWhite:0.0 alpha:0.7].CGColor);
    [[UIColor whiteColor] setFill];
    [circle fill];
    CGContextRestoreGState(ctx);

    CGContextSaveGState(ctx);
    [circle addClip];
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    NSArray *colors = @[
        (id)[UIColor colorWithWhite:0.99 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.82 green:0.84 blue:0.87 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.60 green:0.63 blue:0.68 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.86 green:0.88 blue:0.91 alpha:1.0].CGColor
    ];
    CGFloat locs[4] = {0.0, 0.45, 0.82, 1.0};
    CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, locs);
    CGContextDrawLinearGradient(ctx, g, CGPointMake(0, outer.origin.y), CGPointMake(0, CGRectGetMaxY(outer)), 0);
    CGGradientRelease(g);
    CGColorSpaceRelease(cs);
    CGContextRestoreGState(ctx);

    [[UIColor colorWithWhite:0.25 alpha:1.0] setStroke];
    circle.lineWidth = 1.0;
    [circle stroke];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

#pragma mark - UI Construction

- (UIButton *)makeDarkBarButton:(NSString *)title action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    [btn setBackgroundImage:[SILTheme classicDarkBarButtonBackground] forState:UIControlStateNormal];
    [btn setTitle:title forState:UIControlStateNormal];
    btn.titleLabel.font = [SILTheme boldFontOfSize:12.0];
    [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [btn setTitleShadowColor:[UIColor colorWithWhite:0.0 alpha:0.75] forState:UIControlStateNormal];
    btn.titleLabel.shadowOffset = CGSizeMake(0.0, -1.0);
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)buildUI {
    // 1. Centerpiece Square Artwork + Reflection
    _artworkView = [[UIImageView alloc] init];
    _artworkView.contentMode = UIViewContentModeScaleAspectFill;
    _artworkView.clipsToBounds = YES;
    _artworkView.layer.borderWidth = 1.0;
    _artworkView.layer.borderColor = [UIColor colorWithWhite:0.20 alpha:1.0].CGColor;
    [self.view addSubview:_artworkView];

    _reflectionView = [[UIImageView alloc] init];
    _reflectionView.contentMode = UIViewContentModeScaleToFill;
    _reflectionView.clipsToBounds = YES;
    [self.view addSubview:_reflectionView];

    // 2. Top Glossy Black Bar
    _topBar = [[UIView alloc] init];
    _topBarGradient = [SILTheme classicDarkGlossyBarGradientWithBounds:CGRectZero];
    [_topBar.layer insertSublayer:_topBarGradient atIndex:0];
    [self.view addSubview:_topBar];

    _topBarBottomBorder = [[UIView alloc] init];
    _topBarBottomBorder.backgroundColor = [UIColor blackColor];
    [_topBar addSubview:_topBarBottomBorder];

    _dismissButton = [self makeDarkBarButton:@"Done" action:@selector(onDismiss:)];
    [_topBar addSubview:_dismissButton];

    _artistLabel = [[UILabel alloc] init];
    _artistLabel.backgroundColor = [UIColor clearColor];
    _artistLabel.font = [SILTheme boldFontOfSize:11.5];
    _artistLabel.textColor = [UIColor colorWithRed:0.70 green:0.72 blue:0.76 alpha:1.0];
    _artistLabel.textAlignment = NSTextAlignmentCenter;
    _artistLabel.shadowColor = [UIColor blackColor];
    _artistLabel.shadowOffset = CGSizeMake(0.0, -1.0);
    [_topBar addSubview:_artistLabel];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.backgroundColor = [UIColor clearColor];
    _titleLabel.font = [SILTheme boldFontOfSize:14.5];
    _titleLabel.textColor = [UIColor whiteColor];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    _titleLabel.shadowColor = [UIColor blackColor];
    _titleLabel.shadowOffset = CGSizeMake(0.0, -1.0);
    [_topBar addSubview:_titleLabel];

    _albumLabel = [[UILabel alloc] init];
    _albumLabel.backgroundColor = [UIColor clearColor];
    _albumLabel.font = [SILTheme regularFontOfSize:11.0];
    _albumLabel.textColor = [UIColor colorWithRed:0.65 green:0.67 blue:0.71 alpha:1.0];
    _albumLabel.textAlignment = NSTextAlignmentCenter;
    _albumLabel.shadowColor = [UIColor blackColor];
    _albumLabel.shadowOffset = CGSizeMake(0.0, -1.0);
    [_topBar addSubview:_albumLabel];

    _alwaysOnButton = [self makeDarkBarButton:@"Auto-Lock" action:@selector(onToggleAlwaysOn:)];
    [_topBar addSubview:_alwaysOnButton];

    _eqButton = [self makeDarkBarButton:@"EQ" action:@selector(onOpenEQ:)];
    [_topBar addSubview:_eqButton];

    _queueButton = [self makeDarkBarButton:@"Up Next" action:@selector(onOpenQueueTap:)];
    [_topBar addSubview:_queueButton];

    // 3. Classic iOS 6 Translucent Scrubber & Rating Strip
    _scrubberStrip = [[UIView alloc] init];
    _scrubberStrip.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.72];
    [self.view addSubview:_scrubberStrip];

    _scrubberStripBorder = [[UIView alloc] init];
    _scrubberStripBorder.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.14];
    [_scrubberStrip addSubview:_scrubberStripBorder];

    UIFont *digitFont = [SILTheme boldFontOfSize:11.5];
    _elapsedLabel = [[UILabel alloc] init];
    _elapsedLabel.backgroundColor = [UIColor clearColor];
    _elapsedLabel.font = digitFont;
    _elapsedLabel.textColor = [UIColor colorWithWhite:0.88 alpha:1.0];
    _elapsedLabel.textAlignment = NSTextAlignmentRight;
    [_scrubberStrip addSubview:_elapsedLabel];

    _scrubber = [[UISlider alloc] init];
    [_scrubber setMinimumTrackImage:[self classicScrubberTrackFilled:YES] forState:UIControlStateNormal];
    [_scrubber setMaximumTrackImage:[self classicScrubberTrackFilled:NO] forState:UIControlStateNormal];
    [_scrubber setThumbImage:[self classicChromeKnobImageWithDiameter:20.0] forState:UIControlStateNormal];
    [_scrubber addTarget:self action:@selector(onScrubStart:) forControlEvents:UIControlEventTouchDown];
    [_scrubber addTarget:self action:@selector(onScrubChanged:) forControlEvents:UIControlEventValueChanged];
    [_scrubber addTarget:self action:@selector(onScrubEnd:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [_scrubberStrip addSubview:_scrubber];

    _remainingLabel = [[UILabel alloc] init];
    _remainingLabel.backgroundColor = [UIColor clearColor];
    _remainingLabel.font = digitFont;
    _remainingLabel.textColor = [UIColor colorWithWhite:0.88 alpha:1.0];
    [_scrubberStrip addSubview:_remainingLabel];

    _shuffleButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [_shuffleButton setImage:[SILIcons icon:SILIconShuffle size:16.0 color:[UIColor colorWithWhite:0.65 alpha:1.0]] forState:UIControlStateNormal];
    [_shuffleButton addTarget:self action:@selector(onToggleShuffle:) forControlEvents:UIControlEventTouchUpInside];
    [_scrubberStrip addSubview:_shuffleButton];

    NSMutableArray<UIButton *> *stars = [NSMutableArray arrayWithCapacity:5];
    for (NSInteger i = 1; i <= 5; i++) {
        UIButton *sb = [UIButton buttonWithType:UIButtonTypeCustom];
        sb.tag = i;
        [sb setImage:[SILIcons icon:SILIconStarEmpty size:15.0 color:[UIColor colorWithWhite:0.55 alpha:1.0]] forState:UIControlStateNormal];
        [sb addTarget:self action:@selector(onTapStar:) forControlEvents:UIControlEventTouchUpInside];
        [_scrubberStrip addSubview:sb];
        [stars addObject:sb];
    }
    _starButtons = [stars copy];

    _repeatButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [_repeatButton setImage:[SILIcons icon:SILIconRepeat size:16.0 color:[UIColor colorWithWhite:0.65 alpha:1.0]] forState:UIControlStateNormal];
    [_repeatButton addTarget:self action:@selector(onToggleRepeat:) forControlEvents:UIControlEventTouchUpInside];
    [_scrubberStrip addSubview:_repeatButton];

    _formatLabel = [[UILabel alloc] init];
    _formatLabel.backgroundColor = [UIColor clearColor];
    _formatLabel.font = [SILTheme boldFontOfSize:10.0];
    _formatLabel.textColor = [UIColor colorWithWhite:0.58 alpha:1.0];
    _formatLabel.textAlignment = NSTextAlignmentCenter;
    [_scrubberStrip addSubview:_formatLabel];

    // 4. Bottom Glossy Black Transport & Volume Dock
    _bottomDock = [[UIView alloc] init];
    _bottomDockGradient = [SILTheme classicDarkGlossyBarGradientWithBounds:CGRectZero];
    [_bottomDock.layer insertSublayer:_bottomDockGradient atIndex:0];
    [self.view addSubview:_bottomDock];

    _bottomDockTopBorder = [[UIView alloc] init];
    _bottomDockTopBorder.backgroundColor = [UIColor blackColor];
    [_bottomDock addSubview:_bottomDockTopBorder];

    _bottomDockTopHighlight = [[UIView alloc] init];
    _bottomDockTopHighlight.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.22];
    [_bottomDock addSubview:_bottomDockTopHighlight];

    _prevButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _prevButton.showsTouchWhenHighlighted = YES;
    [_prevButton setImage:[SILIcons icon:SILIconPrevious size:24.0 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [_prevButton addTarget:self action:@selector(onPrev:) forControlEvents:UIControlEventTouchUpInside];
    [_bottomDock addSubview:_prevButton];

    _playPauseButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _playPauseButton.showsTouchWhenHighlighted = YES;
    [_playPauseButton setImage:[SILIcons icon:SILIconPlay size:28.0 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [_playPauseButton addTarget:self action:@selector(onPlayPause:) forControlEvents:UIControlEventTouchUpInside];
    [_bottomDock addSubview:_playPauseButton];

    _nextButton = [UIButton buttonWithType:UIButtonTypeCustom];
    _nextButton.showsTouchWhenHighlighted = YES;
    [_nextButton setImage:[SILIcons icon:SILIconNext size:24.0 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [_nextButton addTarget:self action:@selector(onNext:) forControlEvents:UIControlEventTouchUpInside];
    [_bottomDock addSubview:_nextButton];

    _volumeView = [[MPVolumeView alloc] init];
    _volumeView.showsRouteButton = YES;
    [_volumeView setVolumeThumbImage:[self classicChromeKnobImageWithDiameter:18.0] forState:UIControlStateNormal];
    [_volumeView setMinimumVolumeSliderImage:[self classicScrubberTrackFilled:YES] forState:UIControlStateNormal];
    [_volumeView setMaximumVolumeSliderImage:[self classicScrubberTrackFilled:NO] forState:UIControlStateNormal];
    [_bottomDock addSubview:_volumeView];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layoutViewsForSize:self.view.bounds.size];
}

- (void)willAnimateRotationToInterfaceOrientation:(UIInterfaceOrientation)toInterfaceOrientation duration:(NSTimeInterval)duration {
    [super willAnimateRotationToInterfaceOrientation:toInterfaceOrientation duration:duration];
    [self layoutViewsForSize:self.view.bounds.size];
}

- (void)layoutViewsForSize:(CGSize)size {
    self.stageGradient.frame = self.view.bounds;

    CGFloat w = size.width;
    CGFloat h = size.height;
    CGFloat topBarH = 52.0;
    CGFloat stripH = 68.0;
    CGFloat dockH = 104.0;

    // Top Bar
    self.topBar.frame = CGRectMake(0.0, 0.0, w, topBarH);
    self.topBarGradient.frame = self.topBar.bounds;
    self.topBarBottomBorder.frame = CGRectMake(0.0, topBarH - 1.0, w, 1.0);

    self.dismissButton.frame = CGRectMake(12.0, 11.0, 62.0, 30.0);

    BOOL wide = (w >= 540.0);
    if (wide) {
        self.alwaysOnButton.hidden = NO;
        self.queueButton.frame = CGRectMake(w - 76.0, 11.0, 64.0, 30.0);
        self.eqButton.frame = CGRectMake(CGRectGetMinX(self.queueButton.frame) - 48.0, 11.0, 42.0, 30.0);
        self.alwaysOnButton.frame = CGRectMake(CGRectGetMinX(self.eqButton.frame) - 82.0, 11.0, 76.0, 30.0);
    } else {
        self.alwaysOnButton.hidden = YES;
        self.queueButton.frame = CGRectMake(w - 68.0, 11.0, 58.0, 30.0);
        self.eqButton.frame = CGRectMake(CGRectGetMinX(self.queueButton.frame) - 42.0, 11.0, 38.0, 30.0);
    }

    CGFloat titleLeft = CGRectGetMaxX(self.dismissButton.frame) + 10.0;
    CGFloat titleRight = (wide ? CGRectGetMinX(self.alwaysOnButton.frame) : CGRectGetMinX(self.eqButton.frame)) - 10.0;
    CGFloat titleW = MAX(80.0, titleRight - titleLeft);
    self.artistLabel.frame = CGRectMake(titleLeft, 3.0, titleW, 14.0);
    self.titleLabel.frame = CGRectMake(titleLeft, 17.0, titleW, 18.0);
    self.albumLabel.frame = CGRectMake(titleLeft, 35.0, titleW, 14.0);

    // Scrubber Strip directly below Top Bar (authentic iOS 6 Music.app style)
    self.scrubberStrip.frame = CGRectMake(0.0, topBarH, w, stripH);
    self.scrubberStripBorder.frame = CGRectMake(0.0, stripH - 1.0, w, 1.0);

    CGFloat scrubMargin = wide ? 80.0 : 14.0;
    CGFloat timeW = 44.0;
    self.elapsedLabel.frame = CGRectMake(scrubMargin, 8.0, timeW, 18.0);
    self.remainingLabel.frame = CGRectMake(w - scrubMargin - timeW, 8.0, timeW, 18.0);
    self.scrubber.frame = CGRectMake(CGRectGetMaxX(self.elapsedLabel.frame) + 8.0,
                                     4.0,
                                     w - 2.0 * (scrubMargin + timeW + 8.0),
                                     26.0);

    // Row 2 of Scrubber Strip: Shuffle, 5 Stars, Repeat + Format
    CGFloat row2Y = 36.0;
    self.shuffleButton.frame = CGRectMake(scrubMargin, row2Y, 32.0, 26.0);
    self.repeatButton.frame = CGRectMake(w - scrubMargin - 32.0, row2Y, 32.0, 26.0);

    CGFloat starsTotalW = 5.0 * 26.0;
    CGFloat starsX = floor((w - starsTotalW) * 0.5);
    for (NSInteger i = 0; i < (NSInteger)self.starButtons.count; i++) {
        self.starButtons[i].frame = CGRectMake(starsX + i * 26.0, row2Y, 26.0, 26.0);
    }
    self.formatLabel.frame = CGRectMake(CGRectGetMaxX(self.shuffleButton.frame) + 8.0,
                                        row2Y + 5.0,
                                        MAX(0.0, starsX - CGRectGetMaxX(self.shuffleButton.frame) - 12.0),
                                        16.0);
    self.formatLabel.hidden = !wide;

    // Bottom Dock
    self.bottomDock.frame = CGRectMake(0.0, h - dockH, w, dockH);
    self.bottomDockGradient.frame = self.bottomDock.bounds;
    self.bottomDockTopBorder.frame = CGRectMake(0.0, 0.0, w, 1.0);
    self.bottomDockTopHighlight.frame = CGRectMake(0.0, 1.0, w, 1.0);

    CGFloat centerX = w * 0.5;
    self.playPauseButton.frame = CGRectMake(centerX - 28.0, 10.0, 56.0, 44.0);
    self.prevButton.frame = CGRectMake(centerX - 116.0, 10.0, 52.0, 44.0);
    self.nextButton.frame = CGRectMake(centerX + 64.0, 10.0, 52.0, 44.0);

    CGFloat volW = MIN(420.0, w - 48.0);
    self.volumeView.frame = CGRectMake(floor((w - volW) * 0.5), 62.0, volW, 28.0);

    // Centerpiece Square Artwork + Reflection
    CGFloat stageTop = topBarH + stripH;
    CGFloat stageH = (h - dockH) - stageTop;
    CGFloat artSize = floor(MIN(w - 48.0, stageH * 0.76));
    artSize = MAX(140.0, MIN(440.0, artSize));

    CGFloat artX = floor((w - artSize) * 0.5);
    CGFloat artY = floor(stageTop + MAX(12.0, (stageH - artSize * 1.18) * 0.5));
    self.artworkView.frame = CGRectMake(artX, artY, artSize, artSize);

    CGFloat refH = floor(artSize * 0.22);
    self.reflectionView.frame = CGRectMake(artX, artY + artSize + 1.0, artSize, refH);
}

#pragma mark - State & Actions

- (void)refreshState {
    SILLibraryService *svc = [SILLibraryService sharedService];
    SILTrack *t = [svc currentTrack];
    NSString *artKey = t
        ? [NSString stringWithFormat:@"%lld|%@|%@", t.trackId, t.artworkHash ?: @"", t.album ?: @""]
        : @"__idle__";

    if (![artKey isEqualToString:self.lastArtworkCacheKey]) {
        self.lastArtworkCacheKey = artKey;
        UIImage *art = t
            ? [svc artworkForHash:t.artworkHash title:t.album size:CGSizeMake(440, 440)]
            : [SILTheme placeholderArtworkForTitle:@"Idle" size:CGSizeMake(440, 440)];
        self.artworkView.image = art;
        self.reflectionView.image = [SILTheme reflectionImageForImage:art heightRatio:0.22];
    }

    if (t) {
        self.artistLabel.text = t.artist.length > 0 ? t.artist : @"Unknown Artist";
        self.titleLabel.text = t.title.length > 0 ? t.title : @"Untitled Track";
        self.albumLabel.text = t.album.length > 0 ? t.album : @"Unknown Album";
        self.formatLabel.text = [t audioFormatBadge];
        CGFloat ratio = (t.duration > 0) ? (CGFloat)(svc.currentTime / t.duration) : 0.0f;
        self.scrubber.value = MAX(0.0f, MIN(1.0f, ratio));
        self.elapsedLabel.text = [self formatSeconds:svc.currentTime];
        self.remainingLabel.text = [NSString stringWithFormat:@"-%@", [self formatSeconds:MAX(0.0, t.duration - svc.currentTime)]];
    } else {
        self.artistLabel.text = @"Silhouette";
        self.titleLabel.text = @"Not Playing";
        self.albumLabel.text = @"Select an album to begin";
        self.formatLabel.text = @"FLAC";
        self.scrubber.value = 0.0f;
        self.elapsedLabel.text = @"0:00";
        self.remainingLabel.text = @"-0:00";
    }

    UIImage *ppImg = [SILIcons icon:(svc.isPlaying ? SILIconPause : SILIconPlay) size:28.0 color:[UIColor whiteColor]];
    [self.playPauseButton setImage:ppImg forState:UIControlStateNormal];

    UIColor *aqua = [UIColor colorWithRed:0.36 green:0.64 blue:0.95 alpha:1.0];
    UIColor *dimGrey = [UIColor colorWithWhite:0.55 alpha:1.0];
    [self.shuffleButton setImage:[SILIcons icon:SILIconShuffle size:16.0 color:(svc.shuffleEnabled ? aqua : dimGrey)] forState:UIControlStateNormal];
    [self.repeatButton setImage:[SILIcons icon:SILIconRepeat size:16.0 color:((svc.repeatMode > 0) ? aqua : dimGrey)] forState:UIControlStateNormal];

    [self.alwaysOnButton setTitle:(svc.alwaysOnScreen ? @"Always On" : @"Auto-Lock") forState:UIControlStateNormal];
    [self.alwaysOnButton setTitleColor:(svc.alwaysOnScreen ? aqua : [UIColor whiteColor]) forState:UIControlStateNormal];

    NSInteger currentRating = t ? t.rating : 0;
    UIImage *filledStar = [SILIcons icon:SILIconStarFilled size:15.0 color:aqua];
    UIImage *emptyStar = [SILIcons icon:SILIconStarEmpty size:15.0 color:dimGrey];
    for (UIButton *sb in self.starButtons) {
        BOOL active = (sb.tag <= currentRating);
        [sb setImage:(active ? filledStar : emptyStar) forState:UIControlStateNormal];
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
    void (^cb)(void) = self.onOpenEqualizer;
    [self dismissViewControllerAnimated:YES completion:^{
        if (cb) cb();
    }];
}

- (void)onOpenQueueTap:(id)sender {
    void (^cb)(void) = self.onOpenQueue;
    [self dismissViewControllerAnimated:YES completion:^{
        if (cb) cb();
    }];
}

@end
