#import <UIKit/UIKit.h>

@interface SILTheme : NSObject

+ (UIColor *)canvasBackgroundColor;
+ (UIColor *)sidebarBackgroundColor;
+ (UIColor *)surfaceColor;
+ (UIColor *)elevatedSilverColor;
+ (UIColor *)chromeTopHighlightColor;
+ (UIColor *)hairlineBorderColor;
+ (UIColor *)darkSteelBorderColor;
+ (UIColor *)subtleSeparatorColor;
+ (UIColor *)primaryTextColor;
+ (UIColor *)secondaryTextColor;
+ (UIColor *)tertiaryTextColor;
+ (UIColor *)accentColor;
+ (UIColor *)selectedRowBackgroundColor;

+ (UIFont *)boldFontOfSize:(CGFloat)size;
+ (UIFont *)mediumFontOfSize:(CGFloat)size;
+ (UIFont *)regularFontOfSize:(CGFloat)size;

+ (void)styleNavigationBar:(UINavigationBar *)navBar;
+ (void)applySilverCardStyleToView:(UIView *)view cornerRadius:(CGFloat)radius;
+ (void)applyArtworkFrameStyleToView:(UIView *)view cornerRadius:(CGFloat)radius;
+ (void)applyGlossySilverButton:(UIButton *)button cornerRadius:(CGFloat)radius;
+ (void)applyGlossyAccentButton:(UIButton *)button accentColor:(UIColor *)accent cornerRadius:(CGFloat)radius;
+ (void)applyEmbossedLabelStyle:(UILabel *)label;

+ (CAGradientLayer *)silverHeaderGradientWithBounds:(CGRect)bounds;
+ (CAGradientLayer *)brushedAluminumGradientWithBounds:(CGRect)bounds;
+ (CAGradientLayer *)silverSidebarGradientWithBounds:(CGRect)bounds;
+ (UIColor *)steelTextureColor;
+ (UIColor *)recessedWellColor;
+ (UIImage *)brushedSteelPatternImage;
+ (void)applyRecessedWellStyleToView:(UIView *)view cornerRadius:(CGFloat)radius;
+ (CAGradientLayer *)classicAwningGradientWithBounds:(CGRect)bounds;
+ (CAGradientLayer *)classicDarkGlossyBarGradientWithBounds:(CGRect)bounds;
+ (CAGradientLayer *)classicAquaSelectionGradientWithBounds:(CGRect)bounds;
+ (UIImage *)classicDarkBarButtonBackground;
+ (UIImage *)classicSilverBarButtonBackground;
+ (UIImage *)placeholderArtworkForTitle:(NSString *)title size:(CGSize)size;
+ (UIImage *)reflectionImageForImage:(UIImage *)image heightRatio:(CGFloat)ratio;

@end
