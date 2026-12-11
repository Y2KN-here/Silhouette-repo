#import "SILTheme.h"
#import <QuartzCore/QuartzCore.h>

@implementation SILTheme

+ (UIColor *)canvasBackgroundColor {
    return [UIColor colorWithRed:0.898 green:0.906 blue:0.922 alpha:1.0]; // Classic silver-linen canvas #E5E7EB
}

+ (UIColor *)sidebarBackgroundColor {
    return [UIColor colorWithRed:0.835 green:0.851 blue:0.875 alpha:1.0]; // Brushed aluminum #D5D9DF
}

+ (UIColor *)surfaceColor {
    return [UIColor colorWithRed:0.976 green:0.980 blue:0.988 alpha:1.0]; // #F9FAFC
}

+ (UIColor *)elevatedSilverColor {
    return [UIColor colorWithRed:0.855 green:0.871 blue:0.894 alpha:1.0]; // #DADEE4
}

+ (UIColor *)chromeTopHighlightColor {
    return [UIColor colorWithWhite:1.0 alpha:0.92];
}

+ (UIColor *)hairlineBorderColor {
    return [UIColor colorWithRed:0.659 green:0.682 blue:0.722 alpha:1.0]; // #A8AEB8
}

+ (UIColor *)darkSteelBorderColor {
    return [UIColor colorWithRed:0.490 green:0.518 blue:0.565 alpha:1.0]; // #7D8490
}

+ (UIColor *)subtleSeparatorColor {
    return [UIColor colorWithRed:0.784 green:0.804 blue:0.835 alpha:1.0]; // #C8CDD5
}

+ (UIColor *)primaryTextColor {
    return [UIColor colorWithRed:0.110 green:0.122 blue:0.145 alpha:1.0]; // #1C1F25
}

+ (UIColor *)secondaryTextColor {
    return [UIColor colorWithRed:0.329 green:0.357 blue:0.404 alpha:1.0]; // #545B67
}

+ (UIColor *)tertiaryTextColor {
    return [UIColor colorWithRed:0.478 green:0.506 blue:0.553 alpha:1.0]; // #7A818D
}

+ (UIColor *)accentColor {
    return [UIColor colorWithRed:0.118 green:0.396 blue:0.784 alpha:1.0]; // Classic Apple aqua-cobalt #1E65C8
}

+ (UIColor *)selectedRowBackgroundColor {
    return [UIColor colorWithRed:0.149 green:0.416 blue:0.808 alpha:0.16];
}

+ (UIFont *)boldFontOfSize:(CGFloat)size {
    return [UIFont fontWithName:@"HelveticaNeue-Bold" size:size] ?: [UIFont boldSystemFontOfSize:size];
}

+ (UIFont *)mediumFontOfSize:(CGFloat)size {
    return [UIFont fontWithName:@"HelveticaNeue-Medium" size:size] ?: [UIFont systemFontOfSize:size];
}

+ (UIFont *)regularFontOfSize:(CGFloat)size {
    return [UIFont fontWithName:@"HelveticaNeue" size:size] ?: [UIFont systemFontOfSize:size];
}

+ (UIImage *)metallicBarBackgroundImageForHeight:(CGFloat)height {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(4.0, height), YES, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat locs[4] = {0.0, 0.48, 0.50, 1.0};
    NSArray *colors = @[
        (id)[UIColor colorWithRed:0.961 green:0.969 blue:0.980 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.863 green:0.878 blue:0.902 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.816 green:0.835 blue:0.867 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.753 green:0.776 blue:0.816 alpha:1.0].CGColor
    ];
    CGGradientRef grad = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, locs);
    CGContextDrawLinearGradient(ctx, grad, CGPointZero, CGPointMake(0.0, height), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    // Bright top bevel + dark steel bottom border
    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.9].CGColor);
    CGContextFillRect(ctx, CGRectMake(0.0, 0.0, 4.0, 1.0));
    CGContextSetFillColorWithColor(ctx, [self darkSteelBorderColor].CGColor);
    CGContextFillRect(ctx, CGRectMake(0.0, height - 1.0, 4.0, 1.0));

    UIImage *img = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsMake(1, 0, 1, 0)];
    UIGraphicsEndImageContext();
    return img;
}

