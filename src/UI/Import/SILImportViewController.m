#import "SILImportViewController.h"
#import "App/SILTheme.h"
#import "App/SILSpikeViewController.h"
#import "Library/SILLibraryService.h"
#import "Importer/SILFileImporter.h"
#import "Importer/SILWiFiUploadServer.h"

@interface SILImportViewController () <UITableViewDataSource, UITableViewDelegate>
@property (strong, nonatomic) UITableView *tableView;
@property (copy, nonatomic) NSString *scanStatusText;
@property (assign, nonatomic) BOOL scanning;
@property (copy, nonatomic) NSString *batchStatusText;
@property (strong, nonatomic) SILWiFiUploadServer *wifiServer;
@property (copy, nonatomic) NSString *wifiStatusText;
@end

@implementation SILImportViewController

- (void)dealloc {
    [_wifiServer stop];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Import Music";
    self.view.backgroundColor = [SILTheme steelTextureColor];
    self.scanStatusText = @"Scan USB & Documents for FLAC, MP3, AAC, M4A, ALAC & WAV";
    self.batchStatusText = @"One-tap folder/M3U import with cover art, author & star rating";
    self.wifiStatusText = @"Toggle ON for web upload (Tracks, Import Album, Import Playlist)";
    self.wifiServer = [[SILWiFiUploadServer alloc] init];

    __weak typeof(self) weakSelf = self;
    self.wifiServer.onBatchUploaded = ^(SILWiFiUploadBatch *batch) {
        [weakSelf handleWiFiUploadBatch:batch];
    };

    _tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    _tableView.translatesAutoresizingMaskIntoConstraints = NO;
    _tableView.backgroundColor = [SILTheme steelTextureColor];
    _tableView.separatorColor = [SILTheme subtleSeparatorColor];
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.tableFooterView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 84.0)];
    [self.view addSubview:_tableView];

    [NSLayoutConstraint activateConstraints:@[
        [_tableView.topAnchor constraintEqualToAnchor:self.topLayoutGuide.bottomAnchor],
        [_tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_tableView.bottomAnchor constraintEqualToAnchor:self.bottomLayoutGuide.topAnchor]
    ]];
}

#pragma mark - Wi-Fi Batch Handling

