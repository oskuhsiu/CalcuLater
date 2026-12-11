#import "VerticalArithmeticBoardView.h"
#import "ChildUIKit.h"
#import "TeachingMotion.h"
#import "TeachingBoardDrawing.h"
#import <math.h>

static const NSTimeInterval VABExchangeDuration = 0.88;
static const CGFloat VABInset = 16.0;
static const CGFloat VABUnitGap = 6.0;
static const CGFloat VABExchangeHandoff = 0.5;
// The 28 pt sign has its own lane, outside both 4 pt outline outsets.
static const CGFloat VABExchangeLane = 40.0;

typedef NS_ENUM(NSUInteger, VABExchangeGroup) {
    VABExchangedSource,
    VABExchangedDestination,
    VABRetainedSource,
    VABRetainedDestination,
    VABExchangeGroupCount
};

typedef struct {
    NSInteger place;
    NSInteger count;
} VABMaterial;

typedef struct {
    CGSize unit, pitch;
    NSInteger columns, rows;
    BOOL fixed;
} VABUnitGrid;

typedef struct {
    CGRect caption;
    CGRect units;
    VABUnitGrid grid;
} VABExchangeGroupLayout;

typedef struct {
    CGRect scope;
    CGRect mode;
    CGRect sign;
    CGRect counts;
    VABExchangeGroupLayout groups[VABExchangeGroupCount];
    CGFloat height;
} VABExchangeLayout;

static CGSize VABUnitSize(NSInteger place) {
    return place == 1 ? CGSizeMake(13, 40) : CGSizeMake(22, 22);
}

static VABUnitGrid VABMeasureUnits(VABMaterial material, CGSize area, BOOL fixed) {
    if (!material.count) return (VABUnitGrid){0};
    CGSize unit = VABUnitSize(material.place);
    CGSize pitch = CGSizeMake(unit.width + VABUnitGap, unit.height + VABUnitGap);
    NSInteger cap = fixed ? MAX(1, (NSInteger)floor((area.width + VABUnitGap) / pitch.width))
        : (area.width < 180 && material.place != 1 ? 5 : 10);
    NSInteger columns = MIN(cap, material.count);
    NSInteger rows = (material.count + columns - 1) / columns;
    if (!fixed) {
        pitch = CGSizeMake(area.width / columns, area.height / rows);
        unit.width = MAX(1, MIN(unit.width, pitch.width - 3));
        unit.height = MIN(material.place == 1 ? unit.height : unit.width, pitch.height - 4);
    }
    return (VABUnitGrid){unit, pitch, columns, rows, fixed};
}

static CGFloat VABGridHeight(VABUnitGrid grid) {
    return grid.rows ? (grid.rows - 1) * grid.pitch.height + grid.unit.height : 0;
}

static NSString * const VABScope = @"這一步兩欄，不是整題全部";
static NSString * const VABComparison = @"換前、換後比一比";
static NSString * const VABPlaying = @"圈起這一組，再換一換";

NSString *VerticalPlaceName(NSInteger column, NSInteger columnCount) {
    return ArithmeticPlaceName(columnCount - 1 - column);
}

NSString *VerticalUnitName(NSInteger column, NSInteger columnCount) {
    return ArithmeticUnitName(columnCount - 1 - column);
}

static CGFloat VABFitPair(CGFloat widths[2], CGFloat gap, CGFloat minimum) {
    CGFloat natural = widths[0] + gap + widths[1];
    CGFloat padding = MAX(0, minimum - natural);
    widths[0] += padding / 2;
    widths[1] += padding / 2;
    return natural + padding;
}

static CAShapeLayer *VABStroke(UIBezierPath *path) {
    CAShapeLayer *stroke = [CAShapeLayer layer];
    stroke.path = path.CGPath;
    stroke.strokeColor = ChildUI.brownText.CGColor;
    stroke.fillColor = UIColor.clearColor.CGColor;
    stroke.lineWidth = 2;
    return stroke;
}

static CAKeyframeAnimation *VABKeyframes(NSString *key, NSArray<NSNumber *> *values,
    NSArray<NSNumber *> *times, CFTimeInterval duration) {
    CAKeyframeAnimation *animation = [CAKeyframeAnimation animationWithKeyPath:key];
    animation.values = values;
    animation.keyTimes = times;
    animation.duration = duration;
    return animation;
}

static void VABHoldEndpoint(CAAnimation *animation) {
    animation.fillMode = kCAFillModeForwards;
    animation.removedOnCompletion = NO;
}

static CAAnimationGroup *VABExchangeGroupAnimation(NSArray<CAAnimation *> *animations) {
    CAAnimationGroup *group = [CAAnimationGroup animation];
    group.animations = animations;
    group.duration = VABExchangeDuration;
    return group;
}

static NSArray<NSNumber *> *VABHandoffTimes(void) {
    return @[@0, @(VABExchangeHandoff), @1];
}

static CAKeyframeAnimation *VABOwnership(BOOL source) {
    CAKeyframeAnimation *animation = VABKeyframes(@"opacity", source ? @[@1, @0, @0] : @[@0, @1, @1],
        VABHandoffTimes(), VABExchangeDuration);
    animation.calculationMode = kCAAnimationDiscrete;
    return animation;
}

/// One concrete unit, not one accessibility element per dot. A ten is a segmented
/// rod, a hundred a labelled block. Higher places retain an explicit unit label.
@interface VABUnitView : UIView
@property (nonatomic) NSInteger place;
@property (nonatomic) BOOL crossedOut;
@property (nonatomic, strong) UIColor *unitColor;
@end

@implementation VABUnitView
- (void)drawRect:(CGRect)rect {
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (!context) return;
    CGRect body = CGRectInset(self.bounds, 2, 2);
    [self.unitColor setFill];
    [ChildUI.brownText setStroke];
    UIBezierPath *shape = [UIBezierPath bezierPathWithRoundedRect:body cornerRadius:self.place == 0 ? body.size.width / 2 : 3];
    shape.lineWidth = 1;
    [shape fill];
    [shape stroke];
    if (self.place == 1) {
        CGContextSetStrokeColorWithColor(context, [ChildUI.brownText colorWithAlphaComponent:0.45].CGColor);
        CGContextSetLineWidth(context, 0.7);
        for (NSInteger i = 1; i < 10; i++) {
            CGFloat y = CGRectGetMinY(body) + body.size.height * i / 10;
            CGContextMoveToPoint(context, CGRectGetMinX(body), y);
            CGContextAddLineToPoint(context, CGRectGetMaxX(body), y);
        }
        CGContextStrokePath(context);
    } else if (self.place >= 2) {
        NSDictionary *attributes = @{NSFontAttributeName:[ChildUI roundedFontOfSize:MIN(13, body.size.width * 0.7) weight:UIFontWeightBold], NSForegroundColorAttributeName:ChildUI.brownText};
        NSString *unit = ArithmeticUnitName(self.place);
        CGSize textSize = [unit sizeWithAttributes:attributes];
        [unit drawAtPoint:CGPointMake(CGRectGetMidX(body) - textSize.width / 2, CGRectGetMidY(body) - textSize.height / 2) withAttributes:attributes];
    }
    if (self.crossedOut) {
        CGContextSetStrokeColorWithColor(context, ChildUI.brownText.CGColor);
        CGContextSetLineWidth(context, 2);
        CGContextMoveToPoint(context, CGRectGetMinX(body), CGRectGetMaxY(body));
        CGContextAddLineToPoint(context, CGRectGetMaxX(body), CGRectGetMinY(body));
        CGContextStrokePath(context);
    }
}
@end

