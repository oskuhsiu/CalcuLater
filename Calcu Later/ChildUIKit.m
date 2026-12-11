#import "ChildUIKit.h"
#import <math.h>

NSLayoutConstraint *ChildConstraintWithPriority(NSLayoutConstraint *constraint, UILayoutPriority priority) {
    constraint.priority = priority;
    return constraint;
}

UIStackView *ChildStack(NSArray<UIView *> *views, UILayoutConstraintAxis axis, CGFloat spacing) {
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:views];
    stack.axis = axis;
    stack.spacing = spacing;
    return stack;
}

UIScrollView *ChildScroll(UIView *content, NSString *identifier, NSDirectionalEdgeInsets insets, CGFloat maximumWidth) {
    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.accessibilityIdentifier = identifier;
    [ChildUI installContent:content inScrollView:scroll insets:insets maximumWidth:maximumWidth];
    return scroll;
}

void ChildMountView(UIView *view, UIView *host, NSLayoutYAxisAnchor *top, UILayoutGuide *edges, NSDirectionalEdgeInsets insets) {
    view.translatesAutoresizingMaskIntoConstraints = NO;
    [host addSubview:view];
    [NSLayoutConstraint activateConstraints:@[
        [view.topAnchor constraintEqualToAnchor:top constant:insets.top],
        [view.leadingAnchor constraintEqualToAnchor:edges ? edges.leadingAnchor : host.leadingAnchor constant:insets.leading],
        [view.trailingAnchor constraintEqualToAnchor:edges ? edges.trailingAnchor : host.trailingAnchor constant:-insets.trailing],
        [view.bottomAnchor constraintEqualToAnchor:edges ? edges.bottomAnchor : host.bottomAnchor constant:-insets.bottom]
    ]];
}

@implementation ChildWrappingLabel
+ (instancetype)labelWithFont:(UIFont *)font text:(NSString *)text {
    ChildWrappingLabel *label = [[self alloc] init];
    label.font = font;
    label.text = text;
    label.textColor = ChildUI.brownText;
    label.adjustsFontForContentSizeCategory = YES;
    return label;
}
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.numberOfLines = 0;
        self.lineBreakMode = NSLineBreakByWordWrapping;
        [self setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
        [self setContentCompressionResistancePriority:999 forAxis:UILayoutConstraintAxisVertical];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.numberOfLines == 0 && self.bounds.size.width > 0
        && fabs(self.preferredMaxLayoutWidth - self.bounds.size.width) > 0.5) {
        self.preferredMaxLayoutWidth = self.bounds.size.width;
        [self invalidateIntrinsicContentSize];
    }
}
@end

@implementation ChildUI

+ (UIColor *)creamBackground {
    return [UIColor colorWithRed:1.00 green:0.98 blue:0.94 alpha:1.0];
}

+ (UIColor *)brownText {
    return [UIColor colorWithRed:0.24 green:0.18 blue:0.12 alpha:1.0];
}

+ (UIColor *)calmGreen {
    return [UIColor colorWithRed:0.16 green:0.55 blue:0.36 alpha:1.0];
}

+ (UIColor *)pinkAccent     { return [UIColor colorWithRed:1.00 green:0.56 blue:0.64 alpha:1.0]; }
+ (UIColor *)pumpkinOrange  { return [UIColor colorWithRed:1.00 green:0.72 blue:0.38 alpha:1.0]; }
+ (UIColor *)eggYolk        { return [UIColor colorWithRed:1.00 green:0.85 blue:0.24 alpha:1.0]; }
+ (UIColor *)mintGreen      { return [UIColor colorWithRed:0.48 green:0.83 blue:0.54 alpha:1.0]; }
+ (UIColor *)skyBlue        { return [UIColor colorWithRed:0.37 green:0.77 blue:0.90 alpha:1.0]; }
+ (UIColor *)lavender       { return [UIColor colorWithRed:0.71 green:0.55 blue:1.00 alpha:1.0]; }

+ (UIColor *)correctGreen   { return [UIColor colorWithRed:0.36 green:0.80 blue:0.50 alpha:1.0]; }
+ (UIColor *)wrongPink      { return [UIColor colorWithRed:1.00 green:0.64 blue:0.70 alpha:1.0]; }

+ (UIColor *)candyColorAtIndex:(NSInteger)index {
    static NSArray<UIColor *> *colors = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        colors = @[
            ChildUI.pinkAccent,
            ChildUI.pumpkinOrange,
            ChildUI.eggYolk,
            ChildUI.mintGreen,
            ChildUI.skyBlue,
            ChildUI.lavender,
        ];
    });
    NSInteger n = (NSInteger)colors.count;
    NSInteger idx = ((index % n) + n) % n;
    return colors[idx];
}

