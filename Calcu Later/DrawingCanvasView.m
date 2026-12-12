#import "DrawingCanvasView.h"
#import "HandwritingGuide.h"
#import "ChildUIKit.h"
#import "TeachingBoardDrawing.h"

static NSString *const CLGuideCompletionPrompt = @"引導完成，算好再對照。";

static BOOL ClipStrokeAxis(CGFloat start, CGFloat delta, CGFloat minimum, CGFloat maximum, CGFloat *entry, CGFloat *exit) {
    if (!delta) return start >= minimum && start <= maximum;
    CGFloat first = (minimum - start) / delta, second = (maximum - start) / delta;
    *entry = MAX(*entry, MIN(first, second));
    *exit = MIN(*exit, MAX(first, second));
    return *entry < *exit;
}

static BOOL StrokePassesRect(CGPoint start, CGPoint end, CGRect rect) {
    CGFloat entry = 0, exit = 1;
    return ClipStrokeAxis(start.x, end.x - start.x, CGRectGetMinX(rect), CGRectGetMaxX(rect), &entry, &exit)
        && ClipStrokeAxis(start.y, end.y - start.y, CGRectGetMinY(rect), CGRectGetMaxY(rect), &entry, &exit);
}

static BOOL CLStrokeSegmentHitsRect(CGPoint start, CGPoint end, CGRect rect) {
    if (CGRectContainsPoint(rect, end)) return YES;
    CGRect bounds = CGRectStandardize(CGRectMake(start.x, start.y, end.x - start.x, end.y - start.y));
    if (CGPointEqualToPoint(start, end) || !CGRectIntersectsRect(bounds, rect)) return NO;

    const CGFloat edgeTolerance = 0.01;
    if (StrokePassesRect(start, end, CGRectInset(rect, edgeTolerance, edgeTolerance))) return YES;
    if (!StrokePassesRect(start, end, CGRectInset(rect, -edgeTolerance, -edgeTolerance))) return NO;
    CGMutablePathRef segment = CGPathCreateMutable();
    CGPathMoveToPoint(segment, NULL, start.x, start.y);
    CGPathAddLineToPoint(segment, NULL, end.x, end.y);
    CGPathRef target = CGPathCreateWithRect(rect, NULL);
    CGPathRef inside = CGPathCreateCopyOfLineByIntersectingPath(segment, target, false);
    BOOL hits = !CGPathIsEmpty(inside);
    CGPathRelease(inside);
    CGPathRelease(target);
    CGPathRelease(segment);
    return hits;
}

@interface CLCanvasStroke : NSObject
@property (nonatomic, readonly) CGPoint lastPoint;
@property (nonatomic, strong, readonly) CAShapeLayer *layer;
- (instancetype)initWithPoint:(CGPoint)point;
- (void)appendPoint:(CGPoint)point;
- (void)updateLayer;
@end

@implementation CLCanvasStroke {
    UIBezierPath *_path;
    CGRect _inkBounds;
    BOOL _hasLine, _needsLayerUpdate;
}
- (instancetype)initWithPoint:(CGPoint)point {
    if (!(self = [super init])) return nil;
    _lastPoint = point;
    _inkBounds = (CGRect){point, CGSizeZero};
    _path = [UIBezierPath bezierPath];
    [_path moveToPoint:point];
    _layer = [CAShapeLayer layer];
    _layer.anchorPoint = CGPointZero;
    _layer.lineWidth = 3.0;
    _layer.lineCap = kCALineCapRound;
    _layer.lineJoin = kCALineJoinRound;
    _needsLayerUpdate = YES;
    return self;
}

- (void)appendPoint:(CGPoint)point {
    if (CGPointEqualToPoint(point, _lastPoint)) return;
    [_path addLineToPoint:point];
    _inkBounds = CGRectUnion(_inkBounds, (CGRect){point, CGSizeZero});
    _lastPoint = point;
    _hasLine = _needsLayerUpdate = YES;
}

