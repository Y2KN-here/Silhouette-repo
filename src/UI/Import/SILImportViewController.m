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
    self.scanStatusText = @"Tap to scan USB & Documents folders for .flac files";
    self.wifiStatusText = @"Toggle ON to upload .flac files from your Windows 11 browser";
    self.wifiServer = [[SILWiFiUploadServer alloc] init];

    __weak typeof(self) weakSelf = self;
    self.wifiServer.onUploadCompleted = ^(NSInteger filesSaved) {
        weakSelf.wifiStatusText = [NSString stringWithFormat:@"Received %ld FLAC file(s); indexing...", (long)filesSaved];
        [weakSelf.tableView reloadData];
        [weakSelf triggerLibraryScan];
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

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (section == 0) ? 2 : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"USB Music Import (Windows 11)";
        case 1: return @"Wi-Fi Upload Server (Optional)";
        case 2: return @"UI Preview Mode";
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

    if (indexPath.section == 0 && indexPath.row == 0) {
        cell.textLabel.text = @"USB Music Folder";
        cell.detailTextLabel.text = @"/var/mobile/Media/Silhouette/Music (copy FLAC folders from Windows via AFC / iFunBox / OpenSSH)";
    } else if (indexPath.section == 0 && indexPath.row == 1) {
        cell.textLabel.text = self.scanning ? @"Scanning FLAC Library..." : @"Scan USB & Documents Folders";
        cell.detailTextLabel.text = self.scanStatusText;
        cell.textLabel.textColor = [SILTheme accentColor];
        cell.accessoryType = self.scanning ? UITableViewCellAccessoryNone : UITableViewCellAccessoryDisclosureIndicator;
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
        cell.textLabel.text = @"UI Preview Albums";
        cell.detailTextLabel.text = @"Populate sample albums to preview Grid, Cover Flow & Now Playing";
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = [SILLibraryService sharedService].demoModeActive;
        sw.onTintColor = [SILTheme accentColor];
        [sw addTarget:self action:@selector(onTogglePreview:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
    } else {
        cell.textLabel.text = @"Open Hardware & Audio Probe";
        cell.detailTextLabel.text = @"Verify ARMv7, libFLAC 1.3.4 static link, and 440 Hz AUGraph + NBandEQ";
        cell.textLabel.textColor = [SILTheme accentColor];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}

- (void)onToggleWiFiServer:(UISwitch *)sw {
    if (sw.isOn) {
        NSString *dir = [[SILFileImporter primaryUSBMusicDirectory] stringByAppendingPathComponent:@"WiFi-Import"];
        NSError *err = nil;
        if ([self.wifiServer startWithUploadDirectory:dir error:&err]) {
            self.wifiStatusText = [NSString stringWithFormat:@"Open %@ in Windows 11 browser on the same Wi-Fi", self.wifiServer.serverURLString];
        } else {
            sw.on = NO;
            self.wifiStatusText = err.localizedDescription ?: @"Failed to start Wi-Fi server";
        }
    } else {
        [self.wifiServer stop];
        self.wifiStatusText = @"Toggle ON to upload .flac files from your Windows 11 browser";
    }
    [self.tableView reloadData];
}

- (void)onTogglePreview:(UISwitch *)sw {
    [[SILLibraryService sharedService] toggleDemoPreviewTracks:sw.isOn];
}

- (void)triggerLibraryScan {
    if (self.scanning) return;
    self.scanning = YES;
    self.scanStatusText = @"Starting scan...";
    [self.tableView reloadData];

    __weak typeof(self) weakSelf = self;
    [[SILLibraryService sharedService] rescanLibraryWithProgress:^(NSInteger processed, NSInteger total, NSString *currentFile) {
        weakSelf.scanStatusText = [NSString stringWithFormat:@"Indexing %ld / %ld: %@", (long)processed, (long)total, currentFile];
        [weakSelf.tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:1 inSection:0]] withRowAnimation:UITableViewRowAnimationNone];
    } completion:^(SILImportSummary *summary) {
        weakSelf.scanning = NO;
        weakSelf.scanStatusText = [NSString stringWithFormat:@"Indexed %ld files (%ld new/updated, %ld unchanged)",
                                   (long)summary.scannedFiles,
                                   (long)summary.addedOrUpdatedFiles,
                                   (long)summary.skippedUnchangedFiles];
        [weakSelf.tableView reloadData];
    }];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 3) {
        SILSpikeViewController *probe = [[SILSpikeViewController alloc] init];
        [self.navigationController pushViewController:probe animated:YES];
    } else if (indexPath.section == 0 && indexPath.row == 1) {
        [self triggerLibraryScan];
    }
}

@end
