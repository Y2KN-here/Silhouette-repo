#import "SILRootViewController.h"
#import "App/SILTheme.h"
#import "App/SILCompat.h"
#import "App/SILIcons.h"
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
@property (strong, nonatomic) UIView *sidebarHeaderView;
@property (strong, nonatomic) CAGradientLayer *sidebarHeaderGradient;
@property (strong, nonatomic) UILabel *brandLabel;
@property (strong, nonatomic) UILabel *brandSubLabel;
@property (strong, nonatomic) UIView *sidebarHeaderBorder;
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
@end

@implementation SILRootViewController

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
    self.view.backgroundColor = [SILTheme canvasBackgroundColor];
    self.cachedViewControllers = [NSMutableDictionary dictionary];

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
    _sidebarContainer.backgroundColor = [UIColor colorWithRed:0.847 green:0.871 blue:0.902 alpha:1.0];
    [self.view addSubview:_sidebarContainer];

    _sidebarHeaderView = [[UIView alloc] init];
    _sidebarHeaderGradient = [SILTheme silverHeaderGradientWithBounds:CGRectZero];
    [_sidebarHeaderView.layer insertSublayer:_sidebarHeaderGradient atIndex:0];
    [_sidebarContainer addSubview:_sidebarHeaderView];

    _brandLabel = [[UILabel alloc] init];
    _brandLabel.backgroundColor = [UIColor clearColor];
    _brandLabel.text = @"Silhouette";
    _brandLabel.font = [SILTheme boldFontOfSize:18.0];
    _brandLabel.textColor = [SILTheme primaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_brandLabel];
    [_sidebarHeaderView addSubview:_brandLabel];

    _brandSubLabel = [[UILabel alloc] init];
    _brandSubLabel.backgroundColor = [UIColor clearColor];
    _brandSubLabel.text = @"LOSSLESS PLAYER";
    _brandSubLabel.font = [SILTheme boldFontOfSize:9.5];
    _brandSubLabel.textColor = [SILTheme secondaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_brandSubLabel];
    [_sidebarHeaderView addSubview:_brandSubLabel];

    _sidebarHeaderBorder = [[UIView alloc] init];
    _sidebarHeaderBorder.backgroundColor = [SILTheme darkSteelBorderColor];
    [_sidebarHeaderView addSubview:_sidebarHeaderBorder];

    _sidebarTable = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    _sidebarTable.backgroundColor = [UIColor clearColor];
    _sidebarTable.backgroundView = nil;
    _sidebarTable.separatorStyle = UITableViewCellSeparatorStyleNone;
    _sidebarTable.dataSource = self;
    _sidebarTable.delegate = self;
    _sidebarTable.rowHeight = 40.0;
    [_sidebarContainer addSubview:_sidebarTable];

    _sidebarDivider = [[UIView alloc] init];
    _sidebarDivider.backgroundColor = [SILTheme darkSteelBorderColor];
    [self.view addSubview:_sidebarDivider];
}

- (void)buildDetailAndChrome {
    _detailContainer = [[UIView alloc] init];
    _detailContainer.backgroundColor = [SILTheme canvasBackgroundColor];
    [self.view addSubview:_detailContainer];

    _detailNav = [[UINavigationController alloc] init];
    [SILTheme styleNavigationBar:_detailNav.navigationBar];
    [self addChildViewController:_detailNav];
    [_detailContainer addSubview:_detailNav.view];
    [_detailNav didMoveToParentViewController:self];

    _miniPlayerBar = [[SILMiniPlayerBar alloc] init];
    _miniPlayerBar.delegate = self;
    [self.view addSubview:_miniPlayerBar];

    _portraitTabBar = [[SILSilverChromeView alloc] init];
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
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
        [btn setTitle:t[@"title"] forState:UIControlStateNormal];
        btn.titleLabel.font = [SILTheme boldFontOfSize:13.0];
        btn.tag = [t[@"section"] integerValue];
        [btn addTarget:self action:@selector(onPortraitTabTap:) forControlEvents:UIControlEventTouchUpInside];
        [_portraitTabBar addSubview:btn];
        [btns addObject:btn];
    }
    self.portraitTabButtons = btns;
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
    BOOL landscape = (size.width > size.height) && (UI_USER_INTERFACE_IDIOM() == UIUserInterfaceIdiomPad);
    CGFloat miniH = 60.0;
    CGFloat tabH = 44.0;
    CGFloat sidebarW = 228.0;

    self.sidebarContainer.hidden = !landscape;
    self.sidebarDivider.hidden = !landscape;
    self.portraitTabBar.hidden = landscape;

    if (landscape) {
        CGFloat topH = size.height - miniH;
        self.sidebarContainer.frame = CGRectMake(0.0, 0.0, sidebarW, topH);
        self.sidebarHeaderView.frame = CGRectMake(0.0, 0.0, sidebarW, 44.0);
        self.sidebarHeaderGradient.frame = self.sidebarHeaderView.bounds;
        self.brandLabel.frame = CGRectMake(14.0, 4.0, sidebarW - 28.0, 22.0);
        self.brandSubLabel.frame = CGRectMake(14.0, 25.0, sidebarW - 28.0, 13.0);
        self.sidebarHeaderBorder.frame = CGRectMake(0.0, 43.0, sidebarW, 1.0);
        self.sidebarTable.frame = CGRectMake(0.0, 44.0, sidebarW, topH - 44.0);

        self.sidebarDivider.frame = CGRectMake(sidebarW, 0.0, 1.0, topH);
        self.detailContainer.frame = CGRectMake(sidebarW + 1.0, 0.0, size.width - sidebarW - 1.0, topH);
        self.detailNav.view.frame = self.detailContainer.bounds;

        self.miniPlayerBar.frame = CGRectMake(0.0, topH, size.width, miniH);
    } else {
        CGFloat detailH = size.height - miniH - tabH;
        self.detailContainer.frame = CGRectMake(0.0, 0.0, size.width, detailH);
        self.detailNav.view.frame = self.detailContainer.bounds;

        self.miniPlayerBar.frame = CGRectMake(0.0, detailH, size.width, miniH);
        self.portraitTabBar.frame = CGRectMake(0.0, detailH + miniH, size.width, tabH);

        NSInteger count = self.portraitTabButtons.count;
        if (count > 0) {
            CGFloat btnW = floor(size.width / (CGFloat)count);
            for (NSInteger i = 0; i < count; i++) {
                UIButton *b = self.portraitTabButtons[i];
                CGFloat x = i * btnW;
                CGFloat w = (i == count - 1) ? (size.width - x) : btnW;
                b.frame = CGRectMake(x, 2.0, w, tabH - 2.0);
            }
        }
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
        if (active) {
            [b setTitleColor:[SILTheme accentColor] forState:UIControlStateNormal];
            [b setTitleShadowColor:[UIColor colorWithWhite:1.0 alpha:0.9] forState:UIControlStateNormal];
            b.titleLabel.shadowOffset = CGSizeMake(0.0, 1.0);
        } else {
            [b setTitleColor:[SILTheme secondaryTextColor] forState:UIControlStateNormal];
            [b setTitleShadowColor:[UIColor colorWithWhite:1.0 alpha:0.75] forState:UIControlStateNormal];
            b.titleLabel.shadowOffset = CGSizeMake(0.0, 1.0);
        }
    }
}

