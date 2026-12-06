#import "SILPlaylistsViewController.h"
#import "SILPlaylistDetailViewController.h"
#import "App/SILTheme.h"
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

    _tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    _tableView.translatesAutoresizingMaskIntoConstraints = NO;
    _tableView.backgroundColor = [SILTheme steelTextureColor];
    _tableView.separatorColor = [SILTheme subtleSeparatorColor];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 60.0;
    _tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 84.0)];
    [self.view addSubview:_tableView];

    [NSLayoutConstraint activateConstraints:@[
        [_tableView.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [_tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_tableView.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor]
    ]];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadData) name:SILLibraryDidChangeNotification object:nil];
    [self reloadData];
}

- (void)reloadData {
    self.playlists = [SILLibraryService sharedService].playlists;
    [self.tableView reloadData];
}

- (void)onCreatePlaylist:(id)sender {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"New Playlist"
                                                                   message:@"Enter a name for your offline playlist."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
        textField.placeholder = @"Playlist Name";
        textField.autocapitalizationType = UITextAutocapitalizationTypeWords;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Create" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *name = alert.textFields.firstObject.text;
        [[SILLibraryService sharedService] createPlaylistNamed:name];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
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
        cell.textLabel.font = [UIFont boldSystemFontOfSize:16.0];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:13.0];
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
