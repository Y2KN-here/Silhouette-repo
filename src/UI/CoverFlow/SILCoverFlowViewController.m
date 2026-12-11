#import "SILCoverFlowViewController.h"
#import "UI/Library/SILAlbumDetailViewController.h"
#import "App/SILTheme.h"
#import "App/SILIcons.h"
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
        _coverImageView.layer.borderWidth = 1.0;
        _coverImageView.layer.borderColor = [UIColor colorWithWhite:0.25 alpha:1.0].CGColor;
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
    self.view.backgroundColor = [UIColor blackColor];
    self.visibleCards = [NSMutableDictionary dictionary];

    self.stageView = [[UIView alloc] init];
    self.stageView.clipsToBounds = YES;

    self.stageGradient = [CAGradientLayer layer];
    self.stageGradient.colors = @[
        (id)[UIColor colorWithRed:0.08 green:0.09 blue:0.10 alpha:1.0].CGColor,
        (id)[UIColor blackColor].CGColor,
        (id)[UIColor colorWithRed:0.05 green:0.05 blue:0.06 alpha:1.0].CGColor
    ];
    self.stageGradient.locations = @[@0.0, @0.68, @1.0];
    [self.stageView.layer insertSublayer:self.stageGradient atIndex:0];
    [self.view addSubview:self.stageView];

    self.floorLineView = [[UIView alloc] init];
    self.floorLineView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.12];
    [self.stageView addSubview:self.floorLineView];

    self.albumTitleLabel = [[UILabel alloc] init];
    self.albumTitleLabel.backgroundColor = [UIColor clearColor];
    self.albumTitleLabel.font = [SILTheme boldFontOfSize:20.0];
    self.albumTitleLabel.textColor = [UIColor whiteColor];
    self.albumTitleLabel.textAlignment = NSTextAlignmentCenter;
    self.albumTitleLabel.shadowColor = [UIColor blackColor];
    self.albumTitleLabel.shadowOffset = CGSizeMake(0.0, -1.0);
    [self.view addSubview:self.albumTitleLabel];

    self.artistLabel = [[UILabel alloc] init];
    self.artistLabel.backgroundColor = [UIColor clearColor];
    self.artistLabel.font = [SILTheme regularFontOfSize:14.0];
    self.artistLabel.textColor = [UIColor colorWithWhite:0.72 alpha:1.0];
    self.artistLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:self.artistLabel];

    self.playCenterButton = [UIButton buttonWithType:UIButtonTypeCustom];
    [self.playCenterButton setBackgroundImage:[SILTheme classicDarkBarButtonBackground] forState:UIControlStateNormal];
    [self.playCenterButton setImage:[SILIcons icon:SILIconPlay size:13.0 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [self.playCenterButton setTitle:@"  Play Album" forState:UIControlStateNormal];
    self.playCenterButton.titleLabel.font = [SILTheme boldFontOfSize:13.5];
    [self.playCenterButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [self.playCenterButton addTarget:self action:@selector(onPlayCenter:) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.playCenterButton];

    self.emptyLabel = [[UILabel alloc] init];
    self.emptyLabel.backgroundColor = [UIColor clearColor];
    self.emptyLabel.text = @"Import FLAC albums (or load UI Preview Albums from Import Music) to browse in Cover Flow.";
    self.emptyLabel.font = [SILTheme boldFontOfSize:15.0];
    self.emptyLabel.textColor = [UIColor colorWithWhite:0.68 alpha:1.0];
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.numberOfLines = 0;
    [self.view addSubview:self.emptyLabel];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    [self.stageView addGestureRecognizer:pan];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
    [self.stageView addGestureRecognizer:tap];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadAlbums) name:SILLibraryDidChangeNotification object:nil];
    [self reloadAlbums];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = CGRectGetWidth(self.view.bounds);
    CGFloat h = CGRectGetHeight(self.view.bounds);

    self.playCenterButton.frame = CGRectMake(floor((w - 150.0) * 0.5), h - 54.0, 150.0, 34.0);
    self.artistLabel.frame = CGRectMake(24.0, CGRectGetMinY(self.playCenterButton.frame) - 28.0, w - 48.0, 18.0);
    self.albumTitleLabel.frame = CGRectMake(24.0, CGRectGetMinY(self.artistLabel.frame) - 26.0, w - 48.0, 24.0);

    self.stageView.frame = CGRectMake(0.0, 0.0, w, MAX(120.0, CGRectGetMinY(self.albumTitleLabel.frame) - 8.0));
    self.stageGradient.frame = self.stageView.bounds;

    self.emptyLabel.frame = CGRectMake(32.0, floor((h - 60.0) * 0.5), w - 64.0, 60.0);
    [self layoutFlowCards];
}

