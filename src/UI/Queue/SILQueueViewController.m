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

    _tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _tableView.translatesAutoresizingMaskIntoConstraints = NO;
    _tableView.backgroundColor = [SILTheme steelTextureColor];
    _tableView.separatorColor = [SILTheme subtleSeparatorColor];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 58.0;
    _tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 84.0)];
    [self.view addSubview:_tableView];

    _emptyLabel = [[UILabel alloc] init];
    _emptyLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _emptyLabel.text = @"Playback queue is empty.";
    _emptyLabel.font = [UIFont boldSystemFontOfSize:15.0];
    _emptyLabel.textColor = [SILTheme secondaryTextColor];
    [SILTheme applyEmbossedLabelStyle:_emptyLabel];
    [self.view addSubview:_emptyLabel];

    [NSLayoutConstraint activateConstraints:@[
        [_tableView.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [_tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_tableView.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor],

        [_emptyLabel.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_emptyLabel.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-20.0]
    ]];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadQueue) name:SILPlaybackStateDidChangeNotification object:nil];
    [self reloadQueue];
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
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15.5];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.5];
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
