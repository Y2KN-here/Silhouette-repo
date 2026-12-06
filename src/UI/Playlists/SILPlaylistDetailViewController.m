#import "SILPlaylistDetailViewController.h"
#import "App/SILTheme.h"
#import "App/SILIcons.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"

@interface SILPlaylistDetailViewController () <UITableViewDataSource, UITableViewDelegate>
@property (strong, nonatomic) SILPlaylist *playlist;
@property (strong, nonatomic) NSMutableArray<SILTrack *> *tracks;
@property (strong, nonatomic) UITableView *tableView;
@end

@implementation SILPlaylistDetailViewController

- (instancetype)initWithPlaylist:(SILPlaylist *)playlist {
    self = [super init];
    if (self) {
        _playlist = playlist;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.playlist.name;
    self.view.backgroundColor = [SILTheme steelTextureColor];

    UIBarButtonItem *editBtn = [[UIBarButtonItem alloc] initWithTitle:@"Edit"
                                                                style:UIBarButtonItemStylePlain
                                                               target:self
                                                               action:@selector(toggleEdit:)];
    UIBarButtonItem *renameBtn = [[UIBarButtonItem alloc] initWithTitle:@"Rename"
                                                                  style:UIBarButtonItemStylePlain
                                                                 target:self
                                                                 action:@selector(onRename:)];
    self.navigationItem.rightBarButtonItems = @[editBtn, renameBtn];

    _tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _tableView.translatesAutoresizingMaskIntoConstraints = NO;
    _tableView.backgroundColor = [SILTheme steelTextureColor];
    _tableView.separatorColor = [SILTheme subtleSeparatorColor];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 58.0;
    _tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 84.0)];
    [self.view addSubview:_tableView];

    [NSLayoutConstraint activateConstraints:@[
        [_tableView.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [_tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_tableView.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor]
    ]];

    [self buildHeader];
    [self reloadTracks];
}

- (void)buildHeader {
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0, 0, CGRectGetWidth(self.view.bounds), 74.0)];
    hdr.backgroundColor = [SILTheme surfaceColor];

    UIButton *playBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    playBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [playBtn setImage:[SILIcons icon:SILIconPlay size:14.0 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [playBtn setTitle:@"  Play Playlist" forState:UIControlStateNormal];
    playBtn.titleLabel.font = [UIFont boldSystemFontOfSize:14.5];
    playBtn.tintColor = [UIColor whiteColor];
    [playBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [SILTheme applyGlossyAccentButton:playBtn accentColor:[SILTheme accentColor] cornerRadius:9.0];
    [playBtn addTarget:self action:@selector(onPlayAll:) forControlEvents:UIControlEventTouchUpInside];
    [hdr addSubview:playBtn];

    UIView *line = [[UIView alloc] init];
    line.translatesAutoresizingMaskIntoConstraints = NO;
    line.backgroundColor = [SILTheme hairlineBorderColor];
    [hdr addSubview:line];

    [NSLayoutConstraint activateConstraints:@[
        [playBtn.centerYAnchor constraintEqualToAnchor:hdr.centerYAnchor],
        [playBtn.leadingAnchor constraintEqualToAnchor:hdr.leadingAnchor constant:20.0],
        [playBtn.widthAnchor constraintEqualToConstant:156.0],
        [playBtn.heightAnchor constraintEqualToConstant:38.0],

        [line.leadingAnchor constraintEqualToAnchor:hdr.leadingAnchor],
        [line.trailingAnchor constraintEqualToAnchor:hdr.trailingAnchor],
        [line.bottomAnchor constraintEqualToAnchor:hdr.bottomAnchor],
        [line.heightAnchor constraintEqualToConstant:1.0]
    ]];
    self.tableView.tableHeaderView = hdr;
}

- (void)reloadTracks {
    self.tracks = [[[SILLibraryService sharedService] tracksForPlaylist:self.playlist] mutableCopy];
    [self.tableView reloadData];
}

- (void)onPlayAll:(id)sender {
    [[SILLibraryService sharedService] playTracks:self.tracks startingAtIndex:0];
}

- (void)toggleEdit:(UIBarButtonItem *)btn {
    BOOL editing = !self.tableView.editing;
    [self.tableView setEditing:editing animated:YES];
    btn.title = editing ? @"Done" : @"Edit";
}

- (void)onRename:(id)sender {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Rename Playlist"
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.text = self.playlist.name;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *name = alert.textFields.firstObject.text;
        [[SILLibraryService sharedService] renamePlaylist:self.playlist toName:name];
        self.title = name;
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - UITableViewDataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return MAX(1, (NSInteger)self.tracks.count);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"PLTrackCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
        cell.backgroundColor = [SILTheme surfaceColor];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15.5];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.5];
        cell.detailTextLabel.textColor = [SILTheme secondaryTextColor];
    }
    if (self.tracks.count == 0) {
        cell.textLabel.text = @"Playlist Is Empty";
        cell.detailTextLabel.text = @"Long-press any track inside an album to add it here.";
        return cell;
    }
    SILTrack *t = self.tracks[indexPath.row];
    cell.textLabel.text = t.title;
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ - %@  •  %@", t.artist, t.album, [t formattedDuration]];
    return cell;
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return self.tracks.count > 0;
}

- (BOOL)tableView:(UITableView *)tableView canMoveRowAtIndexPath:(NSIndexPath *)indexPath {
    return self.tracks.count > 0;
}

- (void)tableView:(UITableView *)tableView moveRowAtIndexPath:(NSIndexPath *)sourceIndexPath toIndexPath:(NSIndexPath *)destinationIndexPath {
    SILTrack *moved = self.tracks[sourceIndexPath.row];
    [self.tracks removeObjectAtIndex:sourceIndexPath.row];
    [self.tracks insertObject:moved atIndex:destinationIndexPath.row];
    [[SILLibraryService sharedService] updateTracks:self.tracks forPlaylist:self.playlist];
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete && indexPath.row < (NSInteger)self.tracks.count) {
        [self.tracks removeObjectAtIndex:indexPath.row];
        [[SILLibraryService sharedService] updateTracks:self.tracks forPlaylist:self.playlist];
        [tableView reloadData];
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.tracks.count > 0) {
        [[SILLibraryService sharedService] playTracks:self.tracks startingAtIndex:indexPath.row];
    }
}

@end
