#import "SILAlbumDetailViewController.h"
#import "App/SILTheme.h"
#import "App/SILCompat.h"
#import "App/SILIcons.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"
#import "Database/SILDatabase.h"

@interface SILAlbumDetailViewController () <UITableViewDataSource, UITableViewDelegate>
@property (strong, nonatomic) SILAlbum *album;
@property (strong, nonatomic) NSArray<SILTrack *> *tracks;
@property (strong, nonatomic) UITableView *tableView;
@end

@implementation SILAlbumDetailViewController

- (instancetype)initWithAlbum:(SILAlbum *)album {
    self = [super init];
    if (self) {
        _album = album;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.album.title;
    self.view.backgroundColor = [SILTheme canvasBackgroundColor];

    self.tracks = [[SILLibraryService sharedService] tracksForAlbum:self.album];

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundColor = [SILTheme surfaceColor];
    self.tableView.separatorColor = [SILTheme subtleSeparatorColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = 54.0;
    self.tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 24.0)];
    [self.view addSubview:self.tableView];

    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleTrackLongPress:)];
    [self.tableView addGestureRecognizer:lp];

    [self buildTableHeader];
}

- (void)buildTableHeader {
    CGFloat w = MAX(320.0, CGRectGetWidth(self.view.bounds));
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 206.0)];
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    header.backgroundColor = [SILTheme canvasBackgroundColor];

    UIView *artFrame = [[UIView alloc] initWithFrame:CGRectMake(20.0, 18.0, 168.0, 168.0)];
    [SILTheme applyArtworkFrameStyleToView:artFrame cornerRadius:2.0];
    artFrame.layer.shadowPath = [UIBezierPath bezierPathWithRect:artFrame.bounds].CGPath;

    UIImageView *artView = [[UIImageView alloc] initWithFrame:artFrame.bounds];
    artView.clipsToBounds = YES;
    UIImage *artImg = [[SILLibraryService sharedService] artworkForHash:self.album.artworkHash
                                                                  title:self.album.title
                                                                   size:CGSizeMake(180, 180)];
    artView.image = artImg;
    [artFrame addSubview:artView];
    [header addSubview:artFrame];

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(208.0, 26.0, w - 228.0, 54.0)];
    titleLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    titleLbl.backgroundColor = [UIColor clearColor];
    titleLbl.text = self.album.title;
    titleLbl.font = [SILTheme boldFontOfSize:22.0];
    titleLbl.textColor = [SILTheme primaryTextColor];
    titleLbl.numberOfLines = 2;
    [SILTheme applyEmbossedLabelStyle:titleLbl];
    [header addSubview:titleLbl];

    UILabel *artistLbl = [[UILabel alloc] initWithFrame:CGRectMake(208.0, 84.0, w - 228.0, 20.0)];
    artistLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    artistLbl.backgroundColor = [UIColor clearColor];
    artistLbl.text = [NSString stringWithFormat:@"%@ • %ld • %ld Tracks",
                      self.album.artist ?: @"Unknown Artist",
                      (long)self.album.year,
                      (long)self.tracks.count];
    artistLbl.font = [SILTheme regularFontOfSize:14.0];
    artistLbl.textColor = [SILTheme secondaryTextColor];
    [SILTheme applyEmbossedLabelStyle:artistLbl];
    [header addSubview:artistLbl];

    UIButton *playBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    playBtn.frame = CGRectMake(208.0, 120.0, 136.0, 34.0);
    [playBtn setImage:[SILIcons icon:SILIconPlay size:13.0 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [playBtn setTitle:@"  Play Album" forState:UIControlStateNormal];
    playBtn.titleLabel.font = [SILTheme boldFontOfSize:13.5];
    [SILTheme applyGlossyAccentButton:playBtn accentColor:[SILTheme accentColor] cornerRadius:5.0];
    [playBtn addTarget:self action:@selector(onPlayAlbum:) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:playBtn];

    UIButton *shuffleBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    shuffleBtn.frame = CGRectMake(354.0, 120.0, 116.0, 34.0);
    [shuffleBtn setImage:[SILIcons icon:SILIconShuffle size:13.0 color:[SILTheme primaryTextColor]] forState:UIControlStateNormal];
    [shuffleBtn setTitle:@"  Shuffle" forState:UIControlStateNormal];
    shuffleBtn.titleLabel.font = [SILTheme boldFontOfSize:13.5];
    [SILTheme applyGlossySilverButton:shuffleBtn cornerRadius:5.0];
    [shuffleBtn addTarget:self action:@selector(onShuffleAlbum:) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:shuffleBtn];

    UIView *divider = [[UIView alloc] initWithFrame:CGRectMake(0.0, 205.0, w, 1.0)];
    divider.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    divider.backgroundColor = [SILTheme hairlineBorderColor];
    [header addSubview:divider];

    self.tableView.tableHeaderView = header;
}

- (void)onPlayAlbum:(id)sender {
    [[SILLibraryService sharedService] playAlbum:self.album startingAtIndex:0];
}

- (void)onShuffleAlbum:(id)sender {
    [[SILLibraryService sharedService] shuffleAlbum:self.album];
}

- (void)handleTrackLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    CGPoint pt = [gr locationInView:self.tableView];
    NSIndexPath *ip = [self.tableView indexPathForRowAtPoint:pt];
    if (!ip) return;
    UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:ip];
    [self showTrackMenuForIndex:ip.row sourceView:cell ?: self.tableView];
}