- (void)updateLayer {
    if (!_needsLayerUpdate) return;
    _needsLayerUpdate = NO;
    CGFloat radius = _layer.lineWidth / 2;
    UIBezierPath *ink = _hasLine ? _path : [UIBezierPath bezierPathWithOvalInRect:
        CGRectMake(_lastPoint.x - radius, _lastPoint.y - radius, radius * 2, radius * 2)];
    CGRect bounds = CGRectInset(_hasLine ? _inkBounds : ink.bounds, -radius - 1, -radius - 1);
    CGColorRef color = UIColor.systemBlueColor.CGColor;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _layer.bounds = bounds;
    _layer.position = bounds.origin;
    _layer.fillColor = _hasLine ? nil : color;
    _layer.strokeColor = _hasLine ? color : nil;
    _layer.path = ink.CGPath;
    [CATransaction commit];
}
@end

@interface DrawingCanvasView ()
@property (nonatomic, strong) NSMutableArray<CAShapeLayer *> *strokes;
@property (nonatomic, strong) NSMutableArray<NSMutableArray<CAShapeLayer *> *> *clearedStrokes;
@property (nonatomic, strong, nullable) UITouch *activeTouch;
@property (nonatomic, strong, nullable) CLCanvasStroke *activeStroke;
@property (nonatomic, strong) HandwritingGuide *guide;
@property (nonatomic) NSUInteger canonicalGuideIndex;
@property (nonatomic, copy) NSIndexSet *visibleGuideIndexes;
@property (nonatomic, copy, readwrite) NSArray<NSString *> *guidePromptsForLayout;
@property (nonatomic, readwrite) BOOL guideCompleted;
@property (nonatomic) BOOL strokeCanAdvanceGuide;
@property (nonatomic, strong, nullable) NSTimer *guideAdvanceTimer;
@property (nonatomic, strong) NSMutableSet<NSValue *> *triggeredGuideTargets;
@end

@implementation DrawingCanvasView

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.backgroundColor = UIColor.clearColor;
    self.strokes = [NSMutableArray array];
    self.clearedStrokes = [NSMutableArray array];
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
    return self;
}

- (NSUInteger)strokeCount {
    return self.strokes.count + (self.activeStroke ? 1 : 0);
}

