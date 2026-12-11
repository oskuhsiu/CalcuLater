#import "MathConceptView.h"
#import "ChildUIKit.h"
#import "ArithmeticProblem.h"
#import <math.h>

static const NSInteger CLMaximumFractionSegments = 12;

typedef NS_ENUM(NSInteger, CLConceptKind) {
    CLConceptKindEmpty,
    CLConceptKindAddition,
    CLConceptKindSubtraction,
    CLConceptKindFraction,
    CLConceptKindNumberCards,
    CLConceptKindPlaceValue,
};

typedef NS_ENUM(NSInteger, CLDotRole) {
    CLDotRoleFirst,
    CLDotRoleSecond,
    CLDotRoleRemoved,
};

typedef struct {
    CGRect first;
    CGSize pitch;
    NSUInteger columns, count;
} CLConceptGrid;

typedef struct {
    CGFloat headline, equation, explanation;
} CLConceptTextHeights;

@interface CLConceptLayer : CALayer
@property (nonatomic, copy) void (^paint)(CGRect bounds);
@end

@implementation CLConceptLayer
- (void)drawInContext:(CGContextRef)context {
    UIGraphicsPushContext(context);
    if (self.paint) self.paint(self.bounds);
    UIGraphicsPopContext();
}
@end

@interface MathConceptView ()
@property (nonatomic, strong) UILabel *headlineLabel;
@property (nonatomic, strong) UILabel *equationLabel;
@property (nonatomic, strong) UILabel *explanationLabel;
@property (nonatomic) CGFloat lastLayoutWidth;
@property (nonatomic, strong) CLConceptLayer *diagramLayer;
@property (nonatomic) CLConceptKind kind;
@property (nonatomic) NSInteger primary;
@property (nonatomic) NSInteger secondary;
@property (nonatomic, copy) NSArray<NSString *> *cardTitles;
@property (nonatomic, copy) NSArray<NSString *> *cardValues;
@property (nonatomic, copy) NSArray<NSString *> *placeValueLines;
@property (nonatomic, copy, nullable) NSString *compactSummary;
@property (nonatomic) BOOL geometryChanged;
@end

@implementation MathConceptView {
    CLConceptGrid _grid;
}

- (NSInteger)numerator { return self.primary; }

- (void)resetDiagram {
    self.kind = CLConceptKindEmpty;
    self.primary = self.secondary = 0;
    self.cardTitles = self.cardValues = self.placeValueLines = @[];
    _grid = (CLConceptGrid){0};
    self.compactSummary = nil;
}

- (void)layoutDotsAtSize:(CGSize)size {
    NSInteger first = self.primary, second = self.secondary;
    BOOL addition = self.kind == CLConceptKindAddition;
    if (size.width < 200 || size.height < 74) {
        self.compactSummary = [NSString stringWithFormat:@"用數字表示：%ld %@ %ld", (long)first, addition ? @"+" : @"−", (long)second];
        return;
    }
    NSInteger count = addition ? first + second : first;
    NSInteger columns = MIN(10, MAX(1, count));
    NSInteger rows = MAX(1, (count + columns - 1) / columns);
    CGFloat diameter = MIN(26, (size.width - 12 - (columns - 1) * 5) / columns);
    CGFloat pitch = diameter + 5, rowHeight = diameter + 14;
    CGFloat x = (size.width - (columns * pitch - 5)) / 2;
    CGFloat y = (size.height - rows * rowHeight + 14) / 2;
    _grid = (CLConceptGrid){CGRectMake(x, y, diameter, diameter), CGSizeMake(pitch, rowHeight), columns, count};
}

