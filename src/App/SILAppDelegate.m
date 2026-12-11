#import "SILAppDelegate.h"
#import "SILRootViewController.h"
#import "SILTheme.h"
#import "Library/SILLibraryService.h"

@implementation SILAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    [[SILLibraryService sharedService] initializeStorageAndReload];
    [[SILLibraryService sharedService] rescanLibraryWithProgress:nil completion:nil];
    [application beginReceivingRemoteControlEvents];

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [SILTheme canvasBackgroundColor];

    SILRootViewController *rootVC = [[SILRootViewController alloc] init];
    self.window.rootViewController = rootVC;
    [self.window makeKeyAndVisible];
    return YES;
}

- (void)remoteControlReceivedWithEvent:(UIEvent *)event {
    if (event.type != UIEventTypeRemoteControl) return;
    SILLibraryService *svc = [SILLibraryService sharedService];
    switch (event.subtype) {
        case UIEventSubtypeRemoteControlPlay:
            if (!svc.isPlaying) [svc togglePlayPause];
            break;
        case UIEventSubtypeRemoteControlPause:
            if (svc.isPlaying) [svc togglePlayPause];
            break;
        case UIEventSubtypeRemoteControlTogglePlayPause:
            [svc togglePlayPause];
            break;
        case UIEventSubtypeRemoteControlNextTrack:
            [svc nextTrack];
            break;
        case UIEventSubtypeRemoteControlPreviousTrack:
            [svc previousTrack];
            break;
        default:
            break;
    }
}

@end
