#import "SILAppDelegate.h"
#import "SILSpikeViewController.h"
#import "SILTheme.h"

@implementation SILAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [SILTheme canvasBackgroundColor];

    SILSpikeViewController *rootVC = [[SILSpikeViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:rootVC];
    [SILTheme styleNavigationBar:nav.navigationBar];

    self.window.rootViewController = nav;
    [self.window makeKeyAndVisible];
    return YES;
}

@end
