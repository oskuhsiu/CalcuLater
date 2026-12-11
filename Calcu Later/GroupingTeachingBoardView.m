#import "GroupingTeachingBoardView.h"
#import "GroupingTeachingAction.h"
#import "ChildUIKit.h"
#import "TeachingMotion.h"
#import "TeachingBoardDrawing.h"
#import <math.h>

static const NSTimeInterval GBTMotionDuration = 1.0;
static const CGFloat GBTInset = 12;
static const CGFloat GBTGap = 12;

typedef NS_ENUM(NSInteger, GBTDisplayPhase) {
    GBTDisplayPhaseSettled,
    GBTDisplayPhaseBefore,
    GBTDisplayPhaseMoving
};

@implementation GroupingCounterView {
    BOOL _focused;
}

- (instancetype)initWithSize:(CGFloat)size focused:(BOOL)focused {
    self = [super initWithFrame:CGRectMake(0, 0, size, size)];
    if (self) {
        _focused = focused;
        self.backgroundColor = UIColor.clearColor;
        self.isAccessibilityElement = NO;
    }
    return self;
}

- (void)setColor:(UIColor *)color {
    if ([_color isEqual:color]) return;
    _color = color;
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    UIBezierPath *path = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(self.bounds, 1, 1)];
    [self.color setFill];
    [(_focused ? [ChildUI.brownText colorWithAlphaComponent:0.65] : ChildUI.brownText) setStroke];
    path.lineWidth = _focused ? 1.2 : 1.4;
    [path fill];
    [path stroke];
}

@end

typedef struct {
    CGFloat width, height;
    CGRect legendFrame, stateFrame, actionFrame, sourceFrame, emptyFrame, firstGroupFrame, answerFrame, remainderFrame;
    CGFloat sourceTitleHeight, sourceCounterY, sourceUnitSize, groupTitleHeight, groupCounterY, groupUnitSize, groupCountY, groupCountHeight;
    NSInteger sourceColumns, groupColumns;
} GBTLayout;

void GroupingAppendCounts(NSMutableArray<NSString *> *spoken, NSArray<NSNumber *> *counts, GroupingStoryContext *context) {
    for (NSInteger index = 0; index < (NSInteger)counts.count; index++) {
        [spoken addObject:[NSString stringWithFormat:@"第 %ld %@有 %@ %@", (long)index + 1, context.groupName, counts[index], context.itemUnit]];
    }
}
NSString *GroupingPoolDescription(GroupingStoryContext *context, NSInteger count) {
    NSString *action = context.meaning == GroupingStoryMeaningShareEqually ? @"待分" : @"待分組";
    return [NSString stringWithFormat:@"%@的%@：%ld %@", action, context.itemName, (long)count, context.itemUnit];
}

@interface GBTTransfer : NSObject
@property (nonatomic, strong) GroupingCounterView *counter;
@property (nonatomic, weak) UIView *destinationView;
@property (nonatomic) CGRect destinationFrame;
@property (nonatomic) CGPoint start;
@property (nonatomic) CGPoint end;
@property (nonatomic, strong) UIColor *settledColor;
@end
@implementation GBTTransfer @end

@implementation GroupingCardView @end

@interface GroupingTeachingBoardView () {
    GBTLayout _measuredLayout, _renderedLayout;
}
@property (nonatomic, strong, readwrite, nullable) GroupingTeachingSequence *sequence;
@property (nonatomic, assign, readwrite) NSInteger currentStepIndex;
@property (nonatomic, strong, readwrite, nullable) GroupingTeachingStep *currentStep;
@property (nonatomic, strong) UIView *contentView;
@property (nonatomic, strong) UILabel *stateLabel;
@property (nonatomic, strong) UILabel *actionLabel;
@property (nonatomic, strong) GroupingTeachingAction *selectedAction;
@property (nonatomic, strong) GroupingCardView *sourceView;
@property (nonatomic, strong) NSMutableArray<GroupingCardView *> *groupViews;
@property (nonatomic, strong) NSMutableArray<GBTTransfer *> *transfers;
@property (nonatomic) CGSize renderedSize;
@property (nonatomic) BOOL needsSnapshotLayout;
@property (nonatomic) GBTDisplayPhase displayPhase;
@property (nonatomic, strong, nullable) CADisplayLink *animationDisplayLink;
@property (nonatomic) CFTimeInterval animationStartTime;
- (void)animationTick:(CADisplayLink *)link;
@end