@interface VABExchangeMaterial : NSObject
@property (nonatomic) VABMaterial material;
@property (nonatomic, copy) NSString *caption;
@property (nonatomic, copy) NSArray<VABUnitView *> *units;
@property (nonatomic, strong) CAShapeLayer *outline;
@end

@implementation VABExchangeMaterial
@end

typedef struct {
    CGFloat width;
    CGFloat headingHeight;
    CGFloat annotationHeight;
    CGFloat operandHeight;
    CGFloat answerHeight;
    CGFloat gridHeight;
    CGFloat illustrationHeight;
    CGFloat height;
    VABExchangeLayout exchange;
} VABMetrics;

@interface VerticalArithmeticBoardView ()
@property (nonatomic, strong, readwrite, nullable) ArithmeticTeachingSequence *sequence;
@property (nonatomic, assign, readwrite) NSInteger currentStepIndex;
@property (nonatomic, strong, readwrite, nullable) ArithmeticTeachingStep *currentStep;
@property (nonatomic, strong) UIView *contentView;
@property (nonatomic, strong) UIView *gridView;
@property (nonatomic, strong) UIView *illustrationView;
@property (nonatomic, strong) NSMutableArray<UILabel *> *annotationLabels;
@property (nonatomic, strong) UILabel *writtenAnswerLabel;
@property (nonatomic, copy) NSArray<VABExchangeMaterial *> *exchangeMaterials;
@property (nonatomic, strong) UILabel *exchangeModeLabel;
@property (nonatomic, strong) UILabel *exchangeEqualsLabel;
@property (nonatomic) CFTimeInterval exchangeAnimationStartTime;
@property (nonatomic, strong) NSMutableSet<CALayer *> *animatedLayers;
@property (nonatomic, strong) NSMutableArray<UIView *> *transientViews;
@property (nonatomic, strong, nullable) CADisplayLink *animationDisplayLink;
@property (nonatomic) CFTimeInterval animationEndTime;
@property (nonatomic) CGSize renderedSize;
@property (nonatomic) VABMetrics measuredLayout;
@property (nonatomic) BOOL needsSnapshotLayout;
@property (nonatomic) BOOL playsWrittenExchange;
@property (nonatomic, assign, readwrite) VerticalArithmeticPlaybackState playbackState;
@property (nonatomic, strong) UIAccessibilityElement *summaryElement;
@property (nonatomic, strong) UIAccessibilityElement *concreteElement;
- (void)animationTick:(CADisplayLink *)link;
- (VABExchangeLayout)exchangeLayoutForWidth:(CGFloat)width;
@end

@implementation VerticalArithmeticBoardView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    _currentStepIndex = NSNotFound;
    _annotationLabels = [NSMutableArray array];
    _animatedLayers = [NSMutableSet set];
    _transientViews = [NSMutableArray array];
    self.backgroundColor = ChildUI.creamBackground;
    self.layer.cornerRadius = 24;
    self.clipsToBounds = YES;
    self.accessibilityIdentifier = @"verticalTeachingBoardContainer";
    self.accessibilityLabel = @"一步一步看直式";
    self.accessibilityLanguage = @"zh-TW";
    self.accessibilityTraits = UIAccessibilityTraitStaticText;
    TeachingObservePlayback(self, @selector(stopForNotification:), @selector(stopForNotification:), @selector(contentSizeChanged:), YES);
    return self;
}

