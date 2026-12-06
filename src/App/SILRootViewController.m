#import "SILRootViewController.h"
#import "App/SILTheme.h"
#import "App/SILIcons.h"
#import "App/SILAmbientColor.h"
#import "Library/SILLibraryService.h"
#import "UI/Common/SILMiniPlayerBar.h"
#import "UI/Common/SILSilverChromeView.h"
#import "UI/Library/SILAlbumsViewController.h"
#import "UI/Library/SILArtistsViewController.h"
#import "UI/Library/SILRecentViewController.h"
#import "UI/CoverFlow/SILCoverFlowViewController.h"
#import "UI/Playlists/SILPlaylistsViewController.h"
#import "UI/Queue/SILQueueViewController.h"
#import "UI/Equalizer/SILEqualizerViewController.h"
#import "UI/Import/SILImportViewController.h"
#import "UI/NowPlaying/SILNowPlayingViewController.h"

typedef NS_ENUM(NSInteger, SILSectionIndex) {
    SILSectionAlbums = 0,
    SILSectionArtists,
    SILSectionCoverFlow,
    SILSectionRecent,
    SILSectionPlaylists,
    SILSectionQueue,
    SILSectionEqualizer,
    SILSectionImport
};

@interface SILRootViewController () <UITableViewDataSource, UITableViewDelegate, SILMiniPlayerBarDelegate>
@property (strong, nonatomic) UIView *sidebarContainer;
@property (strong, nonatomic) CAGradientLayer *sidebarGradient;
@property (strong, nonatomic) UILabel *brandLabel;
@property (strong, nonatomic) UILabel *brandSubLabel;
@property (strong, nonatomic) UITableView *sidebarTable;
@property (strong, nonatomic) UIView *sidebarDivider;

@property (strong, nonatomic) UIView *detailContainer;
@property (strong, nonatomic) UINavigationController *detailNav;
@property (strong, nonatomic) SILMiniPlayerBar *miniPlayerBar;
@property (strong, nonatomic) SILSilverChromeView *portraitTabBar;
@property (strong, nonatomic) NSArray<UIButton *> *portraitTabButtons;

@property (strong, nonatomic) NSArray<NSDictionary *> *sidebarSections;
@property (assign, nonatomic) SILSectionIndex activeSection;
@property (strong, nonatomic) NSMutableDictionary<NSNumber *, UIViewController *> *cachedViewControllers;
@property (strong, nonatomic) UIColor *activeAmbientTint;

@property (strong, nonatomic) NSArray<NSLayoutConstraint *> *landscapeConstraints;
@property (strong, nonatomic) NSArray<NSLayoutConstraint *> *portraitConstraints;
@end

@implementation SILRootViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [SILTheme canvasBackgroundColor];
    self.cachedViewControllers = [NSMutableDictionary dictionary];
    self.activeAmbientTint = [SILTheme accentColor];

    self.sidebarSections = @[
        @{@"header": @"LIBRARY", @"items": @[
            @{@"title": @"Albums", @"icon": @(SILIconAlbums), @"section": @(SILSectionAlbums)},
            @{@"title": @"Artists", @"icon": @(SILIconArtists), @"section": @(SILSectionArtists)},
            @{@"title": @"Cover Flow", @"icon": @(SILIconCoverFlow), @"section": @(SILSectionCoverFlow)},
            @{@"title": @"Recently Played", @"icon": @(SILIconRecent), @"section": @(SILSectionRecent)}
        ]},
        @{@"header": @"COLLECTIONS", @"items": @[
            @{@"title": @"Playlists", @"icon": @(SILIconPlaylists), @"section": @(SILSectionPlaylists)},
            @{@"title": @"Up Next Queue", @"icon": @(SILIconQueue), @"section": @(SILSectionQueue)}
        ]},
        @{@"header": @"AUDIO & FILES", @"items": @[
            @{@"title": @"Equaliser", @"icon": @(SILIconEqualizer), @"section": @(SILSectionEqualizer)},
            @{@"title": @"Import Music", @"icon": @(SILIconImport), @"section": @(SILSectionImport)}
        ]}
    ];

    [self buildSidebar];
    [self buildDetailAndChrome];
    [self setupAdaptiveConstraints];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(refreshMiniPlayer)
                                                 name:SILPlaybackStateDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(refreshMiniPlayerProgress)
                                                 name:SILPlaybackTimeDidChangeNotification
                                               object:nil];

    [self selectSection:SILSectionAlbums];
    [self refreshMiniPlayer];
}

