#import "SILRecentViewController.h"
#import "SILAlbumDetailViewController.h"
#import "App/SILTheme.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"

@interface SILRecentViewController () <UITableViewDataSource, UITableViewDelegate>
@property (strong, nonatomic) UITableView *tableView;
@property (strong, nonatomic) UILabel *emptyLabel;
@property (strong, nonatomic) NSArray<SILAlbum *> *recentAlbums;
@property (strong, nonatomic) NSArray<SILTrack *> *recentTracks;
@end

@implementation SILRecentViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Recently Played";
    self.view.backgroundColor = [SILTheme steelTextureColor];

    _tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    _tableView.translatesAutoresizingMaskIntoConstraints = NO;
    _tableView.backgroundColor = [SILTheme steelTextureColor];
    _tableView.separatorColor = [SILTheme subtleSeparatorColor];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 62.0;
    _tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 84.0)];
    [self.view addSubview:_tableView];

    _emptyLabel = [[UILabel alloc] init];
    _emptyLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _emptyLabel.text = @"Tracks and albums you play will appear here with persistent play counts.";
    _emptyLabel.font = [UIFont boldSystemFontOfSize:15.0];
    _emptyLabel.textColor = [SILTheme secondaryTextColor];
    _emptyLabel.textAlignment = NSTextAlignmentCenter;
    _emptyLabel.numberOfLines = 0;
    [SILTheme applyEmbossedLabelStyle:_emptyLabel];
    [self.view addSubview:_emptyLabel];

    [NSLayoutConstraint activateConstraints:@[
        [_tableView.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [_tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_tableView.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor],

        [_emptyLabel.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_emptyLabel.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-20.0],
        [_emptyLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:32.0],
        [_emptyLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-32.0]
    ]];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadData) name:SILLibraryDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadData) name:SILPlaybackStateDidChangeNotification object:nil];
    [self reloadData];
}

- (void)reloadData {
    SILLibraryService *svc = [SILLibraryService sharedService];
    self.recentAlbums = [svc recentlyPlayedAlbums];
    self.recentTracks = [svc recentlyPlayedTracks];
    BOOL empty = (self.recentAlbums.count == 0 && self.recentTracks.count == 0);
    self.emptyLabel.hidden = !empty;
    self.tableView.hidden = empty;
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return self.recentAlbums.count > 0 ? @"Recently Played Albums" : nil;
    return self.recentTracks.count > 0 ? @"Recently Played Tracks" : nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (section == 0) ? self.recentAlbums.count : self.recentTracks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"RecentCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
        cell.backgroundColor = [SILTheme surfaceColor];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15.5];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.5];
        cell.detailTextLabel.textColor = [SILTheme secondaryTextColor];
        cell.imageView.layer.cornerRadius = 6.0;
        cell.imageView.clipsToBounds = YES;
    }

    if (indexPath.section == 0) {
        SILAlbum *a = self.recentAlbums[indexPath.row];
        cell.textLabel.text = a.title;
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@  •  %ld tracks", a.artist, (long)a.trackCount];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.imageView.image = [[SILLibraryService sharedService] artworkForHash:a.artworkHash title:a.title size:CGSizeMake(46, 46)];
    } else {
        SILTrack *t = self.recentTracks[indexPath.row];
        cell.textLabel.text = t.title;
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ - %@  •  Plays: %ld", t.artist, t.album, (long)t.playCount];
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.imageView.image = [[SILLibraryService sharedService] artworkForHash:t.artworkHash title:t.album size:CGSizeMake(46, 46)];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        SILAlbum *a = self.recentAlbums[indexPath.row];
        SILAlbumDetailViewController *detail = [[SILAlbumDetailViewController alloc] initWithAlbum:a];
        [self.navigationController pushViewController:detail animated:YES];
        return;
    }

    SILTrack *t = self.recentTracks[indexPath.row];
    for (SILAlbum *a in [SILLibraryService sharedService].albums) {
        if ([a.title isEqualToString:t.album]) {
            NSArray *albumTracks = [[SILLibraryService sharedService] tracksForAlbum:a];
            NSUInteger idx = [albumTracks indexOfObjectPassingTest:^BOOL(SILTrack *obj, NSUInteger i, BOOL *stop) {
                return [obj.filePath isEqualToString:t.filePath] || [obj.title isEqualToString:t.title];
            }];
            [[SILLibraryService sharedService] playAlbum:a startingAtIndex:(idx == NSNotFound ? 0 : idx)];
            break;
        }
    }
}

@end
