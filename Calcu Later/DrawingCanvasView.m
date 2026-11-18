#import "DrawingCanvasView.h"
#import "ArithmeticProblem.h"
#import "WordProblem.h"
#import "HandwritingGuide.h"
#import "ChildUIKit.h"

static NSString *const CLGuideCompletionPrompt = @"引導完成，算好再對照。";

static BOOL CLStrokeSegmentHitsRect(CGPoint start, CGPoint end, CGRect rect) {
    if (CGRectContainsPoint(rect, end)) return YES;
    CGRect bounds = CGRectStandardize(CGRectMake(start.x, start.y, end.x - start.x, end.y - start.y));
    if (CGPointEqualToPoint(start, end) || !CGRectIntersectsRect(bounds, rect)) return NO;

    UIBezierPath *segment = [UIBezierPath bezierPath];
    [segment moveToPoint:start];
    [segment addLineToPoint:end];
    CGPathRef inside = CGPathCreateCopyOfLineByIntersectingPath(segment.CGPath, [UIBezierPath bezierPathWithRect:rect].CGPath, false);
    BOOL hits = !CGPathIsEmpty(inside);
    CGPathRelease(inside);
    return hits;
}

/// Once committed, a stroke is immutable. Clear history can retain it without copying paths.
@interface CLCanvasStroke : NSObject
@property (nonatomic, strong) UIBezierPath *path;
@property (nonatomic, assign) CGPoint firstPoint;
@property (nonatomic, assign) CGPoint lastPoint;
@property (nonatomic, assign) BOOL hasLine;
- (instancetype)initWithPoint:(CGPoint)point;
- (void)appendPoint:(CGPoint)point;
- (void)draw;
@end

@implementation CLCanvasStroke
- (instancetype)initWithPoint:(CGPoint)point {
    self = [super init];
    if (self) {
        _firstPoint = point;
        _lastPoint = point;
        _path = [UIBezierPath bezierPath];
        _path.lineWidth = 3.0;
        _path.lineCapStyle = kCGLineCapRound;
        _path.lineJoinStyle = kCGLineJoinRound;
        [_path moveToPoint:point];
    }
    return self;
}

- (void)appendPoint:(CGPoint)point {
    if (CGPointEqualToPoint(point, self.lastPoint)) return;
    [self.path addLineToPoint:point];
    self.lastPoint = point;
    self.hasLine = YES;
}

- (void)draw {
    if (self.hasLine) {
        [self.path stroke];
    } else {
        // A move-only path has no ink. A tap is an intentional, round pencil dot.
        CGFloat radius = self.path.lineWidth * 0.5;
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(self.firstPoint.x - radius,
                                                        self.firstPoint.y - radius,
                                                        radius * 2, radius * 2)] fill];
    }
}
@end

@interface CLCanvasUndoAction : NSObject
@property (nonatomic, assign) BOOL restoresClear;
@property (nonatomic, copy) NSArray<CLCanvasStroke *> *strokes;
@end
@implementation CLCanvasUndoAction
@end

@interface DrawingCanvasView ()
@property (nonatomic, strong) NSMutableArray<CLCanvasStroke *> *strokes;
@property (nonatomic, strong) NSMutableArray<CLCanvasUndoAction *> *undoHistory;
@property (nonatomic, strong, nullable) UITouch *activeTouch;
@property (nonatomic, strong, nullable) CLCanvasStroke *activeStroke;
@property (nonatomic, strong) HandwritingGuide *guide;
@property (nonatomic) NSUInteger canonicalGuideIndex;
@property (nonatomic, copy) NSIndexSet *visibleGuideIndexes;
@property (nonatomic, readwrite) BOOL guideCompleted;
@property (nonatomic) BOOL strokeCanAdvanceGuide;
@property (nonatomic, strong, nullable) NSTimer *guideAdvanceTimer;
@property (nonatomic, strong) NSMutableSet<NSValue *> *triggeredGuideTargets;
@end

@implementation DrawingCanvasView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) [self commonInit];
    return self;
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    self = [super initWithCoder:coder];
    if (self) [self commonInit];
    return self;
}