- (void)dealloc {
    [_animationDisplayLink invalidate];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

#pragma mark - Deterministic snapshots

- (BOOL)configureWithSequence:(ArithmeticTeachingSequence *)sequence stepIndex:(NSInteger)stepIndex animated:(BOOL)animated {
    [self cancelAnimations];
    if (!sequence.isValid || stepIndex < 0 || stepIndex >= (NSInteger)sequence.steps.count) {
        self.sequence = nil;
        self.currentStep = nil;
        self.currentStepIndex = NSNotFound;
        self.measuredLayout = (VABMetrics){0};
        self.exchangeMaterials = nil;
        [self clearSnapshot];
        self.isAccessibilityElement = NO;
        self.accessibilityValue = nil;
        [self invalidateIntrinsicContentSize];
        return NO;
    }
    // Replay of the same immutable snapshot must not replace unchanged objects.
    // A real width/trait change still requests a new measured layout.
    ArithmeticTeachingStep *step = sequence.steps[stepIndex];
    BOOL sameSnapshot = self.sequence == sequence && self.currentStep == step && self.contentView;
    self.playbackState = VerticalArithmeticPlaybackStateStill;
    self.playsWrittenExchange = YES;
    self.sequence = sequence;
    self.currentStepIndex = stepIndex;
    self.currentStep = step;
    if (!sameSnapshot) {
        self.measuredLayout = (VABMetrics){0};
        self.exchangeMaterials = step.kind == ArithmeticTeachingStepKindRegroup ? [self materialsForExchange] : nil;
        [self updateSpokenSummary];
        self.needsSnapshotLayout = YES;
        [self invalidateIntrinsicContentSize];
        [self setNeedsLayout];
    }
    self.isAccessibilityElement = NO;
    [self layoutIfNeeded];
    // The convenience path must obey the same full-material admission as the
    // controller-owned playback path, including newly added retained rows.
    if (animated) [self playCurrentActionInVisibleRect:self.bounds];
    return YES;
}

- (BOOL)showStepAtIndex:(NSInteger)stepIndex animated:(BOOL)animated {
    return [self configureWithSequence:self.sequence stepIndex:stepIndex animated:animated];
}

- (void)clearSnapshot {
    self.summaryElement = nil;
    self.concreteElement = nil;
    [self.contentView removeFromSuperview];
    self.contentView = nil;
    self.gridView = nil;
    self.illustrationView = nil;
    [self.annotationLabels removeAllObjects];
    self.writtenAnswerLabel = nil;
    self.exchangeModeLabel = nil;
    self.exchangeEqualsLabel = nil;
    for (VABExchangeMaterial *material in self.exchangeMaterials) {
        material.units = nil;
        material.outline = nil;
    }
}

- (BOOL)validColumn:(NSInteger)column {
    return column >= 0 && column < self.sequence.columnCount;
}

- (NSString *)exchangeCountsText {
    ArithmeticTeachingStep *step = self.currentStep;
    return [NSString stringWithFormat:@"%@ %@ → %@　・　%@ %@ → %@",
            VerticalPlaceName(step.sourceColumn, self.sequence.columnCount), step.workingDigitsBefore[step.sourceColumn], step.workingDigits[step.sourceColumn],
            VerticalPlaceName(step.destinationColumn, self.sequence.columnCount), step.workingDigitsBefore[step.destinationColumn], step.workingDigits[step.destinationColumn]];
}

- (void)updateSpokenSummary {
    ArithmeticTeachingStep *step = self.currentStep;
    ArithmeticProblem *problem = self.sequence.problem;
    NSString *spokenProblem = [NSString stringWithFormat:@"%ld %@ %ld。", (long)problem.number1,
                               [problem.operatorSymbol isEqualToString:@"+"] ? @"加" : @"減", (long)problem.number2];
    NSMutableArray<NSString *> *parts = [NSMutableArray arrayWithObjects:spokenProblem, step.explanation, nil];
    if (step.kind == ArithmeticTeachingStepKindPrediction && step.prompt.length) [parts addObject:step.prompt];
    if (step.kind == ArithmeticTeachingStepKindRegroup) {
        [parts addObject:VABScope];
        [parts addObject:[self exchangeCountsText]];
        [parts addObject:self.exchangeMaterials[VABRetainedSource].caption];
        [parts addObject:self.exchangeMaterials[VABRetainedDestination].caption];
    }
    NSMutableArray<NSString *> *written = [NSMutableArray array];
    for (NSInteger column = 0; column < self.sequence.columnCount; column++) {
        id digit = step.visibleAnswerDigits[column];
        if ([digit isKindOfClass:NSNumber.class]) [written addObject:[NSString stringWithFormat:@"%@寫 %@", VerticalPlaceName(column, self.sequence.columnCount), digit]];
    }
    [parts addObject:written.count ? [written componentsJoinedByString:@"，"] : @"答案還沒寫，先看這一步。"];
    self.accessibilityValue = [parts componentsJoinedByString:@" "];
}

- (BOOL)isPlaying { return self.playbackState == VerticalArithmeticPlaybackStatePlaying; }

- (NSString *)playbackDescription {
    switch (self.playbackState) {
        case VerticalArithmeticPlaybackStatePlaying: return @"正在交換";
        case VerticalArithmeticPlaybackStateCompleted: return @"動態已播放完成";
        case VerticalArithmeticPlaybackStateInterrupted: return @"動態已暫停，停在這一步";
        case VerticalArithmeticPlaybackStateReducedMotion: return @"減少動態，直接看這一步";
        case VerticalArithmeticPlaybackStateStill: return @"停在這一步";
    }
}

- (void)setPlaybackState:(VerticalArithmeticPlaybackState)playbackState {
    _playbackState = playbackState;
    if (self.concreteElement) self.concreteElement.accessibilityValue = self.concreteAccessibilityValue;
}

- (NSString *)concreteAccessibilityValue {
    return [NSString stringWithFormat:@"%@。%@。%@。%@。%@", VABScope, self.exchangeCountsText,
        self.exchangeMaterials[VABRetainedSource].caption, self.exchangeMaterials[VABRetainedDestination].caption, self.playbackDescription];
}

- (UIAccessibilityElement *)accessibleRegion:(NSString *)identifier label:(NSString *)label {
    UIAccessibilityElement *element = [[UIAccessibilityElement alloc] initWithAccessibilityContainer:self];
    element.accessibilityIdentifier = identifier;
    element.accessibilityLabel = label;
    element.accessibilityLanguage = @"zh-TW";
    element.accessibilityTraits = UIAccessibilityTraitStaticText;
    return element;
}

- (NSArray *)accessibilityElements {
    if (!self.currentStep) return @[];
    if (!self.summaryElement) self.summaryElement = [self accessibleRegion:@"verticalTeachingBoard" label:self.accessibilityLabel];
    self.summaryElement.accessibilityValue = self.accessibilityValue;
    self.summaryElement.accessibilityFrameInContainerSpace = self.bounds;
    CGRect concrete = self.currentConcreteTransformationRect;
    if (CGRectIsNull(concrete) || CGRectIsEmpty(concrete)) return @[self.summaryElement];
    if (!self.concreteElement) self.concreteElement = [self accessibleRegion:@"verticalTeachingExchange" label:@"這一步兩欄的交換與不動的數量"];
    self.concreteElement.accessibilityValue = self.concreteAccessibilityValue;
    self.concreteElement.accessibilityFrameInContainerSpace = concrete;
    return @[self.summaryElement, self.concreteElement];
}

#pragma mark - Width-aware layout

- (VABMetrics)metricsForWidth:(CGFloat)width {
    if (self.measuredLayout.width == width) return self.measuredLayout;
    VABMetrics m = {0};
    m.width = MAX(1, width);
    if (!self.currentStep) return m;
    CGFloat textWidth = MAX(1, width - 2 * VABInset);
    UIFont *headingFont = [ChildUI scaledRoundedFontOfSize:15 weight:UIFontWeightBold textStyle:UIFontTextStyleCaption1 maximumPointSize:20];
    CGFloat numberScale = MIN(1.45, [UIFontMetrics.defaultMetrics scaledValueForValue:1]);
    m.headingHeight = ceil(headingFont.lineHeight + 8);
    m.annotationHeight = ceil(28 * numberScale) + 18; // Includes a dedicated exchange-arrow lane.
    m.operandHeight = ceil(40 * numberScale);
    m.answerHeight = ceil(44 * numberScale);
    m.gridHeight = m.headingHeight + m.annotationHeight + m.operandHeight * 2 + 10 + m.answerHeight;
    if (self.currentStep.kind == ArithmeticTeachingStepKindRegroup) {
        m.exchange = [self exchangeLayoutForWidth:textWidth];
        m.illustrationHeight = m.exchange.height;
    } else if ([self validColumn:self.currentStep.activeColumn] && self.currentStep.kind != ArithmeticTeachingStepKindPrediction) {
        m.illustrationHeight = 100 + TeachingBoardTextHeight([self illustrationTitle], TeachingBoardFont(self, UIFontTextStyleBody, 18, UIFontWeightMedium, 30), textWidth - 20, NO);
    }
    m.height = VABInset + m.gridHeight + (m.illustrationHeight ? 12 + m.illustrationHeight : 0) + VABInset;
    self.measuredLayout = m;
    return m;
}

- (CGSize)sizeThatFits:(CGSize)size {
    CGFloat width = isfinite(size.width) && size.width > 0 ? size.width : MAX(1, CGRectGetWidth(self.bounds));
    return CGSizeMake(width, [self metricsForWidth:width].height);
}

- (CGRect)currentConcreteTransformationRect {
    if (!self.currentStep || self.currentStep.kind != ArithmeticTeachingStepKindRegroup || !self.illustrationView) return CGRectNull;
    return [self.illustrationView convertRect:self.illustrationView.bounds toView:self];
}

- (CGRect)currentWrittenRect {
    return self.gridView ? [self.gridView convertRect:self.gridView.bounds toView:self] : CGRectNull;
}

- (CGRect)currentActionRect {
    if (self.currentStep.kind == ArithmeticTeachingStepKindRegroup) return self.currentConcreteTransformationRect;
    UILabel *answer = self.writtenAnswerLabel;
    return answer ? [answer convertRect:CGRectInset(answer.bounds, -5, -5) toView:self] : CGRectNull;
}

- (CGRect)currentPlaybackRect {
    if (self.currentStep.kind == ArithmeticTeachingStepKindRegroup && self.playsWrittenExchange) return self.currentTransformationRect;
    return self.currentActionRect;
}

- (CGRect)currentTransformationRect {
    CGRect concrete = self.currentConcreteTransformationRect;
    if (CGRectIsNull(concrete) || !self.gridView) return CGRectNull;
    return CGRectUnion(self.currentWrittenRect, concrete);
}

- (CGSize)intrinsicContentSize {
    CGFloat width = CGRectGetWidth(self.bounds);
    return CGSizeMake(UIViewNoIntrinsicMetric, width > 0 ? [self sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height : UIViewNoIntrinsicMetric);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size = self.bounds.size;
    BOOL widthChanged = self.renderedSize.width != size.width;
    if (!CGSizeEqualToSize(self.renderedSize, size)) [self cancelAnimations];
    self.renderedSize = size;
    if (!widthChanged && !self.needsSnapshotLayout) return;
    if (widthChanged) [self invalidateIntrinsicContentSize];
    self.needsSnapshotLayout = NO;
    [self rebuildSnapshot];
}

- (void)rebuildSnapshot {
    [self clearSnapshot];
    if (!self.currentStep || CGRectGetWidth(self.bounds) <= 0) return;
    VABMetrics m = [self metricsForWidth:CGRectGetWidth(self.bounds)];
    self.contentView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, m.width, m.height)];
    self.contentView.accessibilityElementsHidden = YES;
    [self addSubview:self.contentView];
    CGFloat availableWidth = MAX(1, m.width - 2 * VABInset);
    CGFloat gridWidth = MIN(availableWidth, self.sequence.columnCount * 78 + 26);
    self.gridView = [[UIView alloc] initWithFrame:CGRectMake((m.width - gridWidth) / 2, VABInset, gridWidth, m.gridHeight)];
    self.gridView.accessibilityIdentifier = @"verticalTeachingGrid";
    [self.contentView addSubview:self.gridView];
    CGFloat operatorWidth = MIN(26, gridWidth * 0.12);
    CGFloat cellWidth = (gridWidth - operatorWidth) / self.sequence.columnCount;
    CGFloat numberSize = MIN(m.operandHeight * 0.72, cellWidth * 0.74);
    UIFont *numberFont = [ChildUI roundedMonoFontOfSize:numberSize weight:UIFontWeightSemibold];
    UIFont *annotationFont = [ChildUI roundedMonoFontOfSize:MIN(28, cellWidth * 0.58) weight:UIFontWeightBold];
    UIFont *headingFont = [ChildUI scaledRoundedFontOfSize:15 weight:UIFontWeightBold textStyle:UIFontTextStyleCaption1 maximumPointSize:20];
    CGFloat annotationY = m.headingHeight + 18;
    CGFloat firstY = m.headingHeight + m.annotationHeight;
    CGFloat secondY = firstY + m.operandHeight;
    CGFloat lineY = secondY + m.operandHeight + 4;
    CGFloat answerY = secondY + m.operandHeight + 10;
    BOOL addition = [self.sequence.problem.operatorSymbol isEqualToString:@"+"];
    ArithmeticTeachingStep *step = self.currentStep;

    enum { RewriteRow = 1, FirstRow, AnswerRow = 4, GridRowCount };
    static NSString *const rowNames[] = {@"verticalPlace", @"verticalWorking", @"verticalFirst", @"verticalSecond", @"verticalAnswer"};
    UIFont *fonts[GridRowCount] = {headingFont, annotationFont, numberFont, numberFont, numberFont};
    for (NSInteger column = 0; column < self.sequence.columnCount; column++) {
        CGFloat x = operatorWidth + column * cellWidth;
        CGRect columnFrame = CGRectMake(x + 2, 0, MAX(1, cellWidth - 4), m.gridHeight);
        if (column == step.activeColumn || (step.kind == ArithmeticTeachingStepKindRegroup && (column == step.sourceColumn || column == step.destinationColumn))) {
            UIView *focus = [[UIView alloc] initWithFrame:columnFrame];
            focus.backgroundColor = [(column == step.sourceColumn ? ChildUI.pumpkinOrange : ChildUI.skyBlue) colorWithAlphaComponent:0.20];
            focus.layer.cornerRadius = 14;
            focus.layer.borderColor = [ChildUI.brownText colorWithAlphaComponent:0.28].CGColor;
            focus.layer.borderWidth = 1;
            focus.accessibilityIdentifier = [NSString stringWithFormat:@"verticalFocus%ld", (long)column];
            [self.gridView addSubview:focus];
        }
        NSString *annotation = @"";
        BOOL rewritten = !addition && ![step.workingDigits[column] isEqual:step.firstDigits[column]];
        if (rewritten) annotation = step.workingDigits[column].stringValue;
        else if (addition && step.carryDigits[column].integerValue > 0) annotation = [NSString stringWithFormat:@"+%@", step.carryDigits[column]];
        else if (addition && column == step.activeColumn &&
                 (step.kind == ArithmeticTeachingStepKindColumnCalculation || step.kind == ArithmeticTeachingStepKindRegroup)) annotation = step.workingDigits[column].stringValue;
        id answerDigit = step.visibleAnswerDigits[column];
        BOOL written = [answerDigit isKindOfClass:NSNumber.class];
        NSString *texts[GridRowCount] = {
            VerticalPlaceName(column, self.sequence.columnCount), annotation,
            column >= self.sequence.firstOperandStartColumn ? step.firstDigits[column].stringValue : @"",
            column >= self.sequence.secondOperandStartColumn ? step.secondDigits[column].stringValue : @"",
            written ? [answerDigit stringValue] : @""
        };
        CGRect frames[GridRowCount] = {
            CGRectMake(x, 0, cellWidth, m.headingHeight),
            CGRectMake(x + 2, annotationY, MAX(1, cellWidth - 4), m.annotationHeight - 18),
            CGRectMake(x, firstY, cellWidth, m.operandHeight),
            CGRectMake(x, secondY, cellWidth, m.operandHeight),
            CGRectMake(x, answerY, cellWidth, m.answerHeight)
        };
        for (NSUInteger row = 0; row < GridRowCount; row++) {
            NSString *identifier = [NSString stringWithFormat:@"%@%ld", rowNames[row], (long)column];
            UILabel *label = TeachingBoardLabel(self.gridView, frames[row], identifier, fonts[row], texts[row], TeachingBoardLabelCenteredSingleLine);
            if (row == RewriteRow) {
                if (annotation.length) {
                    label.backgroundColor = [ChildUI.eggYolk colorWithAlphaComponent:0.40];
                    label.layer.cornerRadius = 10;
                    label.clipsToBounds = YES;
                }
                [self.annotationLabels addObject:label];
            } else if (row == FirstRow && rewritten && label.text.length) {
                label.attributedText = [[NSAttributedString alloc] initWithString:label.text attributes:@{
                    NSStrikethroughStyleAttributeName:@(NSUnderlineStyleSingle), NSForegroundColorAttributeName:[ChildUI.brownText colorWithAlphaComponent:0.65]}];
            } else if (row == AnswerRow && step.kind == ArithmeticTeachingStepKindWriteAnswer && column == step.activeColumn && written) {
                self.writtenAnswerLabel = label;
            }
        }
        if (!written && column >= self.sequence.answerStartColumn) {
            UIView *placeholder = [[UIView alloc] initWithFrame:CGRectMake(x + cellWidth * 0.31, answerY + m.answerHeight * 0.76, cellWidth * 0.38, 2)];
            placeholder.backgroundColor = [ChildUI.brownText colorWithAlphaComponent:0.25];
            placeholder.accessibilityIdentifier = [NSString stringWithFormat:@"verticalBlank%ld", (long)column];
            [self.gridView addSubview:placeholder];
        }
    }
    TeachingBoardLabel(self.gridView, CGRectMake(0, secondY, operatorWidth, m.operandHeight), @"verticalOperator", numberFont, addition ? @"+" : @"−", TeachingBoardLabelCenteredSingleLine);
    UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, lineY, gridWidth, 2)];
    line.backgroundColor = ChildUI.brownText;
    [self.gridView addSubview:line];
    if (step.kind == ArithmeticTeachingStepKindRegroup) {
        CGFloat origin = operatorWidth + 2 + MAX(1, cellWidth - 4) / 2;
        [self addExchangeArrowFrom:origin + cellWidth * step.sourceColumn
                                to:origin + cellWidth * step.destinationColumn y:m.headingHeight + 9];
    }

    CGFloat y = CGRectGetMaxY(self.gridView.frame) + 12;
    if (m.illustrationHeight > 0) {
        self.illustrationView = [[UIView alloc] initWithFrame:CGRectMake(VABInset, y, availableWidth, m.illustrationHeight)];
        self.illustrationView.backgroundColor = [ChildUI.mintGreen colorWithAlphaComponent:0.18];
        self.illustrationView.layer.cornerRadius = 16;
        self.illustrationView.accessibilityIdentifier = @"verticalUnitIllustration";
        [self.contentView addSubview:self.illustrationView];
        if (step.kind == ArithmeticTeachingStepKindRegroup) [self buildExchangeIllustration:m.exchange];
        else [self buildColumnIllustrationAtTitleHeight:m.illustrationHeight - 100];
    }
}

