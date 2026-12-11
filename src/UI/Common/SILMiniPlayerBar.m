#import "SILMiniPlayerBar.h"
#import "App/SILTheme.h"
#import "App/SILIcons.h"
#import "Library/SILModels.h"

@interface SILMiniPlayerBar ()
@property (strong, nonatomic) UIView *progressTrackView;
@property (strong, nonatomic) UIView *progressFillView;
@property (assign, nonatomic) CGFloat progressRatio;

@property (strong, nonatomic) UIImageView *artworkView;
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *subtitleLabel;
@property (strong, nonatomic) UILabel *badgeLabel;

@property (strong, nonatomic) UIButton *prevButton;
@property (strong, nonatomic) UIButton *playPauseButton;
@property (strong, nonatomic) UIButton *nextButton;
@property (strong, nonatomic) UIButton *eqButton;
@property (strong, nonatomic) UIButton *queueButton;
@end

@implementation SILMiniPlayerBar

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.showsBottomBorder = NO;
        [self setupSubviews];
    }
    return self;
}

- (void)setupSubviews {
    _progressTrackView = [[UIView alloc] init];
    _progressTrackView.backgroundColor = [SILTheme hairlineBorderColor];
    [self addSubview:_progressTrackView];

    _progressFillView = [[UIView alloc] init];
    _progressFillView.backgroundColor = [SILTheme accentColor];
    [_progressTrackView addSubview:_progressFillView];

    _artworkView = [[UIImageView alloc] init];
    _artworkView.contentMode = UIViewContentModeScaleAspectFill;
    _artworkView.clipsToBounds = YES;
    _artworkView.layer.borderWidth = 1.0;
    _artworkView.layer.borderColor = [SILTheme darkSteelBorderColor].CGColor;
    _artworkView.image = [SILTheme placeholderArtworkForTitle:@"Idle" size:CGSizeMake(48, 48)];
    [self addSubview:_artworkView];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.backgroundColor = [UIColor clearColor];
    _titleLabel.font = [SILTheme boldFontOfSize:14.0];
    _titleLabel.textColor = [SILTheme primaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_titleLabel];
    _titleLabel.text = @"Not Playing";
    [self addSubview:_titleLabel];

    _subtitleLabel = [[UILabel alloc] init];
    _subtitleLabel.backgroundColor = [UIColor clearColor];
    _subtitleLabel.font = [SILTheme regularFontOfSize:12.0];
    _subtitleLabel.textColor = [SILTheme secondaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_subtitleLabel];
    _subtitleLabel.text = @"Import FLAC, ALAC, AAC, MP3 or WAV";
    [self addSubview:_subtitleLabel];

    _badgeLabel = [[UILabel alloc] init];
    _badgeLabel.font = [SILTheme boldFontOfSize:10.0];
    _badgeLabel.textColor = [SILTheme secondaryTextColor];
    _badgeLabel.backgroundColor = [SILTheme surfaceColor];
    _badgeLabel.textAlignment = NSTextAlignmentCenter;
    _badgeLabel.layer.cornerRadius = 3.0;
    _badgeLabel.layer.masksToBounds = YES;
    _badgeLabel.layer.borderWidth = 1.0;
    _badgeLabel.layer.borderColor = [SILTheme hairlineBorderColor].CGColor;
    _badgeLabel.text = @" FLAC ";
    [self addSubview:_badgeLabel];

    _prevButton = [self makeIconButton:SILIconPrevious iconSize:17.0 action:@selector(onPrev:)];
    _playPauseButton = [self makeIconButton:SILIconPlay iconSize:19.0 action:@selector(onPlayPause:)];
    _nextButton = [self makeIconButton:SILIconNext iconSize:17.0 action:@selector(onNext:)];
    _eqButton = [self makeBarButtonWithTitle:@"EQ" action:@selector(onEQ:)];
    _queueButton = [self makeBarButtonWithTitle:@"Queue" action:@selector(onQueue:)];

    [self addSubview:_prevButton];
    [self addSubview:_playPauseButton];
    [self addSubview:_nextButton];
    [self addSubview:_eqButton];
    [self addSubview:_queueButton];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onExpand:)];
    tap.cancelsTouchesInView = NO;
    [self addGestureRecognizer:tap];
}