- (void)buildSidebar {
    _sidebarContainer = [[UIView alloc] init];
    _sidebarContainer.translatesAutoresizingMaskIntoConstraints = NO;
    _sidebarContainer.backgroundColor = [SILTheme steelTextureColor];
    [self.view addSubview:_sidebarContainer];

    _brandLabel = [[UILabel alloc] init];
    _brandLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _brandLabel.text = @"Silhouette";
    _brandLabel.font = [UIFont boldSystemFontOfSize:22.0];
    _brandLabel.textColor = [SILTheme primaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_brandLabel];
    [_sidebarContainer addSubview:_brandLabel];

    _brandSubLabel = [[UILabel alloc] init];
    _brandSubLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _brandSubLabel.text = @"LOSSLESS FLAC PLAYER";
    _brandSubLabel.font = [UIFont boldSystemFontOfSize:10.0];
    _brandSubLabel.textColor = [SILTheme secondaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_brandSubLabel];
    [_sidebarContainer addSubview:_brandSubLabel];

    _sidebarTable = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    _sidebarTable.translatesAutoresizingMaskIntoConstraints = NO;
    _sidebarTable.backgroundColor = [UIColor clearColor];
    _sidebarTable.separatorStyle = UITableViewCellSeparatorStyleNone;
    _sidebarTable.dataSource = self;
    _sidebarTable.delegate = self;
    _sidebarTable.rowHeight = 42.0;
    [_sidebarContainer addSubview:_sidebarTable];

    _sidebarDivider = [[UIView alloc] init];
    _sidebarDivider.translatesAutoresizingMaskIntoConstraints = NO;
    _sidebarDivider.backgroundColor = [SILTheme darkSteelBorderColor];
    [self.view addSubview:_sidebarDivider];

    [NSLayoutConstraint activateConstraints:@[
        [_brandLabel.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor constant:18.0],
        [_brandLabel.leadingAnchor constraintEqualToAnchor:_sidebarContainer.leadingAnchor constant:18.0],
        [_brandLabel.trailingAnchor constraintEqualToAnchor:_sidebarContainer.trailingAnchor constant:-12.0],

        [_brandSubLabel.topAnchor constraintEqualToAnchor:_brandLabel.bottomAnchor constant:2.0],
        [_brandSubLabel.leadingAnchor constraintEqualToAnchor:_brandLabel.leadingAnchor],

        [_sidebarTable.topAnchor constraintEqualToAnchor:_brandSubLabel.bottomAnchor constant:8.0],
        [_sidebarTable.leadingAnchor constraintEqualToAnchor:_sidebarContainer.leadingAnchor],
        [_sidebarTable.trailingAnchor constraintEqualToAnchor:_sidebarContainer.trailingAnchor],
        [_sidebarTable.bottomAnchor constraintEqualToAnchor:_sidebarContainer.bottomAnchor]
    ]];
}

