#import "SILImportViewController.h"
#import "App/SILTheme.h"
#import "App/SILSpikeViewController.h"
#import "Library/SILLibraryService.h"

@interface SILImportViewController () <UITableViewDataSource, UITableViewDelegate>
@property (strong, nonatomic) UITableView *tableView;
@end

@implementation SILImportViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Import Music";
    self.view.backgroundColor = [SILTheme canvasBackgroundColor];

    _tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleGrouped];
    _tableView.translatesAutoresizingMaskIntoConstraints = NO;
    _tableView.backgroundColor = [SILTheme canvasBackgroundColor];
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
    switch (section) {
        case 0: return 2;
        case 1: return 1;
        case 2: return 1;
        default: return 1;
    }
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
        cell.textLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
        cell.textLabel.textColor = [SILTheme primaryTextColor];
        cell.detailTextLabel.font = [UIFont systemFontOfSize:12.5];
        cell.detailTextLabel.textColor = [SILTheme secondaryTextColor];
        cell.detailTextLabel.numberOfLines = 0;
    }
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    if (indexPath.section == 0 && indexPath.row == 0) {
        cell.textLabel.text = @"USB Music Folder";
        cell.detailTextLabel.text = @"/var/mobile/Media/Silhouette/Music (copy FLAC folders from Windows via AFC / iFunBox / OpenSSH)";
    } else if (indexPath.section == 0 && indexPath.row == 1) {
        cell.textLabel.text = @"Scan USB & Documents Folders";
        cell.detailTextLabel.text = @"Metadata & artwork indexing arrives in Phase 3";
        cell.textLabel.textColor = [SILTheme accentColor];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else if (indexPath.section == 1) {
        cell.textLabel.text = @"Start Local Wi-Fi Import Server";
        cell.detailTextLabel.text = @"Browser drag-and-drop FLAC uploader arrives in Phase 6";
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else if (indexPath.section == 2) {
        cell.textLabel.text = @"UI Preview Albums";
        cell.detailTextLabel.text = @"Populate sample albums to preview Grid, Cover Flow & Now Playing";
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = [SILLibraryService sharedService].demoModeActive;
        sw.onTintColor = [SILTheme accentColor];
        [sw addTarget:self action:@selector(onTogglePreview:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
    } else {
        cell.textLabel.text = @"Open Phase 1 Audio & Hardware Probe";
        cell.detailTextLabel.text = @"Verify ARMv7, libFLAC 1.3.4 static link, and 440 Hz AUGraph + NBandEQ";
        cell.textLabel.textColor = [SILTheme accentColor];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}

- (void)onTogglePreview:(UISwitch *)sw {
    [[SILLibraryService sharedService] toggleDemoPreviewTracks:sw.isOn];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 3) {
        SILSpikeViewController *probe = [[SILSpikeViewController alloc] init];
        [self.navigationController pushViewController:probe animated:YES];
    } else if ((indexPath.section == 0 && indexPath.row == 1) || indexPath.section == 1) {
        NSString *msg = (indexPath.section == 0)
            ? @"FLAC metadata & artwork indexing will be wired in Phase 3."
            : @"Local Wi-Fi HTTP upload server will be wired in Phase 6.";
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Coming in Next Phase"
                                                                       message:msg
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}

@end