+ (void)styleNavigationBar:(UINavigationBar *)navBar {
    navBar.translucent = NO;
    [navBar setBackgroundImage:[self metallicBarBackgroundImageForHeight:44.0] forBarMetrics:UIBarMetricsDefault];
    if ([navBar respondsToSelector:@selector(setShadowImage:)]) {
        navBar.shadowImage = [[UIImage alloc] init];
    }
    navBar.tintColor = [UIColor colorWithRed:0.78 green:0.80 blue:0.84 alpha:1.0];

    NSDictionary *attrs = @{
        UITextAttributeTextColor: [self primaryTextColor],
        UITextAttributeFont: [self boldFontOfSize:18.0],
        UITextAttributeTextShadowColor: [UIColor colorWithWhite:1.0 alpha:0.85],
        UITextAttributeTextShadowOffset: [NSValue valueWithUIOffset:UIOffsetMake(0.0, 1.0)]
    };
    navBar.titleTextAttributes = attrs;
}

+ (void)applySilverCardStyleToView:(UIView *)view cornerRadius:(CGFloat)radius {
    view.backgroundColor = [self surfaceColor];
    view.layer.cornerRadius = MIN(radius, 6.0);
    view.layer.borderWidth = 1.0;
    view.layer.borderColor = [self hairlineBorderColor].CGColor;
    view.layer.shadowColor = [UIColor blackColor].CGColor;
    view.layer.shadowOpacity = 0.10f;
    view.layer.shadowRadius = 2.0f;
    view.layer.shadowOffset = CGSizeMake(0.0f, 1.0f);
}

+ (void)applyArtworkFrameStyleToView:(UIView *)view cornerRadius:(CGFloat)radius {
    view.backgroundColor = [self elevatedSilverColor];
    view.layer.cornerRadius = MIN(radius, 2.0);
    view.layer.borderWidth = 1.0;
    view.layer.borderColor = [UIColor colorWithWhite:0.0 alpha:0.35].CGColor;
    view.layer.shadowColor = [UIColor blackColor].CGColor;
    view.layer.shadowOpacity = 0.25f;
    view.layer.shadowRadius = 4.0f;
    view.layer.shadowOffset = CGSizeMake(0.0f, 2.0f);
}

+ (void)applyGlossySilverButton:(UIButton *)button cornerRadius:(CGFloat)radius {
    button.layer.cornerRadius = MIN(radius, 5.0);
    button.layer.borderWidth = 0.0;
    button.layer.shadowOpacity = 0.0f;
    button.backgroundColor = [UIColor clearColor];
    [button setBackgroundImage:[self classicSilverBarButtonBackground] forState:UIControlStateNormal];
    [button setTitleColor:[self primaryTextColor] forState:UIControlStateNormal];
    [button setTitleShadowColor:[UIColor colorWithWhite:1.0 alpha:0.85] forState:UIControlStateNormal];
    button.titleLabel.shadowOffset = CGSizeMake(0.0, 1.0);
}

