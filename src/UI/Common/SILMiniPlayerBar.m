#import "SILMiniPlayerBar.h"
#import "App/SILTheme.h"
#import "App/SILIcons.h"
#import "App/SILAmbientColor.h"
#import "Library/SILModels.h"

@interface SILMiniPlayerBar ()
@property (strong, nonatomic) UIView *ambientWashView;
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
    _ambientWashView = [[UIView alloc] init];
    _ambientWashView.alpha = 0.14f;
    _ambientWashView.userInteractionEnabled = NO;
    [self insertSubview:_ambientWashView atIndex:0];

    _progressTrackView = [[UIView alloc] init];
    _progressTrackView.backgroundColor = [SILTheme hairlineBorderColor];
    [self addSubview:_progressTrackView];

    _progressFillView = [[UIView alloc] init];
    _progressFillView.backgroundColor = [SILTheme accentColor];
    [_progressTrackView addSubview:_progressFillView];

    _artworkView = [[UIImageView alloc] init];
    _artworkView.translatesAutoresizingMaskIntoConstraints = NO;
    _artworkView.contentMode = UIViewContentModeScaleAspectFill;
    _artworkView.clipsToBounds = YES;
    _artworkView.layer.cornerRadius = 5.0;
    _artworkView.layer.borderWidth = 1.0;
    _artworkView.layer.borderColor = [SILTheme darkSteelBorderColor].CGColor;
    _artworkView.image = [SILTheme placeholderArtworkForTitle:@"Idle" size:CGSizeMake(48, 48)];
    [self addSubview:_artworkView];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
    _titleLabel.textColor = [SILTheme primaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_titleLabel];
    _titleLabel.text = @"Not Playing";
    [self addSubview:_titleLabel];

    _subtitleLabel = [[UILabel alloc] init];
    _subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _subtitleLabel.font = [UIFont systemFontOfSize:12.5];
    _subtitleLabel.textColor = [SILTheme secondaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_subtitleLabel];
    _subtitleLabel.text = @"Import FLAC music via USB or Wi-Fi";
    [self addSubview:_subtitleLabel];

    _badgeLabel = [[UILabel alloc] init];
    _badgeLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _badgeLabel.font = [UIFont boldSystemFontOfSize:10.5];
    _badgeLabel.textColor = [SILTheme secondaryTextColor];
    _badgeLabel.backgroundColor = [SILTheme surfaceColor];
    _badgeLabel.textAlignment = NSTextAlignmentCenter;
    _badgeLabel.layer.cornerRadius = 5.0;
    _badgeLabel.layer.masksToBounds = YES;
    _badgeLabel.layer.borderWidth = 1.0;
    _badgeLabel.layer.borderColor = [SILTheme hairlineBorderColor].CGColor;
    _badgeLabel.text = @" FLAC ";
    [self addSubview:_badgeLabel];

    _prevButton = [self makeIconButton:SILIconPrevious iconSize:18.0 action:@selector(onPrev:)];
    _playPauseButton = [self makeIconButton:SILIconPlay iconSize:22.0 action:@selector(onPlayPause:)];
    [SILTheme applyGlossySilverButton:_playPauseButton cornerRadius:18.0];
    _nextButton = [self makeIconButton:SILIconNext iconSize:18.0 action:@selector(onNext:)];
    _eqButton = [self makePillButtonWithTitle:@"EQ" action:@selector(onEQ:)];
    _queueButton = [self makePillButtonWithTitle:@"Queue" action:@selector(onQueue:)];

    [self addSubview:_prevButton];
    [self addSubview:_playPauseButton];
    [self addSubview:_nextButton];
    [self addSubview:_eqButton];
    [self addSubview:_queueButton];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onExpand:)];
    tap.cancelsTouchesInView = NO;
    [self addGestureRecognizer:tap];

    [NSLayoutConstraint activateConstraints:@[
        [_artworkView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16.0],
        [_artworkView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor constant:1.0],
        [_artworkView.widthAnchor constraintEqualToConstant:46.0],
        [_artworkView.heightAnchor constraintEqualToConstant:46.0],

        [_titleLabel.leadingAnchor constraintEqualToAnchor:_artworkView.trailingAnchor constant:12.0],
        [_titleLabel.topAnchor constraintEqualToAnchor:_artworkView.topAnchor constant:3.0],
        [_titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_badgeLabel.leadingAnchor constant:-8.0],

        [_subtitleLabel.leadingAnchor constraintEqualToAnchor:_titleLabel.leadingAnchor],
        [_subtitleLabel.bottomAnchor constraintEqualToAnchor:_artworkView.bottomAnchor constant:-3.0],
        [_subtitleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:_badgeLabel.leadingAnchor constant:-8.0],

        [_badgeLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_badgeLabel.trailingAnchor constraintEqualToAnchor:_prevButton.leadingAnchor constant:-14.0],
        [_badgeLabel.widthAnchor constraintGreaterThanOrEqualToConstant:62.0],
        [_badgeLabel.heightAnchor constraintEqualToConstant:22.0],

        [_prevButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_prevButton.trailingAnchor constraintEqualToAnchor:_playPauseButton.leadingAnchor constant:-8.0],
        [_prevButton.widthAnchor constraintEqualToConstant:34.0],
        [_prevButton.heightAnchor constraintEqualToConstant:34.0],

        [_playPauseButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_playPauseButton.trailingAnchor constraintEqualToAnchor:_nextButton.leadingAnchor constant:-8.0],
        [_playPauseButton.widthAnchor constraintEqualToConstant:36.0],
        [_playPauseButton.heightAnchor constraintEqualToConstant:36.0],

        [_nextButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_nextButton.trailingAnchor constraintEqualToAnchor:_eqButton.leadingAnchor constant:-14.0],
        [_nextButton.widthAnchor constraintEqualToConstant:34.0],
        [_nextButton.heightAnchor constraintEqualToConstant:34.0],

        [_eqButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_eqButton.trailingAnchor constraintEqualToAnchor:_queueButton.leadingAnchor constant:-8.0],
        [_eqButton.widthAnchor constraintEqualToConstant:46.0],
        [_eqButton.heightAnchor constraintEqualToConstant:28.0],

        [_queueButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_queueButton.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16.0],
        [_queueButton.widthAnchor constraintEqualToConstant:64.0],
        [_queueButton.heightAnchor constraintEqualToConstant:28.0]
    ]];

    [_badgeLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_titleLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_subtitleLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
}