- (void)addExchangeArrowFrom:(CGFloat)start to:(CGFloat)end y:(CGFloat)y {
    CGFloat direction = end > start ? 1 : -1;
    UIBezierPath *path = [UIBezierPath bezierPath];
    [path moveToPoint:CGPointMake(start, y)];
    [path addLineToPoint:CGPointMake(end - 5 * direction, y)];
    [path moveToPoint:CGPointMake(end - 11 * direction, y - 4)];
    [path addLineToPoint:CGPointMake(end - 5 * direction, y)];
    [path addLineToPoint:CGPointMake(end - 11 * direction, y + 4)];
    CAShapeLayer *arrow = VABStroke(path);
    arrow.name = @"verticalExchangeArrow";
    [self.gridView.layer addSublayer:arrow];
}

#pragma mark - Bounded, meaningful concrete units

- (NSArray<VABExchangeMaterial *> *)materialsForExchange {
    ArithmeticTeachingStep *step = self.currentStep;
    NSInteger source = step.sourceColumn, destination = step.destinationColumn;
    NSInteger sourceAfter = step.workingDigits[source].integerValue;
    NSInteger destinationBefore = step.workingDigitsBefore[destination].integerValue;
    NSInteger place = self.sequence.columnCount - 1;
    const VABMaterial amounts[] = {
        {place - source, step.workingDigitsBefore[source].integerValue - sourceAfter},
        {place - destination, step.workingDigits[destination].integerValue - destinationBefore},
        {place - source, sourceAfter},
        {place - destination, destinationBefore}
    };
    NSMutableArray<VABExchangeMaterial *> *materials = [NSMutableArray arrayWithCapacity:VABExchangeGroupCount];
    for (VABExchangeGroup role = 0; role < VABExchangeGroupCount; role++) {
        VABExchangeMaterial *group = [[VABExchangeMaterial alloc] init];
        VABMaterial amount = amounts[role];
        group.material = amount;
        NSString *caption = [NSString stringWithFormat:@"%ld 個%@", (long)amount.count, ArithmeticUnitName(amount.place)];
        group.caption = role < VABRetainedSource ? caption : [NSString stringWithFormat:@"%@%@ %@，不換",
            ArithmeticPlaceName(amount.place), role == VABRetainedSource ? @"留下" : @"原有", caption];
        [materials addObject:group];
    }
    return materials;
}