@implementation GroupingTeachingBoardView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    _currentStepIndex = NSNotFound;
    _groupViews = [NSMutableArray array];
    _transfers = [NSMutableArray array];
    self.backgroundColor = ChildUI.creamBackground;
    self.layer.cornerRadius = 22;
    self.clipsToBounds = YES;
    self.accessibilityIdentifier = @"groupingTeachingBoard";
    self.accessibilityLabel = @"一步一步看分組";
    self.accessibilityLanguage = @"zh-TW";
    self.accessibilityTraits = UIAccessibilityTraitStaticText;
    TeachingObservePlayback(self, @selector(stopForNotification:), @selector(stopForNotification:), @selector(contentSizeChanged:), YES);
    return self;
}
- (void)dealloc {
    [_animationDisplayLink invalidate];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

#pragma mark - Selected snapshot only

- (BOOL)configureWithSequence:(GroupingTeachingSequence *)sequence stepIndex:(NSInteger)stepIndex animated:(BOOL)animated {
    return [self configureWithSequence:sequence stepIndex:stepIndex action:nil animated:animated];
}
- (BOOL)configureWithAction:(GroupingTeachingAction *)action {
    return [self configureWithSequence:action.sequence stepIndex:action.stepIndex action:action animated:NO];
}
- (BOOL)configureWithSequence:(GroupingTeachingSequence *)sequence stepIndex:(NSInteger)stepIndex
                        action:(GroupingTeachingAction *)action animated:(BOOL)animated {
    [self cancelAnimations];
    BOOL sameSnapshot = self.currentStep && self.sequence == sequence && self.currentStepIndex == stepIndex && self.selectedAction == action;
    if (!sameSnapshot) {
        _measuredLayout = (GBTLayout){0};
        self.selectedAction = nil;
        GroupingTeachingStep *step = sequence.isSupported && stepIndex >= 0 && stepIndex < (NSInteger)sequence.steps.count
            ? (action ? action.snapshot : sequence.steps[stepIndex]) : nil;
        if (!step) {
            self.sequence = nil;
            self.currentStep = nil;
            self.currentStepIndex = NSNotFound;
            [self clearSnapshot];
            self.isAccessibilityElement = NO;
            self.accessibilityValue = nil;
            [self invalidateIntrinsicContentSize];
            return NO;
        }
        self.sequence = sequence;
        self.selectedAction = action;
        self.currentStep = step;
        self.currentStepIndex = stepIndex;
        self.displayPhase = GBTDisplayPhaseSettled;
        self.isAccessibilityElement = YES;
        self.needsSnapshotLayout = YES;
        [self invalidateIntrinsicContentSize];
        [self setNeedsLayout];
    }
    [self layoutIfNeeded];
    if (!sameSnapshot) [self updateStateLabels];
    if (animated && [self canAnimate]) [self animateCurrentAction];
    return YES;
}
- (BOOL)showStepAtIndex:(NSInteger)stepIndex animated:(BOOL)animated {
    return [self configureWithSequence:self.sequence stepIndex:stepIndex animated:animated];
}
- (void)clearSnapshot {
    [self.contentView removeFromSuperview];
    self.contentView = nil;
    self.stateLabel = nil;
    self.actionLabel = nil;
    self.sourceView = nil;
    _renderedLayout = (GBTLayout){0};
    [self.groupViews removeAllObjects];
}
- (BOOL)isBuild { return self.sequence.context.meaning == GroupingStoryMeaningBuildEqualGroups; }
- (BOOL)isShare { return self.sequence.context.meaning == GroupingStoryMeaningShareEqually; }
- (BOOL)isTransform {
    GroupingTeachingStepKind kind = self.currentStep.kind;
    return self.currentStep && (kind == GroupingTeachingStepKindBuildGroup || kind == GroupingTeachingStepKindShareRound || kind == GroupingTeachingStepKindPackGroup);
}
- (NSString *)legendText {
    GroupingStoryContext *context = self.sequence.context;
    return [NSString stringWithFormat:@"每個圓點代表 1 %@%@", context.itemUnit, context.itemName];
}
- (NSString *)stateTextForPhase:(GBTDisplayPhase)phase {
    GroupingTeachingStep *step = self.currentStep;
    GroupingStoryContext *context = self.sequence.context;
    NSInteger groups = phase == GBTDisplayPhaseSettled ? step.groupCountsAfter.count : step.groupCountsBefore.count;
    if (self.isBuild) {
        NSInteger unopened = step.unopenedGroupCount.integerValue;
        if (phase != GBTDisplayPhaseSettled) unopened += step.groupCountsAfter.count - step.groupCountsBefore.count;
        return [NSString stringWithFormat:@"已建立 %ld %@\n還有 %ld %@尚未建立", (long)groups, context.groupName, (long)unopened, context.groupName];
    }
    if (self.isShare && self.selectedAction && !self.selectedAction.isRoundComplete) return [NSString stringWithFormat:@"動作後總覽\n%@\n這輪還沒分完，不是每位都一樣多", self.selectedAction.progressText];
    if (self.isShare) return [NSString stringWithFormat:@"%@平均分給 %ld %@", self.selectedAction ? @"動作後總覽\n" : @"", (long)groups, context.groupName];
    return [NSString stringWithFormat:@"已分成 %ld %@", (long)groups, context.groupName];
}
- (NSString *)actionTextForPhase:(GBTDisplayPhase)phase {
    if (!self.isTransform) return @"可以停下來數一數，再看下一步。";
    if (phase == GBTDisplayPhaseBefore) return [@"準備：" stringByAppendingString:self.currentStep.actionTitle];
    if (phase == GBTDisplayPhaseMoving) return [NSString stringWithFormat:@"正在：%@\n移動中：%ld %@", self.currentStep.actionTitle, (long)self.currentStep.transferCount, self.sequence.context.itemUnit];
    return [@"已完成：" stringByAppendingString:self.currentStep.actionTitle];
}
- (NSString *)sourceTextForPhase:(GBTDisplayPhase)phase {
    if (self.isBuild) {
        if (self.currentStep.kind != GroupingTeachingStepKindBuildGroup) return @"準備區：每次建立一組";
        if (phase == GBTDisplayPhaseSettled) return @"這一組已放好了";
        return [NSString stringWithFormat:@"這次的一組：%ld %@", (long)self.currentStep.transferCount, self.sequence.context.itemUnit];
    }
    NSNumber *count = phase == GBTDisplayPhaseBefore ? self.currentStep.poolCountBefore : self.currentStep.poolCountAfter;
    return GroupingPoolDescription(self.sequence.context, count.integerValue);
}
- (NSString *)groupTitleAtIndex:(NSInteger)index phase:(GBTDisplayPhase)phase {
    BOOL preparing = phase != GBTDisplayPhaseSettled && index >= (NSInteger)self.currentStep.groupCountsBefore.count;
    return [NSString stringWithFormat:@"%@第 %ld %@", preparing ? @"準備" : @"", (long)index + 1, self.sequence.context.groupName];
}
- (NSString *)answerText {
    if (!self.currentStep.visibleAnswer) return @"答案還沒寫，先把數量看清楚。";
    return [NSString stringWithFormat:@"寫下：%@ %@", self.currentStep.visibleAnswer, self.sequence.context.answerUnit];
}
- (NSString *)remainderText {
    NSNumber *remainder = self.currentStep.visibleRemainder;
    if (!remainder) return @"";
    if (remainder.integerValue == 0) return @"剛好分完，沒有剩下。";
    return [NSString stringWithFormat:@"共同剩下：%@ %@%@\n這些還在待分區，不在任何一組裡。", remainder, self.sequence.context.itemUnit, self.sequence.context.itemName];
}

#pragma mark - Readable width-bounded layout

- (CGFloat)unitSizeForWidth:(CGFloat)width columns:(NSInteger)columns {
    return MAX(2, MIN(20, (width - 4 * (columns - 1) - (columns == 10 ? 8 : 0)) / columns));
}
CGFloat GroupingCounterHeight(NSInteger count, NSInteger columns, CGFloat unitSize) {
    NSInteger rows = (count + columns - 1) / columns;
    return rows ? rows * (unitSize + 6) - 6 : 0;
}
- (GBTLayout)layoutForWidth:(CGFloat)width {
    if (_measuredLayout.width == width) return _measuredLayout;
    GBTLayout layout = {.width = MAX(1, width)};
    if (!self.currentStep) return layout;
    CGFloat innerWidth = MAX(1, width - 2 * GBTInset), y = GBTInset;
    UIFont *body = TeachingBoardFont(self, UIFontTextStyleBody, 18, UIFontWeightMedium, 28);
    UIFont *caption = TeachingBoardFont(self, UIFontTextStyleBody, 18, UIFontWeightSemibold, 28);
    UIFont *countFont = TeachingBoardFont(self, UIFontTextStyleBody, 22, UIFontWeightBold, 32);
    GroupingStoryContext *context = self.sequence.context;
    NSString *boundedState = self.isBuild
        ? [NSString stringWithFormat:@"已建立 9 %@\n還有 9 %@尚未建立", context.groupName, context.groupName]
        : (self.isShare ? [NSString stringWithFormat:@"平均分給 9 %@", context.groupName]
                       : [NSString stringWithFormat:@"已分成 9 %@", context.groupName]);
    NSString *boundedAction = self.isBuild ? [@"建立一" stringByAppendingString:context.groupName]
        : (self.isShare ? [NSString stringWithFormat:@"每%@再分 1 %@", context.groupName, context.itemUnit]
                       : [@"分出一" stringByAppendingString:context.groupName]);
    if (self.isShare && self.selectedAction) {
        boundedState = @"動作後總覽\n第 10 輪 · 第 9 / 9 位\n這輪還沒分完，不是每位都一樣多";
        boundedAction = [NSString stringWithFormat:@"第 9 %@再拿 1 %@", context.groupName, context.itemUnit];
    }
    NSString *boundedMovingText = [NSString stringWithFormat:@"正在：%@\n移動中：10 %@", boundedAction, context.itemUnit];
    CGFloat h = TeachingBoardTextHeight(self.legendText, body, innerWidth, YES);
    layout.legendFrame = CGRectMake(GBTInset, y, innerWidth, h); y += h + 8;
    h = TeachingBoardMaximumTextHeight(@[boundedState, [self stateTextForPhase:GBTDisplayPhaseBefore], [self stateTextForPhase:GBTDisplayPhaseSettled]], caption, innerWidth, YES);
    layout.stateFrame = CGRectMake(GBTInset, y, innerWidth, h); y += h + 8;
    h = TeachingBoardMaximumTextHeight(@[boundedMovingText, [@"已完成：" stringByAppendingString:boundedAction], @"可以停下來數一數，再看下一步。", [self actionTextForPhase:GBTDisplayPhaseBefore], [self actionTextForPhase:GBTDisplayPhaseMoving], [self actionTextForPhase:GBTDisplayPhaseSettled]], body, innerWidth, YES);
    layout.actionFrame = CGRectMake(GBTInset, y, innerWidth, h); y += h + GBTGap;

    BOOL sourceVisible = self.currentStep.poolCountAfter != nil || self.isBuild;
    if (sourceVisible) {
        CGFloat sourceInner = MAX(1, innerWidth - 2 * GBTInset);
        NSString *boundedSource = self.isBuild ? [NSString stringWithFormat:@"這次的一組：10 %@", context.itemUnit]
            : [NSString stringWithFormat:@"%@的%@：90 %@", self.isShare ? @"待分" : @"待分組", context.itemName, context.itemUnit];
        NSMutableArray<NSString *> *sourceTitles = [NSMutableArray arrayWithObjects:boundedSource,
            [self sourceTextForPhase:GBTDisplayPhaseBefore], [self sourceTextForPhase:GBTDisplayPhaseSettled], nil];
        if (self.isBuild) [sourceTitles addObject:@"準備區：每次建立一組"];
        layout.sourceTitleHeight = TeachingBoardMaximumTextHeight(sourceTitles, caption, sourceInner, YES);
        layout.sourceColumns = self.isBuild ? 5 : (sourceInner >= 204 ? 10 : 5);
        layout.sourceUnitSize = [self unitSizeForWidth:sourceInner columns:layout.sourceColumns];
        NSInteger maxCount = self.isBuild ? 10 : self.sequence.problem.number1;
        layout.sourceCounterY = GBTInset + layout.sourceTitleHeight + 10;
        CGFloat counterHeight = GroupingCounterHeight(maxCount, layout.sourceColumns, layout.sourceUnitSize);
        CGFloat emptyHeight = TeachingBoardTextHeight(self.isBuild ? @"準備區現在是空的。" : @"沒有待分的物件", body, sourceInner, YES);
        CGFloat sourceHeight = layout.sourceCounterY + MAX(counterHeight, emptyHeight) + GBTInset;
        layout.sourceFrame = CGRectMake(GBTInset, y, innerWidth, sourceHeight); y += sourceHeight + GBTGap;
    }

    NSInteger groupCount = self.currentStep.groupCountsAfter.count;
    if (groupCount > 0) {
        NSInteger columns = innerWidth >= 570 ? 3 : (innerWidth >= 232 && !(caption.pointSize > 24 && innerWidth < 420) ? 2 : 1);
        CGFloat cardWidth = (innerWidth - GBTGap * (columns - 1)) / columns;
        CGFloat cardInner = MAX(1, cardWidth - 2 * GBTInset);
        // A newly prepared group must not resize or move earlier groups. Fixed
        // width-based slots reserve no empty cards, only stable positions.
        NSString *longestTitle = [NSString stringWithFormat:@"準備第 9 %@", self.sequence.context.groupName];
        layout.groupTitleHeight = TeachingBoardTextHeight(longestTitle, caption, cardInner, YES);
        for (NSInteger i = 0; i < groupCount; i++) {
            NSString *settled = [self groupTitleAtIndex:i phase:GBTDisplayPhaseSettled];
            layout.groupTitleHeight = MAX(layout.groupTitleHeight, TeachingBoardTextHeight(settled, caption, cardInner, YES));
            if (i >= (NSInteger)self.currentStep.groupCountsBefore.count) {
                NSString *preparing = [self groupTitleAtIndex:i phase:GBTDisplayPhaseBefore];
                layout.groupTitleHeight = MAX(layout.groupTitleHeight, TeachingBoardTextHeight(preparing, caption, cardInner, YES));
            }
        }
        layout.groupUnitSize = [self unitSizeForWidth:cardInner columns:5];
        layout.groupCounterY = GBTInset + layout.groupTitleHeight + 10;
        layout.groupCountY = layout.groupCounterY + GroupingCounterHeight(10, 5, layout.groupUnitSize) + 10;
        NSString *maximumCount = [NSString stringWithFormat:@"10 %@", self.sequence.context.itemUnit];
        layout.groupCountHeight = TeachingBoardTextHeight(maximumCount, countFont, cardInner, YES);
        CGFloat cardHeight = layout.groupCountY + layout.groupCountHeight + GBTInset;
        layout.firstGroupFrame = CGRectMake(GBTInset, y, cardWidth, cardHeight);
        layout.groupColumns = columns;
        NSInteger rows = (groupCount + columns - 1) / columns;
        y += rows * (cardHeight + GBTGap);
    } else {
        NSString *empty = self.isBuild ? @"還沒有建立任何一組。" : @"還沒有分出完整的一組。";
        h = TeachingBoardTextHeight(empty, body, innerWidth, YES);
        layout.emptyFrame = CGRectMake(GBTInset, y, innerWidth, h); y += h + GBTGap;
    }
    UIFont *answerFont = TeachingBoardFont(self, UIFontTextStyleBody, 21, UIFontWeightBold, 32);
    h = TeachingBoardTextHeight(self.answerText, answerFont, innerWidth, YES);
    layout.answerFrame = CGRectMake(GBTInset, y, innerWidth, h); y += h + GBTInset;
    if (self.remainderText.length) {
        h = TeachingBoardTextHeight(self.remainderText, body, innerWidth, YES);
        layout.remainderFrame = CGRectMake(GBTInset, y, innerWidth, h); y += h + GBTInset;
    }
    layout.height = ceil(y);
    _measuredLayout = layout;
    return layout;
}
- (CGSize)sizeThatFits:(CGSize)size {
    CGFloat width = isfinite(size.width) && size.width > 0 ? size.width : (CGRectGetWidth(self.bounds) > 0 ? CGRectGetWidth(self.bounds) : 320);
    return CGSizeMake(width, [self layoutForWidth:width].height);
}
- (CGSize)intrinsicContentSize { return CGSizeMake(UIViewNoIntrinsicMetric, [self sizeThatFits:self.bounds.size].height); }
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size = self.bounds.size;
    BOOL resized = !CGSizeEqualToSize(size, self.renderedSize);
    if (!self.currentStep || CGRectGetWidth(self.bounds) <= 0 || (!resized && !self.needsSnapshotLayout)) return;
    [self cancelAnimations];
    BOOL redraw = self.needsSnapshotLayout || size.width != self.renderedSize.width;
    self.renderedSize = size;
    self.needsSnapshotLayout = NO;
    if (redraw) [self renderSnapshot];
}
GroupingCardView *GroupingCard(UIView *parent, CGRect frame, NSString *identifier, UIColor *color) {
    GroupingCardView *card = [[GroupingCardView alloc] initWithFrame:frame];
    card.backgroundColor = [color colorWithAlphaComponent:0.25];
    card.layer.borderColor = [ChildUI.brownText colorWithAlphaComponent:0.5].CGColor;
    card.layer.borderWidth = 1.3;
    card.layer.cornerRadius = 16;
    card.isAccessibilityElement = NO;
    card.accessibilityIdentifier = identifier;
    [parent addSubview:card];
    return card;
}
CGPoint GroupingCounterCenter(NSInteger index, CGRect tray, CGFloat y, CGFloat unit, NSInteger columns, BOOL split) {
    CGFloat width = columns * unit + (columns - 1) * 4 + (split ? 8 : 0);
    NSInteger column = index % columns;
    return CGPointMake(CGRectGetMinX(tray) + (CGRectGetWidth(tray) - width) / 2 + unit / 2 + column * (unit + 4)
        + (split && column >= 5 ? 8 : 0), CGRectGetMinY(tray) + y + unit / 2 + (index / columns) * (unit + 6));
}
- (void)renderCardForGroup:(NSInteger)group layout:(GBTLayout)layout titleFont:(UIFont *)titleFont detailFont:(UIFont *)detailFont {
    BOOL source = group == NSNotFound;
    CGRect first = layout.firstGroupFrame;
    CGRect frame = source ? layout.sourceFrame : CGRectOffset(first, (group % layout.groupColumns) * (first.size.width + GBTGap),
        (group / layout.groupColumns) * (first.size.height + GBTGap));
    UIColor *color = source ? ChildUI.skyBlue : [ChildUI candyColorAtIndex:group];
    NSString *identifier = source ? (self.isBuild ? @"groupingStagingArea" : @"groupingPool") : [NSString stringWithFormat:@"groupingGroup%ld", (long)group];
    GroupingCardView *card = GroupingCard(self.contentView, frame, identifier, color);
    if (source) self.sourceView = card;
    else [self.groupViews addObject:card];
    CGFloat inside = CGRectGetWidth(card.bounds) - 2 * GBTInset;
    NSString *titleID = source ? @"groupingPoolCount" : [NSString stringWithFormat:@"groupingGroupTitle%ld", (long)group];
    card.titleLabel = TeachingBoardLabel(card, CGRectMake(GBTInset, GBTInset, inside, source ? layout.sourceTitleHeight : layout.groupTitleHeight),
        titleID, titleFont, @"", TeachingBoardLabelWrapping);
    CGFloat y = source ? layout.sourceCounterY : layout.groupCounterY;
    CGFloat unit = source ? layout.sourceUnitSize : layout.groupUnitSize;
    NSInteger columns = source ? layout.sourceColumns : 5;
    NSInteger count = source ? self.currentStep.poolCountAfter.integerValue : self.currentStep.groupCountsAfter[group].integerValue;
    NSMutableArray<GroupingCounterView *> *counters = [NSMutableArray arrayWithCapacity:count];
    for (NSInteger index = 0; index < count; index++) {
        GroupingCounterView *counter = [[GroupingCounterView alloc] initWithSize:unit focused:NO];
        counter.color = color;
        counter.center = GroupingCounterCenter(index, card.bounds, y, unit, columns, columns == 10);
        [card addSubview:counter];
        [counters addObject:counter];
    }
    card.counters = counters;
    CGFloat detailY = source ? y : layout.groupCountY;
    CGFloat detailHeight = source ? CGRectGetHeight(card.bounds) - y - GBTInset : layout.groupCountHeight;
    NSString *detailID = source ? @"groupingEmptyPool" : [NSString stringWithFormat:@"groupingGroupCount%ld", (long)group];
    NSString *detail = source ? (self.isBuild ? @"準備區現在是空的。" : @"沒有待分的物件") : @"";
    card.detailLabel = TeachingBoardLabel(card, CGRectMake(GBTInset, detailY, inside, detailHeight), detailID, detailFont, detail, TeachingBoardLabelWrapping);
}
- (NSArray<GroupingCounterView *> *)poolCounters { return self.sourceView.counters ?: @[]; }
- (NSArray<NSArray<GroupingCounterView *> *> *)groupCounters { return [self.groupViews valueForKey:@"counters"]; }