- (UIButton *)makeIconButton:(SILIconType)type iconSize:(CGFloat)sz action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setImage:[SILIcons icon:type size:sz color:[SILTheme primaryTextColor]] forState:UIControlStateNormal];
    btn.tintColor = [SILTheme primaryTextColor];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (UIButton *)makePillButtonWithTitle:(NSString *)title action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setTitle:title forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:12.0];
    btn.tintColor = [SILTheme accentColor];
    [SILTheme applyGlossySilverButton:btn cornerRadius:7.0];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = CGRectGetWidth(self.bounds);
    CGFloat h = CGRectGetHeight(self.bounds);
    self.ambientWashView.frame = CGRectMake(0.0, 2.0, w, h - 2.0);
    self.progressTrackView.frame = CGRectMake(0.0, 2.0, w, 2.0);
    self.progressFillView.frame = CGRectMake(0.0, 0.0, w * MAX(0.0f, MIN(1.0f, self.progressRatio)), 2.0);
}

- (void)configureWithTrack:(SILTrack *)track
                 isPlaying:(BOOL)isPlaying
                  progress:(CGFloat)progress
                   artwork:(UIImage *)artwork {
    self.progressRatio = progress;
    UIImage *resolvedArt = artwork ?: [SILTheme placeholderArtworkForTitle:(track.album ?: @"Idle") size:CGSizeMake(48, 48)];
    SILAmbientPalette *palette = track ? [SILAmbientColor paletteForImage:resolvedArt] : [SILAmbientColor defaultSilverPalette];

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

    UIImage *ppIcon = [SILIcons icon:(isPlaying ? SILIconPause : SILIconPlay) size:19.0 color:palette.primaryTint];
    [self.playPauseButton setImage:ppIcon forState:UIControlStateNormal];
    self.playPauseButton.tintColor = palette.primaryTint;

    [UIView animateWithDuration:0.45 animations:^{
        self.ambientWashView.backgroundColor = palette.softGlowColor;
        self.progressFillView.backgroundColor = palette.primaryTint;
        self.eqButton.tintColor = palette.primaryTint;
        self.queueButton.tintColor = palette.primaryTint;
    }];

    [self setNeedsLayout];
}

- (void)updateProgressRatio:(CGFloat)progress {
    self.progressRatio = progress;
    CGFloat w = CGRectGetWidth(self.bounds);
    self.progressFillView.frame = CGRectMake(0.0, 0.0, w * MAX(0.0f, MIN(1.0f, progress)), 2.0);
}

- (void)onExpand:(UITapGestureRecognizer *)gr {
    CGPoint loc = [gr locationInView:self];
    if (loc.x < CGRectGetMinX(self.badgeLabel.frame)) {
        [self.delegate miniPlayerDidTapExpand:self];
    }
}

- (void)onPrev:(id)sender { [self.delegate miniPlayerDidTapPrevious:self]; }
- (void)onPlayPause:(id)sender { [self.delegate miniPlayerDidTapPlayPause:self]; }
- (void)onNext:(id)sender { [self.delegate miniPlayerDidTapNext:self]; }
- (void)onEQ:(id)sender { [self.delegate miniPlayerDidTapEqualizer:self]; }
- (void)onQueue:(id)sender { [self.delegate miniPlayerDidTapQueue:self]; }

@end
