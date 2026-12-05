#import "SILCoverFlowViewController.h"
#import "UI/Library/SILAlbumDetailViewController.h"
#import "App/SILTheme.h"
#import "App/SILIcons.h"
#import "App/SILAmbientColor.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"
#import <QuartzCore/QuartzCore.h>

@interface SILCoverFlowCardView : UIView
@property (strong, nonatomic) UIImageView *coverImageView;
@property (strong, nonatomic) UIImageView *reflectionImageView;
@end

@implementation SILCoverFlowCardView
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _coverImageView = [[UIImageView alloc] init];
        _coverImageView.contentMode = UIViewContentModeScaleAspectFill;
        _coverImageView.clipsToBounds = YES;
        _coverImageView.layer.cornerRadius = 5.0;
        _coverImageView.layer.borderWidth = 1.0;
        _coverImageView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.55].CGColor;
        [self addSubview:_coverImageView];

        _reflectionImageView = [[UIImageView alloc] init];
        _reflectionImageView.contentMode = UIViewContentModeScaleToFill;
        _reflectionImageView.clipsToBounds = YES;
        [self addSubview:_reflectionImageView];
    }
    return self;
}

- (void)layoutWithCardSize:(CGFloat)cardSize {
    CGFloat refH = floor(cardSize * 0.34);
    self.bounds = CGRectMake(0, 0, cardSize, cardSize + refH + 2.0);
    self.coverImageView.frame = CGRectMake(0, 0, cardSize, cardSize);
    self.reflectionImageView.frame = CGRectMake(0, cardSize + 2.0, cardSize, refH);
}
@end

@interface SILCoverFlowViewController ()
@property (strong, nonatomic) UIView *stageView;
@property (strong, nonatomic) CAGradientLayer *stageGradient;
@property (strong, nonatomic) UIView *floorLineView;
@property (strong, nonatomic) UILabel *albumTitleLabel;
@property (strong, nonatomic) UILabel *artistLabel;
@property (strong, nonatomic) UIButton *playCenterButton;
@property (strong, nonatomic) UILabel *emptyLabel;

@property (strong, nonatomic) NSArray<SILAlbum *> *albums;
@property (strong, nonatomic) NSMutableDictionary<NSNumber *, SILCoverFlowCardView *> *visibleCards;
@property (assign, nonatomic) CGFloat currentOffset;
@property (assign, nonatomic) CGFloat targetOffset;
@property (assign, nonatomic) NSInteger lastAmbientIndex;
@property (strong, nonatomic) CADisplayLink *displayLink;
@end

@implementation SILCoverFlowViewController

- (void)dealloc {
    [_displayLink invalidate];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Cover Flow";
    self.view.backgroundColor = [SILTheme canvasBackgroundColor];
    self.visibleCards = [NSMutableDictionary dictionary];
    self.lastAmbientIndex = NSNotFound;

    self.stageView = [[UIView alloc] init];
    self.stageView.translatesAutoresizingMaskIntoConstraints = NO;
    self.stageView.clipsToBounds = YES;

    self.stageGradient = [CAGradientLayer layer];
    self.stageGradient.colors = @[
        (id)[UIColor colorWithRed:0.93 green:0.94 blue:0.96 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.78 green:0.80 blue:0.84 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.86 green:0.88 blue:0.91 alpha:1.0].CGColor
    ];
    self.stageGradient.locations = @[@0.0, @0.66, @1.0];
    [self.stageView.layer insertSublayer:self.stageGradient atIndex:0];
    [self.view addSubview:self.stageView];

    self.floorLineView = [[UIView alloc] init];
    self.floorLineView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.65];
    [self.stageView addSubview:self.floorLineView];

    self.albumTitleLabel = [[UILabel alloc] init];
    self.albumTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.albumTitleLabel.font = [UIFont boldSystemFontOfSize:22.0];
    self.albumTitleLabel.textColor = [SILTheme primaryTextColor];
    self.albumTitleLabel.textAlignment = NSTextAlignmentCenter;
    [SILTheme applyEmbossedLabelStyle:self.albumTitleLabel];
    [self.view addSubview:self.albumTitleLabel];

    self.artistLabel = [[UILabel alloc] init];
    self.artistLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.artistLabel.font = [UIFont systemFontOfSize:15.0];
    self.artistLabel.textColor = [SILTheme secondaryTextColor];
    self.artistLabel.textAlignment = NSTextAlignmentCenter;
    [SILTheme applyEmbossedLabelStyle:self.artistLabel];
    [self.view addSubview:self.artistLabel];

    self.playCenterButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.playCenterButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.playCenterButton setImage:[SILIcons icon:SILIconPlay size:15.0 color:[SILTheme accentColor]] forState:UIControlStateNormal];
    [self.playCenterButton setTitle:@"  Play Album" forState:UIControlStateNormal];
    self.playCenterButton.titleLabel.font = [UIFont boldSystemFontOfSize:14.5];
    self.playCenterButton.tintColor = [SILTheme accentColor];
    [SILTheme applyGlossySilverButton:self.playCenterButton cornerRadius:9.0];
    [self.playCenterButton addTarget:self action:@selector(onPlayCenter:) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.playCenterButton];

    self.emptyLabel = [[UILabel alloc] init];
    self.emptyLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.emptyLabel.text = @"Import FLAC albums (or load UI Preview Albums from Import Music) to browse in Cover Flow.";
    self.emptyLabel.font = [UIFont boldSystemFontOfSize:15.0];
    self.emptyLabel.textColor = [SILTheme secondaryTextColor];
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.numberOfLines = 0;
    [SILTheme applyEmbossedLabelStyle:self.emptyLabel];
    [self.view addSubview:self.emptyLabel];

    [NSLayoutConstraint activateConstraints:@[
        [self.stageView.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [self.stageView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.stageView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.stageView.bottomAnchor constraintEqualToAnchor:self.albumTitleLabel.topAnchor constant:-12.0],

        [self.albumTitleLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24.0],
        [self.albumTitleLabel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24.0],
        [self.albumTitleLabel.bottomAnchor constraintEqualToAnchor:self.artistLabel.topAnchor constant:-4.0],

        [self.artistLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:24.0],
        [self.artistLabel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-24.0],
        [self.artistLabel.bottomAnchor constraintEqualToAnchor:self.playCenterButton.topAnchor constant:-12.0],

        [self.playCenterButton.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.playCenterButton.widthAnchor constraintEqualToConstant:168.0],
        [self.playCenterButton.heightAnchor constraintEqualToConstant:38.0],
        [self.playCenterButton.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor constant:-84.0],

        [self.emptyLabel.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.emptyLabel.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-20.0],
        [self.emptyLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:32.0],
        [self.emptyLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-32.0]
    ]];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    [self.stageView addGestureRecognizer:pan];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
    [self.stageView addGestureRecognizer:tap];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadAlbums) name:SILLibraryDidChangeNotification object:nil];
    [self reloadAlbums];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.stageGradient.frame = self.stageView.bounds;
    [self layoutFlowCards];
}