- (void)commonInit {
    self.backgroundColor = UIColor.clearColor;
    self.strokes = [NSMutableArray array];
    self.undoHistory = [NSMutableArray array];
    self.triggeredGuideTargets = [NSMutableSet set];
    self.guideOptions = HandwritingGuideOptionAll;
    self.multipleTouchEnabled = NO;
    self.clipsToBounds = YES;
    self.contentMode = UIViewContentModeRedraw;
    self.isAccessibilityElement = YES;
    self.accessibilityIdentifier = @"scratchpad.canvas";
    self.accessibilityLabel = @"計算草稿板";
    self.accessibilityLanguage = @"zh-TW";
    self.accessibilityHint = @"可以畫圖或寫字幫助思考。這裡不會辨識或檢查答案。可用動作選單清除或復原。";
    self.accessibilityTraits = UIAccessibilityTraitAllowsDirectInteraction;
    [self updateAccessibilityState];
}

- (NSUInteger)strokeCount {
    return self.strokes.count + (self.activeStroke ? 1 : 0);
}

- (BOOL)canUndo {
    return self.activeStroke != nil || self.undoHistory.count > 0;
}

- (BOOL)hasActiveStroke { return self.activeStroke != nil; }
- (NSUInteger)guideStepCount { return self.visibleGuideIndexes.count; }
- (NSUInteger)guideStepIndex {
    if (self.guideCompleted) return self.guideStepCount;
    return [self.visibleGuideIndexes countOfIndexesInRange:NSMakeRange(0, self.canonicalGuideIndex)];
}
- (HandwritingGuideStep *)currentGuideStep {
    return self.guideStepCount && !self.guideCompleted ? self.guide.steps[self.canonicalGuideIndex] : nil;
}
- (BOOL)guideAdvancesOnTouch { return self.currentGuideStep.advancesOnTouch; }
- (BOOL)guideTargetTriggered {
    return self.currentGuideStep && [self.triggeredGuideTargets containsObject:[NSValue valueWithCGRect:self.guideFocusRect]];
}
- (NSString *)guidePrompt {
    if (self.guideCompleted && self.guideOptions != 0) return CLGuideCompletionPrompt;
    return self.currentGuideStep ? self.currentGuideStep.prompt : @"";
}
- (NSArray<NSString *> *)guidePromptsForLayout {
    if (self.guideOptions == 0) return @[];
    NSMutableArray<NSString *> *prompts = [NSMutableArray arrayWithCapacity:self.guideStepCount];
    [self.visibleGuideIndexes enumerateIndexesUsingBlock:^(NSUInteger index, BOOL *stop) {
        [prompts addObject:self.guide.steps[index].prompt];
    }];
    [prompts addObject:CLGuideCompletionPrompt];
    return [prompts copy];
}
- (NSString *)guideStepID { return self.currentGuideStep ? self.currentGuideStep.identifier : @""; }
- (HandwritingGuideOptions)currentGuideOption { return self.currentGuideStep ? self.currentGuideStep.option : 0; }
- (CGRect)guideFocusRect { return self.currentGuideStep ? self.currentGuideStep.targetRect : CGRectZero; }
- (CGSize)paperSize { return self.guide ? self.guide.paperSize : self.bounds.size; }
- (void)updateVisibleGuideIndexes {
    NSMutableIndexSet *indexes = [NSMutableIndexSet indexSet];
    [self.guide.steps enumerateObjectsUsingBlock:^(HandwritingGuideStep *step, NSUInteger index, BOOL *stop) {
        if (step.option & self.guideOptions) [indexes addIndex:index];
    }];
    self.visibleGuideIndexes = indexes;
    if (indexes.count && self.guideCompleted) {
        NSUInteger next = [indexes indexGreaterThanIndex:self.canonicalGuideIndex];
        if (next != NSNotFound) {
            self.canonicalGuideIndex = next;
            self.guideCompleted = NO;
        }
    } else if (indexes.count && ![indexes containsIndex:self.canonicalGuideIndex]) {
        NSUInteger next = [indexes indexGreaterThanOrEqualToIndex:self.canonicalGuideIndex];
        self.canonicalGuideIndex = next == NSNotFound ? indexes.lastIndex : next;
    }
    [self setNeedsDisplay];
}
- (void)setGuideOptions:(HandwritingGuideOptions)guideOptions {
    NSParameterAssert((guideOptions & ~HandwritingGuideOptionAll) == 0);
    if (_guideOptions != guideOptions) [self cancelGuideAdvance];
    _guideOptions = guideOptions;
    [self updateVisibleGuideIndexes];
}
- (BOOL)advanceGuide {
    if (self.guideStepCount == 0 || self.guideCompleted) return NO;
    NSUInteger next = [self.visibleGuideIndexes indexGreaterThanIndex:self.canonicalGuideIndex];
    if (next == NSNotFound) {
        if (!self.currentGuideStep.advancesOnTouch) return NO;
        self.guideCompleted = YES;
    } else {
        self.canonicalGuideIndex = next;
    }
    [self cancelGuideAdvance];
    [self setNeedsDisplay];
    return YES;
}
- (BOOL)previousGuide {
    if (self.guideStepCount == 0) return NO;
    if (self.guideCompleted) {
        self.guideCompleted = NO;
        self.canonicalGuideIndex = self.visibleGuideIndexes.lastIndex;
    } else {
        NSUInteger previous = [self.visibleGuideIndexes indexLessThanIndex:self.canonicalGuideIndex];
        if (previous == NSNotFound) return NO;
        self.canonicalGuideIndex = previous;
    }
    [self cancelGuideAdvance];
    [self setNeedsDisplay];
    return YES;
}
- (void)configureGuideForProblem:(ArithmeticProblem *)problem wordProblem:(WordProblem *)word minimumSize:(CGSize)minimumSize {
    self.guide = word ? [HandwritingGuide guideForWordProblem:word minimumSize:minimumSize]
        : [HandwritingGuide guideWithNumber1:problem.number1 number2:problem.number2 operator:problem.operatorSymbol minimumSize:minimumSize];
    self.canonicalGuideIndex = 0;
    self.guideCompleted = NO;
    [self cancelGuideAdvance];
    [self.triggeredGuideTargets removeAllObjects];
    [self updateVisibleGuideIndexes];
}
- (void)configureGuideWithNumber1:(NSInteger)number1 number2:(NSInteger)number2 operator:(NSString *)operatorSymbol minimumSize:(CGSize)minimumSize {
    self.guide = [HandwritingGuide guideWithNumber1:number1 number2:number2 operator:operatorSymbol minimumSize:minimumSize];
    self.canonicalGuideIndex = 0;
    self.guideCompleted = NO;
    [self cancelGuideAdvance];
    [self.triggeredGuideTargets removeAllObjects];
    [self updateVisibleGuideIndexes];
}
- (void)cancelGuideAdvance {
    [self.guideAdvanceTimer invalidate];
    self.guideAdvanceTimer = nil;
    self.strokeCanAdvanceGuide = NO;
}

