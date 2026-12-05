#import "SILAlbumDetailViewController.h"
#import "App/SILTheme.h"
#import "App/SILIcons.h"
#import "App/SILAmbientColor.h"
#import "Library/SILLibraryService.h"
#import "Library/SILModels.h"

@interface SILAlbumDetailViewController () <UITableViewDataSource, UITableViewDelegate>
@property (strong, nonatomic) SILAlbum *album;
@property (strong, nonatomic) NSArray<SILTrack *> *tracks;
@property (strong, nonatomic) UITableView *tableView;
@property (strong, nonatomic) UIView *headerContainer;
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

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.backgroundColor = [SILTheme canvasBackgroundColor];
    self.tableView.separatorColor = [SILTheme subtleSeparatorColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = 56.0;
    self.tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 84.0)];
    [self.view addSubview:self.tableView];

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor]
    ]];

    [self buildTableHeader];
}

- (void)buildTableHeader {
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, CGRectGetWidth(self.view.bounds), 220.0)];
    header.backgroundColor = [SILTheme surfaceColor];

    UIView *artFrame = [[UIView alloc] initWithFrame:CGRectMake(24.0, 20.0, 172.0, 172.0)];
    [SILTheme applyArtworkFrameStyleToView:artFrame cornerRadius:10.0];
    artFrame.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:artFrame.bounds cornerRadius:10.0].CGPath;

    UIImageView *artView = [[UIImageView alloc] initWithFrame:artFrame.bounds];
    artView.layer.cornerRadius = 10.0;
    artView.clipsToBounds = YES;
    UIImage *artImg = [[SILLibraryService sharedService] artworkForHash:self.album.artworkHash
                                                                  title:self.album.title
                                                                   size:CGSizeMake(180, 180)];
    artView.image = artImg;
    [artFrame addSubview:artView];
    [header addSubview:artFrame];

    SILAmbientPalette *pal = [SILAmbientColor paletteForImage:artImg];
    CAGradientLayer *hdrGrad = [CAGradientLayer layer];
    hdrGrad.frame = header.bounds;
    hdrGrad.colors = @[
        (id)[SILTheme surfaceColor].CGColor,
        (id)[pal.softGlowColor colorWithAlphaComponent:0.55].CGColor
    ];
    [header.layer insertSublayer:hdrGrad atIndex:0];

    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
    titleLbl.text = self.album.title;
    titleLbl.font = [UIFont boldSystemFontOfSize:24.0];
    titleLbl.textColor = [SILTheme primaryTextColor];
    titleLbl.numberOfLines = 2;
    [SILTheme applyEmbossedLabelStyle:titleLbl];
    [header addSubview:titleLbl];

    UILabel *artistLbl = [[UILabel alloc] init];
    artistLbl.translatesAutoresizingMaskIntoConstraints = NO;
    artistLbl.text = [NSString stringWithFormat:@"%@ • %ld • %ld Tracks",
                      self.album.artist ?: @"Unknown Artist",
                      (long)self.album.year,
                      (long)self.tracks.count];
    artistLbl.font = [UIFont systemFontOfSize:14.5];
    artistLbl.textColor = [SILTheme secondaryTextColor];
    [SILTheme applyEmbossedLabelStyle:artistLbl];
    [header addSubview:artistLbl];

    UIButton *playBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    playBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [playBtn setImage:[SILIcons icon:SILIconPlay size:14.0 color:[UIColor whiteColor]] forState:UIControlStateNormal];
    [playBtn setTitle:@"  Play Album" forState:UIControlStateNormal];
    playBtn.titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
    playBtn.tintColor = [UIColor whiteColor];
    [playBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [SILTheme applyGlossyAccentButton:playBtn accentColor:pal.primaryTint cornerRadius:9.0];
    [playBtn addTarget:self action:@selector(onPlayAlbum:) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:playBtn];

    UIView *divider = [[UIView alloc] init];
    divider.translatesAutoresizingMaskIntoConstraints = NO;
    divider.backgroundColor = [SILTheme hairlineBorderColor];
    [header addSubview:divider];

    [NSLayoutConstraint activateConstraints:@[
        [titleLbl.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:216.0],
        [titleLbl.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-24.0],
        [titleLbl.topAnchor constraintEqualToAnchor:header.topAnchor constant:28.0],

        [artistLbl.leadingAnchor constraintEqualToAnchor:titleLbl.leadingAnchor],
        [artistLbl.trailingAnchor constraintEqualToAnchor:titleLbl.trailingAnchor],
        [artistLbl.topAnchor constraintEqualToAnchor:titleLbl.bottomAnchor constant:6.0],

        [playBtn.leadingAnchor constraintEqualToAnchor:titleLbl.leadingAnchor],
        [playBtn.topAnchor constraintEqualToAnchor:artistLbl.bottomAnchor constant:18.0],
        [playBtn.widthAnchor constraintEqualToConstant:148.0],
        [playBtn.heightAnchor constraintEqualToConstant:38.0],

        [divider.leadingAnchor constraintEqualToAnchor:header.leadingAnchor],
        [divider.trailingAnchor constraintEqualToAnchor:header.trailingAnchor],
        [divider.bottomAnchor constraintEqualToAnchor:header.bottomAnchor],
        [divider.heightAnchor constraintEqualToConstant:1.0]
    ]];

    self.tableView.tableHeaderView = header;
}

- (void)onPlayAlbum:(id)sender {
    [[SILLibraryService sharedService] playAlbum:self.album startingAtIndex:0];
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
        cell.textLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightMedium];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.5];
        cell.detailTextLabel.textColor = [SILTheme secondaryTextColor];

        UILabel *rightLbl = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 120, 24)];
        rightLbl.textAlignment = NSTextAlignmentRight;
        rightLbl.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightRegular];
        rightLbl.textColor = [SILTheme secondaryTextColor];
        cell.accessoryView = rightLbl;
    }

    SILTrack *t = self.tracks[indexPath.row];
    cell.textLabel.text = [NSString stringWithFormat:@"%ld.  %@", (long)t.trackNumber, t.title];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@  •  Plays: %ld", [t audioFormatBadge], (long)t.playCount];
    UILabel *rightLbl = (UILabel *)cell.accessoryView;
    rightLbl.text = [t formattedDuration];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [[SILLibraryService sharedService] playAlbum:self.album startingAtIndex:indexPath.row];
}

@end