- (BOOL)canUndo {
    return self.strokeCount > 0 || self.clearedStrokes.count > 0;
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
    if (self.guideCompleted && self.guideStepCount) return CLGuideCompletionPrompt;
    return self.currentGuideStep.prompt ?: @"";
}
- (NSString *)guideStepID { return self.currentGuideStep.identifier ?: @""; }
- (CGRect)guideFocusRect { return self.currentGuideStep ? self.currentGuideStep.targetRect : CGRectZero; }
- (CGSize)paperSize { return self.guide ? self.guide.paperSize : self.bounds.size; }
- (void)updateVisibleGuideIndexes {
    NSMutableIndexSet *indexes = [NSMutableIndexSet indexSet];
    NSMutableArray<NSString *> *prompts = [NSMutableArray array];
    NSArray<HandwritingGuideStep *> *steps = self.guide.steps;
    for (NSUInteger index = 0; index < steps.count; index++) {
        HandwritingGuideStep *step = steps[index];
        if (!self.freeWriting && (step.option & self.guideOptions)) {
            [indexes addIndex:index];
            [prompts addObject:step.prompt];
        }
    }
    if (!self.freeWriting && self.guideOptions) [prompts addObject:CLGuideCompletionPrompt];
    self.guidePromptsForLayout = prompts;
    self.visibleGuideIndexes = indexes;
    NSUInteger next = [indexes indexGreaterThanOrEqualToIndex:self.canonicalGuideIndex + self.guideCompleted];
    if (next != NSNotFound) {
        self.canonicalGuideIndex = next;
        self.guideCompleted = NO;
    } else if (indexes.count && !self.guideCompleted) {
        self.canonicalGuideIndex = indexes.lastIndex;
    }
    [self setNeedsDisplay];
}
- (void)setFreeWriting:(BOOL)freeWriting {
    if (_freeWriting == freeWriting) return;
    [self cancelGuideAdvance];
    _freeWriting = freeWriting;
    [self updateVisibleGuideIndexes];
}
- (void)setGuideOptions:(HandwritingGuideOptions)guideOptions {
    NSParameterAssert((guideOptions & ~HandwritingGuideOptionAll) == 0);
    if (self.visibleGuideIndexes && _guideOptions == guideOptions) return;
    [self cancelGuideAdvance];
    _guideOptions = guideOptions;
    [self updateVisibleGuideIndexes];
}
- (BOOL)advanceGuide {
    return [self moveGuideForward:YES];
}
- (BOOL)previousGuide {
    return [self moveGuideForward:NO];
}
- (BOOL)moveGuideForward:(BOOL)forward {
    if (self.guideStepCount == 0 || (forward && self.guideCompleted)) return NO;
    NSIndexSet *visible = self.visibleGuideIndexes;
    NSUInteger target = forward ? [visible indexGreaterThanIndex:self.canonicalGuideIndex]
        : self.guideCompleted ? visible.lastIndex : [visible indexLessThanIndex:self.canonicalGuideIndex];
    if (target == NSNotFound && !(forward && self.guideAdvancesOnTouch)) return NO;
    HandwritingGuideStep *previous = self.currentGuideStep;
    self.guideCompleted = target == NSNotFound;
    if (!self.guideCompleted) self.canonicalGuideIndex = target;
    [self cancelGuideAdvance];
    HandwritingGuideStep *current = self.currentGuideStep;
    if (previous) [self setNeedsDisplayInRect:CGRectInset(previous.targetRect, -5, -5)];
    if (current) [self setNeedsDisplayInRect:CGRectInset(current.targetRect, -5, -5)];
    return YES;
}
- (void)applyGuide:(HandwritingGuide *)guide {
    self.guide = guide;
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
    UITouch *primary = nil;
    for (UITouch *touch in touches) {
        if (!primary || touch.timestamp < primary.timestamp) primary = touch;
    }
    self.activeTouch = primary;
    CGPoint point = [primary preciseLocationInView:self];
    self.activeStroke = [[CLCanvasStroke alloc] initWithPoint:point];
    self.activeStroke.layer.contentsScale = self.contentScaleFactor;
    [self.activeStroke updateLayer];
    [self.layer addSublayer:self.activeStroke.layer];
    self.strokeCanAdvanceGuide = !self.guideAdvanceTimer && self.guideAdvancesOnTouch && !self.guideTargetTriggered;
    [self appendStrokePoint:point];
    [self updateAccessibilityState];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self updateActiveStrokeWithTouches:touches event:event];
}

- (BOOL)updateActiveStrokeWithTouches:(NSSet<UITouch *> *)touches event:(UIEvent *)event {
    UITouch *touch = self.activeTouch;
    if (!touch || ![touches containsObject:touch]) return NO;
    for (UITouch *sample in [event coalescedTouchesForTouch:touch]) {
        [self appendStrokePoint:[sample preciseLocationInView:self]];
    }
    [self appendStrokePoint:[touch preciseLocationInView:self]];
    [self.activeStroke updateLayer];
    return YES;
}

- (void)appendStrokePoint:(CGPoint)point {
    CGPoint previous = self.activeStroke.lastPoint;
    [self.activeStroke appendPoint:point];
    if (!self.strokeCanAdvanceGuide || self.guideAdvanceTimer) return;
    CGRect target = self.guideFocusRect;
    if (!CLStrokeSegmentHitsRect(previous, point, target)) return;

    self.guideAdvanceTimer = [NSTimer timerWithTimeInterval:1.0 repeats:NO block:^(__unused NSTimer *timer) {
        [self advanceGuide];
        [self.triggeredGuideTargets addObject:[NSValue valueWithCGRect:target]];
        [self.delegate drawingCanvas:self didAdvanceGuideFromRect:target];
    }];
    [NSRunLoop.mainRunLoop addTimer:self.guideAdvanceTimer forMode:NSRunLoopCommonModes];
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if ([self updateActiveStrokeWithTouches:touches event:event]) [self commitActiveStroke];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!self.activeTouch || ![touches containsObject:self.activeTouch]) return;
    if (self.strokeCanAdvanceGuide) [self cancelGuideAdvance];
    [self commitActiveStroke];
}