- (void)buildDetailAndChrome {
    _detailContainer = [[UIView alloc] init];
    _detailContainer.translatesAutoresizingMaskIntoConstraints = NO;
    _detailContainer.backgroundColor = [SILTheme canvasBackgroundColor];
    [self.view addSubview:_detailContainer];

    _detailNav = [[UINavigationController alloc] init];
    [SILTheme styleNavigationBar:_detailNav.navigationBar];
    [self addChildViewController:_detailNav];
    _detailNav.view.translatesAutoresizingMaskIntoConstraints = NO;
    [_detailContainer addSubview:_detailNav.view];
    [_detailNav didMoveToParentViewController:self];

    [NSLayoutConstraint activateConstraints:@[
        [_detailNav.view.topAnchor constraintEqualToAnchor:_detailContainer.topAnchor],
        [_detailNav.view.leadingAnchor constraintEqualToAnchor:_detailContainer.leadingAnchor],
        [_detailNav.view.trailingAnchor constraintEqualToAnchor:_detailContainer.trailingAnchor],
        [_detailNav.view.bottomAnchor constraintEqualToAnchor:_detailContainer.bottomAnchor]
    ]];

    _miniPlayerBar = [[SILMiniPlayerBar alloc] init];
    _miniPlayerBar.translatesAutoresizingMaskIntoConstraints = NO;
    _miniPlayerBar.delegate = self;
    [self.view addSubview:_miniPlayerBar];

    _portraitTabBar = [[SILSilverChromeView alloc] init];
    _portraitTabBar.translatesAutoresizingMaskIntoConstraints = NO;
    _portraitTabBar.showsBottomBorder = NO;
    [self.view addSubview:_portraitTabBar];

    NSArray *tabs = @[
        @{@"title": @"Albums", @"section": @(SILSectionAlbums)},
        @{@"title": @"Artists", @"section": @(SILSectionArtists)},
        @{@"title": @"Cover Flow", @"section": @(SILSectionCoverFlow)},
        @{@"title": @"Playlists", @"section": @(SILSectionPlaylists)},
        @{@"title": @"More", @"section": @(-1)}
    ];
    NSMutableArray *btns = [NSMutableArray array];
    for (NSDictionary *t in tabs) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.translatesAutoresizingMaskIntoConstraints = NO;
        [btn setTitle:t[@"title"] forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont boldSystemFontOfSize:13.0];
        btn.tag = [t[@"section"] integerValue];
        [btn addTarget:self action:@selector(onPortraitTabTap:) forControlEvents:UIControlEventTouchUpInside];
        [_portraitTabBar addSubview:btn];
        [btns addObject:btn];
    }
    self.portraitTabButtons = btns;

    for (NSInteger i = 0; i < (NSInteger)btns.count; i++) {
        UIButton *b = btns[i];
        [b.topAnchor constraintEqualToAnchor:_portraitTabBar.topAnchor constant:2.0].active = YES;
        [b.bottomAnchor constraintEqualToAnchor:_portraitTabBar.bottomAnchor].active = YES;
        if (i == 0) {
            [b.leadingAnchor constraintEqualToAnchor:_portraitTabBar.leadingAnchor].active = YES;
        } else {
            UIButton *prev = btns[i - 1];
            [b.leadingAnchor constraintEqualToAnchor:prev.trailingAnchor].active = YES;
            [b.widthAnchor constraintEqualToAnchor:prev.widthAnchor].active = YES;
        }
        if (i == (NSInteger)btns.count - 1) {
            [b.trailingAnchor constraintEqualToAnchor:_portraitTabBar.trailingAnchor].active = YES;
        }
    }
}

- (void)setupAdaptiveConstraints {
    self.landscapeConstraints = @[
        [_sidebarContainer.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_sidebarContainer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_sidebarContainer.bottomAnchor constraintEqualToAnchor:_miniPlayerBar.topAnchor],
        [_sidebarContainer.widthAnchor constraintEqualToConstant:236.0],

        [_sidebarDivider.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_sidebarDivider.leadingAnchor constraintEqualToAnchor:_sidebarContainer.trailingAnchor],
        [_sidebarDivider.bottomAnchor constraintEqualToAnchor:_miniPlayerBar.topAnchor],
        [_sidebarDivider.widthAnchor constraintEqualToConstant:1.0],

        [_detailContainer.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_detailContainer.leadingAnchor constraintEqualToAnchor:_sidebarDivider.trailingAnchor],
        [_detailContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_detailContainer.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],

        [_miniPlayerBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_miniPlayerBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_miniPlayerBar.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor],
        [_miniPlayerBar.heightAnchor constraintEqualToConstant:68.0]
    ];

    self.portraitConstraints = @[
        [_detailContainer.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [_detailContainer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_detailContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_detailContainer.bottomAnchor constraintEqualToAnchor:_portraitTabBar.topAnchor],

        [_miniPlayerBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_miniPlayerBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_miniPlayerBar.bottomAnchor constraintEqualToAnchor:_portraitTabBar.topAnchor],
        [_miniPlayerBar.heightAnchor constraintEqualToConstant:68.0],

        [_portraitTabBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_portraitTabBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_portraitTabBar.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor],
        [_portraitTabBar.heightAnchor constraintEqualToConstant:48.0]
    ];

    [self updateAdaptiveLayoutForSize:self.view.bounds.size];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.sidebarGradient.frame = self.sidebarContainer.bounds;
    [self updateAdaptiveLayoutForSize:self.view.bounds.size];
}

- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
    [coordinator animateAlongsideTransition:^(id<UIViewControllerTransitionCoordinatorContext> ctx) {
        [self updateAdaptiveLayoutForSize:size];
        [self.view layoutIfNeeded];
    } completion:nil];
}

