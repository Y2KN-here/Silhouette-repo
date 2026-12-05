#import "SILMiniPlayerBar.h"
#import "App/SILTheme.h"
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
    _progressTrackView.backgroundColor = [SILTheme subtleSeparatorColor];
    [self addSubview:_progressTrackView];

    _progressFillView = [[UIView alloc] init];
    _progressFillView.backgroundColor = [SILTheme accentColor];
    [_progressTrackView addSubview:_progressFillView];

    _artworkView = [[UIImageView alloc] init];
    _artworkView.translatesAutoresizingMaskIntoConstraints = NO;
    _artworkView.contentMode = UIViewContentModeScaleAspectFill;
    _artworkView.clipsToBounds = YES;
    _artworkView.layer.cornerRadius = 6.0;
    _artworkView.layer.borderWidth = 1.0;
    _artworkView.layer.borderColor = [SILTheme hairlineBorderColor].CGColor;
    _artworkView.image = [SILTheme placeholderArtworkForTitle:@"♪" size:CGSizeMake(48, 48)];
    [self addSubview:_artworkView];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    _titleLabel.textColor = [SILTheme primaryTextColor];
    _titleLabel.text = @"Not Playing";
    [self addSubview:_titleLabel];

    _subtitleLabel = [[UILabel alloc] init];
    _subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _subtitleLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
    _subtitleLabel.textColor = [SILTheme secondaryTextColor];
    _subtitleLabel.text = @"Import FLAC music via USB or Wi-Fi";
    [self addSubview:_subtitleLabel];

    _badgeLabel = [[UILabel alloc] init];
    _badgeLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _badgeLabel.font = [UIFont systemFontOfSize:10.5 weight:UIFontWeightSemibold];
    _badgeLabel.textColor = [SILTheme secondaryTextColor];
    _badgeLabel.backgroundColor = [SILTheme elevatedSilverColor];
    _badgeLabel.textAlignment = NSTextAlignmentCenter;
    _badgeLabel.layer.cornerRadius = 4.0;
    _badgeLabel.layer.masksToBounds = YES;
    _badgeLabel.layer.borderWidth = 0.5;
    _badgeLabel.layer.borderColor = [SILTheme hairlineBorderColor].CGColor;
    _badgeLabel.text = @"FLAC";
    [self addSubview:_badgeLabel];

    _prevButton = [self makeControlButtonWithTitle:@"◀◀" fontSize:14.0 action:@selector(onPrev:)];
    _playPauseButton = [self makeControlButtonWithTitle:@"▶" fontSize:18.0 action:@selector(onPlayPause:)];
    _nextButton = [self makeControlButtonWithTitle:@"▶▶" fontSize:14.0 action:@selector(onNext:)];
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
        [_prevButton.trailingAnchor constraintEqualToAnchor:_playPauseButton.leadingAnchor constant:-6.0],
        [_prevButton.widthAnchor constraintEqualToConstant:36.0],
        [_prevButton.heightAnchor constraintEqualToConstant:36.0],

        [_playPauseButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_playPauseButton.trailingAnchor constraintEqualToAnchor:_nextButton.leadingAnchor constant:-6.0],
        [_playPauseButton.widthAnchor constraintEqualToConstant:40.0],
        [_playPauseButton.heightAnchor constraintEqualToConstant:40.0],

        [_nextButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_nextButton.trailingAnchor constraintEqualToAnchor:_eqButton.leadingAnchor constant:-14.0],
        [_nextButton.widthAnchor constraintEqualToConstant:36.0],
        [_nextButton.heightAnchor constraintEqualToConstant:36.0],

        [_eqButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_eqButton.trailingAnchor constraintEqualToAnchor:_queueButton.leadingAnchor constant:-8.0],
        [_eqButton.widthAnchor constraintEqualToConstant:44.0],
        [_eqButton.heightAnchor constraintEqualToConstant:28.0],

        [_queueButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [_queueButton.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16.0],
        [_queueButton.widthAnchor constraintEqualToConstant:62.0],
        [_queueButton.heightAnchor constraintEqualToConstant:28.0]
    ]];

    [_badgeLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [_titleLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_subtitleLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
}

- (UIButton *)makeControlButtonWithTitle:(NSString *)title fontSize:(CGFloat)size action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setTitle:title forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:size weight:UIFontWeightSemibold];
    btn.tintColor = [SILTheme primaryTextColor];
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (UIButton *)makePillButtonWithTitle:(NSString *)title action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setTitle:title forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    btn.tintColor = [SILTheme accentColor];
    btn.backgroundColor = [SILTheme surfaceColor];
    btn.layer.cornerRadius = 7.0;
    btn.layer.borderWidth = 1.0;
    btn.layer.borderColor = [SILTheme hairlineBorderColor].CGColor;
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = CGRectGetWidth(self.bounds);
    self.progressTrackView.frame = CGRectMake(0.0, 2.0, w, 2.0);
    self.progressFillView.frame = CGRectMake(0.0, 0.0, w * MAX(0.0f, MIN(1.0f, self.progressRatio)), 2.0);
}

- (void)configureWithTrack:(SILTrack *)track
                 isPlaying:(BOOL)isPlaying
                  progress:(CGFloat)progress
                   artwork:(UIImage *)artwork {
    self.progressRatio = progress;
    if (track) {
        self.titleLabel.text = track.title.length > 0 ? track.title : @"Untitled Track";
        NSString *artist = track.artist.length > 0 ? track.artist : @"Unknown Artist";
        NSString *album = track.album.length > 0 ? track.album : @"Unknown Album";
        self.subtitleLabel.text = [NSString stringWithFormat:@"%@ — %@", artist, album];
        self.badgeLabel.text = [NSString stringWithFormat:@" %@ ", [track audioFormatBadge]];
        self.artworkView.image = artwork ?: [SILTheme placeholderArtworkForTitle:album size:CGSizeMake(48, 48)];
    } else {
        self.titleLabel.text = @"Not Playing";
        self.subtitleLabel.text = @"Tap Import Music to add FLAC tracks";
        self.badgeLabel.text = @" FLAC ";
        self.artworkView.image = [SILTheme placeholderArtworkForTitle:@"♪" size:CGSizeMake(48, 48)];
    }
    [self.playPauseButton setTitle:(isPlaying ? @"❚❚" : @"▶") forState:UIControlStateNormal];
    [self setNeedsLayout];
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
