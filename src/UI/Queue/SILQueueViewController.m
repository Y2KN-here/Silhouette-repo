#import "SILQueueViewController.h"
#import "App/SILTheme.h"
#import "App/SILIcons.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"

@interface SILQueueViewController () <UITableViewDataSource, UITableViewDelegate>
@property (strong, nonatomic) UITableView *tableView;
@property (strong, nonatomic) UILabel *emptyLabel;
@end

@implementation SILQueueViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Up Next Queue";
    self.view.backgroundColor = [SILTheme steelTextureColor];

    UIBarButtonItem *reorderBtn = [[UIBarButtonItem alloc] initWithTitle:@"Edit"
                                                                   style:UIBarButtonItemStylePlain
                                                                  target:self
                                                                  action:@selector(toggleReorder:)];
    UIBarButtonItem *clearBtn = [[UIBarButtonItem alloc] initWithTitle:@"Clear"
                                                                 style:UIBarButtonItemStylePlain
                                                                target:self
                                                                action:@selector(onClearQueue:)];
    self.navigationItem.rightBarButtonItems = @[reorderBtn, clearBtn];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = [SILTheme surfaceColor];
    _tableView.separatorColor = [SILTheme subtleSeparatorColor];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 56.0;
    _tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 24.0)];
    [self.view addSubview:_tableView];

    _emptyLabel = [[UILabel alloc] initWithFrame:CGRectMake(24, 120, 272, 30)];
    _emptyLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    _emptyLabel.backgroundColor = [UIColor clearColor];
    _emptyLabel.text = @"Playback queue is empty.";
    _emptyLabel.textAlignment = NSTextAlignmentCenter;
    _emptyLabel.font = [SILTheme boldFontOfSize:15.0];
    _emptyLabel.textColor = [SILTheme secondaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_emptyLabel];
    [self.view addSubview:_emptyLabel];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadQueue) name:SILPlaybackStateDidChangeNotification object:nil];
    [self reloadQueue];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = CGRectGetWidth(self.view.bounds);
    CGFloat h = CGRectGetHeight(self.view.bounds);
    self.emptyLabel.frame = CGRectMake(24.0, floor((h - 30.0) * 0.5), w - 48.0, 30.0);
}

- (void)toggleReorder:(UIBarButtonItem *)sender {
    BOOL editing = !self.tableView.editing;
    [self.tableView setEditing:editing animated:YES];
    sender.title = editing ? @"Done" : @"Edit";
}

- (void)onClearQueue:(id)sender {
    [[SILLibraryService sharedService] clearQueue];
}

- (void)reloadQueue {
    NSArray *queue = [SILLibraryService sharedService].queueTracks;
    self.emptyLabel.hidden = (queue.count > 0);
    self.tableView.hidden = (queue.count == 0);
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [SILLibraryService sharedService].queueTracks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"QueueCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
        cell.textLabel.font = [SILTheme boldFontOfSize:15.5];
        cell.detailTextLabel.font = [SILTheme regularFontOfSize:12.5];
    }

    SILLibraryService *svc = [SILLibraryService sharedService];
    SILTrack *t = svc.queueTracks[indexPath.row];
    BOOL isCurrent = (indexPath.row == svc.currentQueueIndex);
    cell.backgroundColor = isCurrent ? [SILTheme selectedRowBackgroundColor] : [SILTheme surfaceColor];
    cell.textLabel.textColor = isCurrent ? [SILTheme accentColor] : [SILTheme primaryTextColor];
    cell.detailTextLabel.textColor = [SILTheme secondaryTextColor];
    cell.textLabel.text = t.title;
    cell.imageView.image = isCurrent ? [SILIcons icon:SILIconPlay size:14.0 color:[SILTheme accentColor]] : nil;
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ - %@  •  %@", t.artist, t.album, [t formattedDuration]];
    return cell;
}

- (BOOL)tableView:(UITableView *)tableView canMoveRowAtIndexPath:(NSIndexPath *)indexPath {
    return YES;
}

- (void)tableView:(UITableView *)tableView moveRowAtIndexPath:(NSIndexPath *)sourceIndexPath toIndexPath:(NSIndexPath *)destinationIndexPath {
    [[SILLibraryService sharedService] moveQueueTrackFromIndex:sourceIndexPath.row toIndex:destinationIndexPath.row];
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        [[SILLibraryService sharedService] removeQueueTrackAtIndex:indexPath.row];
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [[SILLibraryService sharedService] playTrackAtQueueIndex:indexPath.row];
}

@end