+ (void)applyGlossyAccentButton:(UIButton *)button accentColor:(UIColor *)accent cornerRadius:(CGFloat)radius {
    button.layer.cornerRadius = MIN(radius, 5.0);
    button.layer.borderWidth = 1.0;
    button.layer.borderColor = [UIColor colorWithRed:0.10 green:0.31 blue:0.62 alpha:1.0].CGColor;
    button.layer.shadowColor = [UIColor blackColor].CGColor;
    button.layer.shadowOpacity = 0.18f;
    button.layer.shadowRadius = 1.5f;
    button.layer.shadowOffset = CGSizeMake(0.0f, 1.0f);
    button.backgroundColor = accent ?: [self accentColor];
    [button setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [button setTitleShadowColor:[UIColor colorWithWhite:0.0 alpha:0.45] forState:UIControlStateNormal];
    button.titleLabel.shadowOffset = CGSizeMake(0.0, -1.0);
}

+ (void)applyEmbossedLabelStyle:(UILabel *)label {
    label.shadowColor = [UIColor colorWithWhite:1.0 alpha:0.85];
    label.shadowOffset = CGSizeMake(0.0, 1.0);
}

+ (CAGradientLayer *)silverHeaderGradientWithBounds:(CGRect)bounds {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.frame = bounds;
    layer.colors = @[
        (id)[UIColor colorWithRed:0.973 green:0.980 blue:0.988 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.875 green:0.890 blue:0.914 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.824 green:0.843 blue:0.875 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.765 green:0.788 blue:0.824 alpha:1.0].CGColor
    ];
    layer.locations = @[@0.0, @0.49, @0.51, @1.0];
    layer.startPoint = CGPointMake(0.5, 0.0);
    layer.endPoint = CGPointMake(0.5, 1.0);
    return layer;
}

+ (CAGradientLayer *)brushedAluminumGradientWithBounds:(CGRect)bounds {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.frame = bounds;
    layer.colors = @[
        (id)[UIColor colorWithRed:0.922 green:0.933 blue:0.949 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.835 green:0.851 blue:0.878 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.875 green:0.886 blue:0.910 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.796 green:0.816 blue:0.847 alpha:1.0].CGColor
    ];
    layer.locations = @[@0.0, @0.38, @0.68, @1.0];
    layer.startPoint = CGPointMake(0.0, 0.0);
    layer.endPoint = CGPointMake(0.0, 1.0);
    return layer;
}

+ (UIColor *)steelTextureColor {
    return [UIColor colorWithPatternImage:[self brushedSteelPatternImage]];
}

+ (UIColor *)recessedWellColor {
    return [UIColor colorWithRed:0.843 green:0.859 blue:0.882 alpha:1.0];
}

+ (UIImage *)brushedSteelPatternImage {
    static UIImage *tile = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        const int w = 128;
        const int h = 128;
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(w, h), YES, 1.0);
        CGContextRef ctx = UIGraphicsGetCurrentContext();

        // Base brushed light-grey aluminum
        CGContextSetFillColorWithColor(ctx, [UIColor colorWithRed:0.867 green:0.878 blue:0.898 alpha:1.0].CGColor);
        CGContextFillRect(ctx, CGRectMake(0, 0, w, h));

        // Subtle satin-aluminum micro-grain (no high-contrast horizontal scroll banding)
        uint32_t seed = 0x51A7E001;
        for (int y = 0; y < h; y++) {
            seed = seed * 1664525u + 1013904223u;
            int delta = (int)((seed >> 24) & 0x0F) - 7;
            CGFloat lum = 0.870 + (CGFloat)delta * 0.0008;
            CGContextSetFillColorWithColor(ctx, [UIColor colorWithRed:lum green:lum + 0.005 blue:lum + 0.012 alpha:1.0].CGColor);
            CGContextFillRect(ctx, CGRectMake(0, y, w, 1));
        }

        tile = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    });
    return tile;
}

+ (void)applyRecessedWellStyleToView:(UIView *)view cornerRadius:(CGFloat)radius {
    view.backgroundColor = [self surfaceColor];
    view.layer.cornerRadius = radius;
    view.layer.borderWidth = 1.0;
    view.layer.borderColor = [self darkSteelBorderColor].CGColor;
    view.layer.shadowColor = [UIColor whiteColor].CGColor;
    view.layer.shadowOpacity = 0.80f;
    view.layer.shadowRadius = 0.0f;
    view.layer.shadowOffset = CGSizeMake(0.0f, 1.0f);
}

