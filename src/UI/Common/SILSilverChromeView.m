#import "SILSilverChromeView.h"
#import "App/SILTheme.h"

@interface SILSilverChromeView ()
@property (strong, nonatomic) CAGradientLayer *gradientLayer;
@property (strong, nonatomic) UIView *topHighlightLine;
@property (strong, nonatomic) UIView *topBorderLine;
@property (strong, nonatomic) UIView *bottomBorderLine;
@end

@implementation SILSilverChromeView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _showsTopBorder = YES;
        _showsBottomBorder = YES;

        _gradientLayer = [SILTheme classicAwningGradientWithBounds:self.bounds];
        [self.layer insertSublayer:_gradientLayer atIndex:0];

        _topBorderLine = [[UIView alloc] init];
        _topBorderLine.backgroundColor = [SILTheme darkSteelBorderColor];
        [self addSubview:_topBorderLine];

        _topHighlightLine = [[UIView alloc] init];
        _topHighlightLine.backgroundColor = [SILTheme chromeTopHighlightColor];
        [self addSubview:_topHighlightLine];

        _bottomBorderLine = [[UIView alloc] init];
        _bottomBorderLine.backgroundColor = [SILTheme darkSteelBorderColor];
        [self addSubview:_bottomBorderLine];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.gradientLayer.frame = self.bounds;
    CGFloat w = CGRectGetWidth(self.bounds);
    CGFloat h = CGRectGetHeight(self.bounds);

    self.topBorderLine.hidden = !self.showsTopBorder;
    self.topBorderLine.frame = CGRectMake(0.0, 0.0, w, 1.0);
    self.topHighlightLine.frame = CGRectMake(0.0, self.showsTopBorder ? 1.0 : 0.0, w, 1.0);

    self.bottomBorderLine.hidden = !self.showsBottomBorder;
    self.bottomBorderLine.frame = CGRectMake(0.0, h - 1.0, w, 1.0);
}

@end