- (CGFloat)widthForCaption:(NSString *)text font:(UIFont *)font wraps:(BOOL)wraps {
    CGFloat upper = ceil([text sizeWithAttributes:@{NSFontAttributeName:font}].width) + 1;
    if (!wraps) return upper;
    CGFloat lower = 1;
    CGFloat twoLines = 2 * TeachingBoardTextHeight(text, font, upper, NO);
    // Find the actual wrapping boundary, rather than estimating CJK glyph widths.
    while (upper - lower > 1) {
        CGFloat width = floor((lower + upper) / 2);
        if (TeachingBoardTextHeight(text, font, width, NO) <= twoLines) upper = width;
        else lower = width;
    }
    return ceil(upper);
}

- (CGFloat)shortRowWidthForMaterial:(VABMaterial)material {
    if (material.count == 0) return 0;
    CGSize unit = VABUnitSize(material.place);
    NSInteger rows = material.place == 1 ? 1 : 2;
    NSInteger columns = (material.count + rows - 1) / rows;
    return columns * unit.width + (columns - 1) * VABUnitGap;
}

- (VABExchangeLayout)exchangeLayoutForWidth:(CGFloat)width {
    VABExchangeLayout layout = {0};
    NSArray<VABExchangeMaterial *> *materials = self.exchangeMaterials;
    UIFont *font = TeachingBoardFont(self, UIFontTextStyleCallout, 17, UIFontWeightBold, 24);
    UIFont *scopeFont = TeachingBoardFont(self, UIFontTextStyleCaption1, 15, UIFontWeightMedium, 22);
    const CGFloat groupGap = 12;
    CGFloat groupWidths[VABExchangeGroupCount];
    for (VABExchangeGroup group = 0; group < VABExchangeGroupCount; group++) {
        VABExchangeMaterial *material = materials[group];
        CGFloat captionWidth = [self widthForCaption:material.caption font:font wraps:group >= VABRetainedSource];
        groupWidths[group] = MAX(captionWidth, [self shortRowWidthForMaterial:material.material]);
    }

    CGFloat modeWidth = MAX([self widthForCaption:VABComparison font:font wraps:NO],
                            [self widthForCaption:VABPlaying font:font wraps:NO]);
    CGFloat exchangeWidth = VABFitPair(groupWidths + VABExchangedSource, VABExchangeLane, modeWidth);
    CGFloat retainedWidth = VABFitPair(groupWidths + VABRetainedSource, groupGap, [self widthForCaption:VABScope font:scopeFont wraps:NO]);
    BOOL wide = exchangeWidth + groupGap + retainedWidth <= width - 12;
    CGFloat inset = wide ? 6 : 10;
    CGFloat innerWidth = MAX(1, width - 2 * inset);
    CGFloat half = MAX(1, (innerWidth - VABExchangeLane) / 2);
    if (wide) {
        CGFloat remaining = innerWidth - exchangeWidth - retainedWidth - groupGap;
        groupWidths[VABRetainedSource] += remaining / 2;
        groupWidths[VABRetainedDestination] += remaining / 2;
        retainedWidth += remaining;
    } else {
        for (VABExchangeGroup group = 0; group < VABExchangeGroupCount; group++) groupWidths[group] = half;
    }

    CGFloat headerWidth = wide ? exchangeWidth : innerWidth;
    CGFloat scopeWidth = wide ? retainedWidth : innerWidth;
    CGFloat modeHeight = MAX(TeachingBoardTextHeight(VABComparison, font, headerWidth, NO),
                             TeachingBoardTextHeight(VABPlaying, font, headerWidth, NO));
    CGFloat scopeHeight = TeachingBoardTextHeight(VABScope, scopeFont, scopeWidth, NO);
    CGFloat sharedHeaderHeight = MAX(modeHeight, scopeHeight);
    CGFloat scopeX = wide ? inset + exchangeWidth + groupGap : inset;
    CGFloat modeY = wide ? inset : inset + scopeHeight + 6;
    layout.scope = CGRectMake(scopeX, inset, scopeWidth, wide ? sharedHeaderHeight : scopeHeight);
    layout.mode = CGRectMake(inset, modeY, headerWidth, wide ? sharedHeaderHeight : modeHeight);
    CGFloat y = wide ? inset + sharedHeaderHeight + 2 : modeY + modeHeight + 6;

    CGFloat x = inset;
    CGFloat lowerEdge = y;
    for (VABExchangeGroup pair = VABExchangedSource; pair < VABExchangeGroupCount; pair += 2) {
        CGFloat labelHeights[2];
        CGFloat unitHeights[2];
        for (NSUInteger side = 0; side < 2; side++) {
            VABExchangeGroup group = pair + side;
            VABExchangeMaterial *material = materials[group];
            labelHeights[side] = TeachingBoardTextHeight(material.caption, font, groupWidths[group], NO);
            layout.groups[group].grid = VABMeasureUnits(material.material, CGSizeMake(groupWidths[group], 0), YES);
            unitHeights[side] = VABGridHeight(layout.groups[group].grid);
        }
        BOOL exchanged = pair == VABExchangedSource;
        BOOL alignRows = exchanged || !wide;
        CGFloat gap = wide ? (exchanged ? 4 : 2) : 6;
        CGFloat pairBottom = y;
        for (NSUInteger side = 0; side < 2; side++) {
            VABExchangeGroup group = pair + side;
            CGFloat labelHeight = alignRows ? MAX(labelHeights[0], labelHeights[1]) : labelHeights[side];
            CGFloat unitsHeight = alignRows ? MAX(unitHeights[0], unitHeights[1]) : unitHeights[side];
            if (!wide) x = side == 0 ? inset : width - inset - half;
            layout.groups[group].caption = CGRectMake(x, y, groupWidths[group], labelHeight);
            layout.groups[group].units = CGRectMake(x, y + labelHeight + gap, groupWidths[group], unitsHeight);
            CGRect last = !wide || exchanged || materials[group].material.count > 0
                ? layout.groups[group].units : layout.groups[group].caption;
            pairBottom = MAX(pairBottom, CGRectGetMaxY(last));
            x += groupWidths[group] + (group == VABExchangedSource ? VABExchangeLane : groupGap);
        }
        if (exchanged) {
            CGFloat signX = wide ? inset + groupWidths[VABExchangedSource] + (VABExchangeLane - 28) / 2 : width / 2 - 14;
            layout.sign = CGRectMake(signX, CGRectGetMidY(layout.groups[VABExchangedSource].units) - 20, 28, 40);
            if (wide) pairBottom = MAX(pairBottom + 4, CGRectGetMaxY(layout.sign));
        }
        lowerEdge = MAX(lowerEdge, pairBottom);
        if (!wide) y = pairBottom + (exchanged ? 12 : 10);
    }
    if (wide) y = lowerEdge + 2;
    layout.counts = CGRectMake(inset, y, innerWidth, TeachingBoardTextHeight(self.exchangeCountsText, TeachingBoardFont(self, UIFontTextStyleBody, 18, UIFontWeightMedium, 30), innerWidth, NO));
    layout.height = CGRectGetMaxY(layout.counts) + inset;
    return layout;
}