+ (CAGradientLayer *)classicAwningGradientWithBounds:(CGRect)bounds {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.frame = bounds;
    // Iconic classic iTunes/iPod light-grey metallic awning
    layer.colors = @[
        (id)[UIColor colorWithRed:0.945 green:0.953 blue:0.965 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.851 green:0.867 blue:0.890 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.796 green:0.816 blue:0.847 alpha:1.0].CGColor,
        (id)[UIColor colorWithRed:0.733 green:0.757 blue:0.796 alpha:1.0].CGColor
    ];
    layer.locations = @[@0.0, @0.46, @0.50, @1.0];
    layer.startPoint = CGPointMake(0.5, 0.0);
    layer.endPoint = CGPointMake(0.5, 1.0);
    return layer;
}

+ (CAGradientLayer *)classicDarkGlossyBarGradientWithBounds:(CGRect)bounds {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.frame = bounds;
    // Classic iOS 6 Music.app black glossy split bar
    layer.colors = @[
        (id)[UIColor colorWithRed:0.24 green:0.25 blue:0.27 alpha:0.96].CGColor,
        (id)[UIColor colorWithRed:0.15 green:0.16 blue:0.18 alpha:0.96].CGColor,
        (id)[UIColor colorWithRed:0.06 green:0.07 blue:0.08 alpha:0.96].CGColor,
        (id)[UIColor colorWithRed:0.09 green:0.10 blue:0.11 alpha:0.96].CGColor
    ];
    layer.locations = @[@0.0, @0.49, @0.50, @1.0];
    layer.startPoint = CGPointMake(0.5, 0.0);
    layer.endPoint = CGPointMake(0.5, 1.0);
    return layer;
}

+ (CAGradientLayer *)classicAquaSelectionGradientWithBounds:(CGRect)bounds {
    CAGradientLayer *layer = [CAGradientLayer layer];
    layer.frame = bounds;
    layer.colors = @[
        (id)[UIColor colorWithRed:0.361 green:0.639 blue:0.949 alpha:1.0].CGColor, // #5CA3F2
        (id)[UIColor colorWithRed:0.161 green:0.455 blue:0.820 alpha:1.0].CGColor  // #2974D1
    ];
    layer.startPoint = CGPointMake(0.5, 0.0);
    layer.endPoint = CGPointMake(0.5, 1.0);
    return layer;
}

+ (UIImage *)classicSilverBarButtonBackground {
    static UIImage *img = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        CGSize sz = CGSizeMake(24.0, 30.0);
        UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0);
        CGContextRef ctx = UIGraphicsGetCurrentContext();
        CGRect rect = CGRectInset(CGRectMake(0, 0, sz.width, sz.height), 0.5, 0.5);
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:5.0];

        CGContextSaveGState(ctx);
        [path addClip];
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        NSArray *colors = @[
            (id)[UIColor colorWithRed:0.98 green:0.98 blue:0.99 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.87 green:0.89 blue:0.91 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.80 green:0.82 blue:0.86 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.85 green:0.87 blue:0.90 alpha:1.0].CGColor
        ];
        CGFloat locs[4] = {0.0, 0.49, 0.50, 1.0};
        CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, locs);
        CGContextDrawLinearGradient(ctx, g, CGPointZero, CGPointMake(0, sz.height), 0);
        CGGradientRelease(g);
        CGColorSpaceRelease(cs);
        CGContextRestoreGState(ctx);

        [[self darkSteelBorderColor] setStroke];
        path.lineWidth = 1.0;
        [path stroke];

        img = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsMake(6, 6, 6, 6)];
        UIGraphicsEndImageContext();
    });
    return img;
}