- (void)reloadAlbums {
    self.albums = [SILLibraryService sharedService].albums;
    for (UIView *v in self.visibleCards.allValues) {
        [v removeFromSuperview];
    }
    [self.visibleCards removeAllObjects];
    self.lastAmbientIndex = NSNotFound;

    BOOL empty = (self.albums.count == 0);
    self.emptyLabel.hidden = !empty;
    self.albumTitleLabel.hidden = empty;
    self.artistLabel.hidden = empty;
    self.playCenterButton.hidden = empty;
    self.floorLineView.hidden = empty;

    self.currentOffset = 0.0;
    [self layoutFlowCards];
    [self updateMetadataAndAmbientColor];
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    if (self.albums.count == 0) return;

    if (pan.state == UIGestureRecognizerStateBegan) {
        [self stopMomentum];
    } else if (pan.state == UIGestureRecognizerStateChanged) {
        CGPoint delta = [pan translationInView:self.stageView];
        [pan setTranslation:CGPointZero inView:self.stageView];
        self.currentOffset -= delta.x / 180.0;
        self.currentOffset = MAX(-0.35, MIN((CGFloat)self.albums.count - 0.65, self.currentOffset));
        [self layoutFlowCards];
        [self updateMetadataAndAmbientColor];
    } else if (pan.state == UIGestureRecognizerStateEnded || pan.state == UIGestureRecognizerStateCancelled) {
        CGPoint vel = [pan velocityInView:self.stageView];
        CGFloat projected = self.currentOffset - (vel.x / 1400.0);
        NSInteger target = (NSInteger)llround(projected);
        target = MAX(0, MIN((NSInteger)self.albums.count - 1, target));
        [self animateToIndex:target];
    }
}

- (void)handleTap:(UITapGestureRecognizer *)tap {
    if (self.albums.count == 0) return;
    CGPoint pt = [tap locationInView:self.stageView];
    CGFloat centerX = CGRectGetMidX(self.stageView.bounds);
    NSInteger centerIndex = [self clampedCenterIndex];
    if (fabs(pt.x - centerX) < 130.0) {
        SILAlbum *alb = self.albums[centerIndex];
        SILAlbumDetailViewController *detail = [[SILAlbumDetailViewController alloc] initWithAlbum:alb];
        [self.navigationController pushViewController:detail animated:YES];
    } else {
        NSInteger step = (pt.x > centerX) ? 1 : -1;
        NSInteger target = MAX(0, MIN((NSInteger)self.albums.count - 1, centerIndex + step));
        [self animateToIndex:target];
    }
}

