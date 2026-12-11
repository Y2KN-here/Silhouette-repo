#import "SILAlbumsViewController.h"
#import "SILAlbumDetailViewController.h"
#import "App/SILTheme.h"
#import "App/SILCompat.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"

@interface SILAlbumGridCell : UICollectionViewCell
@property (strong, nonatomic) UIView *artworkFrame;
@property (strong, nonatomic) UIImageView *artworkImageView;
@property (strong, nonatomic) UILabel *titleLabel;
@property (strong, nonatomic) UILabel *artistLabel;
@end

@implementation SILAlbumGridCell

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _artworkFrame = [[UIView alloc] init];
        [SILTheme applyArtworkFrameStyleToView:_artworkFrame cornerRadius:2.0];
        [self.contentView addSubview:_artworkFrame];

        _artworkImageView = [[UIImageView alloc] init];
        _artworkImageView.contentMode = UIViewContentModeScaleAspectFill;
        _artworkImageView.clipsToBounds = YES;
        [_artworkFrame addSubview:_artworkImageView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.backgroundColor = [UIColor clearColor];
        _titleLabel.font = [SILTheme boldFontOfSize:13.5];
        _titleLabel.textColor = [SILTheme primaryTextColor];
        [SILTheme applyEmbossedLabelStyle:_titleLabel];
        [self.contentView addSubview:_titleLabel];

        _artistLabel = [[UILabel alloc] init];
        _artistLabel.backgroundColor = [UIColor clearColor];
        _artistLabel.font = [SILTheme regularFontOfSize:12.0];
        _artistLabel.textColor = [SILTheme secondaryTextColor];
        [SILTheme applyEmbossedLabelStyle:_artistLabel];
        [self.contentView addSubview:_artistLabel];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = CGRectGetWidth(self.contentView.bounds);
    self.artworkFrame.frame = CGRectMake(0.0, 0.0, w, w);
    self.artworkImageView.frame = self.artworkFrame.bounds;
    self.titleLabel.frame = CGRectMake(0.0, w + 6.0, w, 17.0);
    self.artistLabel.frame = CGRectMake(0.0, w + 24.0, w, 15.0);
    self.artworkFrame.layer.shadowPath = [UIBezierPath bezierPathWithRect:self.artworkFrame.bounds].CGPath;
}

@end

@interface SILAlbumsViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UISearchBarDelegate>
@property (strong, nonatomic) UISearchBar *searchBar;
@property (strong, nonatomic) UICollectionView *collectionView;
@property (strong, nonatomic) UIView *emptyCard;
@property (strong, nonatomic) NSArray<SILAlbum *> *allAlbums;
@property (strong, nonatomic) NSArray<SILAlbum *> *filteredAlbums;
@property (assign, nonatomic) CGFloat lastLayoutWidth;
@end

@implementation SILAlbumsViewController

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Albums";
    self.view.backgroundColor = [SILTheme steelTextureColor];

    self.searchBar = [[UISearchBar alloc] init];
    self.searchBar.placeholder = @"Search Albums or Artists";
    self.searchBar.tintColor = [UIColor colorWithRed:0.78 green:0.80 blue:0.84 alpha:1.0];
    self.searchBar.delegate = self;
    [self.view addSubview:self.searchBar];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = 20.0;
    layout.minimumLineSpacing = 24.0;
    layout.sectionInset = UIEdgeInsetsMake(20.0, 24.0, 48.0, 24.0);

    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    self.collectionView.backgroundColor = [UIColor clearColor];
    self.collectionView.alwaysBounceVertical = YES;
    self.collectionView.showsVerticalScrollIndicator = YES;
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    [self.collectionView registerClass:[SILAlbumGridCell class] forCellWithReuseIdentifier:@"AlbumCell"];
    [self.view addSubview:self.collectionView];

    [self buildEmptyStateCard];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reloadLibrary)
                                                 name:SILLibraryDidChangeNotification
                                               object:nil];
    [self reloadLibrary];
}

