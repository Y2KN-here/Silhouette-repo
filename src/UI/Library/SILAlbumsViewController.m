#import "SILAlbumsViewController.h"
#import "SILAlbumDetailViewController.h"
#import "App/SILTheme.h"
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
        _artworkFrame.translatesAutoresizingMaskIntoConstraints = NO;
        [SILTheme applyArtworkFrameStyleToView:_artworkFrame cornerRadius:8.0];
        [self.contentView addSubview:_artworkFrame];

        _artworkImageView = [[UIImageView alloc] init];
        _artworkImageView.translatesAutoresizingMaskIntoConstraints = NO;
        _artworkImageView.contentMode = UIViewContentModeScaleAspectFill;
        _artworkImageView.clipsToBounds = YES;
        _artworkImageView.layer.cornerRadius = 8.0;
        [_artworkFrame addSubview:_artworkImageView];

        _titleLabel = [[UILabel alloc] init];
        _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _titleLabel.font = [SILTheme boldFontOfSize:14.0];
        _titleLabel.textColor = [SILTheme primaryTextColor];
        [SILTheme applyEmbossedLabelStyle:_titleLabel];
        [self.contentView addSubview:_titleLabel];

        _artistLabel = [[UILabel alloc] init];
        _artistLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _artistLabel.font = [SILTheme regularFontOfSize:12.5];
        _artistLabel.textColor = [SILTheme secondaryTextColor];
        [SILTheme applyEmbossedLabelStyle:_artistLabel];
        [self.contentView addSubview:_artistLabel];

        [NSLayoutConstraint activateConstraints:@[
            [_artworkFrame.topAnchor constraintEqualToAnchor:self.contentView.topAnchor],
            [_artworkFrame.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
            [_artworkFrame.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],
            [_artworkFrame.heightAnchor constraintEqualToAnchor:_artworkFrame.widthAnchor],

            [_artworkImageView.topAnchor constraintEqualToAnchor:_artworkFrame.topAnchor],
            [_artworkImageView.leadingAnchor constraintEqualToAnchor:_artworkFrame.leadingAnchor],
            [_artworkImageView.trailingAnchor constraintEqualToAnchor:_artworkFrame.trailingAnchor],
            [_artworkImageView.bottomAnchor constraintEqualToAnchor:_artworkFrame.bottomAnchor],

            [_titleLabel.topAnchor constraintEqualToAnchor:_artworkFrame.bottomAnchor constant:8.0],
            [_titleLabel.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
            [_titleLabel.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],

            [_artistLabel.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:2.0],
            [_artistLabel.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],
            [_artistLabel.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor]
        ]];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self.contentView layoutIfNeeded];
    self.artworkFrame.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.artworkFrame.bounds cornerRadius:8.0].CGPath;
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
    self.searchBar.translatesAutoresizingMaskIntoConstraints = NO;
    self.searchBar.placeholder = @"Search Albums or Artists";
    self.searchBar.searchBarStyle = UISearchBarStyleProminent;
    self.searchBar.barTintColor = [SILTheme elevatedSilverColor];
    self.searchBar.delegate = self;
    [self.view addSubview:self.searchBar];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = 20.0;
    layout.minimumLineSpacing = 24.0;
    layout.sectionInset = UIEdgeInsetsMake(20.0, 24.0, 96.0, 24.0);

    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    self.collectionView.translatesAutoresizingMaskIntoConstraints = NO;
    self.collectionView.backgroundColor = [UIColor clearColor];
    self.collectionView.alwaysBounceVertical = YES;
    self.collectionView.showsVerticalScrollIndicator = YES;
    self.collectionView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    [self.collectionView registerClass:[SILAlbumGridCell class] forCellWithReuseIdentifier:@"AlbumCell"];
    [self.view addSubview:self.collectionView];

    [NSLayoutConstraint activateConstraints:@[
        [self.searchBar.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [self.searchBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.searchBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.searchBar.heightAnchor constraintEqualToConstant:44.0],

        [self.collectionView.topAnchor constraintEqualToAnchor:self.searchBar.bottomAnchor],
        [self.collectionView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.collectionView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.collectionView.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor]
    ]];

    [self buildEmptyStateCard];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reloadLibrary)
                                                 name:SILLibraryDidChangeNotification
                                               object:nil];
    [self reloadLibrary];
}

