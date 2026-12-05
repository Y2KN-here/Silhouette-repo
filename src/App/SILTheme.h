#import <UIKit/UIKit.h>

@interface SILTheme : NSObject

+ (UIColor *)canvasBackgroundColor;
+ (UIColor *)sidebarBackgroundColor;
+ (UIColor *)surfaceColor;
+ (UIColor *)elevatedSilverColor;
+ (UIColor *)chromeTopHighlightColor;
+ (UIColor *)hairlineBorderColor;
+ (UIColor *)subtleSeparatorColor;
+ (UIColor *)primaryTextColor;
+ (UIColor *)secondaryTextColor;
+ (UIColor *)tertiaryTextColor;
+ (UIColor *)accentColor;
+ (UIColor *)selectedRowBackgroundColor;

+ (void)styleNavigationBar:(UINavigationBar *)navBar;
+ (void)applySilverCardStyleToView:(UIView *)view cornerRadius:(CGFloat)radius;
+ (void)applyArtworkFrameStyleToView:(UIView *)view cornerRadius:(CGFloat)radius;
+ (CAGradientLayer *)silverHeaderGradientWithBounds:(CGRect)bounds;
+ (CAGradientLayer *)silverSidebarGradientWithBounds:(CGRect)bounds;
+ (UIImage *)placeholderArtworkForTitle:(NSString *)title size:(CGSize)size;

@end
