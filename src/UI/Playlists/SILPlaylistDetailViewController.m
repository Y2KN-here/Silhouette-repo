#import "SILPlaylistDetailViewController.h"
#import "App/SILTheme.h"
#import "App/SILCompat.h"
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

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [SILTheme surfaceColor];
    _tableView.separatorColor = [SILTheme subtleSeparatorColor];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 56.0;
    _tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 24.0)];
    [self.view addSubview:_tableView];

    [self buildHeader];
    [self reloadTracks];
}

- (void)buildHeader {
    CGFloat w = MAX(320.0, CGRectGetWidth(self.view.bounds));
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 68.0)];
    hdr.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    hdr.backgroundColor = [SILTheme canvasBackgroundColor];

    UIButton *playBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    playBtn.frame = CGRectMake(20.0, 17.0, 152.0, 34.0);
    [playBtn setImage:[SILIcons icon:SILIconPlay size:13.0 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [playBtn setTitle:@"  Play Playlist" forState:UIControlStateNormal];
    playBtn.titleLabel.font = [SILTheme boldFontOfSize:13.5];
    [SILTheme applyGlossyAccentButton:playBtn accentColor:[SILTheme accentColor] cornerRadius:5.0];
    [playBtn addTarget:self action:@selector(onPlayAll:) forControlEvents:UIControlEventTouchUpInside];
    [hdr addSubview:playBtn];

    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0.0, 67.0, w, 1.0)];
    line.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    line.backgroundColor = [SILTheme hairlineBorderColor];
    [hdr addSubview:line];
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
    __weak typeof(self) weakSelf = self;
    [SILCompatAlert showTextPromptWithTitle:@"Rename Playlist"
                                    message:nil
                                placeholder:@"Playlist Name"
                                initialText:self.playlist.name
                               confirmTitle:@"Save"
                                 completion:^(NSString *name) {
        if (name.length > 0) {
            [[SILLibraryService sharedService] renamePlaylist:weakSelf.playlist toName:name];
            weakSelf.title = name;
        }
    }];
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
        cell.textLabel.font = [SILTheme boldFontOfSize:15.5];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.detailTextLabel.font = [SILTheme regularFontOfSize:12.5];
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
