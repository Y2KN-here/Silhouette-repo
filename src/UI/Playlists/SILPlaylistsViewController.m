#import "SILPlaylistsViewController.h"
#import "SILPlaylistDetailViewController.h"
#import "App/SILTheme.h"
#import "App/SILCompat.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"

@interface SILPlaylistsViewController () <UITableViewDataSource, UITableViewDelegate>
@property (strong, nonatomic) UITableView *tableView;
@property (strong, nonatomic) NSArray<SILPlaylist *> *playlists;
@end

@implementation SILPlaylistsViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Playlists";
    self.view.backgroundColor = [SILTheme steelTextureColor];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                                           target:self
                                                                                           action:@selector(onCreatePlaylist:)];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [SILTheme steelTextureColor];
    _tableView.backgroundView = nil;
    _tableView.separatorColor = [SILTheme subtleSeparatorColor];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 60.0;
    _tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 24.0)];
    [self.view addSubview:_tableView];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadData) name:SILLibraryDidChangeNotification object:nil];
    [self reloadData];
}

- (void)reloadData {
    self.playlists = [SILLibraryService sharedService].playlists;
    [self.tableView reloadData];
}

- (void)onCreatePlaylist:(id)sender {
    [SILCompatAlert showTextPromptWithTitle:@"New Playlist"
                                    message:@"Enter a name for your offline playlist."
                                placeholder:@"Playlist Name"
                                initialText:@""
                               confirmTitle:@"Create"
                                 completion:^(NSString *name) {
        if (name.length > 0) {
            [[SILLibraryService sharedService] createPlaylistNamed:name];
        }
    }];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return MAX(1, (NSInteger)self.playlists.count);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"PlaylistCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
        cell.backgroundColor = [SILTheme surfaceColor];
        cell.textLabel.font = [SILTheme boldFontOfSize:16.0];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.detailTextLabel.font = [SILTheme regularFontOfSize:13.0];
        cell.detailTextLabel.textColor = [SILTheme secondaryTextColor];
    }

    if (self.playlists.count == 0) {
        cell.textLabel.text = @"No Playlists Yet";
        cell.detailTextLabel.text = @"Tap + in the top right to create a playlist.";
        cell.accessoryType = UITableViewCellAccessoryNone;
        return cell;
    }

    SILPlaylist *pl = self.playlists[indexPath.row];
    cell.textLabel.text = pl.name;
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld tracks", (long)pl.trackCount];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return self.playlists.count > 0;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete && indexPath.row < (NSInteger)self.playlists.count) {
        [[SILLibraryService sharedService] deletePlaylist:self.playlists[indexPath.row]];
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row < (NSInteger)self.playlists.count) {
        SILPlaylistDetailViewController *detail = [[SILPlaylistDetailViewController alloc] initWithPlaylist:self.playlists[indexPath.row]];
        [self.navigationController pushViewController:detail animated:YES];
    }
}

@end
