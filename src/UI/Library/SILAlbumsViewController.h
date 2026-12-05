#import <UIKit/UIKit.h>

@interface SILAlbumsViewController : UIViewController
@property (copy, nonatomic) void (^onOpenImportRequested)(void);
@end