#pragma mark - Single-stroke touch tracking

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (self.activeTouch || touches.count == 0) return;
    // UIKit normally supplies one touch because multipleTouchEnabled is NO. Choose one
    // deterministically if an event supplies more; never connect unrelated fingers' paths.
    UITouch *primary = nil;
    for (UITouch *touch in touches) {
        if (!primary || touch.timestamp < primary.timestamp) primary = touch;
    }
    self.activeTouch = primary;
    CGPoint point = [primary preciseLocationInView:self];
    self.activeStroke = [[CLCanvasStroke alloc] initWithPoint:point];
    self.strokeCanAdvanceGuide = !self.guideAdvanceTimer && self.guideAdvancesOnTouch && !self.guideTargetTriggered;
    [self appendStrokePoint:point];
    [self setNeedsDisplay];
    [self updateAccessibilityState];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!self.activeTouch || ![touches containsObject:self.activeTouch]) return;
    [self appendSamplesForTouch:self.activeTouch event:event];
    [self setNeedsDisplay];
}

- (void)appendSamplesForTouch:(UITouch *)touch event:(UIEvent *)event {
    for (UITouch *sample in [event coalescedTouchesForTouch:touch]) {
        [self appendStrokePoint:[sample preciseLocationInView:self]];
    }
    // Include the event's final position even if the coalesced array is empty/incomplete.
    [self appendStrokePoint:[touch preciseLocationInView:self]];
}