- (void)buildEmptyStateCard {
    self.emptyCard = [[UIView alloc] init];
    self.emptyCard.translatesAutoresizingMaskIntoConstraints = NO;
    [SILTheme applySilverCardStyleToView:self.emptyCard cornerRadius:14.0];
    [self.view addSubview:self.emptyCard];

    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
    titleLbl.text = @"Your Silver Music Library Is Empty";
    titleLbl.font = [SILTheme boldFontOfSize:20.0];
    titleLbl.textColor = [SILTheme primaryTextColor];
    titleLbl.textAlignment = NSTextAlignmentCenter;
    [self.emptyCard addSubview:titleLbl];

    UILabel *bodyLbl = [[UILabel alloc] init];
    bodyLbl.translatesAutoresizingMaskIntoConstraints = NO;
    bodyLbl.text = @"Import FLAC, ALAC, AAC, MP3 or WAV albums via iFunBox (/var/mobile/Media/Silhouette/Music) or Wi-Fi, or load preview albums.";
    bodyLbl.font = [SILTheme regularFontOfSize:14.0];
    bodyLbl.textColor = [SILTheme secondaryTextColor];
    bodyLbl.textAlignment = NSTextAlignmentCenter;
    bodyLbl.numberOfLines = 0;
    [self.emptyCard addSubview:bodyLbl];

    UIButton *importBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    importBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [importBtn setTitle:@"Open Import Music" forState:UIControlStateNormal];
    importBtn.titleLabel.font = [SILTheme boldFontOfSize:15.0];
    [importBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [SILTheme applyGlossyAccentButton:importBtn accentColor:[SILTheme accentColor] cornerRadius:9.0];
    [importBtn addTarget:self action:@selector(onImportTap:) forControlEvents:UIControlEventTouchUpInside];
    [self.emptyCard addSubview:importBtn];

    UIButton *previewBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    previewBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [previewBtn setTitle:@"Load UI Preview Albums" forState:UIControlStateNormal];
    previewBtn.titleLabel.font = [SILTheme boldFontOfSize:14.5];
    previewBtn.tintColor = [SILTheme accentColor];
    [SILTheme applyGlossySilverButton:previewBtn cornerRadius:9.0];
    [previewBtn addTarget:self action:@selector(onPreviewTap:) forControlEvents:UIControlEventTouchUpInside];
    [self.emptyCard addSubview:previewBtn];

    [NSLayoutConstraint activateConstraints:@[
        [self.emptyCard.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [self.emptyCard.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor constant:-10.0],
        [self.emptyCard.widthAnchor constraintLessThanOrEqualToConstant:460.0],
        [self.emptyCard.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:24.0],
        [self.emptyCard.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-24.0],

        [titleLbl.topAnchor constraintEqualToAnchor:self.emptyCard.topAnchor constant:24.0],
        [titleLbl.leadingAnchor constraintEqualToAnchor:self.emptyCard.leadingAnchor constant:24.0],
        [titleLbl.trailingAnchor constraintEqualToAnchor:self.emptyCard.trailingAnchor constant:-24.0],

        [bodyLbl.topAnchor constraintEqualToAnchor:titleLbl.bottomAnchor constant:10.0],
        [bodyLbl.leadingAnchor constraintEqualToAnchor:self.emptyCard.leadingAnchor constant:24.0],
        [bodyLbl.trailingAnchor constraintEqualToAnchor:self.emptyCard.trailingAnchor constant:-24.0],

        [importBtn.topAnchor constraintEqualToAnchor:bodyLbl.bottomAnchor constant:20.0],
        [importBtn.leadingAnchor constraintEqualToAnchor:self.emptyCard.leadingAnchor constant:24.0],
        [importBtn.trailingAnchor constraintEqualToAnchor:self.emptyCard.trailingAnchor constant:-24.0],
        [importBtn.heightAnchor constraintEqualToConstant:42.0],

        [previewBtn.topAnchor constraintEqualToAnchor:importBtn.bottomAnchor constant:10.0],
        [previewBtn.leadingAnchor constraintEqualToAnchor:self.emptyCard.leadingAnchor constant:24.0],
        [previewBtn.trailingAnchor constraintEqualToAnchor:self.emptyCard.trailingAnchor constant:-24.0],
        [previewBtn.heightAnchor constraintEqualToConstant:40.0],
        [previewBtn.bottomAnchor constraintEqualToAnchor:self.emptyCard.bottomAnchor constant:-24.0]
    ]];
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
            if ([a.title localizedCaseInsensitiveContainsString:q] ||
                [a.artist localizedCaseInsensitiveContainsString:q]) {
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

- (void)viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    CGFloat w = CGRectGetWidth(self.collectionView.bounds);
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
