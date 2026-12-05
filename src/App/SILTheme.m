#import "SILTheme.h"
#import <QuartzCore/QuartzCore.h>

@implementation SILTheme

+ (UIColor *)canvasBackgroundColor {
    return [UIColor colorWithRed:0.949 green:0.953 blue:0.961 alpha:1.0]; // #F2F3F5
}

+ (UIColor *)surfaceColor {
    return [UIColor colorWithRed:0.988 green:0.990 blue:0.994 alpha:1.0]; // #FCFCFE
}

+ (UIColor *)elevatedSilverColor {
    return [UIColor colorWithRed:0.898 green:0.906 blue:0.922 alpha:1.0]; // #E5E7EB
}

+ (UIColor *)hairlineBorderColor {
    return [UIColor colorWithRed:0.780 green:0.796 blue:0.824 alpha:1.0]; // #C7CBD2
}

+ (UIColor *)primaryTextColor {
    return [UIColor colorWithRed:0.110 green:0.118 blue:0.133 alpha:1.0]; // #1C1E22
}

+ (UIColor *)secondaryTextColor {
    return [UIColor colorWithRed:0.420 green:0.443 blue:0.486 alpha:1.0]; // #6B717C
}

+ (UIColor *)accentColor {
    return [UIColor colorWithRed:0.000 green:0.478 blue:1.000 alpha:1.0]; // Classic crisp iOS blue
}

+ (void)styleNavigationBar:(UINavigationBar *)navBar {
    navBar.translucent = NO;
    navBar.barTintColor = [UIColor colorWithRed:0.961 green:0.965 blue:0.973 alpha:1.0];
    navBar.tintColor = [self accentColor];
    navBar.titleTextAttributes = @{
        NSForegroundColorAttributeName: [self primaryTextColor],
        NSFontAttributeName: [UIFont systemFontOfSize:18.0 weight:UIFontWeightSemibold]
    };
}

+ (void)applySilverCardStyleToView:(UIView *)view cornerRadius:(CGFloat)radius {
    view.backgroundColor = [self surfaceColor];
    view.layer.cornerRadius = radius;
    view.layer.borderWidth = 1.0;
    view.layer.borderColor = [self hairlineBorderColor].CGColor;
    view.layer.shadowColor = [UIColor blackColor].CGColor;
    view.layer.shadowOpacity = 0.06f;
    view.layer.shadowRadius = 8.0f;
    view.layer.shadowOffset = CGSizeMake(0.0f, 2.0f);
}

+ (CAGradientLayer *)silverHeaderGradientWithBounds:(CGRect)bounds {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.frame = bounds;
    layer.colors = @[
        (id)[UIColor colorWithRed:0.985 green:0.988 blue:0.992 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.905 green:0.914 blue:0.929 alpha:1.0].CGColor
    ];
    layer.startPoint = CGPointMake(0.5, 0.0);
    layer.endPoint = CGPointMake(0.5, 1.0);
    return layer;
}

@end