- (void)commitActiveStroke {
    if (!self.activeStroke) return;
    [self.strokes addObject:self.activeStroke.layer];
    self.activeStroke = nil;
    self.activeTouch = nil;
    self.strokeCanAdvanceGuide = NO;
    [self updateAccessibilityState];
    [self.delegate drawingCanvasDidFinishStroke:self];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) [self finishWritingInteraction];
}

- (void)setHidden:(BOOL)hidden {
    [super setHidden:hidden];
    if (hidden) [self finishWritingInteraction];
}

- (void)finishWritingInteraction {
    [self cancelGuideAdvance];
    [self commitActiveStroke];
}

#pragma mark - Drawing and history

- (void)drawRect:(CGRect)rect {
    if (!self.guide || (!self.freeWriting && self.guideOptions == 0)) return;
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGRect paint = CGRectIntersection(CGRectInset(rect, -2, -2), self.bounds);
    if (CGRectIsEmpty(paint)) return;
    UIColor *ink = ChildUI.brownText;
    [[ink colorWithAlphaComponent:0.08] setFill];
    CGFloat startX = 18 + 26 * ceil((CGRectGetMinX(paint) - 18) / 26);
    CGFloat startY = 18 + 26 * MAX(0, floor((CGRectGetMinY(paint) - 18) / 26));
    for (CGFloat x = startX; x < CGRectGetMaxX(paint); x += 26) {
        for (CGFloat y = startY; y < CGRectGetMaxY(paint); y += 26) {
            CGContextAddEllipseInRect(context, CGRectMake(x, y, 1.5, 1.5));
        }
    }
    CGContextFillPath(context);
    if (self.currentGuideStep) {
        UIBezierPath *focus = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.guideFocusRect, -3, -3) cornerRadius:12];
        [[ChildUI.eggYolk colorWithAlphaComponent:0.13] setFill];
        [[ChildUI.pumpkinOrange colorWithAlphaComponent:0.8] setStroke];
        CGContextAddPath(context, focus.CGPath);
        CGContextSetLineWidth(context, 2.5);
        CGContextDrawPath(context, kCGPathFillStroke);
    }
    if (self.freeWriting) {
        [self.guide.operatorLabel drawWithinRect:paint];
    } else {
        [[ink colorWithAlphaComponent:0.18] setStroke];
        CGFloat dash[] = {3, 5};
        CGContextSetLineDash(context, 0, dash, 2);
        CGContextSetLineWidth(context, 1);
        for (NSValue *value in self.guide.boxes) {
            if (!CGRectIntersectsRect(paint, value.CGRectValue)) continue;
            CGContextAddPath(context, [UIBezierPath bezierPathWithRoundedRect:value.CGRectValue cornerRadius:9].CGPath);
            CGContextStrokePath(context);
        }
    }
    [[ink colorWithAlphaComponent:0.6] setStroke];
    CGContextSetLineDash(context, 0, NULL, 0);
    CGContextSetLineWidth(context, 2);
    for (NSValue *value in self.guide.rules) {
        CGRect line = value.CGRectValue;
        if (!CGRectIntersectsRect(paint, CGRectInset(line, -1, -1))) continue;
        TeachingAddLine(context, CGRectGetMinX(line), CGRectGetMinY(line), CGRectGetMaxX(line), CGRectGetMaxY(line));
        CGContextStrokePath(context);
    }
    for (HandwritingGuideLabel *label in self.guide.labels) [label drawWithinRect:paint];
}

- (void)clearCanvas {
    [self finishWritingInteraction];
    if (self.strokes.count == 0) return;
    [self.clearedStrokes addObject:self.strokes];
    for (CAShapeLayer *ink in self.strokes) [ink removeFromSuperlayer];
    self.strokes = [NSMutableArray array];
    [self updateAccessibilityState];
}

- (void)undoLastStroke {
    [self finishWritingInteraction];
    if (self.strokes.count) {
        [self.strokes.lastObject removeFromSuperlayer];
        [self.strokes removeLastObject];
    } else {
        NSMutableArray<CAShapeLayer *> *restored = self.clearedStrokes.lastObject;
        if (!restored) return;
        self.strokes = restored;
        [self.clearedStrokes removeLastObject];
        for (CAShapeLayer *ink in restored) [self.layer addSublayer:ink];
    }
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