- (void)updateAdaptiveLayoutForSize:(CGSize)size {
    BOOL landscape = size.width > size.height;
    self.sidebarContainer.hidden = !landscape;
    self.sidebarDivider.hidden = !landscape;
    self.portraitTabBar.hidden = landscape;

    if (landscape) {
        [NSLayoutConstraint deactivateConstraints:self.portraitConstraints];
        [NSLayoutConstraint activateConstraints:self.landscapeConstraints];
    } else {
        [NSLayoutConstraint deactivateConstraints:self.landscapeConstraints];
        [NSLayoutConstraint activateConstraints:self.portraitConstraints];
    }
}

- (UIViewController *)viewControllerForSection:(SILSectionIndex)section {
    UIViewController *vc = self.cachedViewControllers[@(section)];
    if (vc) return vc;

    switch (section) {
        case SILSectionAlbums: {
            SILAlbumsViewController *albums = [[SILAlbumsViewController alloc] init];
            __weak typeof(self) weakSelf = self;
            albums.onOpenImportRequested = ^{
                [weakSelf selectSection:SILSectionImport];
            };
            vc = albums;
            break;
        }
        case SILSectionArtists:
            vc = [[SILArtistsViewController alloc] init];
            break;
        case SILSectionCoverFlow:
            vc = [[SILCoverFlowViewController alloc] init];
            break;
        case SILSectionRecent:
            vc = [[SILRecentViewController alloc] init];
            break;
        case SILSectionPlaylists:
            vc = [[SILPlaylistsViewController alloc] init];
            break;
        case SILSectionQueue:
            vc = [[SILQueueViewController alloc] init];
            break;
        case SILSectionEqualizer:
            vc = [[SILEqualizerViewController alloc] init];
            break;
        case SILSectionImport:
            vc = [[SILImportViewController alloc] init];
            break;
    }

    if (vc) {
        self.cachedViewControllers[@(section)] = vc;
    }
    return vc;
}

- (void)selectSection:(SILSectionIndex)section {
    self.activeSection = section;
    UIViewController *vc = [self viewControllerForSection:section];
    [self.detailNav setViewControllers:@[vc] animated:NO];
    [self.sidebarTable reloadData];
    [self refreshPortraitTabColors];
}

- (void)refreshPortraitTabColors {
    for (UIButton *b in self.portraitTabButtons) {
        BOOL active = (b.tag == self.activeSection) ||
                      (b.tag == -1 && (self.activeSection == SILSectionRecent ||
                                       self.activeSection == SILSectionQueue ||
                                       self.activeSection == SILSectionEqualizer ||
                                       self.activeSection == SILSectionImport));
        b.tintColor = active ? self.activeAmbientTint : [SILTheme secondaryTextColor];
    }
}

