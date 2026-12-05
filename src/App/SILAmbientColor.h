#import <UIKit/UIKit.h>

@interface SILAmbientPalette : NSObject
@property (strong, nonatomic) UIColor *primaryTint;
@property (strong, nonatomic) UIColor *softGlowColor;
@property (strong, nonatomic) UIColor *deepAmbientColor;
@end

@interface SILAmbientColor : NSObject
+ (SILAmbientPalette *)paletteForImage:(UIImage *)image;
+ (SILAmbientPalette *)defaultSilverPalette;
@end