- (void)appendStrokePoint:(CGPoint)point {
    CGPoint previous = self.activeStroke.lastPoint;
    [self.activeStroke appendPoint:point];
    if (!self.strokeCanAdvanceGuide || self.guideAdvanceTimer) return;
    CGRect target = self.guideFocusRect;
    if (!CLStrokeSegmentHitsRect(previous, point, target)) return;

    self.guideAdvanceTimer = [NSTimer timerWithTimeInterval:1.0 repeats:NO block:^(NSTimer *timer) {
        [self advanceGuide];
        [self.triggeredGuideTargets addObject:[NSValue valueWithCGRect:target]];
        [self.delegate drawingCanvas:self didAdvanceGuideFromRect:target];
    }];
    [NSRunLoop.mainRunLoop addTimer:self.guideAdvanceTimer forMode:NSRunLoopCommonModes];
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!self.activeTouch || ![touches containsObject:self.activeTouch]) return;
    [self appendSamplesForTouch:self.activeTouch event:event];
    [self commitActiveStroke];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!self.activeTouch || ![touches containsObject:self.activeTouch]) return;
    // Keep ink already drawn when a system gesture interrupts, without a synthetic tail.
    if (self.strokeCanAdvanceGuide) [self cancelGuideAdvance];
    [self commitActiveStroke];
}

- (void)commitActiveStroke {
    if (!self.activeStroke) return;
    [self.strokes addObject:self.activeStroke];
    CLCanvasUndoAction *action = [[CLCanvasUndoAction alloc] init];
    action.strokes = @[self.activeStroke];
    [self.undoHistory addObject:action];
    self.activeStroke = nil;
    self.activeTouch = nil;
    self.strokeCanAdvanceGuide = NO;
    [self setNeedsDisplay];
    [self updateAccessibilityState];
    [self.delegate drawingCanvasDidFinishStroke:self];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) {
        [self cancelGuideAdvance];
        [self commitActiveStroke];
    }
}

- (void)setHidden:(BOOL)hidden {
    [super setHidden:hidden];
    if (hidden) {
        [self cancelGuideAdvance];
        [self commitActiveStroke];
    }
}

#pragma mark - Drawing and history

- (void)drawRect:(CGRect)rect {
    if (self.guide && self.guideOptions != 0) [self drawGuide];
    [UIColor.systemBlueColor setStroke];
    [UIColor.systemBlueColor setFill];
    for (CLCanvasStroke *stroke in self.strokes) [stroke draw];
    [self.activeStroke draw];
}