- (void)showTrackMenuForIndex:(NSInteger)row sourceView:(UIView *)sourceView {
    if (row < 0 || row >= (NSInteger)self.tracks.count) return;
    SILTrack *t = self.tracks[row];
    NSArray<SILPlaylist *> *pls = [SILLibraryService sharedService].playlists;

    NSMutableArray *buttons = [NSMutableArray arrayWithObjects:@"Play Now", @"Play Next", @"Add to Queue", @"Rate Track...", nil];
    if (pls.count > 0 && t.trackId > 0) {
        [buttons addObject:@"Add to Playlist..."];
    }

    __weak typeof(self) weakSelf = self;
    [SILCompatAlert showActionSheetWithTitle:t.title
                                    fromView:sourceView
                                buttonTitles:buttons
                                  completion:^(NSInteger index) {
        if (index == 0) {
            [[SILLibraryService sharedService] playAlbum:weakSelf.album startingAtIndex:row];
        } else if (index == 1) {
            [[SILLibraryService sharedService] enqueueTrackNext:t];
        } else if (index == 2) {
            [[SILLibraryService sharedService] enqueueTrackAtEnd:t];
        } else if (index == 3) {
            [SILCompatAlert showActionSheetWithTitle:@"Set Track Rating"
                                            fromView:sourceView
                                        buttonTitles:@[@"5 Stars", @"4 Stars", @"3 Stars", @"2 Stars", @"1 Star", @"Clear Rating"]
                                          completion:^(NSInteger rIdx) {
                NSInteger rating = (rIdx == 5) ? 0 : (5 - rIdx);
                [[SILLibraryService sharedService] setRating:rating forTrack:t];
                [weakSelf.tableView reloadData];
            }];
        } else if (index == 4 && pls.count > 0) {
            NSMutableArray *plNames = [NSMutableArray array];
            for (SILPlaylist *pl in pls) [plNames addObject:pl.name];
            [SILCompatAlert showActionSheetWithTitle:@"Choose Playlist"
                                            fromView:sourceView
                                        buttonTitles:plNames
                                          completion:^(NSInteger pIdx) {
                if (pIdx >= 0 && pIdx < (NSInteger)pls.count) {
                    [[SILDatabase sharedDatabase] addTrackId:t.trackId toPlaylistId:pls[pIdx].playlistId];
                }
            }];
        }
    }];
}

#pragma mark - UITableViewDataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.tracks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cellId = @"TrackCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellId];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellId];
        cell.backgroundColor = [SILTheme canvasBackgroundColor];
        cell.textLabel.font = [SILTheme boldFontOfSize:15.5];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.detailTextLabel.font = [SILTheme regularFontOfSize:12.5];
        cell.detailTextLabel.textColor = [SILTheme secondaryTextColor];

        UIView *accContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 150, 24)];
        for (NSInteger i = 0; i < 5; i++) {
            UIImageView *sv = [[UIImageView alloc] initWithFrame:CGRectMake(i * 14, 6, 12, 12)];
            sv.tag = 101 + i;
            sv.contentMode = UIViewContentModeScaleAspectFit;
            [accContainer addSubview:sv];
        }
        UILabel *rightLbl = [[UILabel alloc] initWithFrame:CGRectMake(76, 0, 74, 24)];
        rightLbl.tag = 106;
        rightLbl.textAlignment = NSTextAlignmentRight;
        rightLbl.font = [SILTheme regularFontOfSize:12.5];
        rightLbl.textColor = [SILTheme secondaryTextColor];
        [accContainer addSubview:rightLbl];
        cell.accessoryView = accContainer;
    }

    SILTrack *t = self.tracks[indexPath.row];
    cell.textLabel.text = [NSString stringWithFormat:@"%ld.  %@", (long)t.trackNumber, t.title];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@  •  Plays: %ld", [t audioFormatBadge], (long)t.playCount];
    UIImage *filledStar = [SILIcons icon:SILIconStarFilled size:12.0 color:[SILTheme accentColor]];
    for (NSInteger i = 0; i < 5; i++) {
        UIImageView *sv = (UIImageView *)[cell.accessoryView viewWithTag:(101 + i)];
        if (t.rating > 0 && i < t.rating) {
            sv.hidden = NO;
            sv.image = filledStar;
        } else {
            sv.hidden = YES;
        }
    }
    UILabel *rightLbl = (UILabel *)[cell.accessoryView viewWithTag:106];
    rightLbl.text = [t formattedDuration];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [[SILLibraryService sharedService] playAlbum:self.album startingAtIndex:indexPath.row];
}

@end