- (NSArray<VABUnitView *> *)addUnits:(VABMaterial)material grid:(VABUnitGrid)grid inRect:(CGRect)rect color:(UIColor *)color
                        identifier:(NSString *)identifier crossingFrom:(NSInteger)crossingFrom {
    if (!material.count) return @[];
    CGFloat top = (grid.fixed ? rect.size.height - VABGridHeight(grid) : grid.pitch.height - grid.unit.height) / 2;
    NSMutableArray<VABUnitView *> *units = identifier ? [NSMutableArray arrayWithCapacity:material.count] : nil;
    for (NSInteger index = 0; index < material.count; index++) {
        NSInteger row = index / grid.columns;
        NSInteger perRow = MIN(grid.columns, material.count - row * grid.columns);
        CGFloat leading = (grid.fixed ? rect.size.width - perRow * grid.pitch.width + VABUnitGap
            : grid.pitch.width - grid.unit.width) / 2;
        CGFloat x = rect.origin.x + leading + index % grid.columns * grid.pitch.width;
        CGFloat y = rect.origin.y + top + row * grid.pitch.height;
        VABUnitView *view = [[VABUnitView alloc] initWithFrame:CGRectMake(x, y, grid.unit.width, grid.unit.height)];
        view.backgroundColor = UIColor.clearColor;
        view.place = material.place;
        view.unitColor = color;
        view.crossedOut = crossingFrom != NSNotFound && index >= crossingFrom;
        view.isAccessibilityElement = NO;
        if (identifier) view.accessibilityIdentifier = [NSString stringWithFormat:@"%@.%ld", identifier, (long)index];
        [self.illustrationView addSubview:view];
        [units addObject:view];
    }
    return units;
}

- (CAShapeLayer *)exchangeOutlineForRect:(CGRect)rect {
    CAShapeLayer *outline = VABStroke([UIBezierPath bezierPathWithRoundedRect:CGRectInset(rect, -3, -3) cornerRadius:6]);
    outline.opacity = 0;
    [self.illustrationView.layer addSublayer:outline];
    return outline;
}

- (NSArray<VABUnitView *> *)exchangeSourceUnits { return self.exchangeMaterials[VABExchangedSource].units; }
- (NSArray<VABUnitView *> *)exchangeDestinationUnits { return self.exchangeMaterials[VABExchangedDestination].units; }
- (NSArray<VABUnitView *> *)retainedSourceUnits { return self.exchangeMaterials[VABRetainedSource].units; }
- (NSArray<VABUnitView *> *)retainedDestinationUnits { return self.exchangeMaterials[VABRetainedDestination].units; }
- (CAShapeLayer *)exchangeSourceOutline { return self.exchangeMaterials[VABExchangedSource].outline; }
- (CAShapeLayer *)exchangeDestinationOutline { return self.exchangeMaterials[VABExchangedDestination].outline; }