- (void)layoutFractionAtSize:(CGSize)size {
    NSInteger denominator = self.secondary;
    if (size.width < denominator * 18 + 4 || size.height < 88) {
        self.compactSummary = [NSString stringWithFormat:@"平均分成 %ld 份，選了 %ld 份", (long)denominator, (long)self.numerator];
        return;
    }
    CGFloat width = MIN(420, MAX(0, size.width - 4));
    CGFloat height = MIN(76, MAX(1, size.height - 38));
    CGFloat x = (size.width - width) / 2, y = (size.height - height - 24) / 2;
    CGFloat segment = width / denominator;
    _grid = (CLConceptGrid){CGRectMake(x, y, segment, height), CGSizeMake(segment, 0), denominator, denominator};
}

- (NSUInteger)markCount { return _grid.count; }
- (CGRect)markRectAtIndex:(NSUInteger)index {
    return CGRectMake(_grid.first.origin.x + (index % _grid.columns) * _grid.pitch.width,
        _grid.first.origin.y + (index / _grid.columns) * _grid.pitch.height, _grid.first.size.width, _grid.first.size.height);
}
- (CLDotRole)dotRoleAtIndex:(NSInteger)index {
    if (self.kind == CLConceptKindAddition) return index >= self.primary ? CLDotRoleSecond : CLDotRoleFirst;
    return index >= self.primary - self.secondary ? CLDotRoleRemoved : CLDotRoleFirst;
}

static NSDictionary<NSAttributedStringKey, id> *DiagramTextStyle(CGFloat size, UIFontWeight weight) {
    static NSMutableParagraphStyle *paragraph;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        paragraph = [[NSMutableParagraphStyle alloc] init];
        paragraph.alignment = NSTextAlignmentCenter;
        paragraph.lineBreakMode = NSLineBreakByWordWrapping;
    });
    UIFont *font = [ChildUI roundedMonoFontOfSize:size weight:weight];
    return @{NSFontAttributeName:font, NSForegroundColorAttributeName:ChildUI.brownText, NSParagraphStyleAttributeName:paragraph};
}

- (void)drawText:(NSString *)text rect:(CGRect)rect size:(CGFloat)size weight:(UIFontWeight)weight {
    [text drawInRect:rect withAttributes:DiagramTextStyle(size, weight)];
}

- (void)drawDiagramInBounds:(CGRect)bounds {
    if (self.compactSummary.length > 0) {
        [self drawText:self.compactSummary rect:CGRectInset(bounds, 4, 2) size:18 weight:UIFontWeightMedium];
        return;
    }
    if (self.kind == CLConceptKindNumberCards || self.kind == CLConceptKindPlaceValue) {
        [self drawCardsInBounds:bounds];
        return;
    }
    NSArray<UIColor *> *colors = @[ChildUI.pinkAccent, ChildUI.skyBlue, ChildUI.creamBackground];
    [ChildUI.brownText setStroke];
    BOOL fraction = self.kind == CLConceptKindFraction;
    for (NSUInteger index = 0; !fraction && index < _grid.count; index++) {
        CGRect dot = [self markRectAtIndex:index];
        CLDotRole role = [self dotRoleAtIndex:index];
        [colors[role] setFill];
        UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(dot, 0.75, 0.75)];
        [circle fill]; circle.lineWidth = 1.2; [circle stroke];
        if (role == CLDotRoleRemoved) {
            UIBezierPath *slash = [UIBezierPath bezierPath];
            [slash moveToPoint:CGPointMake(CGRectGetMinX(dot) + 2, CGRectGetMaxY(dot) - 2)];
            [slash addLineToPoint:CGPointMake(CGRectGetMaxX(dot) - 2, CGRectGetMinY(dot) + 2)];
            slash.lineWidth = 2; [slash stroke];
        }
    }
    if (fraction) {
        NSDictionary *ordinalStyle = DiagramTextStyle(13, UIFontWeightMedium);
        UIColor *selectedColor = ChildUI.mintGreen, *paper = ChildUI.creamBackground, *ink = ChildUI.brownText;
        NSUInteger selectedCount = (NSUInteger)self.numerator;
        for (NSUInteger index = 0; index < _grid.count; index++) {
            CGRect segment = [self markRectAtIndex:index];
            BOOL selected = index < selectedCount;
            [(selected ? selectedColor : paper) setFill];
            UIRectFill(segment);
            [ink setStroke];
            UIBezierPath *outline = [UIBezierPath bezierPathWithRect:CGRectInset(segment, 0.5, 0.5)];
            outline.lineWidth = 1; [outline stroke];
            if (selected) {
                CGFloat cx = CGRectGetMidX(segment), cy = CGRectGetMidY(segment);
                CGFloat arm = MIN(8, segment.size.width * 0.22);
                UIBezierPath *tick = [UIBezierPath bezierPath];
                [tick moveToPoint:CGPointMake(cx - arm, cy)];
                [tick addLineToPoint:CGPointMake(cx - arm * 0.2, cy + arm * 0.7)];
                [tick addLineToPoint:CGPointMake(cx + arm, cy - arm * 0.7)];
                tick.lineWidth = 2.2; tick.lineCapStyle = kCGLineCapRound; [tick stroke];
            }
            NSString *ordinal = [NSString stringWithFormat:@"%ld", (long)index + 1];
            [ordinal drawInRect:CGRectMake(segment.origin.x, CGRectGetMaxY(segment) + 6, segment.size.width, 18)
                  withAttributes:ordinalStyle];
        }
    }
    if (self.kind != CLConceptKindEmpty && !_grid.count) {
        [self drawText:@"沒有點點，數量是 0" rect:CGRectMake(0, (bounds.size.height - 28) / 2, bounds.size.width, 56)
                  size:20 weight:UIFontWeightSemibold];
    }
}