- (void)reloadAlbums {
    self.albums = [SILLibraryService sharedService].albums;
    for (UIView *v in self.visibleCards.allValues) {
        [v removeFromSuperview];
    }
    [self.visibleCards removeAllObjects];

    BOOL empty = (self.albums.count == 0);
    self.emptyLabel.hidden = !empty;
    self.albumTitleLabel.hidden = empty;
    self.artistLabel.hidden = empty;
    self.playCenterButton.hidden = empty;
    self.floorLineView.hidden = empty;

    self.currentOffset = 0.0;
    [self layoutFlowCards];
    [self updateMetadata];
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
        [self updateMetadata];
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
    [self updateMetadata];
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

- (void)updateMetadata {
    if (self.albums.count == 0) return;
    NSInteger idx = [self clampedCenterIndex];
    SILAlbum *alb = self.albums[idx];
    self.albumTitleLabel.text = alb.title;
    self.artistLabel.text = [NSString stringWithFormat:@"%@  •  %ld", alb.artist, (long)alb.year];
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
            card = [[SILCoverFlowCardView alloc] init];
            SILAlbum *alb = self.albums[i];
            UIImage *art = [[SILLibraryService sharedService] artworkForHash:alb.artworkHash title:alb.title size:CGSizeMake(280, 280)];
            card.coverImageView.image = art;
            card.reflectionImageView.image = [SILTheme reflectionImageForImage:art heightRatio:0.34];
            [self.stageView addSubview:card];
            self.visibleCards[@(i)] = card;
        }
        [card layoutWithCardSize:cardSize];

        CGFloat delta = (CGFloat)i - self.currentOffset;
        CGFloat absDelta = fabs(delta);

        CATransform3D t = CATransform3DIdentity;
        t.m34 = -1.0 / 680.0;

        CGFloat xShift = 0.0;
        CGFloat angle = 0.0;
        CGFloat zShift = 0.0;

        if (absDelta < 0.001) {
            zShift = 55.0;
        } else {
            CGFloat sign = (delta > 0) ? 1.0 : -1.0;
            CGFloat clamped = MIN(1.0, absDelta);
            xShift = sign * (cardSize * 0.44 * clamped + MAX(0.0, absDelta - 1.0) * (cardSize * 0.24));
            angle = -sign * (M_PI * 0.36) * clamped;
            zShift = -90.0 * clamped - MAX(0.0, absDelta - 1.0) * 26.0;
        }

        t = CATransform3DTranslate(t, xShift, 0.0, zShift);
        t = CATransform3DRotate(t, angle, 0.0, 1.0, 0.0);

        card.layer.transform = t;
        card.center = center;
        card.layer.zPosition = 200.0 - absDelta * 30.0;
        card.alpha = MAX(0.25, 1.0 - MAX(0.0, absDelta - 2.2) * 0.35);
    }
}

- (void)onPlayCenter:(id)sender {
    if (self.albums.count == 0) return;
    SILAlbum *alb = self.albums[[self clampedCenterIndex]];
    [[SILLibraryService sharedService] playAlbum:alb startingAtIndex:0];
}

@end