static UIFont *WithRoundedDesign(UIFont *base, CGFloat size) {
    UIFontDescriptor *desc = [base.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
    return desc ? [UIFont fontWithDescriptor:desc size:size] : base;
}

+ (UIFont *)roundedMonoFontOfSize:(CGFloat)size weight:(UIFontWeight)weight {
    return WithRoundedDesign([UIFont monospacedDigitSystemFontOfSize:size weight:weight], size);
}

+ (UIFont *)roundedFontOfSize:(CGFloat)size weight:(UIFontWeight)weight {
    return WithRoundedDesign([UIFont systemFontOfSize:size weight:weight], size);
}

+ (UIFont *)scaledRoundedFontOfSize:(CGFloat)size
                            weight:(UIFontWeight)weight
                         textStyle:(UIFontTextStyle)textStyle
                  maximumPointSize:(CGFloat)maximumPointSize {
    UIFont *base = [self roundedFontOfSize:size weight:weight];
    return [[UIFontMetrics metricsForTextStyle:textStyle] scaledFontForFont:base
                                                       maximumPointSize:MAX(size, maximumPointSize)];
}

+ (UIFont *)scaledRoundedMonoFontOfSize:(CGFloat)size
                                weight:(UIFontWeight)weight
                             textStyle:(UIFontTextStyle)textStyle
                      maximumPointSize:(CGFloat)maximumPointSize {
    UIFont *base = [self roundedMonoFontOfSize:size weight:weight];
    return [[UIFontMetrics metricsForTextStyle:textStyle] scaledFontForFont:base
                                                       maximumPointSize:MAX(size, maximumPointSize)];
}

+ (BOOL)motionEnabled {
    return !UIAccessibilityIsReduceMotionEnabled();
}

+ (void)applySoftShadowOnLayer:(CALayer *)layer {
    layer.shadowColor = [UIColor blackColor].CGColor;
    layer.shadowOpacity = 0.10;
    layer.shadowRadius = 12.0;
    layer.shadowOffset = CGSizeMake(0, 4);
    layer.masksToBounds = NO;
}

+ (UIStackView *)scrollingColumnInView:(UIView *)view below:(NSLayoutYAxisAnchor *)topAnchor {
    UIStackView *column = ChildStack(@[], UILayoutConstraintAxisVertical, 12);
    UIScrollView *scroll = ChildScroll(column, nil, NSDirectionalEdgeInsetsMake(16, 16, 24, 16), 620);
    scroll.alwaysBounceVertical = YES;
    scroll.delaysContentTouches = NO;
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    ChildMountView(scroll, view, topAnchor, view.safeAreaLayoutGuide, NSDirectionalEdgeInsetsZero);
    return column;
}

+ (void)installContent:(UIView *)content inScrollView:(UIScrollView *)scroll
                insets:(NSDirectionalEdgeInsets)insets maximumWidth:(CGFloat)maximumWidth {
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:content];
    UILayoutGuide *guide = scroll.contentLayoutGuide;
    NSLayoutDimension *frameWidth = scroll.frameLayoutGuide.widthAnchor;
    CGFloat sideInsets = insets.leading + insets.trailing;
    NSLayoutConstraint *width = [content.widthAnchor constraintEqualToAnchor:frameWidth constant:-sideInsets];
    if (maximumWidth > 0) {
        width.priority = 999;
        [content.widthAnchor constraintLessThanOrEqualToConstant:maximumWidth].active = YES;
        [content.widthAnchor constraintLessThanOrEqualToAnchor:frameWidth constant:-sideInsets].active = YES;
    }
    [NSLayoutConstraint activateConstraints:@[
        [guide.widthAnchor constraintEqualToAnchor:frameWidth], width,
        [content.centerXAnchor constraintEqualToAnchor:guide.centerXAnchor constant:(insets.leading - insets.trailing) / 2],
        [content.topAnchor constraintEqualToAnchor:guide.topAnchor constant:insets.top],
        [content.bottomAnchor constraintEqualToAnchor:guide.bottomAnchor constant:-insets.bottom],
    ]];
}

@end

UIImageView *ChildMountNavigationCard(UIView *card, UILabel *title, UILabel *detail, UILabel *footer) {
    BOOL showsDisclosure = footer == nil;
    card.backgroundColor = UIColor.whiteColor;
    card.layer.cornerRadius = 24;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderColor = [ChildUI.brownText colorWithAlphaComponent:0.08].CGColor;
    card.layer.borderWidth = 1;
    detail.textColor = [ChildUI.brownText colorWithAlphaComponent:0.78];
    UIImageView *icon = [[UIImageView alloc] init];
    icon.preferredSymbolConfiguration = [UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightSemibold];
    icon.contentMode = UIViewContentModeCenter;
    icon.tintColor = ChildUI.brownText;
    icon.layer.cornerRadius = showsDisclosure ? 15 : 14;
    icon.isAccessibilityElement = NO;
    CGFloat iconWidth = showsDisclosure ? 48 : 44;
    UIStackView *text = ChildStack(footer ? @[title, detail, footer] : @[title, detail], UILayoutConstraintAxisVertical, showsDisclosure ? 2 : 5);
    UIStackView *row = ChildStack(@[icon, text], UILayoutConstraintAxisHorizontal, showsDisclosure ? 14 : 12);
    row.alignment = showsDisclosure ? UIStackViewAlignmentCenter : UIStackViewAlignmentTop;
    row.layoutMarginsRelativeArrangement = YES;
    row.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(14, 16, 14, showsDisclosure ? 14 : 16);
    if (showsDisclosure) {
        UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.forward"]];
        arrow.contentMode = UIViewContentModeCenter;
        arrow.tintColor = [ChildUI.brownText colorWithAlphaComponent:0.72];
        [row addArrangedSubview:arrow];
        [arrow.widthAnchor constraintEqualToConstant:16].active = YES;
        [card.heightAnchor constraintGreaterThanOrEqualToConstant:84].active = YES;
        row.userInteractionEnabled = NO;
        row.accessibilityElementsHidden = YES;
    }
    ChildMountView(row, card, card.topAnchor, nil, NSDirectionalEdgeInsetsZero);
    [NSLayoutConstraint activateConstraints:@[
        [icon.widthAnchor constraintEqualToConstant:iconWidth], [icon.heightAnchor constraintEqualToAnchor:icon.widthAnchor]
    ]];
    return icon;
}