- (void)onPortraitTabTap:(UIButton *)sender {
    if (sender.tag >= 0) {
        [self selectSection:(SILSectionIndex)sender.tag];
        return;
    }

    __weak typeof(self) weakSelf = self;
    [SILCompatAlert showActionSheetWithTitle:@"More"
                                    fromView:sender
                                buttonTitles:@[@"Recently Played", @"Up Next Queue", @"Equaliser", @"Import Music"]
                                  completion:^(NSInteger index) {
        switch (index) {
            case 0: [weakSelf selectSection:SILSectionRecent]; break;
            case 1: [weakSelf selectSection:SILSectionQueue]; break;
            case 2: [weakSelf selectSection:SILSectionEqualizer]; break;
            case 3: [weakSelf selectSection:SILSectionImport]; break;
            default: break;
        }
    }];
}

#pragma mark - SILMiniPlayerBarDelegate

- (void)refreshMiniPlayer {
    SILLibraryService *svc = [SILLibraryService sharedService];
    SILTrack *t = [svc currentTrack];
    CGFloat progress = (t && t.duration > 0) ? (CGFloat)(svc.currentTime / t.duration) : 0.0f;
    UIImage *art = t ? [svc artworkForHash:t.artworkHash title:t.album size:CGSizeMake(48, 48)] : nil;
    [self.miniPlayerBar configureWithTrack:t isPlaying:svc.isPlaying progress:progress artwork:art];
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
        UIView *selBg = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 228, 40)];
        CAGradientLayer *grad = [SILTheme classicAquaSelectionGradientWithBounds:selBg.bounds];
        [selBg.layer insertSublayer:grad atIndex:0];
        UIView *topLine = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 228, 1)];
        topLine.backgroundColor = [UIColor colorWithRed:0.48 green:0.72 blue:0.96 alpha:1.0];
        topLine.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [selBg addSubview:topLine];
        UIView *botLine = [[UIView alloc] initWithFrame:CGRectMake(0, 39, 228, 1)];
        botLine.backgroundColor = [UIColor colorWithRed:0.11 green:0.34 blue:0.64 alpha:1.0];
        botLine.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        [selBg addSubview:botLine];
        cell.backgroundView = selBg;
        cell.backgroundColor = [SILTheme accentColor];
        cell.textLabel.backgroundColor = [UIColor clearColor];
        cell.textLabel.textColor = [UIColor whiteColor];
        cell.textLabel.shadowColor = [UIColor colorWithWhite:0.0 alpha:0.45];
        cell.textLabel.shadowOffset = CGSizeMake(0.0, -1.0);
        cell.imageView.image = [SILIcons icon:iconType size:17.0 color:[UIColor whiteColor]];
    } else {
        cell.backgroundView = nil;
        cell.backgroundColor = [UIColor clearColor];
        cell.textLabel.backgroundColor = [UIColor clearColor];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.textLabel.shadowColor = [UIColor colorWithWhite:1.0 alpha:0.85];
        cell.textLabel.shadowOffset = CGSizeMake(0.0, 1.0);
        cell.imageView.image = [SILIcons icon:iconType size:17.0 color:[SILTheme secondaryTextColor]];
    }

    cell.textLabel.text = item[@"title"];
    cell.textLabel.font = active ? [SILTheme boldFontOfSize:14.5] : [SILTheme mediumFontOfSize:14.5];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *item = self.sidebarSections[indexPath.section][@"items"][indexPath.row];
    [self selectSection:(SILSectionIndex)[item[@"section"] integerValue]];
}

@end