- (void)drawCardsInBounds:(CGRect)bounds {
    BOOL placeValue = self.kind == CLConceptKindPlaceValue;
    NSArray<NSString *> *values = placeValue ? self.placeValueLines : self.cardValues;
    NSUInteger count = values.count;
    BOOL stacked = placeValue;
    for (NSString *value in values) {
        if (value.length > 7) stacked = YES;
    }
    CGSize size = bounds.size;
    if (size.height < (placeValue ? count * 40 : stacked ? count * 48 : 76)) {
        NSString *summary = placeValue ? [values componentsJoinedByString:@"\n"] : @"用下方算式看數量";
        [self drawText:summary rect:CGRectInset(bounds, 4, 2) size:18 weight:UIFontWeightMedium];
        return;
    }
    CGFloat width = stacked ? size.width - 2 : (size.width - (count - 1) * 8) / count;
    CGFloat height = stacked ? MIN(placeValue ? 52 : 64, size.height / count) : MIN(112, MAX(1, size.height - 4));
    CGFloat top = (size.height - (stacked ? count : 1) * height) / 2;
    for (NSUInteger index = 0; index < count; index++) {
        CGRect card = stacked ? CGRectMake(1, top + index * height + 2, width, height - 4)
            : CGRectMake(index * (width + 8), top, width, height);
        [[[ChildUI candyColorAtIndex:index] colorWithAlphaComponent:placeValue ? 0.25 : 0.35] setFill];
        UIBezierPath *background = [UIBezierPath bezierPathWithRoundedRect:card cornerRadius:stacked ? 12 : 16];
        [background fill];
        if (!stacked) {
            [[ChildUI.brownText colorWithAlphaComponent:0.35] setStroke];
            [background stroke];
        }
        NSString *value = values[index];
        if (placeValue) {
            [self drawText:value rect:CGRectMake(card.origin.x + 8, CGRectGetMidY(card) - 14, width - 16, 30)
                      size:22 weight:UIFontWeightSemibold];
            continue;
        }
        CGRect title = stacked ? CGRectMake(8, CGRectGetMidY(card) - 12, 76, 24)
            : CGRectMake(card.origin.x + 4, card.origin.y + 12, width - 8, 24);
        CGRect body = stacked ? CGRectMake(92, CGRectGetMidY(card) - 16, MAX(1, width - 100), 32)
            : CGRectMake(card.origin.x + 4, card.origin.y + 42, width - 8, height - 44);
        CGFloat fittingWidth = stacked ? body.size.width : width - 12;
        CGFloat fontSize = MIN(stacked ? 24 : 28, MAX(14, fittingWidth / MAX(1, value.length) * 1.55));
        [self drawText:self.cardTitles[index] rect:title size:16 weight:UIFontWeightSemibold];
        [self drawText:value rect:body size:fontSize weight:UIFontWeightBold];
    }
}