- (void)renderSnapshot {
    [self clearSnapshot];
    GBTLayout layout = [self layoutForWidth:CGRectGetWidth(self.bounds)];
    _renderedLayout = layout;
    self.contentView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, layout.width, layout.height)];
    self.contentView.accessibilityElementsHidden = YES;
    [self addSubview:self.contentView];
    UIFont *body = TeachingBoardFont(self, UIFontTextStyleBody, 18, UIFontWeightMedium, 28);
    UIFont *caption = TeachingBoardFont(self, UIFontTextStyleBody, 18, UIFontWeightSemibold, 28);
    UIFont *countFont = TeachingBoardFont(self, UIFontTextStyleBody, 22, UIFontWeightBold, 32);
    TeachingBoardLabel(self.contentView, layout.legendFrame, @"groupingLegend", body, self.legendText, TeachingBoardLabelWrapping);
    self.stateLabel = TeachingBoardLabel(self.contentView, layout.stateFrame, @"groupingState", caption, @"", TeachingBoardLabelWrapping);
    self.actionLabel = TeachingBoardLabel(self.contentView, layout.actionFrame, @"groupingAction", body, @"", TeachingBoardLabelWrapping);
    if (!CGRectIsEmpty(layout.sourceFrame)) [self renderCardForGroup:NSNotFound layout:layout titleFont:caption detailFont:body];
    for (NSInteger i = 0; i < (NSInteger)self.currentStep.groupCountsAfter.count; i++) {
        [self renderCardForGroup:i layout:layout titleFont:caption detailFont:countFont];
    }
    if (!CGRectIsEmpty(layout.emptyFrame)) TeachingBoardLabel(self.contentView, layout.emptyFrame, @"groupingEmptyGroups", body, self.isBuild ? @"還沒有建立任何一組。" : @"還沒有分出完整的一組。", TeachingBoardLabelWrapping);
    TeachingBoardLabel(self.contentView, layout.answerFrame, @"groupingAnswer", TeachingBoardFont(self, UIFontTextStyleBody, 21, UIFontWeightBold, 32), self.answerText, TeachingBoardLabelWrapping);
    if (!CGRectIsEmpty(layout.remainderFrame)) TeachingBoardLabel(self.contentView, layout.remainderFrame, @"groupingRemainder", body, self.remainderText, TeachingBoardLabelWrapping);
    [self updateStateLabels];
}