- (UIButton *)makeIconButton:(SILIconType)type iconSize:(CGFloat)sz action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    [btn setImage:[SILIcons icon:type size:sz color:[SILTheme primaryTextColor]] forState:UIControlStateNormal];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (UIButton *)makeBarButtonWithTitle:(NSString *)title action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    [btn setTitle:title forState:UIControlStateNormal];
    btn.titleLabel.font = [SILTheme boldFontOfSize:12.0];
    [SILTheme applyGlossySilverButton:btn cornerRadius:5.0];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = CGRectGetWidth(self.bounds);
    CGFloat h = CGRectGetHeight(self.bounds);

    self.progressTrackView.frame = CGRectMake(0.0, 2.0, w, 2.0);
    self.progressFillView.frame = CGRectMake(0.0, 0.0, w * MAX(0.0f, MIN(1.0f, self.progressRatio)), 2.0);

    CGFloat artSize = 42.0;
    CGFloat midY = h * 0.5 + 1.0;
    self.artworkView.frame = CGRectMake(12.0, floor(midY - artSize * 0.5), artSize, artSize);

    BOOL compact = (w < 500.0);
    CGFloat rightEdge = w - 12.0;

    if (!compact) {
        self.queueButton.hidden = NO;
        self.eqButton.hidden = NO;
        self.badgeLabel.hidden = NO;

        self.queueButton.frame = CGRectMake(rightEdge - 58.0, floor(midY - 14.0), 58.0, 28.0);
        rightEdge = CGRectGetMinX(self.queueButton.frame) - 8.0;

        self.eqButton.frame = CGRectMake(rightEdge - 42.0, floor(midY - 14.0), 42.0, 28.0);
        rightEdge = CGRectGetMinX(self.eqButton.frame) - 12.0;
    } else {
        self.queueButton.hidden = YES;
        self.eqButton.hidden = YES;
        self.badgeLabel.hidden = YES;
    }

    self.nextButton.frame = CGRectMake(rightEdge - 32.0, floor(midY - 16.0), 32.0, 32.0);
    rightEdge = CGRectGetMinX(self.nextButton.frame) - 4.0;

    self.playPauseButton.frame = CGRectMake(rightEdge - 34.0, floor(midY - 16.0), 34.0, 32.0);
    rightEdge = CGRectGetMinX(self.playPauseButton.frame) - 4.0;

    self.prevButton.frame = CGRectMake(rightEdge - 32.0, floor(midY - 16.0), 32.0, 32.0);
    rightEdge = CGRectGetMinX(self.prevButton.frame) - 10.0;

    if (!compact) {
        self.badgeLabel.frame = CGRectMake(rightEdge - 56.0, floor(midY - 10.0), 56.0, 20.0);
        rightEdge = CGRectGetMinX(self.badgeLabel.frame) - 10.0;
    }

    CGFloat textX = CGRectGetMaxX(self.artworkView.frame) + 10.0;
    CGFloat textW = MAX(40.0, rightEdge - textX);
    self.titleLabel.frame = CGRectMake(textX, CGRectGetMinY(self.artworkView.frame) + 2.0, textW, 18.0);
    self.subtitleLabel.frame = CGRectMake(textX, CGRectGetMaxY(self.titleLabel.frame) + 2.0, textW, 16.0);
}

- (void)configureWithTrack:(SILTrack *)track
                 isPlaying:(BOOL)isPlaying
                  progress:(CGFloat)progress
                   artwork:(UIImage *)artwork {
    self.progressRatio = progress;
    UIImage *resolvedArt = artwork ?: [SILTheme placeholderArtworkForTitle:(track.album ?: @"Idle") size:CGSizeMake(48, 48)];

    if (track) {
        self.titleLabel.text = track.title.length > 0 ? track.title : @"Untitled Track";
        NSString *artist = track.artist.length > 0 ? track.artist : @"Unknown Artist";
        NSString *album = track.album.length > 0 ? track.album : @"Unknown Album";
        self.subtitleLabel.text = [NSString stringWithFormat:@"%@ - %@", artist, album];
        self.badgeLabel.text = [NSString stringWithFormat:@" %@ ", [track audioFormatBadge]];
    } else {
        self.titleLabel.text = @"Not Playing";
        self.subtitleLabel.text = @"Tap Import Music to add FLAC tracks";
        self.badgeLabel.text = @" FLAC ";
    }
    self.artworkView.image = resolvedArt;

    UIImage *ppIcon = [SILIcons icon:(isPlaying ? SILIconPause : SILIconPlay) size:19.0 color:[SILTheme primaryTextColor]];
    [self.playPauseButton setImage:ppIcon forState:UIControlStateNormal];

    [self setNeedsLayout];
}

- (void)updateProgressRatio:(CGFloat)progress {
    self.progressRatio = progress;
    CGFloat w = CGRectGetWidth(self.bounds);
    self.progressFillView.frame = CGRectMake(0.0, 0.0, w * MAX(0.0f, MIN(1.0f, progress)), 2.0);
}

- (void)onExpand:(UITapGestureRecognizer *)gr {
    CGPoint loc = [gr locationInView:self];
    if (loc.x < CGRectGetMinX(self.prevButton.frame) - 8.0) {
        [self.delegate miniPlayerDidTapExpand:self];
    }
}

- (void)onPrev:(id)sender { [self.delegate miniPlayerDidTapPrevious:self]; }
- (void)onPlayPause:(id)sender { [self.delegate miniPlayerDidTapPlayPause:self]; }
- (void)onNext:(id)sender { [self.delegate miniPlayerDidTapNext:self]; }
- (void)onEQ:(id)sender { [self.delegate miniPlayerDidTapEqualizer:self]; }
- (void)onQueue:(id)sender { [self.delegate miniPlayerDidTapQueue:self]; }

@end
