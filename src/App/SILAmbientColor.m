#import "SILAmbientColor.h"

@implementation SILAmbientPalette
@end

@implementation SILAmbientColor

+ (SILAmbientPalette *)defaultSilverPalette {
    SILAmbientPalette *p = [[SILAmbientPalette alloc] init];
    p.primaryTint = [UIColor colorWithRed:0.15 green:0.42 blue:0.78 alpha:1.0];
    p.softGlowColor = [UIColor colorWithRed:0.86 green:0.89 blue:0.94 alpha:1.0];
    p.deepAmbientColor = [UIColor colorWithRed:0.72 green:0.76 blue:0.82 alpha:1.0];
    return p;
}

+ (SILAmbientPalette *)paletteForImage:(UIImage *)image {
    if (!image || !image.CGImage) {
        return [self defaultSilverPalette];
    }

    const size_t dim = 16;
    uint8_t pixels[dim * dim * 4];
    memset(pixels, 0, sizeof(pixels));

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(pixels, dim, dim, 8, dim * 4, cs,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!ctx) {
        return [self defaultSilverPalette];
    }

    CGContextSetInterpolationQuality(ctx, kCGInterpolationLow);
    CGContextDrawImage(ctx, CGRectMake(0, 0, dim, dim), image.CGImage);
    CGContextRelease(ctx);

    double sumR = 0, sumG = 0, sumB = 0, totalWeight = 0;
    double bestR = 0.25, bestG = 0.45, bestB = 0.72, bestScore = -1.0;

    for (size_t i = 0; i < dim * dim; i++) {
        double r = pixels[i * 4 + 0] / 255.0;
        double g = pixels[i * 4 + 1] / 255.0;
        double b = pixels[i * 4 + 2] / 255.0;

        double maxC = MAX(r, MAX(g, b));
        double minC = MIN(r, MIN(g, b));
        double sat = (maxC > 0.001) ? ((maxC - minC) / maxC) : 0.0;
        double luma = 0.299 * r + 0.587 * g + 0.114 * b;

        double weight = 0.25 + sat * 2.0;
        sumR += r * weight;
        sumG += g * weight;
        sumB += b * weight;
        totalWeight += weight;

        // Favor rich, saturated mid-tones for interactive controls and ambient wash
        double lumaPenalty = 1.0 - fabs(luma - 0.50);
        double score = sat * 2.2 + lumaPenalty * 0.6;
        if (score > bestScore && luma > 0.12 && luma < 0.90) {
            bestScore = score;
            bestR = r;
            bestG = g;
            bestB = b;
        }
    }

    double avgR = (totalWeight > 0) ? (sumR / totalWeight) : 0.78;
    double avgG = (totalWeight > 0) ? (sumG / totalWeight) : 0.81;
    double avgB = (totalWeight > 0) ? (sumB / totalWeight) : 0.86;

    // Keep primary tint readable against silver/white surfaces
    UIColor *primary = [UIColor colorWithRed:MIN(0.75, bestR * 0.82)
                                       green:MIN(0.75, bestG * 0.82)
                                        blue:MIN(0.85, bestB * 0.88)
                                       alpha:1.0];

    // Soft pastel/silver-tinted ambient wash for backgrounds
    UIColor *softGlow = [UIColor colorWithRed:(0.68 + avgR * 0.28)
                                        green:(0.70 + avgG * 0.26)
                                         blue:(0.73 + avgB * 0.24)
                                        alpha:1.0];

    UIColor *deepAmbient = [UIColor colorWithRed:(0.42 + bestR * 0.36)
                                           green:(0.44 + bestG * 0.34)
                                            blue:(0.48 + bestB * 0.34)
                                           alpha:1.0];

    SILAmbientPalette *out = [[SILAmbientPalette alloc] init];
    out.primaryTint = primary;
    out.softGlowColor = softGlow;
    out.deepAmbientColor = deepAmbient;
    return out;
}

@end
