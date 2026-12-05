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
@property (strong, nonatomic) NSArray<NSLayoutConstraint *> *wideConstraints;
@property (strong, nonatomic) NSArray<NSLayoutConstraint *> *compactConstraints;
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
    _artistsTable.translatesAutoresizingMaskIntoConstraints = NO;
    _artistsTable.backgroundColor = [SILTheme surfaceColor];
    _artistsTable.separatorColor = [SILTheme subtleSeparatorColor];
    _artistsTable.dataSource = self;
    _artistsTable.delegate = self;
    _artistsTable.rowHeight = 58.0;
    _artistsTable.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 84.0)];
    [self.view addSubview:_artistsTable];

    _dividerView = [[UIView alloc] init];
    _dividerView.translatesAutoresizingMaskIntoConstraints = NO;
    _dividerView.backgroundColor = [SILTheme hairlineBorderColor];
    [self.view addSubview:_dividerView];

    _albumsTable = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _albumsTable.translatesAutoresizingMaskIntoConstraints = NO;
    _albumsTable.backgroundColor = [SILTheme canvasBackgroundColor];
    _albumsTable.separatorColor = [SILTheme subtleSeparatorColor];
    _albumsTable.dataSource = self;
    _albumsTable.delegate = self;
    _albumsTable.rowHeight = 76.0;
    _albumsTable.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 84.0)];
    [self.view addSubview:_albumsTable];

    _emptyLabel = [[UILabel alloc] init];
    _emptyLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _emptyLabel.text = @"No artists indexed yet. Import FLAC music to browse by artist.";
    _emptyLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    _emptyLabel.textColor = [SILTheme secondaryTextColor];
    _emptyLabel.textAlignment = NSTextAlignmentCenter;
    _emptyLabel.numberOfLines = 0;
    [self.view addSubview:_emptyLabel];

    [NSLayoutConstraint activateConstraints:@[
        [_emptyLabel.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_emptyLabel.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-20.0],
        [_emptyLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:32.0],
        [_emptyLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-32.0]
    ]];

    self.wideConstraints = @[
        [_artistsTable.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [_artistsTable.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_artistsTable.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor],
        [_artistsTable.widthAnchor constraintEqualToConstant:270.0],

        [_dividerView.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [_dividerView.leadingAnchor constraintEqualToAnchor:_artistsTable.trailingAnchor],
        [_dividerView.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor],
        [_dividerView.widthAnchor constraintEqualToConstant:1.0],

        [_albumsTable.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [_albumsTable.leadingAnchor constraintEqualToAnchor:_dividerView.trailingAnchor],
        [_albumsTable.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_albumsTable.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor]
    ];

    self.compactConstraints = @[
        [_artistsTable.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [_artistsTable.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_artistsTable.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_artistsTable.heightAnchor constraintEqualToAnchor:self.view.heightAnchor multiplier:0.42],

        [_dividerView.topAnchor constraintEqualToAnchor:_artistsTable.bottomAnchor],
        [_dividerView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_dividerView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_dividerView.heightAnchor constraintEqualToConstant:1.0],

        [_albumsTable.topAnchor constraintEqualToAnchor:_dividerView.bottomAnchor],
        [_albumsTable.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_albumsTable.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_albumsTable.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor]
    ];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reloadData)
                                                 name:SILLibraryDidChangeNotification
                                               object:nil];
    [self updateSplitConstraintsForWidth:CGRectGetWidth(self.view.bounds)];
    [self reloadData];
}

- (void)viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    [self updateSplitConstraintsForWidth:CGRectGetWidth(self.view.bounds)];
}

- (void)updateSplitConstraintsForWidth:(CGFloat)width {
    BOOL wide = (width >= 680.0);
    if (wide) {
        [NSLayoutConstraint deactivateConstraints:self.compactConstraints];
        [NSLayoutConstraint activateConstraints:self.wideConstraints];
    } else {
        [NSLayoutConstraint deactivateConstraints:self.wideConstraints];
        [NSLayoutConstraint activateConstraints:self.compactConstraints];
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
            cell.textLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
            cell.textLabel.textColor = [SILTheme primaryTextColor];
            cell.detailTextLabel.font = [UIFont systemFontOfSize:12.0];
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
        cell.textLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:13.0];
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