void ChildSetNavigationCardSymbol(UIImageView *icon, NSString *symbol, UIColor *accent) {
    icon.image = [UIImage systemImageNamed:symbol];
    icon.backgroundColor = [accent colorWithAlphaComponent:0.5];
}

#pragma mark - ChildButton

@implementation ChildButton

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(motionPreferenceChanged:)
        name:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil];
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

+ (instancetype)buttonWithTitle:(NSString *)title backgroundColor:(UIColor *)bg {
    ChildButton *btn = [self buttonWithType:UIButtonTypeCustom];
    [btn setTitle:title forState:UIControlStateNormal];
    // White fails contrast on the candy palette. Keep text legible even when disabled.
    [btn setTitleColor:ChildUI.brownText forState:UIControlStateNormal];
    [btn setTitleColor:ChildUI.brownText forState:UIControlStateHighlighted];
    [btn setTitleColor:ChildUI.brownText forState:UIControlStateDisabled];
    btn.titleLabel.font = [ChildUI roundedFontOfSize:22.0 weight:UIFontWeightBold];
    btn.titleLabel.adjustsFontSizeToFitWidth = YES;
    btn.titleLabel.minimumScaleFactor = 0.75;
    btn.backgroundColor = bg;
    btn.layer.cornerRadius = 20.0;
    [ChildUI applySoftShadowOnLayer:btn.layer];
    return btn;
}

+ (instancetype)buttonWithTitle:(NSString *)title backgroundColor:(UIColor *)color
                      identifier:(NSString *)identifier target:(id)target action:(SEL)action {
    ChildButton *button = [self buttonWithTitle:title backgroundColor:color];
    button.accessibilityIdentifier = identifier;
    if (action) [button addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

+ (instancetype)navigationCardWithTitle:(NSString *)title detail:(NSString *)detail
                                symbol:(NSString *)symbol accent:(UIColor *)accent
                            identifier:(NSString *)identifier target:(id)target action:(SEL)action {
    ChildButton *card = [self buttonWithType:UIButtonTypeCustom];
    card.isAccessibilityElement = YES;
    card.accessibilityLabel = title;
    card.accessibilityHint = detail;
    card.accessibilityIdentifier = identifier;
    [card addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    UIFont *titleFont = [ChildUI scaledRoundedFontOfSize:24 weight:UIFontWeightBold textStyle:UIFontTextStyleTitle2 maximumPointSize:48];
    UIFont *detailFont = [ChildUI scaledRoundedFontOfSize:15 weight:UIFontWeightMedium textStyle:UIFontTextStyleSubheadline maximumPointSize:34];
    UILabel *heading = [ChildWrappingLabel labelWithFont:titleFont text:title];
    UILabel *caption = [ChildWrappingLabel labelWithFont:detailFont text:detail];
    ChildSetNavigationCardSymbol(ChildMountNavigationCard(card, heading, caption, nil), symbol, accent);
    return card;
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    if (!self.enabled) return;
    if (!ChildUI.motionEnabled || !self.window) {
        [self restoreRestingTransform];
        return;
    }
    [UIView animateWithDuration:highlighted ? 0.10 : 0.18
                          delay:0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
        self.transform = highlighted ? CGAffineTransformMakeScale(0.96, 0.96) : CGAffineTransformIdentity;
    } completion:nil];
}

- (void)setEnabled:(BOOL)enabled {
    [super setEnabled:enabled];
    if (!enabled) [self restoreRestingTransform];
}

- (void)setHidden:(BOOL)hidden {
    [super setHidden:hidden];
    if (hidden) [self restoreRestingTransform];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) [self restoreRestingTransform];
}

- (void)motionPreferenceChanged:(NSNotification *)notification {
    if (!ChildUI.motionEnabled) [self restoreRestingTransform];
}

- (void)restoreRestingTransform {
    [self.layer removeAllAnimations];
    self.transform = CGAffineTransformIdentity;
}

@end
