#import "SILArtistsViewController.h"
#import "SILAlbumDetailViewController.h"
#import "App/SILTheme.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"

@interface SILArtistsViewController () <UITableViewDataSource, UITableViewDelegate>
@property (strong, nonatomic) UITableView *artistsTable;
@property (strong, nonatomic) UITableView *albumsTable;
@property (strong, nonatomic) UIView *dividerView;
@property (strong, nonatomic) UILabel *emptyLabel;

@property (strong, nonatomic) NSArray<SILArtist *> *artists;
@property (strong, nonatomic) NSArray<SILAlbum *> *selectedAlbums;
@property (assign, nonatomic) NSInteger selectedArtistIndex;
@end

@implementation SILArtistsViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Artists";
    self.view.backgroundColor = [SILTheme canvasBackgroundColor];

    _artistsTable = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _artistsTable.backgroundColor = [SILTheme surfaceColor];
    _artistsTable.separatorColor = [SILTheme subtleSeparatorColor];
    _artistsTable.dataSource = self;
    _artistsTable.delegate = self;
    _artistsTable.rowHeight = 56.0;
    _artistsTable.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 24.0)];
    [self.view addSubview:_artistsTable];

    _dividerView = [[UIView alloc] init];
    _dividerView.backgroundColor = [SILTheme hairlineBorderColor];
    [self.view addSubview:_dividerView];

    _albumsTable = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _albumsTable.backgroundColor = [SILTheme canvasBackgroundColor];
    _albumsTable.separatorColor = [SILTheme subtleSeparatorColor];
    _albumsTable.dataSource = self;
    _albumsTable.delegate = self;
    _albumsTable.rowHeight = 76.0;
    _albumsTable.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 24.0)];
    [self.view addSubview:_albumsTable];

    _emptyLabel = [[UILabel alloc] init];
    _emptyLabel.backgroundColor = [UIColor clearColor];
    _emptyLabel.text = @"No artists indexed yet. Import FLAC music to browse by artist.";
    _emptyLabel.font = [SILTheme mediumFontOfSize:15.0];
    _emptyLabel.textColor = [SILTheme secondaryTextColor];
    _emptyLabel.textAlignment = NSTextAlignmentCenter;
    _emptyLabel.numberOfLines = 0;
    [self.view addSubview:_emptyLabel];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reloadData)
                                                 name:SILLibraryDidChangeNotification
                                               object:nil];
    [self reloadData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = CGRectGetWidth(self.view.bounds);
    CGFloat h = CGRectGetHeight(self.view.bounds);
    self.emptyLabel.frame = CGRectMake(32.0, floor((h - 50.0) * 0.5), w - 64.0, 50.0);

    if (w >= 680.0) {
        CGFloat leftW = 260.0;
        self.artistsTable.frame = CGRectMake(0.0, 0.0, leftW, h);
        self.dividerView.frame = CGRectMake(leftW, 0.0, 1.0, h);
        self.albumsTable.frame = CGRectMake(leftW + 1.0, 0.0, w - leftW - 1.0, h);
    } else {
        CGFloat topH = floor(h * 0.42);
        self.artistsTable.frame = CGRectMake(0.0, 0.0, w, topH);
        self.dividerView.frame = CGRectMake(0.0, topH, w, 1.0);
        self.albumsTable.frame = CGRectMake(0.0, topH + 1.0, w, h - topH - 1.0);
    }
}

- (void)reloadData {
    self.artists = [SILLibraryService sharedService].artists;
    BOOL empty = (self.artists.count == 0);
    self.emptyLabel.hidden = !empty;
    self.artistsTable.hidden = empty;
    self.albumsTable.hidden = empty;
    self.dividerView.hidden = empty;

    if (!empty) {
        self.selectedArtistIndex = MIN(self.selectedArtistIndex, (NSInteger)self.artists.count - 1);
        SILArtist *art = self.artists[self.selectedArtistIndex];
        self.selectedAlbums = [[SILLibraryService sharedService] albumsForArtist:art];
    } else {
        self.selectedAlbums = @[];
    }
    [self.artistsTable reloadData];
    [self.albumsTable reloadData];
}

#pragma mark - UITableViewDataSource

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (tableView == self.artistsTable) ? self.artists.count : self.selectedAlbums.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (tableView == self.artistsTable) {
        static NSString *cid = @"ArtistCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
            cell.backgroundColor = [SILTheme surfaceColor];
            cell.textLabel.font = [SILTheme boldFontOfSize:15.5];
            cell.textLabel.textColor = [SILTheme primaryTextColor];
            cell.detailTextLabel.font = [SILTheme regularFontOfSize:12.0];
            cell.detailTextLabel.textColor = [SILTheme secondaryTextColor];
        }
        SILArtist *art = self.artists[indexPath.row];
        cell.textLabel.text = art.name;
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld albums • %ld tracks",
                                     (long)art.albumCount, (long)art.trackCount];
        cell.backgroundColor = (indexPath.row == self.selectedArtistIndex)
            ? [SILTheme selectedRowBackgroundColor]
            : [SILTheme surfaceColor];
        return cell;
    }

    static NSString *aid = @"ArtistAlbumCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:aid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:aid];
        cell.backgroundColor = [SILTheme canvasBackgroundColor];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.textLabel.font = [SILTheme boldFontOfSize:16.0];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.detailTextLabel.font = [SILTheme regularFontOfSize:13.0];
        cell.detailTextLabel.textColor = [SILTheme secondaryTextColor];
        cell.imageView.layer.cornerRadius = 6.0;
        cell.imageView.clipsToBounds = YES;
    }
    SILAlbum *alb = self.selectedAlbums[indexPath.row];
    cell.textLabel.text = alb.title;
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld • %ld tracks", (long)alb.year, (long)alb.trackCount];
    cell.imageView.image = [[SILLibraryService sharedService] artworkForHash:alb.artworkHash title:alb.title size:CGSizeMake(52, 52)];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (tableView == self.artistsTable) {
        self.selectedArtistIndex = indexPath.row;
        self.selectedAlbums = [[SILLibraryService sharedService] albumsForArtist:self.artists[indexPath.row]];
        [self.artistsTable reloadData];
        [self.albumsTable reloadData];
    } else {
        SILAlbum *alb = self.selectedAlbums[indexPath.row];
        SILAlbumDetailViewController *detail = [[SILAlbumDetailViewController alloc] initWithAlbum:alb];
        [self.navigationController pushViewController:detail animated:YES];
    }
}

@end