+ (UIImage *)classicDarkBarButtonBackground {
    static UIImage *img = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        CGSize sz = CGSizeMake(24.0, 30.0);
        UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0);
        CGContextRef ctx = UIGraphicsGetCurrentContext();
        CGRect rect = CGRectInset(CGRectMake(0, 0, sz.width, sz.height), 0.5, 0.5);
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:5.0];

        CGContextSaveGState(ctx);
        [path addClip];
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        NSArray *colors = @[
            (id)[UIColor colorWithRed:0.32 green:0.33 blue:0.36 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.18 green:0.19 blue:0.21 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.09 green:0.10 blue:0.11 alpha:1.0].CGColor,
            (id)[UIColor colorWithRed:0.13 green:0.14 blue:0.16 alpha:1.0].CGColor
        ];
        CGFloat locs[4] = {0.0, 0.49, 0.50, 1.0};
        CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, locs);
        CGContextDrawLinearGradient(ctx, g, CGPointZero, CGPointMake(0, sz.height), 0);
        CGGradientRelease(g);
        CGColorSpaceRelease(cs);
        CGContextRestoreGState(ctx);

        [[UIColor colorWithWhite:0.0 alpha:0.85] setStroke];
        path.lineWidth = 1.0;
        [path stroke];

        UIBezierPath *innerTop = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(rect, 1.0, 1.0) cornerRadius:4.0];
        [[UIColor colorWithWhite:1.0 alpha:0.16] setStroke];
        innerTop.lineWidth = 0.8;
        [innerTop stroke];

        img = [UIGraphicsGetImageFromCurrentImageContext() resizableImageWithCapInsets:UIEdgeInsetsMake(6, 6, 6, 6)];
        UIGraphicsEndImageContext();
    });
    return img;
}

+ (CAGradientLayer *)silverSidebarGradientWithBounds:(CGRect)bounds {
    return [self brushedAluminumGradientWithBounds:bounds];
}

+ (UIImage *)placeholderArtworkForTitle:(NSString *)title size:(CGSize)size {
    static NSCache *cache = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [[NSCache alloc] init];
        cache.countLimit = 24;
    });

    NSString *key = [NSString stringWithFormat:@"%@-%dx%d", title ?: @"default", (int)size.width, (int)size.height];
    UIImage *cached = [cache objectForKey:key];
    if (cached) {
        return cached;
    }

    // Deterministic rich palette per album title so ambient color extraction visibly shifts per cover
    NSUInteger hash = [title hash];
    NSArray *palettes = @[
        @[[UIColor colorWithRed:0.85 green:0.46 blue:0.18 alpha:1.0], [UIColor colorWithRed:0.45 green:0.16 blue:0.08 alpha:1.0]], // Warm Amber
        @[[UIColor colorWithRed:0.16 green:0.44 blue:0.82 alpha:1.0], [UIColor colorWithRed:0.07 green:0.19 blue:0.45 alpha:1.0]], // Deep Cobalt
        @[[UIColor colorWithRed:0.16 green:0.62 blue:0.48 alpha:1.0], [UIColor colorWithRed:0.06 green:0.27 blue:0.23 alpha:1.0]], // Emerald
        @[[UIColor colorWithRed:0.76 green:0.20 blue:0.28 alpha:1.0], [UIColor colorWithRed:0.34 green:0.07 blue:0.14 alpha:1.0]], // Ruby
        @[[UIColor colorWithRed:0.49 green:0.30 blue:0.74 alpha:1.0], [UIColor colorWithRed:0.20 green:0.11 blue:0.38 alpha:1.0]], // Royal Violet
        @[[UIColor colorWithRed:0.66 green:0.48 blue:0.32 alpha:1.0], [UIColor colorWithRed:0.29 green:0.20 blue:0.14 alpha:1.0]]  // Brushed Copper
    ];
    NSArray *pair = (title.length > 0 && ![title isEqualToString:@"Idle"])
        ? palettes[hash % palettes.count]
        : @[[UIColor colorWithRed:0.84 green:0.86 blue:0.90 alpha:1.0], [UIColor colorWithRed:0.64 green:0.68 blue:0.74 alpha:1.0]];

    UIColor *topColor = pair[0];
    UIColor *bottomColor = pair[1];

    UIGraphicsBeginImageContextWithOptions(size, YES, 1.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGFloat locations[2] = {0.0, 1.0};
    NSArray *colors = @[(id)topColor.CGColor, (id)bottomColor.CGColor];
    CGGradientRef gradient = CGGradientCreateWithColors(space, (__bridge CFArrayRef)colors, locations);
    CGContextDrawLinearGradient(ctx, gradient, CGPointZero, CGPointMake(size.width * 0.4, size.height), 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(space);

    // Classic vinyl / iPod glossy specular sheen
    CGRect outerRing = CGRectInset(CGRectMake(0, 0, size.width, size.height), size.width * 0.14, size.height * 0.14);
    CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.28].CGColor);
    CGContextSetLineWidth(ctx, MAX(2.0, size.width * 0.02));
    CGContextStrokeEllipseInRect(ctx, outerRing);

    CGRect innerRing = CGRectInset(CGRectMake(0, 0, size.width, size.height), size.width * 0.34, size.height * 0.34);
    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.14].CGColor);
    CGContextFillEllipseInRect(ctx, innerRing);

    // Top diagonal glass reflection overlay
    CGContextBeginPath(ctx);
    CGContextMoveToPoint(ctx, 0, 0);
    CGContextAddLineToPoint(ctx, size.width, 0);
    CGContextAddLineToPoint(ctx, size.width, size.height * 0.36);
    CGContextAddLineToPoint(ctx, 0, size.height * 0.56);
    CGContextClosePath(ctx);
    CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.12].CGColor);
    CGContextFillPath(ctx);

    NSString *initial = title.length > 0 ? [[title substringToIndex:1] uppercaseString] : @"S";
    UIFont *font = [self boldFontOfSize:MAX(16.0, size.width * 0.28)];
    CGSize textSize = [initial sizeWithFont:font];
    CGPoint textOrigin = CGPointMake((size.width - textSize.width) * 0.5, (size.height - textSize.height) * 0.5);
    CGContextSaveGState(ctx);
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, 2), 2.0, [UIColor colorWithWhite:0.0 alpha:0.35].CGColor);
    [[UIColor colorWithWhite:1.0 alpha:0.92] setFill];
    [initial drawAtPoint:textOrigin withFont:font];
    CGContextRestoreGState(ctx);

    UIImage *result = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    if (result) {
        [cache setObject:result forKey:key];
    }
    return result;
}

