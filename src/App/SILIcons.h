#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, SILIconType) {
    SILIconPlay = 0,
    SILIconPause,
    SILIconPrevious,
    SILIconNext,
    SILIconShuffle,
    SILIconRepeat,
    SILIconAlbums,
    SILIconArtists,
    SILIconCoverFlow,
    SILIconRecent,
    SILIconPlaylists,
    SILIconQueue,
    SILIconEqualizer,
    SILIconImport,
    SILIconChevronDown,
    SILIconStarFilled,
    SILIconStarEmpty
};

@interface SILIcons : NSObject
+ (UIImage *)icon:(SILIconType)type size:(CGFloat)size color:(UIColor *)color;
@end