- (UILabel *)labelWithSize:(CGFloat)size weight:(UIFontWeight)weight {
    UILabel *label = [[UILabel alloc] init];
    label.font = [ChildUI scaledRoundedFontOfSize:size weight:weight textStyle:UIFontTextStyleBody maximumPointSize:CGFLOAT_MAX];
    label.adjustsFontForContentSizeCategory = YES;
    label.textAlignment = NSTextAlignmentCenter;
    label.textColor = ChildUI.brownText;
    label.numberOfLines = 0;
    label.isAccessibilityElement = NO;
    return label;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.backgroundColor = ChildUI.creamBackground;
    self.layer.cornerRadius = 20;
    self.clipsToBounds = YES;
    self.isAccessibilityElement = YES;
    self.accessibilityIdentifier = @"mathConcept.diagram";
    self.accessibilityTraits = UIAccessibilityTraitStaticText;
    self.headlineLabel = [self labelWithSize:21 weight:UIFontWeightSemibold];
    self.equationLabel = [self labelWithSize:27 weight:UIFontWeightBold];
    self.explanationLabel = [self labelWithSize:17 weight:UIFontWeightMedium];
    self.diagramLayer = [CLConceptLayer layer];
    __weak typeof(self) weakSelf = self;
    self.diagramLayer.paint = ^(CGRect bounds) { [weakSelf drawDiagramInBounds:bounds]; };
    [self.layer addSublayer:self.diagramLayer];
    for (UILabel *label in @[self.headlineLabel, self.equationLabel, self.explanationLabel]) [self addSubview:label];
    [self clearContent];
    [self registerForTraitChanges:@[UITraitPreferredContentSizeCategory.class] withAction:@selector(contentSizeCategoryChanged)];
    return self;
}

- (CGRect)diagramFrame { return self.diagramLayer.frame; }

- (CGSize)intrinsicContentSize {
    CGFloat width = self.bounds.size.width > 0 ? self.bounds.size.width : 300;
    return CGSizeMake(UIViewNoIntrinsicMetric, [self sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height);
}

- (CLConceptTextHeights)textHeightsAtWidth:(CGFloat)width {
    CGSize limit = CGSizeMake(width, CGFLOAT_MAX);
    return (CLConceptTextHeights){ceil([self.headlineLabel sizeThatFits:limit].height),
        ceil([self.equationLabel sizeThatFits:limit].height), ceil([self.explanationLabel sizeThatFits:limit].height)};
}

- (CGSize)sizeThatFits:(CGSize)size {
    CGFloat outerWidth = isfinite(size.width) && size.width > 24 ? size.width : 300;
    CLConceptTextHeights text = [self textHeightsAtWidth:outerWidth - 24];
    return CGSizeMake(outerWidth, MAX(340, 220 + text.headline + text.equation + text.explanation));
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.lastLayoutWidth != self.bounds.size.width) {
        self.lastLayoutWidth = self.bounds.size.width;
        [self invalidateIntrinsicContentSize];
    }
    CGFloat width = MAX(0, self.bounds.size.width - 24);
    CLConceptTextHeights text = [self textHeightsAtWidth:width];
    self.headlineLabel.frame = CGRectMake(12, 12, width, text.headline);
    self.explanationLabel.frame = CGRectMake(12, self.bounds.size.height - 12 - text.explanation, width, text.explanation);
    self.equationLabel.frame = CGRectMake(12, CGRectGetMinY(self.explanationLabel.frame) - 4 - text.equation, width, text.equation);
    CGFloat diagramTop = CGRectGetMaxY(self.headlineLabel.frame) + 8;
    CGSize size = CGSizeMake(width, MAX(0, CGRectGetMinY(self.equationLabel.frame) - 8 - diagramTop));
    CGRect frame = (CGRect){CGPointMake(12, diagramTop), size};
    if (!self.geometryChanged && CGRectEqualToRect(self.diagramFrame, frame) && self.diagramLayer.contentsScale == self.contentScaleFactor) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.diagramLayer.frame = frame;
    self.diagramLayer.contentsScale = self.contentScaleFactor;
    [CATransaction commit];
    self.geometryChanged = NO;
    self.compactSummary = nil;
    _grid = (CLConceptGrid){0};
    if (size.width > 0 && size.height > 0) {
        if (self.kind == CLConceptKindFraction) [self layoutFractionAtSize:size];
        else if (self.kind == CLConceptKindAddition || self.kind == CLConceptKindSubtraction) [self layoutDotsAtSize:size];
    }
    [self.diagramLayer setNeedsDisplay];
}