#pragma mark - Coherent before / moving / settled states

- (void)updateStateLabels {
    if (!self.currentStep) return;
    NSString *state = [self stateTextForPhase:self.displayPhase];
    NSString *source = [self sourceTextForPhase:self.displayPhase];
    self.stateLabel.text = state;
    self.actionLabel.text = [self actionTextForPhase:self.displayPhase];
    self.sourceView.titleLabel.text = source;
    BOOL settled = self.displayPhase == GBTDisplayPhaseSettled;
    NSArray<NSNumber *> *counts = settled ? self.currentStep.groupCountsAfter : self.currentStep.groupCountsBefore;
    for (NSInteger i = 0; i < (NSInteger)self.groupViews.count; i++) {
        GroupingCardView *card = self.groupViews[i];
        card.titleLabel.text = [self groupTitleAtIndex:i phase:self.displayPhase];
        NSInteger count = i < (NSInteger)counts.count ? counts[i].integerValue : 0;
        card.detailLabel.text = [NSString stringWithFormat:@"%ld %@", (long)count, self.sequence.context.itemUnit];
        card.layer.borderWidth = !settled && i >= (NSInteger)self.currentStep.groupCountsBefore.count ? 2 : 1.3;
    }
    NSInteger poolCount = self.displayPhase == GBTDisplayPhaseBefore ? self.currentStep.poolCountBefore.integerValue : self.currentStep.poolCountAfter.integerValue;
    self.sourceView.detailLabel.hidden = self.isBuild ? !settled : (poolCount != 0 || self.displayPhase == GBTDisplayPhaseMoving);
    NSMutableArray<NSString *> *spoken = [NSMutableArray arrayWithObjects:self.legendText, state, nil];
    GroupingAppendCounts(spoken, counts, self.sequence.context);
    if (self.currentStep.poolCountAfter || (self.isBuild && self.isTransform && self.displayPhase == GBTDisplayPhaseBefore)) [spoken addObject:source];
    if (self.displayPhase == GBTDisplayPhaseMoving) [spoken addObject:[NSString stringWithFormat:@"另外有 %ld %@正在移動", (long)self.currentStep.transferCount, self.sequence.context.itemUnit]];
    [spoken addObject:self.answerText];
    if (self.remainderText.length) [spoken addObject:self.remainderText];
    self.accessibilityValue = [spoken componentsJoinedByString:@"。"];
}
- (void)visitTransfers:(void (^)(GroupingCounterView *counter, CGPoint start, CGPoint end))visit {
    GBTLayout layout = _renderedLayout;
    NSInteger sourceIndex = self.isBuild ? 0 : self.currentStep.poolCountAfter.integerValue;
    for (NSNumber *activeGroup in self.currentStep.activeGroupIndices) {
        NSInteger group = activeGroup.integerValue;
        NSInteger before = group < (NSInteger)self.currentStep.groupCountsBefore.count ? self.currentStep.groupCountsBefore[group].integerValue : 0;
        GroupingCardView *card = self.groupViews[group];
        for (NSInteger item = before; item < (NSInteger)card.counters.count; item++) {
            GroupingCounterView *counter = card.counters[item];
            CGPoint localStart = GroupingCounterCenter(sourceIndex++, self.sourceView.bounds, layout.sourceCounterY,
                layout.sourceUnitSize, layout.sourceColumns, layout.sourceColumns == 10);
            CGPoint start = [self.sourceView convertPoint:localStart toView:self.contentView];
            CGPoint localEnd = GroupingCounterCenter(item, card.bounds, layout.groupCounterY, layout.groupUnitSize, 5, NO);
            CGPoint end = [card convertPoint:localEnd toView:self.contentView];
            visit(counter, start, end);
        }
    }
}
- (CGRect)currentTransformationRect {
    if (!self.isTransform || !_renderedLayout.width || !self.sourceView) return CGRectNull;
    CGFloat sourceSize = _renderedLayout.sourceUnitSize;
    CGFloat targetSize = _renderedLayout.groupUnitSize;
    __block CGRect region = CGRectNull;
    [self visitTransfers:^(__unused GroupingCounterView *counter, CGPoint start, CGPoint end) {
        CGRect source = CGRectMake(start.x - sourceSize / 2, start.y - sourceSize / 2, sourceSize, sourceSize);
        CGRect destination = CGRectMake(end.x - targetSize / 2, end.y - targetSize / 2, targetSize, targetSize);
        region = CGRectUnion(region, CGRectUnion(source, destination));
    }];
    return region;
}
- (BOOL)canAnimate {
    return self.currentStep && TeachingViewCanAnimate(self)
        && CGRectGetWidth(self.bounds) > 0 && CGRectGetHeight(self.bounds) > 0;
}
- (void)animateCurrentAction {
    if (!self.isTransform || !self.contentView || !self.sourceView) return;
    NSMutableArray<NSValue *> *sourcePoints = [NSMutableArray array];
    [self visitTransfers:^(GroupingCounterView *counter, CGPoint start, CGPoint end) {
        GBTTransfer *transfer = [[GBTTransfer alloc] init];
        transfer.counter = counter;
        transfer.destinationView = counter.superview;
        transfer.destinationFrame = counter.frame;
        transfer.settledColor = counter.color;
        transfer.end = end;
        [self.transfers addObject:transfer];
        [sourcePoints addObject:[NSValue valueWithCGPoint:start]];
    }];
    NSComparator pointOrder = ^NSComparisonResult(NSValue *left, NSValue *right) {
        CGPoint a = left.CGPointValue, b = right.CGPointValue;
        if (fabs(a.x - b.x) > 0.1) return a.x < b.x ? NSOrderedAscending : NSOrderedDescending;
        if (fabs(a.y - b.y) > 0.1) return a.y < b.y ? NSOrderedAscending : NSOrderedDescending;
        return NSOrderedSame;
    };
    [sourcePoints sortUsingComparator:pointOrder];
    NSArray<GBTTransfer *> *orderedTargets = [self.transfers sortedArrayUsingComparator:^NSComparisonResult(GBTTransfer *a, GBTTransfer *b) {
        return pointOrder([NSValue valueWithCGPoint:a.end], [NSValue valueWithCGPoint:b.end]);
    }];
    for (NSUInteger i = 0; i < orderedTargets.count; i++) orderedTargets[i].start = sourcePoints[i].CGPointValue;
    CGFloat size = _renderedLayout.sourceUnitSize;
    UIColor *poolColor = ChildUI.skyBlue;
    for (GBTTransfer *transfer in self.transfers) {
        GroupingCounterView *counter = transfer.counter;
        [self.contentView addSubview:counter];
        counter.bounds = CGRectMake(0, 0, size, size);
        counter.center = transfer.start;
        if (!self.isBuild) counter.color = poolColor;
    }
    self.displayPhase = GBTDisplayPhaseBefore;
    [self updateStateLabels];
    self.animationStartTime = CACurrentMediaTime();
    self.animationDisplayLink = TeachingStartDisplayLink(self, ^(id board, CADisplayLink *link) { [board animationTick:link]; });
}
- (void)renderAnimationAtProgress:(CGFloat)progress {
    if (!self.animationDisplayLink) return;
    if (progress >= 1) { [self cancelAnimations]; return; }
    CGFloat travel = MIN(1, MAX(0, (progress - 0.16) / 0.66));
    // A finite pause before and after makes both quantities inspectable. While
    // moving, source and destination captions exclude the separately counted movers.
    GBTDisplayPhase phase = progress < 0.16 ? GBTDisplayPhaseBefore : (progress < 0.82 ? GBTDisplayPhaseMoving : GBTDisplayPhaseSettled);
    if (phase != self.displayPhase) { self.displayPhase = phase; [self updateStateLabels]; }
    CGFloat t = travel * travel * (3 - 2 * travel);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    CGFloat arc = sin(M_PI * t) * 20;
    CGFloat sourceSize = _renderedLayout.sourceUnitSize;
    UIColor *poolColor = ChildUI.skyBlue;
    for (GBTTransfer *transfer in self.transfers) {
        CGFloat unitSize = sourceSize + (CGRectGetWidth(transfer.destinationFrame) - sourceSize) * t;
        transfer.counter.bounds = CGRectMake(0, 0, unitSize, unitSize);
        transfer.counter.center = CGPointMake(transfer.start.x + (transfer.end.x - transfer.start.x) * t,
            transfer.start.y + (transfer.end.y - transfer.start.y) * t - arc);
        transfer.counter.color = travel >= 1 || self.isBuild ? transfer.settledColor : poolColor;
    }
    [CATransaction commit];
}
- (void)animationTick:(CADisplayLink *)link {
    if (![self canAnimate]) { [self cancelAnimations]; return; }
    [self renderAnimationAtProgress:(CACurrentMediaTime() - self.animationStartTime) / GBTMotionDuration];
}
- (void)cancelAnimations {
    [self.animationDisplayLink invalidate];
    self.animationDisplayLink = nil;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (GBTTransfer *transfer in self.transfers) {
        [transfer.destinationView addSubview:transfer.counter];
        transfer.counter.frame = transfer.destinationFrame;
        transfer.counter.color = transfer.settledColor;
    }
    [CATransaction commit];
    [self.transfers removeAllObjects];
    self.animationStartTime = 0;
    self.displayPhase = GBTDisplayPhaseSettled;
    [self updateStateLabels];
}
- (void)stopForNotification:(NSNotification *)notification { [self cancelAnimations]; }
- (void)contentSizeChanged:(id)sender {
    [self cancelAnimations];
    _measuredLayout = (GBTLayout){0};
    self.needsSnapshotLayout = YES;
    [self invalidateIntrinsicContentSize];
    [self setNeedsLayout];
}
- (void)didMoveToWindow { [super didMoveToWindow]; if (!self.window) [self cancelAnimations]; }
- (void)didMoveToSuperview { [super didMoveToSuperview]; if (!self.superview) [self cancelAnimations]; }
- (void)setHidden:(BOOL)hidden { [super setHidden:hidden]; if (hidden) [self cancelAnimations]; }
- (void)setAlpha:(CGFloat)alpha { [super setAlpha:alpha]; if (alpha <= 0.01) [self cancelAnimations]; }
@end