- (void)handleWiFiUploadBatch:(SILWiFiUploadBatch *)batch {
    if (!batch) return;
    if ([SILLibraryService sharedService].demoModeActive) {
        [[SILLibraryService sharedService] toggleDemoPreviewTracks:NO];
    }

    NSString *urlHint = self.wifiServer.running && self.wifiServer.serverURLString.length > 0
        ? [NSString stringWithFormat:@" Server ready at %@", self.wifiServer.serverURLString]
        : @"";

    if (batch.savedAudioPaths.count == 0 && batch.m3uFilePath.length == 0) {
        self.wifiStatusText = [NSString stringWithFormat:@"Upload completed, no supported audio files (.flac, .mp3, .aac, .m4a, .alac, .wav) found.%@", urlHint];
        [self.tableView reloadData];
        return;
    }

    self.wifiStatusText = [NSString stringWithFormat:@"Received %ld file(s); indexing...", (long)batch.savedAudioPaths.count];
    [self.tableView reloadData];

    __weak typeof(self) weakSelf = self;
    if ([batch.mode isEqualToString:@"album"]) {
        [[SILFileImporter sharedImporter] importAlbumPaths:batch.savedAudioPaths
                                                 albumName:batch.albumName
                                                artistName:batch.artistName
                                                      year:batch.year
                                                    rating:batch.rating
                                             coverFilePath:batch.coverFilePath
                                                completion:^(SILImportSummary *summary) {
            [[SILLibraryService sharedService] reloadLibraryFromDisk];
            NSString *albTitle = batch.albumName.length > 0 ? batch.albumName : @"Album";
            weakSelf.wifiStatusText = [NSString stringWithFormat:@"Imported album \"%@\" (%ld track(s) indexed).%@",
                                       albTitle, (long)summary.scannedFiles, urlHint];
            weakSelf.scanStatusText = [NSString stringWithFormat:@"Last Wi-Fi album import: %ld indexed, %ld failed",
                                       (long)summary.addedOrUpdatedFiles, (long)summary.failedFiles];
            [weakSelf.tableView reloadData];
        }];
    } else if ([batch.mode isEqualToString:@"playlist"]) {
        void (^finishPlaylist)(SILImportSummary *, NSInteger) = ^(SILImportSummary *summary, NSInteger playlistTrackCount) {
            [[SILLibraryService sharedService] reloadLibraryFromDisk];
            NSString *plTitle = batch.playlistName.length > 0 ? batch.playlistName : @"Playlist";
            weakSelf.wifiStatusText = [NSString stringWithFormat:@"Imported playlist \"%@\" (%ld track(s), %ld new).%@",
                                       plTitle, (long)playlistTrackCount, (long)summary.addedOrUpdatedFiles, urlHint];
            weakSelf.scanStatusText = [NSString stringWithFormat:@"Last Wi-Fi playlist import: %ld tracks",
                                       (long)playlistTrackCount];
            [weakSelf.tableView reloadData];
        };

        if (batch.savedAudioPaths.count > 0) {
            [[SILFileImporter sharedImporter] importPlaylistPaths:batch.savedAudioPaths
                                                     playlistName:batch.playlistName
                                                       artistName:batch.artistName
                                                           rating:batch.rating
                                                    coverFilePath:batch.coverFilePath
                                                       completion:finishPlaylist];
        } else {
            [[SILFileImporter sharedImporter] importPlaylistFromPath:batch.m3uFilePath
                                                        playlistName:batch.playlistName
                                                              rating:batch.rating
                                                          completion:finishPlaylist];
        }
    } else {
        [[SILLibraryService sharedService] rescanLibraryWithProgress:^(NSInteger processed, NSInteger total, NSString *currentFile) {
            weakSelf.wifiStatusText = [NSString stringWithFormat:@"Indexing %ld / %ld: %@", (long)processed, (long)total, currentFile];
            weakSelf.scanStatusText = weakSelf.wifiStatusText;
        } completion:^(SILImportSummary *summary) {
            weakSelf.scanning = NO;
            weakSelf.wifiStatusText = [NSString stringWithFormat:@"Indexed %ld file(s) (%ld added/updated, %ld failed).%@",
                                       (long)summary.scannedFiles,
                                       (long)summary.addedOrUpdatedFiles,
                                       (long)summary.failedFiles,
                                       urlHint];
            weakSelf.scanStatusText = [NSString stringWithFormat:@"Indexed %ld files (%ld new/updated, %ld unchanged)",
                                       (long)summary.scannedFiles,
                                       (long)summary.addedOrUpdatedFiles,
                                       (long)summary.skippedUnchangedFiles];
            [weakSelf.tableView reloadData];
        }];
    }
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 4;
    if (section == 2) return 2;
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"USB & Local Music Import";
        case 1: return @"Wi-Fi Upload Server (Windows 11 / Browser)";
        case 2: return @"Playback & Preview Mode";
        default: return @"Hardware & Audio Diagnostics";
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *cid = @"ImportCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
        cell.backgroundColor = [SILTheme surfaceColor];
        cell.textLabel.font = [UIFont boldSystemFontOfSize:15.5];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.5];
        cell.detailTextLabel.textColor = [SILTheme secondaryTextColor];
        cell.detailTextLabel.numberOfLines = 0;
    }
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.textLabel.textColor = [SILTheme primaryTextColor];

    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"USB Music Folder & Supported Codecs";
            cell.detailTextLabel.text = @"/var/mobile/Media/Silhouette/Music — Supports FLAC, MP3, AAC, M4A, ALAC, WAV and M3U playlists";
        } else if (indexPath.row == 1) {
            cell.textLabel.text = self.scanning ? @"Scanning Audio Library..." : @"Scan All USB & Documents Folders";
            cell.detailTextLabel.text = self.scanStatusText;
            cell.textLabel.textColor = [SILTheme accentColor];
            cell.accessoryType = self.scanning ? UITableViewCellAccessoryNone : UITableViewCellAccessoryDisclosureIndicator;
        } else if (indexPath.row == 2) {
            cell.textLabel.text = @"Import Album (Folder)...";
            cell.detailTextLabel.text = self.batchStatusText;
            cell.textLabel.textColor = [SILTheme accentColor];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            cell.textLabel.text = @"Import Playlist (Folder / M3U)...";
            cell.detailTextLabel.text = @"Pick a folder or .m3u/.m3u8 file to create a playlist with ratings & artwork";
            cell.textLabel.textColor = [SILTheme accentColor];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    } else if (indexPath.section == 1) {
        cell.textLabel.text = self.wifiServer.running
            ? [NSString stringWithFormat:@"Wi-Fi Server Active: %@", self.wifiServer.serverURLString]
            : @"Local Wi-Fi Upload Server";
        cell.detailTextLabel.text = self.wifiStatusText;
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = self.wifiServer.running;
        sw.onTintColor = [SILTheme accentColor];
        [sw addTarget:self action:@selector(onToggleWiFiServer:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
    } else if (indexPath.section == 2) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Always-On Screen (Keep Awake)";
            cell.detailTextLabel.text = @"Prevent the iPad screen from auto-locking while Silhouette is open";
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = [SILLibraryService sharedService].alwaysOnScreen;
            sw.onTintColor = [SILTheme accentColor];
            [sw addTarget:self action:@selector(onToggleAlwaysOn:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        } else {
            cell.textLabel.text = @"UI Preview Albums";
            cell.detailTextLabel.text = @"Populate sample albums to preview Grid, Cover Flow & Now Playing";
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = [SILLibraryService sharedService].demoModeActive;
            sw.onTintColor = [SILTheme accentColor];
            [sw addTarget:self action:@selector(onTogglePreview:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = sw;
        }
    } else {
        cell.textLabel.text = @"Open Hardware & Audio Probe";
        cell.detailTextLabel.text = @"Verify ARMv7, libFLAC 1.3.4, Core Audio multi-codec, and 10-band NBandEQ";
        cell.textLabel.textColor = [SILTheme accentColor];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}

#pragma mark - Actions

- (void)onToggleWiFiServer:(UISwitch *)sw {
    if (sw.isOn) {
        NSString *dir = [SILFileImporter writableWiFiImportDirectory];
        NSError *err = nil;
        if ([self.wifiServer startWithUploadDirectory:dir error:&err]) {
            self.wifiStatusText = [NSString stringWithFormat:@"Open %@ in your browser (supports Tracks, Import Album, Import Playlist)", self.wifiServer.serverURLString];
        } else {
            sw.on = NO;
            self.wifiStatusText = err.localizedDescription ?: @"Failed to start Wi-Fi server";
        }
    } else {
        [self.wifiServer stop];
        self.wifiStatusText = @"Toggle ON for web upload (Tracks, Import Album, Import Playlist)";
    }
    [self.tableView reloadData];
}

- (void)onToggleAlwaysOn:(UISwitch *)sw {
    [SILLibraryService sharedService].alwaysOnScreen = sw.isOn;
}

- (void)onTogglePreview:(UISwitch *)sw {
    [[SILLibraryService sharedService] toggleDemoPreviewTracks:sw.isOn];
}

- (void)triggerLibraryScan {
    if ([SILLibraryService sharedService].demoModeActive) {
        [[SILLibraryService sharedService] toggleDemoPreviewTracks:NO];
    }
    self.scanning = YES;
    self.scanStatusText = @"Starting scan...";
    [self.tableView reloadData];

    __weak typeof(self) weakSelf = self;
    [[SILLibraryService sharedService] rescanLibraryWithProgress:^(NSInteger processed, NSInteger total, NSString *currentFile) {
        weakSelf.scanStatusText = [NSString stringWithFormat:@"Indexing %ld / %ld: %@", (long)processed, (long)total, currentFile];
        NSIndexPath *ip = [NSIndexPath indexPathForRow:1 inSection:0];
        if ([weakSelf.tableView cellForRowAtIndexPath:ip]) {
            [weakSelf.tableView reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone];
        }
    } completion:^(SILImportSummary *summary) {
        weakSelf.scanning = NO;
        weakSelf.scanStatusText = [NSString stringWithFormat:@"Indexed %ld files (%ld new/updated, %ld unchanged, %ld failed)",
                                   (long)summary.scannedFiles,
                                   (long)summary.addedOrUpdatedFiles,
                                   (long)summary.skippedUnchangedFiles,
                                   (long)summary.failedFiles];
        [weakSelf.tableView reloadData];
    }];
}

- (void)presentImportAlbumFlowFromCell:(UITableViewCell *)sourceCell {
    NSArray<NSString *> *dirs = [[SILFileImporter sharedImporter] discoverImportableDirectories];
    if (dirs.count == 0) {
        UIAlertController *emptyAlert = [UIAlertController alertControllerWithTitle:@"No Folders Found"
                                                                            message:@"Copy an album folder (with cover.jpg/png and audio files) into /var/mobile/Media/Silhouette/Music or use the Wi-Fi server's Import Album tab."
                                                                     preferredStyle:UIAlertControllerStyleAlert];
        [emptyAlert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:emptyAlert animated:YES completion:nil];
        return;
    }

    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Select Album Folder"
                                                                   message:@"Choose a folder inside USB / Documents Music"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    for (NSString *dirPath in dirs) {
        NSString *label = [NSString stringWithFormat:@"%@ (%@)", [dirPath lastPathComponent], [[dirPath stringByDeletingLastPathComponent] lastPathComponent]];
        [sheet addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [weakSelf promptMetadataAndImportAlbumDirectory:dirPath];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.sourceView = sourceCell ?: self.view;
        sheet.popoverPresentationController.sourceRect = sourceCell ? sourceCell.bounds : CGRectMake(self.view.bounds.size.width * 0.5, 160, 1, 1);
    }
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)promptMetadataAndImportAlbumDirectory:(NSString *)dirPath {
    NSString *defaultAlbum = [dirPath lastPathComponent];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Import Album"
                                                                   message:[NSString stringWithFormat:@"Folder: %@\nBlank fields preserve embedded track tags.", defaultAlbum]
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"Album Title";
        tf.text = defaultAlbum;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"Author / Artist (optional override)";
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"Year (e.g. 2015, optional)";
        tf.keyboardType = UIKeyboardTypeNumberPad;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"Star Rating (0 - 5, optional)";
        tf.keyboardType = UIKeyboardTypeNumberPad;
    }];

    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Import Album" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        if ([SILLibraryService sharedService].demoModeActive) {
            [[SILLibraryService sharedService] toggleDemoPreviewTracks:NO];
        }
        NSString *albName = alert.textFields[0].text;
        NSString *artName = alert.textFields[1].text;
        NSInteger year = [alert.textFields[2].text integerValue];
        NSInteger rating = [alert.textFields[3].text integerValue];
        rating = MAX(0, MIN(5, rating));

        weakSelf.batchStatusText = [NSString stringWithFormat:@"Importing album \"%@\"...", albName.length > 0 ? albName : defaultAlbum];
        [weakSelf.tableView reloadData];

        [[SILFileImporter sharedImporter] importAlbumDirectory:dirPath
                                                     albumName:albName
                                                    artistName:artName
                                                          year:year
                                                        rating:rating
                                                    completion:^(SILImportSummary *summary) {
            [[SILLibraryService sharedService] reloadLibraryFromDisk];
            weakSelf.batchStatusText = [NSString stringWithFormat:@"Imported album \"%@\" (%ld file(s) indexed, %ld failed)",
                                        albName.length > 0 ? albName : defaultAlbum,
                                        (long)summary.scannedFiles,
                                        (long)summary.failedFiles];
            [weakSelf.tableView reloadData];
        }];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)presentImportPlaylistFlowFromCell:(UITableViewCell *)sourceCell {
    NSArray<NSString *> *m3us = [[SILFileImporter sharedImporter] discoverM3UPlaylists];
    NSArray<NSString *> *dirs = [[SILFileImporter sharedImporter] discoverImportableDirectories];
    NSMutableArray<NSString *> *sources = [NSMutableArray array];
    [sources addObjectsFromArray:m3us];
    [sources addObjectsFromArray:dirs];

    if (sources.count == 0) {
        UIAlertController *emptyAlert = [UIAlertController alertControllerWithTitle:@"No Folders or M3U Files Found"
                                                                            message:@"Copy an .m3u/.m3u8 playlist or folder into /var/mobile/Media/Silhouette/Music, or use the Wi-Fi server's Import Playlist tab."
                                                                     preferredStyle:UIAlertControllerStyleAlert];
        [emptyAlert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:emptyAlert animated:YES completion:nil];
        return;
    }

    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Select Playlist Source"
                                                                   message:@"Choose an .m3u/.m3u8 playlist or folder"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    for (NSString *path in sources) {
        BOOL isM3U = ([[path.pathExtension lowercaseString] isEqualToString:@"m3u"] ||
                      [[path.pathExtension lowercaseString] isEqualToString:@"m3u8"]);
        NSString *prefix = isM3U ? @"[M3U] " : @"[Folder] ";
        NSString *title = [prefix stringByAppendingString:[path lastPathComponent]];
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            [weakSelf promptMetadataAndImportPlaylistPath:path];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.sourceView = sourceCell ?: self.view;
        sheet.popoverPresentationController.sourceRect = sourceCell ? sourceCell.bounds : CGRectMake(self.view.bounds.size.width * 0.5, 210, 1, 1);
    }
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)promptMetadataAndImportPlaylistPath:(NSString *)sourcePath {
    NSString *defaultName = [[sourcePath lastPathComponent] stringByDeletingPathExtension];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Import Playlist"
                                                                   message:[NSString stringWithFormat:@"Source: %@", [sourcePath lastPathComponent]]
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"Playlist Name";
        tf.text = defaultName;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"Star Rating for tracks (0 - 5, optional)";
        tf.keyboardType = UIKeyboardTypeNumberPad;
    }];

    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"Import Playlist" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        if ([SILLibraryService sharedService].demoModeActive) {
            [[SILLibraryService sharedService] toggleDemoPreviewTracks:NO];
        }
        NSString *plName = alert.textFields[0].text;
        NSInteger rating = [alert.textFields[1].text integerValue];
        rating = MAX(0, MIN(5, rating));

        weakSelf.batchStatusText = [NSString stringWithFormat:@"Importing playlist \"%@\"...", plName.length > 0 ? plName : defaultName];
        [weakSelf.tableView reloadData];

        [[SILFileImporter sharedImporter] importPlaylistFromPath:sourcePath
                                                    playlistName:plName
                                                          rating:rating
                                                      completion:^(SILImportSummary *summary, NSInteger playlistTrackCount) {
            [[SILLibraryService sharedService] reloadLibraryFromDisk];
            weakSelf.batchStatusText = [NSString stringWithFormat:@"Imported playlist \"%@\" (%ld tracks, %ld new)",
                                        plName.length > 0 ? plName : defaultName,
                                        (long)playlistTrackCount,
                                        (long)summary.addedOrUpdatedFiles];
            [weakSelf.tableView reloadData];
        }];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];
    if (indexPath.section == 3) {
        SILSpikeViewController *probe = [[SILSpikeViewController alloc] init];
        [self.navigationController pushViewController:probe animated:YES];
    } else if (indexPath.section == 0 && indexPath.row == 1) {
        [self triggerLibraryScan];
    } else if (indexPath.section == 0 && indexPath.row == 2) {
        [self presentImportAlbumFlowFromCell:cell];
    } else if (indexPath.section == 0 && indexPath.row == 3) {
        [self presentImportPlaylistFlowFromCell:cell];
    }
}

@end