- (void)contentSizeCategoryChanged {
    [self invalidateIntrinsicContentSize];
    [self setNeedsLayout];
}

- (BOOL)clearContent {
    [self resetDiagram];
    NSString *message = @"這裡需要正確的乘除算式、20 以內加減或分數。";
    [self showHeadline:@"一起檢查這道題目" equation:@"" detail:message description:message];
    return NO;
}

- (BOOL)showHeadline:(NSString *)headline equation:(NSString *)equation detail:(NSString *)detail description:(NSString *)description {
    self.headlineLabel.text = headline;
    self.equationLabel.text = equation;
    self.explanationLabel.text = detail;
    self.accessibilityLabel = description;
    [self invalidateIntrinsicContentSize];
    [self setNeedsLayout];
    self.geometryChanged = YES;
    return YES;
}

- (void)configureNumberCardsWithTitles:(NSArray<NSString *> *)titles values:(NSArray<NSString *> *)values {
    self.kind = CLConceptKindNumberCards;
    self.cardTitles = titles;
    self.cardValues = values;
}

- (BOOL)configureWithNumber1:(NSInteger)a number2:(NSInteger)b operator:(NSString *)symbol answer:(NSInteger)answer remainder:(NSInteger)remainder {
    if (a < 0 || b < 0 || answer < 0 || remainder < 0) return [self clearContent];
    ArithmeticOperation operation = ArithmeticOperationForSymbol(symbol);
    BOOL addition = operation == ArithmeticOperationAdd;
    [self resetDiagram];
    NSString *headline, *equation, *detail, *description;
    if (addition || operation == ArithmeticOperationSubtract) {
        BOOL valid = addition ? (a <= 20 && b <= 20 - a && answer == a + b) : (a <= 20 && b <= a && answer == a - b);
        if (!valid || remainder != 0) return [self clearContent];
        self.kind = addition ? CLConceptKindAddition : CLConceptKindSubtraction;
        self.primary = a;
        self.secondary = b;
        headline = addition ? @"合起來，一起數一數" : @"拿走一些，還剩多少？";
        equation = [NSString stringWithFormat:@"%ld %@ %ld = %ld", (long)a, addition ? @"+" : @"−", (long)b, (long)answer];
        detail = [NSString stringWithFormat:addition ? @"先有 %ld，再加 %ld，共 %ld。" : @"原來 %ld，劃掉 %ld，留下 %ld。",
                  (long)a, (long)b, (long)answer];
        description = [NSString stringWithFormat:@"%@。每個點表示一個。%@", equation, detail];
    } else if (operation == ArithmeticOperationMultiply) {
        if (remainder || (b && a > NSIntegerMax / b) || a * b != answer) return [self clearContent];
        headline = [NSString stringWithFormat:@"每組 %ld，共 %ld 組", (long)a, (long)b];
        equation = [NSString stringWithFormat:@"%ld × %ld = %ld", (long)a, (long)b, (long)answer];
        if (a > 10 && a <= 999 && b > 0 && b <= 9) {
            self.kind = CLConceptKindPlaceValue;
            NSMutableArray *lines = [NSMutableArray array], *parts = [NSMutableArray array];
            for (NSInteger place = 100; place >= 1; place /= 10) {
                NSInteger part = a / place % 10 * place;
                if (part == 0) continue;
                [lines addObject:[NSString stringWithFormat:@"%ld × %ld = %ld", (long)part, (long)b, (long)(part * b)]];
                [parts addObject:@(part * b).stringValue];
            }
            self.placeValueLines = lines;
            headline = @"拆成百、十、個，再相乘";
            detail = [NSString stringWithFormat:@"最後合起來：%@ = %ld", [parts componentsJoinedByString:@" + "], (long)answer];
        } else {
            [self configureNumberCardsWithTitles:@[@"每組", @"組數", @"總數"] values:@[@(a).stringValue, @(b).stringValue, @(answer).stringValue]];
            detail = @"數量較大，用數字卡表示，不是用點點數。";
        }
        description = [NSString stringWithFormat:@"%ld 組，每組 %ld，總共 %ld。%@。%@", (long)b, (long)a, (long)answer, equation, detail];
    } else if (operation == ArithmeticOperationDivide) {
        if (b == 0 || a / b != answer || a % b != remainder) return [self clearContent];
        headline = [NSString stringWithFormat:@"%ld ÷ %ld = %ld", (long)a, (long)b, (long)answer];
        equation = [NSString stringWithFormat:@"%ld = %ld × %ld", (long)a, (long)b, (long)answer];
        if (remainder) {
            headline = [headline stringByAppendingFormat:@" 餘 %ld", (long)remainder];
            equation = [equation stringByAppendingFormat:@" + %ld", (long)remainder];
        }
        [self configureNumberCardsWithTitles:@[@"每組", @"完整組", @"剩下"]
            values:@[@(b).stringValue, @(answer).stringValue, @(remainder).stringValue]];
        NSString *remainderText = remainder ? [NSString stringWithFormat:@"剩下 %ld，不夠再分一組。", (long)remainder] : @"剛好分完，沒有剩下。";
        detail = [NSString stringWithFormat:@"每組 %ld，共 %ld 組。%@", (long)b, (long)answer, remainderText];
        description = [NSString stringWithFormat:@"%@。%@。%@數字卡表示每組數量、完整組數和剩下數量，不是點點圖。",
            headline, equation, detail];
    } else {
        return [self clearContent];
    }
    return [self showHeadline:headline equation:equation detail:detail description:description];
}

- (BOOL)configureWithNumerator:(NSInteger)numerator denominator:(NSInteger)denominator {
    if (denominator <= 0 || denominator > CLMaximumFractionSegments || numerator < 0 || numerator > denominator) {
        return [self clearContent];
    }
    [self resetDiagram];
    self.kind = CLConceptKindFraction;
    self.primary = numerator;
    self.secondary = denominator;
    NSString *equation = [NSString stringWithFormat:@"%ld/%ld", (long)numerator, (long)denominator];
    NSString *detail = [NSString stringWithFormat:@"全部 %ld 等份，選了 %ld 份。\n每一份都是 1/%ld。", (long)denominator, (long)numerator, (long)denominator];
    NSString *description = [NSString stringWithFormat:@"把一個整體平均分成 %ld 份，每一份同樣大。選了 %ld 份，表示 %ld 分之 %ld。有勾勾的格子是選取的部分。",
        (long)denominator, (long)numerator, (long)denominator, (long)numerator];
    return [self showHeadline:@"一個整體，每份一樣大" equation:equation detail:detail description:description];
}
@end
