#import "SILAppDelegate.h"
#import "SILRootViewController.h"
#import "SILTheme.h"

@implementation SILAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [SILTheme canvasBackgroundColor];

    SILRootViewController *rootVC = [[SILRootViewController alloc] init];
    self.window.rootViewController = rootVC;
    [self.window makeKeyAndVisible];
    return YES;
}

@end