- (void)buildExchangeIllustration:(VABExchangeLayout)layout {
    NSArray<NSString *> *labelIDs = @[@"verticalExchangeSource", @"verticalExchangeDestination",
        @"verticalRetainedSource", @"verticalRetainedDestination"];
    NSArray<NSString *> *unitIDs = @[@"verticalExchangedSourceUnit", @"verticalExchangedDestinationUnit",
        @"verticalRetainedSourceUnit", @"verticalRetainedDestinationUnit"];
    NSArray<UIColor *> *colors = @[ChildUI.pumpkinOrange, ChildUI.skyBlue, ChildUI.mintGreen, ChildUI.mintGreen];
    UIFont *font = TeachingBoardFont(self, UIFontTextStyleCallout, 17, UIFontWeightBold, 24);
    TeachingBoardLabel(self.illustrationView, layout.scope, @"verticalExchangeScope", TeachingBoardFont(self, UIFontTextStyleCaption1, 15, UIFontWeightMedium, 22), VABScope, TeachingBoardLabelCentered);
    self.exchangeModeLabel = TeachingBoardLabel(self.illustrationView, layout.mode, @"verticalExchangeMode", font, VABComparison, TeachingBoardLabelCentered);
    self.exchangeEqualsLabel = TeachingBoardLabel(self.illustrationView, layout.sign, @"verticalExchangeEquals", [ChildUI roundedFontOfSize:25 weight:UIFontWeightBold], @"=", TeachingBoardLabelCentered);
    for (VABExchangeGroup group = 0; group < VABExchangeGroupCount; group++) {
        VABExchangeMaterial *material = self.exchangeMaterials[group];
        VABExchangeGroupLayout frames = layout.groups[group];
        TeachingBoardLabel(self.illustrationView, frames.caption, labelIDs[group], font, material.caption, TeachingBoardLabelCentered);
        material.units = [self addUnits:material.material grid:frames.grid inRect:frames.units color:colors[group]
                             identifier:unitIDs[group] crossingFrom:NSNotFound];
    }
    TeachingBoardLabel(self.illustrationView, layout.counts, @"verticalExchangeCounts", TeachingBoardFont(self, UIFontTextStyleBody, 18, UIFontWeightMedium, 30), self.exchangeCountsText, TeachingBoardLabelCentered);
    for (VABExchangeGroup role = VABExchangedSource; role < VABRetainedSource; role++) {
        self.exchangeMaterials[role].outline = [self exchangeOutlineForRect:layout.groups[role].units];
    }
}

- (NSString *)illustrationTitle {
    ArithmeticTeachingStep *step = self.currentStep;
    NSString *unit = VerticalUnitName(step.activeColumn, self.sequence.columnCount);
    if ([self.sequence.problem.operatorSymbol isEqualToString:@"+"]) {
        return [NSString stringWithFormat:@"%@：現在有 %@ 個%@", VerticalPlaceName(step.activeColumn, self.sequence.columnCount), step.workingDigits[step.activeColumn], unit];
    }
    return [NSString stringWithFormat:@"%@：%@ 個%@，拿走 %@ 個", VerticalPlaceName(step.activeColumn, self.sequence.columnCount), step.workingDigits[step.activeColumn], unit, step.secondDigits[step.activeColumn]];
}

- (void)buildColumnIllustrationAtTitleHeight:(CGFloat)titleHeight {
    ArithmeticTeachingStep *step = self.currentStep;
    NSInteger column = step.activeColumn;
    CGFloat width = CGRectGetWidth(self.illustrationView.bounds);
    NSString *title = self.illustrationTitle;
    TeachingBoardLabel(self.illustrationView, CGRectMake(10, 10, width - 20, titleHeight), @"verticalUnitCount", TeachingBoardFont(self, UIFontTextStyleBody, 18, UIFontWeightMedium, 30), title, TeachingBoardLabelCentered);
    BOOL addition = [self.sequence.problem.operatorSymbol isEqualToString:@"+"];
    VABMaterial material = {self.sequence.columnCount - 1 - column, step.workingDigits[column].integerValue};
    NSInteger crossingFrom = !addition && step.columnValue ? step.columnValue.integerValue : NSNotFound;
    CGRect tray = CGRectMake(12, 18 + titleHeight, width - 24, 68);
    [self addUnits:material grid:VABMeasureUnits(material, tray.size, NO) inRect:tray
        color:ChildUI.mintGreen identifier:nil crossingFrom:crossingFrom];
}

#pragma mark - One finite action, no automatic advancement

- (BOOL)playCurrentActionInVisibleRect:(CGRect)visibleRect {
    [self cancelAnimations];
    CGRect required = self.currentActionRect;
    if (CGRectIsNull(required) || CGRectIsEmpty(required) || CGRectIsNull(visibleRect)
        || CGRectIsEmpty(visibleRect) || !CGRectContainsRect(visibleRect, required)) return NO;
    CGRect writtenAndConcrete = self.currentTransformationRect;
    self.playsWrittenExchange = CGRectContainsRect(visibleRect, writtenAndConcrete)
        && [self playbackRectFitsClippingAncestors:writtenAndConcrete];
    if (!self.playsWrittenExchange && ![self playbackRectFitsClippingAncestors:required]) return NO;
    if ([self canAnimate]) [self animateCurrentAction];
    else if (!ChildUI.motionEnabled) self.playbackState = VerticalArithmeticPlaybackStateReducedMotion;
    return YES;
}

- (BOOL)playbackRectFitsClippingAncestors:(CGRect)action {
    return !CGRectIsNull(action) && !CGRectIsEmpty(action)
        && TeachingInspectHierarchy(self, self.window, action, 0, 0, NULL);
}

- (BOOL)canAnimate {
    return [self playbackRectFitsClippingAncestors:self.currentPlaybackRect] && TeachingViewCanAnimate(self);
}

- (void)addAnimation:(CAAnimation *)animation toLayer:(CALayer *)layer key:(NSString *)key {
    if (self.exchangeAnimationStartTime > 0) animation.beginTime = [layer convertTime:self.exchangeAnimationStartTime fromLayer:nil];
    [layer addAnimation:animation forKey:key];
    [self.animatedLayers addObject:layer];
}

- (void)animateCurrentAction {
    if (CGRectGetWidth(self.bounds) <= 0 || CGRectGetHeight(self.bounds) <= 0) return;
    if (self.currentStep.kind == ArithmeticTeachingStepKindRegroup) {
        [self animateExchange];
    } else if (self.writtenAnswerLabel) {
        [self addAnimation:VABKeyframes(@"transform.scale", @[@0.88, @1.08, @1], nil, 0.38)
                   toLayer:self.writtenAnswerLabel.layer key:@"verticalAnswerWrite"];
    }
    if (!self.animatedLayers.count) return;
    self.playbackState = VerticalArithmeticPlaybackStatePlaying;
    self.animationEndTime = (self.exchangeAnimationStartTime > 0 ? self.exchangeAnimationStartTime : CACurrentMediaTime()) + VABExchangeDuration;
    self.animationDisplayLink = TeachingStartDisplayLink(self, ^(id board, CADisplayLink *link) { [board animationTick:link]; });
}

