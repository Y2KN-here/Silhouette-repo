#import <UIKit/UIKit.h>

@interface SILNowPlayingViewController : UIViewController
@property (copy, nonatomic) void (^onOpenQueue)(void);
@property (copy, nonatomic) void (^onOpenEqualizer)(void);
@end