- (void)drawGuide {
    [[ChildUI.brownText colorWithAlphaComponent:0.08] setFill];
    for (CGFloat x = 18; x < self.bounds.size.width; x += 26) {
        for (CGFloat y = 18; y < self.bounds.size.height; y += 26) {
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x, y, 1.5, 1.5)] fill];
        }
    }
    if (self.currentGuideStep) {
        CGRect active = self.guideFocusRect;
        UIBezierPath *focus = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(active, -3, -3) cornerRadius:12];
        [[ChildUI.eggYolk colorWithAlphaComponent:0.13] setFill];
        [focus fill];
        [[ChildUI.pumpkinOrange colorWithAlphaComponent:0.8] setStroke];
        focus.lineWidth = 2.5;
        [focus stroke];
    }
    [[ChildUI.brownText colorWithAlphaComponent:0.18] setStroke];
    CGFloat dash[] = {3, 5};
    for (NSValue *value in self.guide.boxes) {
        UIBezierPath *box = [UIBezierPath bezierPathWithRoundedRect:value.CGRectValue cornerRadius:9];
        box.lineWidth = 1;
        [box setLineDash:dash count:2 phase:0];
        [box stroke];
    }
    [[ChildUI.brownText colorWithAlphaComponent:0.6] setStroke];
    for (NSValue *value in self.guide.rules) {
        CGRect line = value.CGRectValue;
        UIBezierPath *path = [UIBezierPath bezierPath];
        [path moveToPoint:line.origin];
        [path addLineToPoint:CGPointMake(CGRectGetMaxX(line), CGRectGetMaxY(line))];
        path.lineWidth = 2;
        [path stroke];
    }
    for (NSUInteger index = 0; index < self.guide.texts.count; index++) {
        NSString *text = self.guide.texts[index];
        CGRect region = self.guide.textRects[index].CGRectValue;
        CGFloat size = MIN(44, region.size.height * 0.72);
        UIFont *font = [ChildUI roundedMonoFontOfSize:size weight:UIFontWeightSemibold];
        while ([text sizeWithAttributes:@{NSFontAttributeName:font}].width > region.size.width * 0.90 && size > 10) {
            size -= 1;
            font = [ChildUI roundedMonoFontOfSize:size weight:UIFontWeightSemibold];
        }
        UIColor *color = [ChildUI.brownText colorWithAlphaComponent:[text isEqualToString:@"?"] ? 0.24 : 0.85];
        NSDictionary *attributes = @{NSFontAttributeName:font, NSForegroundColorAttributeName:color};
        CGSize measured = [text sizeWithAttributes:attributes];
        [text drawAtPoint:CGPointMake(CGRectGetMidX(region) - measured.width * 0.5,
                                     CGRectGetMidY(region) - measured.height * 0.5) withAttributes:attributes];
    }
}

- (void)clearCanvas {
    [self cancelGuideAdvance];
    [self commitActiveStroke];
    if (self.strokes.count == 0) return;
    CLCanvasUndoAction *action = [[CLCanvasUndoAction alloc] init];
    action.restoresClear = YES;
    action.strokes = [self.strokes copy];
    [self.undoHistory addObject:action];
    [self.strokes removeAllObjects];
    [self setNeedsDisplay];
    [self updateAccessibilityState];
}

- (void)undoLastStroke {
    [self cancelGuideAdvance];
    [self commitActiveStroke];
    CLCanvasUndoAction *action = self.undoHistory.lastObject;
    if (!action) return;
    if (action.restoresClear) {
        [self.strokes setArray:action.strokes];
    } else {
        [self.strokes removeObjectIdenticalTo:action.strokes.firstObject];
    }
    [self.undoHistory removeLastObject];
    [self setNeedsDisplay];
    [self updateAccessibilityState];
}

- (void)resetCanvas {
    self.activeTouch = nil;
    self.activeStroke = nil;
    [self cancelGuideAdvance];
    [self.triggeredGuideTargets removeAllObjects];
    [self.strokes removeAllObjects];
    [self.undoHistory removeAllObjects];
    [self setNeedsDisplay];
    [self updateAccessibilityState];
}

#pragma mark - Accessibility

- (void)updateAccessibilityState {
    if (self.strokeCount > 0) {
        self.accessibilityValue = [NSString stringWithFormat:@"已畫 %lu 筆", (unsigned long)self.strokeCount];
    } else {
        self.accessibilityValue = self.canUndo ? @"空白，可以復原剛才清除的草稿" : @"空白";
    }
    NSMutableArray<UIAccessibilityCustomAction *> *actions = [NSMutableArray array];
    if (self.canUndo) {
        [actions addObject:[[UIAccessibilityCustomAction alloc] initWithName:@"復原上一個動作"
                                                                    target:self selector:@selector(accessibilityUndo)]];
    }
    if (self.strokeCount > 0) {
        [actions addObject:[[UIAccessibilityCustomAction alloc] initWithName:@"清除草稿"
                                                                    target:self selector:@selector(accessibilityClear)]];
    }
    self.accessibilityCustomActions = actions;
}

- (BOOL)accessibilityUndo {
    if (!self.canUndo) return NO;
    [self undoLastStroke];
    return YES;
}

- (BOOL)accessibilityClear {
    if (self.strokeCount == 0) return NO;
    [self clearCanvas];
    return YES;
}

@end
