#import "SILIcons.h"

@implementation SILIcons

+ (UIImage *)icon:(SILIconType)type size:(CGFloat)size color:(UIColor *)color {
    static NSCache *cache = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [[NSCache alloc] init];
        cache.countLimit = 96;
    });

    CGFloat r = 0, g = 0, b = 0, a = 1;
    [color getRed:&r green:&g blue:&b alpha:&a];
    NSString *key = [NSString stringWithFormat:@"%ld-%.1f-%.2f-%.2f-%.2f-%.2f",
                     (long)type, size, r, g, b, a];
    UIImage *cached = [cache objectForKey:key];
    if (cached) return cached;

    CGSize sz = CGSizeMake(size, size);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [color setFill];
    [color setStroke];

    CGFloat pad = size * 0.16;
    CGFloat w = size - 2.0 * pad;
    CGFloat h = size - 2.0 * pad;
    CGFloat midY = size * 0.5;
    CGFloat midX = size * 0.5;

    switch (type) {
        case SILIconPlay: {
            UIBezierPath *p = [UIBezierPath bezierPath];
            [p moveToPoint:CGPointMake(pad + w * 0.14, pad)];
            [p addLineToPoint:CGPointMake(pad + w * 0.92, midY)];
            [p addLineToPoint:CGPointMake(pad + w * 0.14, pad + h)];
            [p closePath];
            [p fill];
            break;
        }
        case SILIconPause: {
            CGFloat barW = w * 0.28;
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(pad + w * 0.12, pad + h * 0.05, barW, h * 0.9) cornerRadius:1.5] fill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(pad + w * 0.60, pad + h * 0.05, barW, h * 0.9) cornerRadius:1.5] fill];
            break;
        }
        case SILIconPrevious: {
            CGFloat barW = MAX(2.0, w * 0.12);
            [[UIBezierPath bezierPathWithRect:CGRectMake(pad, pad + h * 0.12, barW, h * 0.76)] fill];
            for (int i = 0; i < 2; i++) {
                CGFloat xRight = pad + barW + (i + 1) * (w - barW) * 0.5;
                CGFloat xLeft = pad + barW + i * (w - barW) * 0.5;
                UIBezierPath *p = [UIBezierPath bezierPath];
                [p moveToPoint:CGPointMake(xRight, pad + h * 0.12)];
                [p addLineToPoint:CGPointMake(xLeft, midY)];
                [p addLineToPoint:CGPointMake(xRight, pad + h * 0.88)];
                [p closePath];
                [p fill];
            }
            break;
        }
        case SILIconNext: {
            CGFloat barW = MAX(2.0, w * 0.12);
            CGFloat endX = pad + w - barW;
            [[UIBezierPath bezierPathWithRect:CGRectMake(endX, pad + h * 0.12, barW, h * 0.76)] fill];
            for (int i = 0; i < 2; i++) {
                CGFloat xLeft = pad + i * (w - barW) * 0.5;
                CGFloat xRight = pad + (i + 1) * (w - barW) * 0.5;
                UIBezierPath *p = [UIBezierPath bezierPath];
                [p moveToPoint:CGPointMake(xLeft, pad + h * 0.12)];
                [p addLineToPoint:CGPointMake(xRight, midY)];
                [p addLineToPoint:CGPointMake(xLeft, pad + h * 0.88)];
                [p closePath];
                [p fill];
            }
            break;
        }
        case SILIconShuffle: {
            CGContextSetLineWidth(ctx, MAX(1.6, size * 0.09));
            CGContextSetLineCap(ctx, kCGLineCapRound);
            UIBezierPath *p1 = [UIBezierPath bezierPath];
            [p1 moveToPoint:CGPointMake(pad, pad + h * 0.25)];
            [p1 addLineToPoint:CGPointMake(pad + w * 0.35, pad + h * 0.25)];
            [p1 addLineToPoint:CGPointMake(pad + w * 0.65, pad + h * 0.75)];
            [p1 addLineToPoint:CGPointMake(pad + w, pad + h * 0.75)];
            p1.lineWidth = MAX(1.6, size * 0.09);
            [p1 stroke];

            UIBezierPath *p2 = [UIBezierPath bezierPath];
            [p2 moveToPoint:CGPointMake(pad, pad + h * 0.75)];
            [p2 addLineToPoint:CGPointMake(pad + w * 0.35, pad + h * 0.75)];
            [p2 addLineToPoint:CGPointMake(pad + w * 0.65, pad + h * 0.25)];
            [p2 addLineToPoint:CGPointMake(pad + w, pad + h * 0.25)];
            p2.lineWidth = MAX(1.6, size * 0.09);
            [p2 stroke];
            break;
        }
        case SILIconRepeat: {
            UIBezierPath *box = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(pad, pad + h * 0.18, w, h * 0.64) cornerRadius:h * 0.22];
            box.lineWidth = MAX(1.6, size * 0.09);
            [box stroke];
            break;
        }
        case SILIconAlbums: {
            CGFloat cell = w * 0.43;
            CGFloat gap = w - 2.0 * cell;
            for (int row = 0; row < 2; row++) {
                for (int col = 0; col < 2; col++) {
                    CGRect cr = CGRectMake(pad + col * (cell + gap), pad + row * (cell + gap), cell, cell);
                    [[UIBezierPath bezierPathWithRoundedRect:cr cornerRadius:2.0] fill];
                }
            }
            break;
        }
        case SILIconArtists: {
            CGFloat headR = w * 0.24;
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(midX - headR, pad, headR * 2.0, headR * 2.0)] fill];
            UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(pad + w * 0.1, pad + h * 0.56, w * 0.8, h * 0.40) cornerRadius:w * 0.2];
            [body fill];
            break;
        }
        case SILIconCoverFlow: {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(pad + w * 0.24, pad + h * 0.12, w * 0.52, h * 0.76) cornerRadius:2.0] fill];
            [[UIBezierPath bezierPathWithRect:CGRectMake(pad, pad + h * 0.22, w * 0.14, h * 0.56)] fill];
            [[UIBezierPath bezierPathWithRect:CGRectMake(pad + w * 0.86, pad + h * 0.22, w * 0.14, h * 0.56)] fill];
            break;
        }
        case SILIconRecent: {
            UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(pad, pad, w, h)];
            circle.lineWidth = MAX(1.6, size * 0.09);
            [circle stroke];
            UIBezierPath *hands = [UIBezierPath bezierPath];
            [hands moveToPoint:CGPointMake(midX, pad + h * 0.24)];
            [hands addLineToPoint:CGPointMake(midX, midY)];
            [hands addLineToPoint:CGPointMake(pad + w * 0.72, midY + h * 0.12)];
            hands.lineWidth = MAX(1.6, size * 0.09);
            [hands stroke];
            break;
        }
        case SILIconPlaylists: {
            for (int i = 0; i < 3; i++) {
                CGFloat y = pad + h * (0.16 + i * 0.30);
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(pad, y, w, MAX(2.0, h * 0.13)) cornerRadius:1.0] fill];
            }
            break;
        }
        case SILIconQueue: {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(pad, pad + h * 0.14, w, MAX(2.0, h * 0.13)) cornerRadius:1.0] fill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(pad + w * 0.18, pad + h * 0.44, w * 0.82, MAX(2.0, h * 0.13)) cornerRadius:1.0] fill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(pad + w * 0.18, pad + h * 0.74, w * 0.82, MAX(2.0, h * 0.13)) cornerRadius:1.0] fill];
            break;
        }
        case SILIconEqualizer: {
            CGFloat cols[3] = {0.18, 0.50, 0.82};
            CGFloat knobs[3] = {0.32, 0.70, 0.45};
            for (int i = 0; i < 3; i++) {
                CGFloat x = pad + w * cols[i];
                [[UIBezierPath bezierPathWithRect:CGRectMake(x - 1.0, pad, 2.0, h)] fill];
                CGFloat ky = pad + h * knobs[i];
                [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x - 3.5, ky - 3.5, 7.0, 7.0)] fill];
            }
            break;
        }
        case SILIconImport: {
            UIBezierPath *arrow = [UIBezierPath bezierPath];
            [arrow moveToPoint:CGPointMake(midX, pad)];
            [arrow addLineToPoint:CGPointMake(midX, pad + h * 0.65)];
            [arrow moveToPoint:CGPointMake(pad + w * 0.25, pad + h * 0.42)];
            [arrow addLineToPoint:CGPointMake(midX, pad + h * 0.68)];
            [arrow addLineToPoint:CGPointMake(pad + w * 0.75, pad + h * 0.42)];
            [arrow moveToPoint:CGPointMake(pad + w * 0.1, pad + h * 0.86)];
            [arrow addLineToPoint:CGPointMake(pad + w * 0.9, pad + h * 0.86)];
            arrow.lineWidth = MAX(1.6, size * 0.09);
            arrow.lineCapStyle = kCGLineCapRound;
            [arrow stroke];
            break;
        }
        case SILIconChevronDown: {
            UIBezierPath *chev = [UIBezierPath bezierPath];
            [chev moveToPoint:CGPointMake(pad + w * 0.14, pad + h * 0.30)];
            [chev addLineToPoint:CGPointMake(midX, pad + h * 0.70)];
            [chev addLineToPoint:CGPointMake(pad + w * 0.86, pad + h * 0.30)];
            chev.lineWidth = MAX(2.0, size * 0.12);
            chev.lineCapStyle = kCGLineCapRound;
            chev.lineJoinStyle = kCGLineJoinRound;
            [chev stroke];
            break;
        }
        case SILIconStarFilled:
        case SILIconStarEmpty: {
            UIBezierPath *star = [UIBezierPath bezierPath];
            CGFloat outerR = w * 0.46;
            CGFloat innerR = w * 0.20;
            for (NSInteger i = 0; i < 10; i++) {
                CGFloat r = (i % 2 == 0) ? outerR : innerR;
                CGFloat angle = -M_PI_2 + i * (M_PI / 5.0);
                CGPoint pt = CGPointMake(midX + cos(angle) * r, midY + sin(angle) * r);
                if (i == 0) [star moveToPoint:pt];
                else [star addLineToPoint:pt];
            }
            [star closePath];
            if (type == SILIconStarFilled) {
                [star fill];
            } else {
                star.lineWidth = MAX(1.2, size * 0.08);
                star.lineJoinStyle = kCGLineJoinRound;
                [star stroke];
            }
            break;
        }
    }

    UIImage *img = [UIGraphicsGetImageFromCurrentImageContext() imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    UIGraphicsEndImageContext();
    if (img) {
        [cache setObject:img forKey:key];
    }
    return img;
}

@end