- (void)animateToIndex:(NSInteger)target {
    [self stopMomentum];
    self.targetOffset = (CGFloat)target;
    self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(stepSnap:)];
    [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

- (void)stepSnap:(CADisplayLink *)link {
    CGFloat diff = self.targetOffset - self.currentOffset;
    if (fabs(diff) < 0.004) {
        self.currentOffset = self.targetOffset;
        [self stopMomentum];
    } else {
        self.currentOffset += diff * 0.22;
    }
    [self layoutFlowCards];
    [self updateMetadataAndAmbientColor];
}

- (void)stopMomentum {
    [self.displayLink invalidate];
    self.displayLink = nil;
}

- (NSInteger)clampedCenterIndex {
    if (self.albums.count == 0) return 0;
    NSInteger idx = (NSInteger)llround(self.currentOffset);
    return MAX(0, MIN((NSInteger)self.albums.count - 1, idx));
}

- (void)updateMetadataAndAmbientColor {
    if (self.albums.count == 0) return;
    NSInteger idx = [self clampedCenterIndex];
    SILAlbum *alb = self.albums[idx];
    self.albumTitleLabel.text = alb.title;
    self.artistLabel.text = [NSString stringWithFormat:@"%@  •  %ld", alb.artist, (long)alb.year];

    if (idx != self.lastAmbientIndex) {
        self.lastAmbientIndex = idx;
        UIImage *art = [[SILLibraryService sharedService] artworkForHash:alb.artworkHash title:alb.title size:CGSizeMake(64, 64)];
        SILAmbientPalette *palette = [SILAmbientColor paletteForImage:art];

        CABasicAnimation *colorAnim = [CABasicAnimation animationWithKeyPath:@"colors"];
        colorAnim.duration = 0.45;
        NSArray *newColors = @[
            (id)[SILTheme surfaceColor].CGColor,
            (id)palette.softGlowColor.CGColor,
            (id)palette.deepAmbientColor.CGColor
        ];
        colorAnim.fromValue = self.stageGradient.colors;
        colorAnim.toValue = newColors;
        self.stageGradient.colors = newColors;
        [self.stageGradient addAnimation:colorAnim forKey:@"ambientColors"];

        self.playCenterButton.tintColor = palette.primaryTint;
    }
}

- (void)layoutFlowCards {
    if (self.albums.count == 0) return;
    CGRect bounds = self.stageView.bounds;
    if (CGRectIsEmpty(bounds)) return;

    CGFloat cardSize = MIN(270.0, MIN(CGRectGetWidth(bounds) * 0.40, CGRectGetHeight(bounds) * 0.58));
    CGFloat refH = floor(cardSize * 0.34);
    CGPoint center = CGPointMake(CGRectGetMidX(bounds), CGRectGetMidY(bounds) + refH * 0.25);
    self.floorLineView.frame = CGRectMake(0.0, center.y + (cardSize - refH) * 0.5, CGRectGetWidth(bounds), 1.0);

    NSInteger centerIdx = [self clampedCenterIndex];
    NSInteger minIdx = MAX(0, centerIdx - 4);
    NSInteger maxIdx = MIN((NSInteger)self.albums.count - 1, centerIdx + 4);

    for (NSNumber *key in [self.visibleCards allKeys]) {
        NSInteger k = key.integerValue;
        if (k < minIdx || k > maxIdx) {
            [self.visibleCards[key] removeFromSuperview];
            [self.visibleCards removeObjectForKey:key];
        }
    }

    for (NSInteger i = minIdx; i <= maxIdx; i++) {
        SILCoverFlowCardView *card = self.visibleCards[@(i)];
        if (!card) {
            SILAlbum *alb = self.albums[i];
            card = [[SILCoverFlowCardView alloc] initWithFrame:CGRectZero];
            UIImage *art = [[SILLibraryService sharedService] artworkForHash:alb.artworkHash
                                                                       title:alb.title
                                                                        size:CGSizeMake(280, 280)];
            card.coverImageView.image = art;
            card.reflectionImageView.image = [SILTheme reflectionImageForImage:art heightRatio:0.34];
            [self.stageView addSubview:card];
            self.visibleCards[@(i)] = card;
        }

        [card layoutWithCardSize:cardSize];
        card.center = center;

        CGFloat delta = (CGFloat)i - self.currentOffset;
        CGFloat absDelta = fabs(delta);
        CGFloat clamped = MIN(1.0, absDelta);

        CATransform3D t = CATransform3DIdentity;
        t.m34 = -1.0 / 900.0;

        CGFloat tx = delta * (cardSize * 0.42) + (delta > 0 ? 1 : (delta < 0 ? -1 : 0)) * (clamped * cardSize * 0.34);
        CGFloat tz = -clamped * 155.0;
        CGFloat angle = (delta > 0 ? -1.0 : (delta < 0 ? 1.0 : 0.0)) * clamped * (56.0 * M_PI / 180.0);

        t = CATransform3DTranslate(t, tx, 0.0, tz);
        t = CATransform3DRotate(t, angle, 0.0, 1.0, 0.0);
        card.layer.transform = t;
        card.layer.zPosition = 100.0 - absDelta * 10.0;
        card.alpha = MAX(0.45, 1.0 - absDelta * 0.16);
    }
}

- (void)onPlayCenter:(id)sender {
    if (self.albums.count == 0) return;
    SILAlbum *alb = self.albums[[self clampedCenterIndex]];
    [[SILLibraryService sharedService] playAlbum:alb startingAtIndex:0];
}

@end
