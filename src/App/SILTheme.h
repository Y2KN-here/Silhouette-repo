#import <UIKit/UIKit.h>

@interface SILTheme : NSObject

+ (UIColor *)canvasBackgroundColor;
+ (UIColor *)surfaceColor;
+ (UIColor *)elevatedSilverColor;
+ (UIColor *)hairlineBorderColor;
+ (UIColor *)primaryTextColor;
+ (UIColor *)secondaryTextColor;
+ (UIColor *)accentColor;

+ (void)styleNavigationBar:(UINavigationBar *)navBar;
+ (void)applySilverCardStyleToView:(UIView *)view cornerRadius:(CGFloat)radius;
+ (CAGradientLayer *)silverHeaderGradientWithBounds:(CGRect)bounds;

@end
