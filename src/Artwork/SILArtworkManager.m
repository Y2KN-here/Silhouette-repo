#import "SILArtworkManager.h"
#import "App/SILTheme.h"
#import <ImageIO/ImageIO.h>

@interface SILArtworkManager ()
@property (copy, nonatomic) NSString *cacheDirectory;
@property (strong, nonatomic) NSCache *memoryCache;
@end

@implementation SILArtworkManager

+ (instancetype)sharedManager {
    static SILArtworkManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SILArtworkManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _memoryCache = [[NSCache alloc] init];
        _memoryCache.totalCostLimit = 20 * 1024 * 1024; // 20 MB cap for 512 MB iPad 2
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(clearMemoryCache)
                                                     name:UIApplicationDidReceiveMemoryWarningNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)configureCacheDirectory:(NSString *)cacheDir {
    self.cacheDirectory = cacheDir;
    [[NSFileManager defaultManager] createDirectoryAtPath:cacheDir withIntermediateDirectories:YES attributes:nil error:nil];
}

- (void)clearMemoryCache {
    [self.memoryCache removeAllObjects];
}

- (NSString *)fnv1aHexForData:(NSData *)data {
    const uint8_t *bytes = (const uint8_t *)data.bytes;
    NSUInteger len = data.length;
    uint64_t h1 = 14695981039346656037ULL;
    uint64_t h2 = 1099511628211ULL;
    for (NSUInteger i = 0; i < len; i++) {
        h1 ^= bytes[i];
        h1 *= 1099511628211ULL;
        h2 += bytes[i] * (i + 1);
        h2 ^= (h2 >> 13);
    }
    return [NSString stringWithFormat:@"%016llx%08llx", h1, (unsigned long long)(h2 & 0xffffffffULL)];
}

- (NSInteger)tierPixelSizeForTargetSize:(CGSize)targetSize {
    CGFloat maxDim = MAX(targetSize.width, targetSize.height);
    if (maxDim <= 190.0) return 180;
    if (maxDim <= 330.0) return 320;
    return 480;
}

- (NSString *)pathForHash:(NSString *)hash tier:(NSInteger)tier {
    if (self.cacheDirectory.length == 0 || hash.length == 0) return nil;
    return [self.cacheDirectory stringByAppendingPathComponent:[NSString stringWithFormat:@"%@_%ld.jpg", hash, (long)tier]];
}

- (NSString *)storeArtworkDataIfNeeded:(NSData *)rawImageData {
    if (rawImageData.length == 0 || self.cacheDirectory.length == 0) return @"";

    NSString *hash = [self fnv1aHexForData:rawImageData];
    NSString *checkPath = [self pathForHash:hash tier:180];
    if ([[NSFileManager defaultManager] fileExistsAtPath:checkPath]) {
        return hash;
    }

    CGImageSourceRef src = CGImageSourceCreateWithData((__bridge CFDataRef)rawImageData, NULL);
    if (!src) return @"";

    NSArray<NSNumber *> *tiers = @[@180, @320, @480];
    for (NSNumber *tierNum in tiers) {
        NSInteger px = tierNum.integerValue;
        NSDictionary *opts = @{
            (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
            (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
            (id)kCGImageSourceThumbnailMaxPixelSize: @(px)
        };
        CGImageRef thumb = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)opts);
        if (thumb) {
            NSString *outPath = [self pathForHash:hash tier:px];
            NSURL *outURL = [NSURL fileURLWithPath:outPath];
            CGImageDestinationRef dest = CGImageDestinationCreateWithURL((__bridge CFURLRef)outURL, CFSTR("public.jpeg"), 1, NULL);
            if (dest) {
                NSDictionary *jpgProps = @{(id)kCGImageDestinationLossyCompressionQuality: @0.86};
                CGImageDestinationAddImage(dest, thumb, (__bridge CFDictionaryRef)jpgProps);
                CGImageDestinationFinalize(dest);
                CFRelease(dest);
            }
            CGImageRelease(thumb);
        }
    }

    CFRelease(src);
    return hash;
}

- (UIImage *)artworkForHash:(NSString *)artworkHash
              fallbackTitle:(NSString *)title
                       size:(CGSize)targetSize {
    if (artworkHash.length == 0) {
        return [SILTheme placeholderArtworkForTitle:title size:targetSize];
    }

    NSInteger tier = [self tierPixelSizeForTargetSize:targetSize];
    NSString *memKey = [NSString stringWithFormat:@"%@_%ld", artworkHash, (long)tier];
    UIImage *cached = [self.memoryCache objectForKey:memKey];
    if (cached) {
        return cached;
    }

    NSString *filePath = [self pathForHash:artworkHash tier:tier];
    if (filePath.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:filePath]) {
        UIImage *img = [UIImage imageWithContentsOfFile:filePath];
        if (img) {
            NSUInteger cost = (NSUInteger)(img.size.width * img.size.height * 4);
            [self.memoryCache setObject:img forKey:memKey cost:cost];
            return img;
        }
    }

    return [SILTheme placeholderArtworkForTitle:title size:targetSize];
}

@end
