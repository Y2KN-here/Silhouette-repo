#import <UIKit/UIKit.h>

@interface SILArtworkManager : NSObject

+ (instancetype)sharedManager;
- (void)configureCacheDirectory:(NSString *)cacheDir;

// Stores downsampled disk tiers (180, 320, 480) and returns deterministic artwork hash.
- (NSString *)storeArtworkDataIfNeeded:(NSData *)rawImageData;

// Returns cached or disk-loaded thumbnail at the nearest tier, or placeholder if absent.
- (UIImage *)artworkForHash:(NSString *)artworkHash
              fallbackTitle:(NSString *)title
                       size:(CGSize)targetSize;

- (void)clearMemoryCache;

@end