- (UILabel *)transientLabelInView:(UIView *)parent frame:(CGRect)frame identifier:(NSString *)identifier
                             font:(UIFont *)font text:(NSString *)text color:(UIColor *)color {
    UILabel *label = TeachingBoardLabel(parent, frame, identifier, font, text, TeachingBoardLabelCenteredSingleLine);
    label.backgroundColor = color;
    label.layer.cornerRadius = 10;
    label.clipsToBounds = YES;
    label.alpha = 0;
    [self.transientViews addObject:label];
    return label;
}

- (void)animateWrittenExchange {
    ArithmeticTeachingStep *step = self.currentStep;
    const NSInteger columns[] = {step.sourceColumn, step.destinationColumn};
    CGPoint from = [self.gridView convertPoint:self.annotationLabels[columns[0]].center toView:self.contentView];
    CGPoint to = [self.gridView convertPoint:self.annotationLabels[columns[1]].center toView:self.contentView];
    VABMaterial moved = self.exchangeMaterials[VABExchangedSource].material;
    NSString *text = [NSString stringWithFormat:@"%ld%@", (long)moved.count, ArithmeticUnitName(moved.place)];
    UILabel *packet = [self transientLabelInView:self.contentView frame:CGRectMake(0, 0, 44, 30)
        identifier:@"verticalMovingExchange" font:[ChildUI roundedMonoFontOfSize:16 weight:UIFontWeightBold] text:text color:ChildUI.eggYolk];
    packet.center = to;
    UIBezierPath *path = [UIBezierPath bezierPath];
    [path moveToPoint:from];
    [path addQuadCurveToPoint:to controlPoint:CGPointMake((from.x + to.x) / 2, MIN(from.y, to.y) - 32)];
    CAKeyframeAnimation *travel = [CAKeyframeAnimation animationWithKeyPath:@"position"];
    travel.path = path.CGPath;
    travel.duration = VABExchangeDuration * VABExchangeHandoff;
    travel.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    [self addAnimation:VABExchangeGroupAnimation(@[travel, VABOwnership(YES)]) toLayer:packet.layer key:@"verticalUnitTransfer"];

    CAKeyframeAnimation *beforeOwnership = VABOwnership(YES);
    CAKeyframeAnimation *afterOwnership = VABOwnership(NO);
    CAKeyframeAnimation *pulse = VABKeyframes(@"transform.scale", @[@1, @1, @1.12, @1], @[@0, @0.55, @0.76, @1], VABExchangeDuration);
    for (NSUInteger side = 0; side < 2; side++) {
        NSInteger column = columns[side];
        UILabel *label = self.annotationLabels[column];
        BOOL hidesCarry = columns[1] < columns[0] && side == 1;
        NSString *beforeText = hidesCarry ? @"" : step.workingDigitsBefore[column].stringValue;
        UILabel *before = [self transientLabelInView:self.gridView frame:label.frame identifier:@"verticalBeforeExchange"
            font:label.font text:beforeText color:self.backgroundColor];
        [self addAnimation:beforeOwnership toLayer:before.layer key:@"verticalBeforeCount"];
        [self addAnimation:afterOwnership toLayer:label.layer key:@"verticalAfterCount"];
        [self addAnimation:pulse toLayer:label.layer key:@"verticalCountChange"];
    }
}

- (void)animateExchange {
    self.exchangeAnimationStartTime = CACurrentMediaTime();
    self.exchangeModeLabel.text = VABPlaying;
    self.exchangeEqualsLabel.text = @"→";
    if (self.playsWrittenExchange) [self animateWrittenExchange];

    NSArray *keys = @[@"verticalConcreteGather", @"verticalConcreteExchange"];
    for (VABExchangeGroup role = VABExchangedSource; role < VABRetainedSource; role++) {
        VABExchangeMaterial *material = self.exchangeMaterials[role];
        if (!material.outline) continue;
        BOOL source = role == VABExchangedSource;
        CAKeyframeAnimation *ownership = VABOwnership(source);
        VABHoldEndpoint(ownership);
        NSArray *values = source ? @[@0, @1, @1] : @[@0, @0, @1];
        CAKeyframeAnimation *closure = VABKeyframes(@"strokeEnd", values, VABHandoffTimes(), VABExchangeDuration);
        CAAnimationGroup *outline = VABExchangeGroupAnimation(@[closure, [ownership copy]]);
        VABHoldEndpoint(outline);
        [self addAnimation:outline toLayer:material.outline key:@"verticalConcreteClosure"];
        for (VABUnitView *unit in material.units) [self addAnimation:ownership toLayer:unit.layer key:keys[role]];
    }
}

- (void)animationTick:(CADisplayLink *)link {
    if (![self canAnimate]) { [self cancelAnimations]; return; }
    if (self.isPlaying && CACurrentMediaTime() >= self.animationEndTime) {
        [self cancelAnimations];
        self.playbackState = VerticalArithmeticPlaybackStateCompleted;
    }
}

- (void)cancelAnimations {
    if (self.isPlaying) self.playbackState = VerticalArithmeticPlaybackStateInterrupted;
    [self.animationDisplayLink invalidate];
    self.animationDisplayLink = nil;
    for (CALayer *layer in self.animatedLayers) [layer removeAllAnimations];
    [self.animatedLayers removeAllObjects];
    for (UIView *view in self.transientViews) [view removeFromSuperview];
    [self.transientViews removeAllObjects];
    self.animationEndTime = 0;
    self.exchangeAnimationStartTime = 0;
    self.exchangeModeLabel.text = VABComparison;
    self.exchangeEqualsLabel.text = @"=";
}

- (void)stopForNotification:(NSNotification *)notification {
    [self cancelAnimations];
    if ([notification.name isEqualToString:UIAccessibilityReduceMotionStatusDidChangeNotification] && !ChildUI.motionEnabled)
        self.playbackState = VerticalArithmeticPlaybackStateReducedMotion;
}
- (void)contentSizeChanged:(id)sender {
    [self cancelAnimations];
    self.measuredLayout = (VABMetrics){0};
    self.needsSnapshotLayout = YES;
    [self invalidateIntrinsicContentSize];
    [self setNeedsLayout];
}
- (void)didMoveToWindow { [super didMoveToWindow]; if (!self.window) [self cancelAnimations]; }
- (void)didMoveToSuperview { [super didMoveToSuperview]; if (!self.superview) [self cancelAnimations]; }
- (void)setHidden:(BOOL)hidden { [super setHidden:hidden]; if (hidden) [self cancelAnimations]; }
- (void)setAlpha:(CGFloat)alpha { [super setAlpha:alpha]; if (alpha <= 0.01) [self cancelAnimations]; }
@end
