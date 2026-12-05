#import "SILTheme.h"
#import <QuartzCore/QuartzCore.h>

@implementation SILTheme

+ (UIColor *)canvasBackgroundColor {
    return [UIColor colorWithRed:0.945 green:0.953 blue:0.965 alpha:1.0]; // #F1F3F6
}

+ (UIColor *)sidebarBackgroundColor {
    return [UIColor colorWithRed:0.914 green:0.922 blue:0.937 alpha:1.0]; // #E9EBEF
}

+ (UIColor *)surfaceColor {
    return [UIColor colorWithRed:0.992 green:0.994 blue:0.998 alpha:1.0]; // #FDFDFE
}

+ (UIColor *)elevatedSilverColor {
    return [UIColor colorWithRed:0.890 green:0.902 blue:0.918 alpha:1.0]; // #E3E6EA
}

+ (UIColor *)chromeTopHighlightColor {
    return [UIColor colorWithWhite:1.0 alpha:0.85];
}

+ (UIColor *)hairlineBorderColor {
    return [UIColor colorWithRed:0.765 green:0.784 blue:0.816 alpha:1.0]; // #C3C8D0
}

+ (UIColor *)subtleSeparatorColor {
    return [UIColor colorWithRed:0.847 green:0.863 blue:0.890 alpha:1.0]; // #D8DCE3
}

+ (UIColor *)primaryTextColor {
    return [UIColor colorWithRed:0.098 green:0.106 blue:0.122 alpha:1.0]; // #191B1F
}

+ (UIColor *)secondaryTextColor {
    return [UIColor colorWithRed:0.396 green:0.424 blue:0.471 alpha:1.0]; // #656C78
}

+ (UIColor *)tertiaryTextColor {
    return [UIColor colorWithRed:0.557 green:0.584 blue:0.627 alpha:1.0]; // #8E95A0
}

+ (UIColor *)accentColor {
    return [UIColor colorWithRed:0.000 green:0.478 blue:1.000 alpha:1.0]; // #007AFF
}

+ (UIColor *)selectedRowBackgroundColor {
    return [UIColor colorWithRed:0.000 green:0.478 blue:1.000 alpha:0.11];
}

+ (void)styleNavigationBar:(UINavigationBar *)navBar {
    navBar.translucent = NO;
    navBar.barTintColor = [UIColor colorWithRed:0.957 green:0.961 blue:0.973 alpha:1.0];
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

+ (void)applyArtworkFrameStyleToView:(UIView *)view cornerRadius:(CGFloat)radius {
    view.backgroundColor = [self elevatedSilverColor];
    view.layer.cornerRadius = radius;
    view.layer.borderWidth = 1.0;
    view.layer.borderColor = [self hairlineBorderColor].CGColor;
    view.layer.shadowColor = [UIColor blackColor].CGColor;
    view.layer.shadowOpacity = 0.14f;
    view.layer.shadowRadius = 10.0f;
    view.layer.shadowOffset = CGSizeMake(0.0f, 4.0f);
}

+ (CAGradientLayer *)silverHeaderGradientWithBounds:(CGRect)bounds {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.frame = bounds;
    layer.colors = @[
        (id)[UIColor colorWithRed:0.992 green:0.994 blue:0.998 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.902 green:0.914 blue:0.933 alpha:1.0].CGColor
    ];
    layer.startPoint = CGPointMake(0.5, 0.0);
    layer.endPoint = CGPointMake(0.5, 1.0);
    return layer;
}

+ (CAGradientLayer *)silverSidebarGradientWithBounds:(CGRect)bounds {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.frame = bounds;
    layer.colors = @[
        (id)[UIColor colorWithRed:0.945 green:0.953 blue:0.965 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.886 green:0.898 blue:0.918 alpha:1.0].CGColor
    ];
    layer.startPoint = CGPointMake(0.0, 0.0);
    layer.endPoint = CGPointMake(0.0, 1.0);
    return layer;
}

+ (UIImage *)placeholderArtworkForTitle:(NSString *)title size:(CGSize)size {
    static NSCache *cache = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [[NSCache alloc] init];
        cache.countLimit = 16;
    });

    NSString *initial = title.length > 0 ? [[title substringToIndex:1] uppercaseString] : @"♪";
    NSString *key = [NSString stringWithFormat:@"%@-%dx%d", initial, (int)size.width, (int)size.height];
    UIImage *cached = [cache objectForKey:key];
    if (cached) {
        return cached;
    }

    UIGraphicsBeginImageContextWithOptions(size, YES, 1.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGFloat locations[2] = {0.0, 1.0};
    NSArray *colors = @[
        (id)[UIColor colorWithRed:0.94 green:0.95 blue:0.97 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.81 green:0.84 blue:0.89 alpha:1.0].CGColor
    ];
    CGGradientRef gradient = CGGradientCreateWithColors(space, (__bridge CFArrayRef)colors, locations);
    CGContextDrawLinearGradient(ctx, gradient, CGPointZero, CGPointMake(0, size.height), 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(space);

    // Subtle concentric vinyl/iPod ring motif
    CGRect ringRect = CGRectInset(CGRectMake(0, 0, size.width, size.height), size.width * 0.16, size.height * 0.16);
    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.65].CGColor);
    CGContextSetLineWidth(ctx, MAX(1.5, size.width * 0.015));
    CGContextStrokeEllipseInRect(ctx, ringRect);

    UIFont *font = [UIFont systemFontOfSize:MAX(16.0, size.width * 0.30) weight:UIFontWeightLight];
    NSDictionary *attrs = @{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: [UIColor colorWithRed:0.35 green:0.40 blue:0.48 alpha:0.9]
    };
    CGSize textSize = [initial sizeWithAttributes:attrs];
    CGPoint textOrigin = CGPointMake((size.width - textSize.width) * 0.5, (size.height - textSize.height) * 0.5);
    [initial drawAtPoint:textOrigin withAttributes:attrs];

    UIImage *result = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    if (result) {
        [cache setObject:result forKey:key];
    }
    return result;
}

@end
