#import "DecorativeBackgroundView.h"
#import "ChildUIKit.h"

@interface DecorativeBackgroundView ()
@property (nonatomic, strong) CAShapeLayer *pattern;
@end

@implementation DecorativeBackgroundView

+ (Class)layerClass { return CAGradientLayer.class; }

+ (instancetype)backgroundWithTheme:(BackgroundTheme)theme {
    DecorativeBackgroundView *view = [[self alloc] initWithFrame:CGRectZero];
    view.userInteractionEnabled = NO;
    view.isAccessibilityElement = NO;
    view.accessibilityElementsHidden = YES;

    NSArray<UIColor *> *colors = @[
        ChildUI.skyBlue, ChildUI.pumpkinOrange, ChildUI.mintGreen,
        ChildUI.eggYolk, ChildUI.lavender
    ];
    UIColor *accent = colors[theme];
    CAGradientLayer *background = (CAGradientLayer *)view.layer;
    background.startPoint = CGPointMake(0.08, 0);
    background.endPoint = CGPointMake(0.90, 0.86);
    background.colors = @[
        (__bridge id)[accent colorWithAlphaComponent:0.32].CGColor,
        (__bridge id)ChildUI.creamBackground.CGColor
    ];
    view.backgroundColor = ChildUI.creamBackground;

    view.pattern = [CAShapeLayer layer];
    view.pattern.fillColor = nil;
    view.pattern.strokeColor = [accent colorWithAlphaComponent:0.32].CGColor;
    view.pattern.lineWidth = 2;
    view.pattern.lineCap = kCALineCapRound;
    [background addSublayer:view.pattern];
    return view;
}

+ (instancetype)installInViewController:(UIViewController *)controller theme:(BackgroundTheme)theme {
    DecorativeBackgroundView *background = [self backgroundWithTheme:theme];
    background.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *view = controller.view;
    [view insertSubview:background atIndex:0];
    [NSLayoutConstraint activateConstraints:@[
        [background.topAnchor constraintEqualToAnchor:view.topAnchor],
        [background.bottomAnchor constraintEqualToAnchor:view.bottomAnchor],
        [background.leadingAnchor constraintEqualToAnchor:view.leadingAnchor],
        [background.trailingAnchor constraintEqualToAnchor:view.trailingAnchor]
    ]];
    return background;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (CGRectEqualToRect(self.pattern.frame, self.bounds)) return;
    CGFloat width = CGRectGetWidth(self.bounds), height = CGRectGetHeight(self.bounds);
    CGFloat radius = MIN(width, height) * 0.24;
    CGMutablePathRef pattern = CGPathCreateMutable();
    for (NSInteger index = 0; index < 3; index++) {
        CGFloat circleRadius = radius * (1 + 0.25 * index);
        for (NSInteger side = 0; side < 2; side++) {
            CGFloat x = width * side, y = height * (side == 0 ? 0.88 : 0.18);
            CGRect circle = CGRectMake(x - circleRadius, y - circleRadius, 2 * circleRadius, 2 * circleRadius);
            CGPathAddEllipseInRect(pattern, NULL, circle);
        }
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.pattern.frame = self.bounds;
    self.pattern.path = pattern;
    [CATransaction commit];
    CGPathRelease(pattern);
}

@end
