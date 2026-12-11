#import "GroupingTeachingFocusView.h"
#import "GroupingTeachingBoardView.h"
#import "ChildUIKit.h"
#import "TeachingMotion.h"
#import "TeachingBoardDrawing.h"
#import <math.h>

// Full-size countable objects, never scaled to manufacture a fit.
static const CGFloat GFTUnit = 20;
static const CGFloat GFTInset = 12;
static const NSTimeInterval GFTLead = 0.28;
static const NSTimeInterval GFTLeg = 0.82;
static const NSTimeInterval GFTTail = 0.24;

typedef struct {
    CGFloat width, height, actionHeight, sourceCounterY, laneX;
    NSInteger sourceColumns;
    CGRect caption, source, sourceTitle, groups[9], groupTitles[9], summary;
} GFTLayout;

@interface GroupingTeachingFocusView () {
    GFTLayout _sceneLayout, _measuredLayout;
}
@property (nonatomic, strong, readwrite, nullable) GroupingTeachingAction *action;
@property (nonatomic, copy, readwrite) NSString *playbackState;
@property (nonatomic, copy, readwrite) NSString *spokenDescription;
@property (nonatomic, assign, readwrite) NSUInteger playbackGeneration;
@property (nonatomic, assign, readwrite) NSInteger displayedPoolCount;
@property (nonatomic, copy, readwrite) NSArray<NSNumber *> *displayedGroupCounts;
@property (nonatomic, assign, readwrite) NSInteger inFlightCount;
@property (nonatomic, assign, readwrite, getter=isShowingBeforeState) BOOL showingBeforeState;
/// The maps below belong to this exact immutable action, only after construction.
@property (nonatomic, strong, nullable) GroupingTeachingAction *renderedAction;
@property (nonatomic, strong) UILabel *captionLabel;
@property (nonatomic, strong) UILabel *sourceLabel;
@property (nonatomic, strong) UILabel *summaryLabel;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, UILabel *> *groupLabels;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, GroupingCounterView *> *counters;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSValue *> *sourcePoints;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSValue *> *targetPoints;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSNumber *> *targetGroups;
@property (nonatomic, copy) NSArray<NSNumber *> *movingIDs;
@property (nonatomic, strong, nullable) CADisplayLink *clock;
@property (nonatomic) CFTimeInterval startedAt;
@property (nonatomic) CGSize renderedSize;
@property (nonatomic) BOOL sceneNeedsLayout;
- (void)tick:(CADisplayLink *)link generation:(NSUInteger)generation;
@end
@implementation GroupingTeachingFocusView
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _playbackState = @"settled"; _spokenDescription = @""; _displayedGroupCounts = @[];
        self.backgroundColor = ChildUI.creamBackground; self.clipsToBounds = YES;
        self.isAccessibilityElement = YES; self.accessibilityTraits = UIAccessibilityTraitStaticText;
        self.accessibilityIdentifier = @"groupingTeachingBoard";
        self.accessibilityLabel = @"看清楚這一次怎麼分"; self.accessibilityLanguage = @"zh-TW";
        TeachingObservePlayback(self, @selector(interrupted:), @selector(interrupted:), @selector(textSizeChanged:), NO);
    }
    return self;
}
- (void)dealloc { [_clock invalidate]; [NSNotificationCenter.defaultCenter removeObserver:self]; }
- (void)configureWithAction:(GroupingTeachingAction *)action {
    // UIKit can deliver a pending trait change inside layoutIfNeeded, before
    // layoutSubviews. Retire the old action's entire scene BEFORE publishing
    // the new action, so its cancellation never uses the old bag/recipient IDs.
    [self invalidateClock]; [self clearScene]; _measuredLayout = (GFTLayout){0}; self.action = action;
    self.playbackState = action && ![self motionAllowed] ? @"reduced-motion" : @"settled"; self.showingBeforeState = NO;
    self.sceneNeedsLayout = YES;
    [self invalidateIntrinsicContentSize]; [self setNeedsLayout]; [self layoutIfNeeded];
}
- (BOOL)isShare { return self.action.sequence.context.meaning == GroupingStoryMeaningShareEqually; }
- (NSArray<NSNumber *> *)activeGroups { return self.action.snapshot.activeGroupIndices; }
- (NSString *)captionForStatus:(NSString *)status {
    if (self.isShare && !self.action.isFullAction) return [NSString stringWithFormat:@"%@\n這輪每位只再拿 1 %@\n%@", self.action.progressText, self.action.sequence.context.itemUnit, status];
    return [NSString stringWithFormat:@"%@\n%@", self.action.progressText ?: @"", status];
}
- (NSString *)sourceTitle:(NSInteger)count { return [NSString stringWithFormat:@"共同待分：%ld %@", (long)count, self.action.sequence.context.itemUnit]; }
- (NSString *)groupTitle:(NSInteger)group count:(NSInteger)count {
    return [NSString stringWithFormat:@"第 %ld %@：%ld %@", (long)group + 1, self.action.sequence.context.groupName, (long)count, self.action.sequence.context.itemUnit];
}
- (NSString *)summaryForCounts:(NSArray<NSNumber *> *)counts {
    NSInteger total = 0, others = 0;
    NSSet *active = [NSSet setWithArray:self.activeGroups];
    for (NSInteger index = 0; index < (NSInteger)counts.count; index++) if (![active containsObject:@(index)]) { total += counts[index].integerValue; others++; }
    GroupingStoryContext *context = self.action.sequence.context;
    NSString *other = others ? [NSString stringWithFormat:@"\n另外 %ld %@共有 %ld %@，可按「看全部」查看。", (long)others, context.groupName, (long)total, context.itemUnit] : @"";
    return [NSString stringWithFormat:@"每個圓點是 1 %@%@\n仍是原來的 %ld %@", context.itemUnit, other, (long)self.action.sequence.problem.number1, context.itemUnit];
}
- (GFTLayout)layoutForWidth:(CGFloat)width {
    if (_measuredLayout.width == width) return _measuredLayout;
    GFTLayout layout = {0};
    if (!self.action) return layout;
    layout.width = width;
    CGFloat available = MAX(1, width - 2 * GFTInset), y = GFTInset;
    NSArray *captions = @[[self captionForStatus:@"動作前 · 先數一數"], [self captionForStatus:[NSString stringWithFormat:@"移動中：1 %@", self.action.sequence.context.itemUnit]],
        [self captionForStatus:@"這一步完成 · 再慢慢看"], [self captionForStatus:@"先停下來 · 可轉直重看"], [self captionForStatus:@"不播放移動 · 可比較前後"],
        [self captionForStatus:@"已停在這一步 · 按重看"], [self captionForStatus:@"先數一數 · 還是同一份"]];
    UIFont *font = TeachingBoardFont(self, UIFontTextStyleBody, 18, UIFontWeightSemibold, 28);
    CGFloat captionHeight = TeachingBoardMaximumTextHeight(captions, font, available, YES);
    layout.caption = CGRectMake(GFTInset, y, available, captionHeight); y += captionHeight + 8;
    // The right lane is outside every card/title. A 20 pt mover has 12 pt
    // clearance from the right card edge and stays inside the scene bounds.
    CGFloat cardWidth = MAX(1, width - 52), inner = MAX(1, cardWidth - 2 * GFTInset);
    layout.laneX = width - 18;
    layout.sourceColumns = MAX(1, MIN(10, (NSInteger)floor((inner + 4) / 24)));
    CGFloat sourceTitleHeight = MAX(TeachingBoardTextHeight([self sourceTitle:self.action.snapshot.poolCountBefore.integerValue], font, inner, YES),
        TeachingBoardTextHeight([self sourceTitle:self.action.snapshot.poolCountAfter.integerValue], font, inner, YES));
    sourceTitleHeight = MAX(sourceTitleHeight, TeachingBoardTextHeight([self sourceTitle:self.action.sequence.problem.number1], font, inner, YES));
    layout.sourceCounterY = GFTInset + sourceTitleHeight + 8;
    // Reserve the original source tray, including its original digit-width title.
    CGFloat counters = GroupingCounterHeight(self.action.sequence.problem.number1, layout.sourceColumns, GFTUnit);
    CGFloat poolHeight = layout.sourceCounterY + MAX(GFTUnit, counters) + GFTInset;
    layout.source = CGRectMake(GFTInset, y, cardWidth, poolHeight);
    layout.sourceTitle = CGRectMake(GFTInset * 2, y + GFTInset, inner, sourceTitleHeight);
    y = CGRectGetMaxY(layout.source) + 12;
    for (NSNumber *group in self.activeGroups) {
        NSInteger index = group.integerValue;
        NSInteger before = index < (NSInteger)self.action.snapshot.groupCountsBefore.count ? self.action.snapshot.groupCountsBefore[index].integerValue : 0;
        NSInteger after = self.action.snapshot.groupCountsAfter[index].integerValue;
        CGFloat titleHeight = MAX(TeachingBoardTextHeight([self groupTitle:index count:before], font, inner, YES), TeachingBoardTextHeight([self groupTitle:index count:after], font, inner, YES));
        // Two fixed rows; labels BELOW the tray, never across incoming routes.
        CGFloat titleY = y + GFTInset + 46 + 8;
        layout.groups[index] = CGRectMake(GFTInset, y, cardWidth, 2 * GFTInset + 54 + titleHeight);
        layout.groupTitles[index] = CGRectMake(GFTInset * 2, titleY, inner, titleHeight);
        y = CGRectGetMaxY(layout.groups[index]) + 12;
    }
    layout.actionHeight = ceil(y);
    CGFloat summaryHeight = MAX(TeachingBoardTextHeight([self summaryForCounts:self.action.snapshot.groupCountsBefore], font, available, YES),
        TeachingBoardTextHeight([self summaryForCounts:self.action.snapshot.groupCountsAfter], font, available, YES));
    layout.summary = CGRectMake(GFTInset, y, available, summaryHeight); y += summaryHeight + GFTInset;
    layout.height = ceil(y); _measuredLayout = layout; return layout;
}
- (CGSize)requiredActionSizeThatFits:(CGSize)size { return CGSizeMake(size.width, [self layoutForWidth:MAX(1, size.width)].actionHeight); }
- (CGSize)sizeThatFits:(CGSize)size { return CGSizeMake(size.width, [self layoutForWidth:MAX(1, size.width)].height); }
- (CGSize)intrinsicContentSize { return CGSizeMake(UIViewNoIntrinsicMetric, [self sizeThatFits:self.bounds.size].height); }
- (CGRect)requiredActionRect { return self.action && self.renderedAction == self.action && _sceneLayout.width > 0 ? CGRectMake(0, 0, CGRectGetWidth(self.bounds), _sceneLayout.actionHeight) : CGRectNull; }
- (CGRect)accessibilityFrame {
    CGRect rect = self.requiredActionRect;
    return !CGRectIsNull(rect) ? UIAccessibilityConvertFrameToScreenCoordinates(rect, self) : [super accessibilityFrame];
}
- (GroupingCounterView *)counter:(NSNumber *)identity color:(UIColor *)color point:(CGPoint)point {
    GroupingCounterView *counter = self.counters[identity];
    if (!counter) {
        counter = [[GroupingCounterView alloc] initWithSize:GFTUnit focused:YES];
        counter.accessibilityIdentifier = [NSString stringWithFormat:@"grouping.focus.counter.%@", identity];
        self.counters[identity] = counter; [self addSubview:counter];
    }
    counter.color = color; counter.center = point; return counter;
}
- (void)clearScene {
    // Mark the scene unavailable before removing UIKit views, too. Lifecycle
    // callbacks during replacement may invalidate playback, but cannot render.
    self.renderedAction = nil; _sceneLayout = (GFTLayout){0};
    for (UIView *view in self.subviews.copy) [view removeFromSuperview];
    self.counters = [NSMutableDictionary dictionary]; self.sourcePoints = [NSMutableDictionary dictionary];
    self.targetPoints = [NSMutableDictionary dictionary]; self.targetGroups = [NSMutableDictionary dictionary];
    self.groupLabels = [NSMutableDictionary dictionary]; self.movingIDs = @[];
    self.captionLabel = nil; self.sourceLabel = nil; self.summaryLabel = nil;
    self.displayedPoolCount = 0; self.displayedGroupCounts = @[]; self.inFlightCount = 0;
    self.accessibilityValue = nil; self.spokenDescription = @"";
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size = self.bounds.size;
    BOOL resized = !CGSizeEqualToSize(self.renderedSize, size);
    if (!resized && !self.sceneNeedsLayout) return;
    if (!self.sceneNeedsLayout && self.renderedSize.width == size.width) {
        self.renderedSize = size;
        [self cancelPlayback];
        return;
    }
    BOOL interrupted = self.clock != nil, inspectingBefore = self.showingBeforeState && !interrupted;
    [self invalidateClock]; self.renderedSize = size; self.sceneNeedsLayout = NO;
    if (_sceneLayout.width > 0 || !self.counters || self.subviews.count) [self clearScene];
    if (!self.action || CGRectGetWidth(self.bounds) <= 0) return;
    _sceneLayout = [self layoutForWidth:CGRectGetWidth(self.bounds)];
    GFTLayout layout = _sceneLayout;
    UIFont *font = TeachingBoardFont(self, UIFontTextStyleBody, 18, UIFontWeightSemibold, 28);
    self.captionLabel = TeachingBoardLabel(self, layout.caption, @"grouping.focus.caption", font, nil, TeachingBoardLabelNatural);
    GroupingCard(self, layout.source, @"grouping.focus.pool", ChildUI.skyBlue);
    self.sourceLabel = TeachingBoardLabel(self, layout.sourceTitle, @"grouping.focus.poolCount", font, nil, TeachingBoardLabelNatural);
    for (NSNumber *group in self.activeGroups) {
        NSInteger index = group.integerValue;
        GroupingCard(self, layout.groups[index], [NSString stringWithFormat:@"grouping.focus.group.%@", group],
            [ChildUI candyColorAtIndex:index]);
        self.groupLabels[group] = TeachingBoardLabel(self, layout.groupTitles[index],
            [NSString stringWithFormat:@"grouping.focus.groupCount.%@", group], font, nil, TeachingBoardLabelNatural);
    }
    self.summaryLabel = TeachingBoardLabel(self, layout.summary, @"grouping.focus.summary", font, nil, TeachingBoardLabelNatural);
    for (NSInteger index = 0; index < self.action.snapshot.poolCountBefore.integerValue; index++) {
        CGPoint point = GroupingCounterCenter(index, layout.source, layout.sourceCounterY, GFTUnit, layout.sourceColumns, NO);
        self.sourcePoints[@(index)] = [NSValue valueWithCGPoint:point];
        [self counter:@(index) color:ChildUI.skyBlue point:point];
    }
    NSMutableArray *moving = [NSMutableArray array];
    for (NSNumber *group in self.activeGroups) {
        NSInteger groupIndex = group.integerValue;
        NSArray<NSNumber *> *ids = self.action.groupIdentitiesAfter[groupIndex];
        for (NSInteger index = 0; index < (NSInteger)ids.count; index++) {
            NSNumber *identity = ids[index];
            CGPoint point = GroupingCounterCenter(index, layout.groups[groupIndex], GFTInset, GFTUnit, 5, NO);
            self.targetPoints[identity] = [NSValue valueWithCGPoint:point]; self.targetGroups[identity] = group;
            [self counter:identity color:[ChildUI candyColorAtIndex:groupIndex] point:point];
            if (self.sourcePoints[identity]) [moving addObject:identity];
        }
    }
    // Tail-first source exits and left-to-right target arrivals have empty lanes.
    [moving sortUsingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) { return [b compare:a]; }];
    self.movingIDs = moving; self.renderedAction = self.action;
    if (interrupted) self.playbackState = @"cancelled";
    [self renderCompletedCount:inspectingBefore ? 0 : moving.count movingProgress:-1 before:inspectingBefore];
}
- (NSString *)statusText {
    if ([self.playbackState isEqualToString:@"paused-visibility"]) return @"先停下來 · 可轉直重看";
    if ([self.playbackState isEqualToString:@"cancelled"]) return @"已停在這一步 · 按重看";
    if (self.showingBeforeState) return @"動作前 · 先數一數";
    if ([self.playbackState isEqualToString:@"running"]) return self.inFlightCount ? [NSString stringWithFormat:@"移動中：1 %@", self.action.sequence.context.itemUnit] : @"先數一數 · 還是同一份";
    if ([self.playbackState isEqualToString:@"reduced-motion"]) return @"不播放移動 · 可比較前後";
    return @"這一步完成 · 再慢慢看";
}
- (void)updateLabels {
    if (!self.action || self.renderedAction != self.action) return;
    NSString *status = self.statusText;
    self.captionLabel.text = [self captionForStatus:status]; self.sourceLabel.text = [self sourceTitle:self.displayedPoolCount];
    for (NSNumber *group in self.activeGroups) self.groupLabels[group].text = [self groupTitle:group.integerValue count:self.displayedGroupCounts[group.integerValue].integerValue];
    self.summaryLabel.text = [self summaryForCounts:self.displayedGroupCounts];
    NSMutableArray *spoken = [NSMutableArray arrayWithObjects:self.action.progressText, status, nil];
    if (self.isShare) [spoken addObject:[NSString stringWithFormat:@"平均分給 %lu %@；這輪每位只再拿 1 %@", (unsigned long)self.displayedGroupCounts.count, self.action.sequence.context.groupName, self.action.sequence.context.itemUnit]];
    else [spoken addObject:[NSString stringWithFormat:@"已分成 %ld %@", (long)(self.action.snapshot.groupCountsBefore.count + (self.displayedPoolCount == self.action.snapshot.poolCountAfter.integerValue && !self.inFlightCount ? 1 : 0)), self.action.sequence.context.groupName]];
    GroupingAppendCounts(spoken, self.displayedGroupCounts, self.action.sequence.context);
    [spoken addObject:GroupingPoolDescription(self.action.sequence.context, self.displayedPoolCount)];
    if (self.inFlightCount) [spoken addObject:[NSString stringWithFormat:@"另外有 1 %@正在移動", self.action.sequence.context.itemUnit]];
    [spoken addObject:@"答案還沒寫，先把數量看清楚。"];
    self.spokenDescription = [spoken componentsJoinedByString:@"。"];
    if ([self.playbackState isEqualToString:@"completed"]) [spoken addObject:@"播放完成"];
    [spoken addObject:[@"播放狀態：" stringByAppendingString:self.playbackState]];
    self.accessibilityValue = [spoken componentsJoinedByString:@"。"];
}
- (CGPoint)routeFrom:(CGPoint)start to:(CGPoint)end progress:(CGFloat)progress {
    CGFloat lane = _sceneLayout.laneX;
    CGFloat a = fabs(lane - start.x), b = fabs(end.y - start.y), c = fabs(lane - end.x);
    CGFloat distance = MAX(0, MIN(1, progress)) * (a + b + c);
    if (distance <= a) return CGPointMake(start.x + distance, start.y);
    if (distance <= a + b) return CGPointMake(lane, start.y + (end.y >= start.y ? 1 : -1) * (distance - a));
    return CGPointMake(lane - (distance - a - b), end.y);
}
- (void)renderCompletedCount:(NSInteger)completed movingProgress:(CGFloat)progress before:(BOOL)before {
    self.showingBeforeState = before;
    if (!self.action || self.renderedAction != self.action) return;
    completed = MAX(0, MIN(completed, (NSInteger)self.movingIDs.count));
    NSMutableArray<NSNumber *> *counts = [self.action.snapshot.groupCountsBefore mutableCopy];
    while (counts.count < self.action.snapshot.groupCountsAfter.count) [counts addObject:@0];
    NSNumber *lastArrival = completed ? self.movingIDs[completed - 1] : nil;
    NSNumber *movingID = progress >= 0 && completed < (NSInteger)self.movingIDs.count ? self.movingIDs[completed] : nil;
    self.inFlightCount = movingID ? 1 : 0; self.displayedPoolCount = self.action.snapshot.poolCountBefore.integerValue - completed - self.inFlightCount;
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    @try {
        for (NSNumber *identity in self.counters) {
            GroupingCounterView *counter = self.counters[identity];
            NSValue *source = self.sourcePoints[identity], *destination = self.targetPoints[identity];
            BOOL arrived = source && destination && lastArrival && identity.integerValue >= lastArrival.integerValue;
            BOOL moving = [identity isEqual:movingID], inGroup = arrived || !source;
            NSInteger group = inGroup || moving ? self.targetGroups[identity].integerValue : 0;
            counter.center = moving ? [self routeFrom:source.CGPointValue to:destination.CGPointValue progress:progress]
                                    : (inGroup ? destination : source).CGPointValue;
            counter.color = inGroup || moving ? [ChildUI candyColorAtIndex:group] : ChildUI.skyBlue;
            if (arrived) counts[group] = @(counts[group].integerValue + 1);
            if (moving) [self bringSubviewToFront:counter];
        }
    } @finally {
        // Do not swallow an invariant failure, but never leave an explicit
        // transaction open to contaminate unrelated views or later callbacks.
        [CATransaction commit];
    }
    self.displayedGroupCounts = counts; [self updateLabels];
}
- (BOOL)motionAllowed { return ChildUI.motionEnabled; }
- (BOOL)applicationActive { return UIApplication.sharedApplication.applicationState == UIApplicationStateActive; }
- (BOOL)actuallyVisible {
    CGRect action = self.requiredActionRect, visible;
    TeachingHierarchyOptions options = TeachingCheckVisibility | TeachingAllowBoundaryAlpha | TeachingLimitViewportToView;
    return !CGRectIsNull(action) && TeachingInspectHierarchy(self, self.window, CGRectNull, 0, options, &visible)
        && CGRectContainsRect(CGRectInset(visible, -0.5, -0.5), action);
}
- (BOOL)playInVisibleRect:(CGRect)visibleRect {
    [self cancelPlayback]; [self layoutIfNeeded];
    if (!self.action || !self.movingIDs.count) return NO;
    if (!CGRectContainsRect(CGRectInset(visibleRect, -0.5, -0.5), self.requiredActionRect) || ![self actuallyVisible]) { [self pauseForVisibility]; return NO; }
    if (![self motionAllowed]) { self.playbackState = @"reduced-motion"; [self renderCompletedCount:self.movingIDs.count movingProgress:-1 before:NO]; return NO; }
    if (![self applicationActive]) { self.playbackState = @"cancelled"; [self renderCompletedCount:self.movingIDs.count movingProgress:-1 before:NO]; return NO; }
    self.playbackState = @"running"; self.startedAt = CACurrentMediaTime();
    [self renderCompletedCount:0 movingProgress:-1 before:YES];
    NSUInteger generation = self.playbackGeneration;
    self.clock = TeachingStartDisplayLink(self, ^(id view, CADisplayLink *link) { [view tick:link generation:generation]; });
    return YES;
}
- (void)renderElapsed:(NSTimeInterval)elapsed {
    if (![self.playbackState isEqualToString:@"running"]) return;
    NSTimeInterval duration = GFTLead + self.movingIDs.count * GFTLeg + GFTTail;
    if (elapsed >= duration) {
        [self settleBefore:NO state:@"completed"]; return;
    }
    BOOL before = elapsed < GFTLead;
    CGFloat actionTime = MAX(0, (elapsed - GFTLead) / GFTLeg);
    NSInteger completed = MIN((NSInteger)floor(actionTime), (NSInteger)self.movingIDs.count);
    CGFloat progress = -1;
    if (!before && completed < (NSInteger)self.movingIDs.count) {
        CGFloat local = actionTime - completed;
        if (local >= 0.84) completed++;
        else progress = local / 0.84;
    }
    NSInteger moving = progress >= 0 ? 1 : 0;
    NSInteger pool = self.action.snapshot.poolCountBefore.integerValue - completed - moving;
    if (before != self.isShowingBeforeState || pool != self.displayedPoolCount || moving != self.inFlightCount) {
        [self renderCompletedCount:completed movingProgress:progress before:before];
    } else if (moving) {
        NSNumber *identity = self.movingIDs[completed];
        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        self.counters[identity].center = [self routeFrom:self.sourcePoints[identity].CGPointValue
            to:self.targetPoints[identity].CGPointValue progress:progress];
        [CATransaction commit];
    }
}
- (void)tick:(CADisplayLink *)link generation:(NSUInteger)generation {
    if (link != self.clock || generation != self.playbackGeneration) return;
    if (![self actuallyVisible]) { [self pauseForVisibility]; return; }
    if (![self motionAllowed]) { [self settleForReducedMotion]; return; }
    if (![self applicationActive]) { [self cancelPlayback]; return; }
    [self renderElapsed:CACurrentMediaTime() - self.startedAt];
}
- (void)invalidateClock { [self.clock invalidate]; self.clock = nil; self.playbackGeneration++; self.startedAt = 0; }
- (void)settleBefore:(BOOL)before state:(NSString *)state {
    [self invalidateClock];
    if (state) self.playbackState = state;
    [self renderCompletedCount:before ? 0 : self.movingIDs.count movingProgress:-1 before:before];
}
- (void)cancelPlayback {
    BOOL running = self.clock != nil;
    [self settleBefore:self.showingBeforeState && !running state:running ? @"cancelled" : nil];
}
- (void)pauseForVisibility {
    [self settleBefore:self.showingBeforeState && self.clock == nil state:@"paused-visibility"];
}
- (void)showBeforeState { [self invalidateClock]; self.playbackState = [self motionAllowed] ? @"before" : @"reduced-motion"; [self renderCompletedCount:0 movingProgress:-1 before:YES]; }
- (void)showAfterState { [self invalidateClock]; self.playbackState = [self motionAllowed] ? @"settled" : @"reduced-motion"; [self renderCompletedCount:self.movingIDs.count movingProgress:-1 before:NO]; }
- (void)settleForReducedMotion {
    [self cancelPlayback];
    // Containment remains a separate gate. A preference notification cannot
    // turn a paused offscreen scene into a claim of visible playback.
    if (self.action && ![self.playbackState isEqualToString:@"paused-visibility"]) {
        self.playbackState = @"reduced-motion"; [self updateLabels];
    }
}
- (void)interrupted:(NSNotification *)notification {
    if ([notification.name isEqualToString:UIAccessibilityReduceMotionStatusDidChangeNotification] && ![self motionAllowed]) {
        [self settleForReducedMotion]; return;
    }
    [self cancelPlayback];
    if ([notification.name isEqualToString:UIAccessibilityReduceMotionStatusDidChangeNotification] && [self.playbackState isEqualToString:@"reduced-motion"]) {
        self.playbackState = self.showingBeforeState ? @"before" : @"settled"; [self updateLabels];
    }
}
- (void)textSizeChanged:(id)sender { [self cancelPlayback]; _measuredLayout = (GFTLayout){0}; self.sceneNeedsLayout = YES; [self invalidateIntrinsicContentSize]; [self setNeedsLayout]; }
- (void)setHidden:(BOOL)hidden { if (hidden) [self cancelPlayback]; [super setHidden:hidden]; }
- (void)didMoveToWindow { [super didMoveToWindow]; if (!self.window) [self cancelPlayback]; }
- (void)didMoveToSuperview { [super didMoveToSuperview]; if (!self.superview) [self cancelPlayback]; }
@end