- (void)onPortraitTabTap:(UIButton *)sender {
    if (sender.tag >= 0) {
        [self selectSection:(SILSectionIndex)sender.tag];
        return;
    }

    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"More"
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [sheet addAction:[UIAlertAction actionWithTitle:@"Recently Played" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [weakSelf selectSection:SILSectionRecent];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Up Next Queue" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [weakSelf selectSection:SILSectionQueue];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Equaliser" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [weakSelf selectSection:SILSectionEqualizer];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Import Music" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [weakSelf selectSection:SILSectionImport];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];

    sheet.popoverPresentationController.sourceView = sender;
    sheet.popoverPresentationController.sourceRect = sender.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

#pragma mark - SILMiniPlayerBarDelegate

- (void)refreshMiniPlayer {
    SILLibraryService *svc = [SILLibraryService sharedService];
    SILTrack *t = [svc currentTrack];
    CGFloat progress = (t && t.duration > 0) ? (CGFloat)(svc.currentTime / t.duration) : 0.0f;
    UIImage *art = t ? [svc artworkForHash:t.artworkHash title:t.album size:CGSizeMake(48, 48)] : nil;
    [self.miniPlayerBar configureWithTrack:t isPlaying:svc.isPlaying progress:progress artwork:art];

    SILAmbientPalette *pal = art ? [SILAmbientColor paletteForImage:art] : [SILAmbientColor defaultSilverPalette];
    self.activeAmbientTint = pal.primaryTint;
    self.detailNav.navigationBar.tintColor = pal.primaryTint;
    [self.sidebarTable reloadData];
    [self refreshPortraitTabColors];
}

- (void)refreshMiniPlayerProgress {
    SILLibraryService *svc = [SILLibraryService sharedService];
    SILTrack *t = [svc currentTrack];
    CGFloat progress = (t && t.duration > 0) ? (CGFloat)(svc.currentTime / t.duration) : 0.0f;
    [self.miniPlayerBar updateProgressRatio:progress];
}

- (void)miniPlayerDidTapExpand:(id)sender {
    SILNowPlayingViewController *np = [[SILNowPlayingViewController alloc] init];
    np.modalPresentationStyle = UIModalPresentationFullScreen;
    __weak typeof(self) weakSelf = self;
    np.onOpenQueue = ^{
        [weakSelf selectSection:SILSectionQueue];
    };
    np.onOpenEqualizer = ^{
        [weakSelf selectSection:SILSectionEqualizer];
    };
    [self presentViewController:np animated:YES completion:nil];
}

- (void)miniPlayerDidTapPlayPause:(id)sender { [[SILLibraryService sharedService] togglePlayPause]; }
- (void)miniPlayerDidTapPrevious:(id)sender { [[SILLibraryService sharedService] previousTrack]; }
- (void)miniPlayerDidTapNext:(id)sender { [[SILLibraryService sharedService] nextTrack]; }
- (void)miniPlayerDidTapEqualizer:(id)sender { [self selectSection:SILSectionEqualizer]; }
- (void)miniPlayerDidTapQueue:(id)sender { [self selectSection:SILSectionQueue]; }

#pragma mark - Sidebar Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.sidebarSections.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSArray *items = self.sidebarSections[section][@"items"];
    return items.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.sidebarSections[section][@"header"];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"SidebarCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:cid];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }

    NSDictionary *item = self.sidebarSections[indexPath.section][@"items"][indexPath.row];
    SILSectionIndex sec = (SILSectionIndex)[item[@"section"] integerValue];
    SILIconType iconType = (SILIconType)[item[@"icon"] integerValue];
    BOOL active = (sec == self.activeSection);

    if (active) {
        cell.backgroundColor = self.activeAmbientTint;
        cell.textLabel.textColor = [UIColor whiteColor];
        cell.textLabel.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.35];
        cell.textLabel.shadowOffset = CGSizeMake(0.0, -1.0);
        cell.imageView.image = [SILIcons icon:iconType size:17.0 color:[UIColor whiteColor]];
        cell.imageView.tintColor = [UIColor whiteColor];
    } else {
        cell.backgroundColor = [UIColor clearColor];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.textLabel.shadowColor = [UIColor colorWithWhite:1.0 alpha:0.85];
        cell.textLabel.shadowOffset = CGSizeMake(0.0, 1.0);
        cell.imageView.image = [SILIcons icon:iconType size:17.0 color:[SILTheme secondaryTextColor]];
        cell.imageView.tintColor = [SILTheme secondaryTextColor];
    }

    cell.textLabel.text = item[@"title"];
    cell.textLabel.font = active ? [UIFont boldSystemFontOfSize:15.0] : [UIFont systemFontOfSize:15.0];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *item = self.sidebarSections[indexPath.section][@"items"][indexPath.row];
    [self selectSection:(SILSectionIndex)[item[@"section"] integerValue]];
}

@end