+ (UIImage *)reflectionImageForImage:(UIImage *)image heightRatio:(CGFloat)ratio {
    if (!image) return nil;
    CGSize srcSize = image.size;
    CGFloat outH = MAX(16.0, floor(srcSize.height * ratio));
    CGSize outSize = CGSizeMake(srcSize.width, outH);

    UIGraphicsBeginImageContextWithOptions(outSize, NO, 1.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    // Flip vertically to draw top of reflection right under the album bottom
    CGContextTranslateCTM(ctx, 0.0, srcSize.height);
    CGContextScaleCTM(ctx, 1.0, -1.0);
    CGContextDrawImage(ctx, CGRectMake(0.0, 0.0, srcSize.width, srcSize.height), image.CGImage);

    // Restore CTM and apply destination-in alpha fade mask
    CGContextSetBlendMode(ctx, kCGBlendModeDestinationIn);
    CGContextScaleCTM(ctx, 1.0, -1.0);
    CGContextTranslateCTM(ctx, 0.0, -srcSize.height);

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceGray();
    CGFloat locs[2] = {0.0, 1.0};
    NSArray *alphas = @[
        (id)[UIColor colorWithWhite:1.0 alpha:0.42].CGColor,
        (id)[UIColor colorWithWhite:1.0 alpha:0.0].CGColor
    ];
    CGGradientRef mask = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)alphas, locs);
    CGContextDrawLinearGradient(ctx, mask, CGPointZero, CGPointMake(0.0, outH), 0);
    CGGradientRelease(mask);
    CGColorSpaceRelease(cs);

    UIImage *reflected = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return reflected;
}

@end