- (void)buildEmptyStateCard {
    self.emptyCard = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 440, 236)];
    [SILTheme applySilverCardStyleToView:self.emptyCard cornerRadius:6.0];
    [self.view addSubview:self.emptyCard];

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(24, 22, 392, 26)];
    titleLbl.backgroundColor = [UIColor clearColor];
    titleLbl.text = @"Your Music Library Is Empty";
    titleLbl.font = [SILTheme boldFontOfSize:19.0];
    titleLbl.textColor = [SILTheme primaryTextColor];
    titleLbl.textAlignment = NSTextAlignmentCenter;
    [self.emptyCard addSubview:titleLbl];

    UILabel *bodyLbl = [[UILabel alloc] initWithFrame:CGRectMake(24, 54, 392, 54)];
    bodyLbl.backgroundColor = [UIColor clearColor];
    bodyLbl.text = @"Import FLAC, ALAC, AAC, MP3 or WAV albums via iFunBox (/var/mobile/Media/Silhouette/Music) or Wi-Fi, or load preview albums.";
    bodyLbl.font = [SILTheme regularFontOfSize:13.5];
    bodyLbl.textColor = [SILTheme secondaryTextColor];
    bodyLbl.textAlignment = NSTextAlignmentCenter;
    bodyLbl.numberOfLines = 0;
    [self.emptyCard addSubview:bodyLbl];

    UIButton *importBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    importBtn.frame = CGRectMake(24, 122, 392, 38);
    [importBtn setTitle:@"Open Import Music" forState:UIControlStateNormal];
    importBtn.titleLabel.font = [SILTheme boldFontOfSize:14.5];
    [SILTheme applyGlossyAccentButton:importBtn accentColor:[SILTheme accentColor] cornerRadius:5.0];
    [importBtn addTarget:self action:@selector(onImportTap:) forControlEvents:UIControlEventTouchUpInside];
    [self.emptyCard addSubview:importBtn];

    UIButton *previewBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    previewBtn.frame = CGRectMake(24, 170, 392, 38);
    [previewBtn setTitle:@"Load UI Preview Albums" forState:UIControlStateNormal];
    previewBtn.titleLabel.font = [SILTheme boldFontOfSize:14.0];
    [SILTheme applyGlossySilverButton:previewBtn cornerRadius:5.0];
    [previewBtn addTarget:self action:@selector(onPreviewTap:) forControlEvents:UIControlEventTouchUpInside];
    [self.emptyCard addSubview:previewBtn];
}

- (void)reloadLibrary {
    self.allAlbums = [SILLibraryService sharedService].albums;
    [self applySearchFilter:self.searchBar.text];
}

- (void)applySearchFilter:(NSString *)query {
    NSString *q = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (q.length == 0) {
        self.filteredAlbums = self.allAlbums;
    } else {
        NSMutableArray *matches = [NSMutableArray array];
        for (SILAlbum *a in self.allAlbums) {
            if (SILStringContainsCI(a.title, q) ||
                SILStringContainsCI(a.artist, q)) {
                [matches addObject:a];
            }
        }
        self.filteredAlbums = matches;
    }
    self.emptyCard.hidden = (self.allAlbums.count > 0);
    self.searchBar.hidden = (self.allAlbums.count == 0);
    [self.collectionView reloadData];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    [self applySearchFilter:searchText];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = CGRectGetWidth(self.view.bounds);
    CGFloat h = CGRectGetHeight(self.view.bounds);
    self.searchBar.frame = CGRectMake(0.0, 0.0, w, 44.0);
    self.collectionView.frame = CGRectMake(0.0, 44.0, w, MAX(0.0, h - 44.0));
    CGFloat cardW = MIN(440.0, w - 32.0);
    self.emptyCard.frame = CGRectMake(floor((w - cardW) * 0.5), floor((h - 236.0) * 0.5), cardW, 236.0);

    if (fabs(w - self.lastLayoutWidth) > 0.5) {
        self.lastLayoutWidth = w;
        [self.collectionView.collectionViewLayout invalidateLayout];
    }
}

- (void)onImportTap:(id)sender {
    if (self.onOpenImportRequested) {
        self.onOpenImportRequested();
    }
}

- (void)onPreviewTap:(id)sender {
    [[SILLibraryService sharedService] toggleDemoPreviewTracks:YES];
}

#pragma mark - UICollectionViewDataSource & Layout

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return self.filteredAlbums.count;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    SILAlbumGridCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"AlbumCell" forIndexPath:indexPath];
    SILAlbum *album = self.filteredAlbums[indexPath.item];
    cell.titleLabel.text = album.title;
    cell.artistLabel.text = album.artist;
    cell.artworkImageView.image = [[SILLibraryService sharedService] artworkForHash:album.artworkHash
                                                                               title:album.title
                                                                                size:CGSizeMake(180, 180)];
    return cell;
}

- (CGSize)collectionView:(UICollectionView *)collectionView
                  layout:(UICollectionViewLayout *)collectionViewLayout
  sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat availableWidth = CGRectGetWidth(collectionView.bounds) - 48.0;
    NSInteger columns = (availableWidth >= 700.0) ? 4 : 3;
    CGFloat spacing = 20.0 * (columns - 1);
    CGFloat itemWidth = floor((availableWidth - spacing) / columns);
    itemWidth = MAX(120.0, itemWidth);
    return CGSizeMake(itemWidth, itemWidth + 48.0);
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    SILAlbum *album = self.filteredAlbums[indexPath.item];
    SILAlbumDetailViewController *detail = [[SILAlbumDetailViewController alloc] initWithAlbum:album];
    [self.navigationController pushViewController:detail animated:YES];
}

@end
