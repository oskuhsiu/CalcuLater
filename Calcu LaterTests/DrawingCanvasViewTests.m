#include <stdlib.h>
#import <XCTest/XCTest.h>
#import <UIKit/UIKit.h>
#import "DrawingCanvasView.h"
#import "HandwritingGuide.h"
#import "PracticeViewController.h"
#import "SettingsManager.h"

/// Minimal event samples exercise the canvas's public touch entry points without
/// relying on UIKit's private UITouch initializer or synthesizing system events.
@interface CanvasTouchSample : NSObject
@property (nonatomic, assign) CGPoint point;
@property (nonatomic, assign) NSTimeInterval timestamp;
- (CGPoint)preciseLocationInView:(UIView *)view;
@end
@implementation CanvasTouchSample
- (CGPoint)preciseLocationInView:(UIView *)view { return self.point; }
@end

@interface CanvasTouchEvent : NSObject
@property (nonatomic, copy) NSArray<UITouch *> *samples;
- (NSArray<UITouch *> *)coalescedTouchesForTouch:(UITouch *)touch;
@end
@implementation CanvasTouchEvent
- (NSArray<UITouch *> *)coalescedTouchesForTouch:(UITouch *)touch { return self.samples; }
@end

@interface CanvasGuideObserver : NSObject <DrawingCanvasViewDelegate>
@property (nonatomic) NSUInteger advanceCount;
@property (nonatomic) NSUInteger finishCount;
@property (nonatomic) BOOL activeWhenAdvanced;
@property (nonatomic) BOOL activeWhenFinished;
@property (nonatomic) CGRect previousTarget;
@property (nonatomic) NSTimeInterval advanceTime;
@end
@implementation CanvasGuideObserver
- (void)drawingCanvas:(DrawingCanvasView *)canvas didAdvanceGuideFromRect:(CGRect)previousTarget {
    self.advanceCount++;
    self.activeWhenAdvanced = canvas.hasActiveStroke;
    self.previousTarget = previousTarget;
    self.advanceTime = NSProcessInfo.processInfo.systemUptime;
}
- (void)drawingCanvasDidFinishStroke:(DrawingCanvasView *)canvas {
    self.finishCount++;
    self.activeWhenFinished = canvas.hasActiveStroke;
}
@end

@interface DrawingCanvasViewTests : XCTestCase
@end

@implementation DrawingCanvasViewTests

- (DrawingCanvasView *)canvas {
    return [[DrawingCanvasView alloc] initWithFrame:CGRectMake(0, 0, 200, 200)];
}

- (CanvasTouchSample *)touchAt:(CGPoint)point time:(NSTimeInterval)time {
    CanvasTouchSample *touch = [[CanvasTouchSample alloc] init];
    touch.point = point;
    touch.timestamp = time;
    return touch;
}

- (NSSet<UITouch *> *)touchSet:(CanvasTouchSample *)touch {
    return [NSSet setWithObject:(UITouch *)(id)touch];
}

- (void)drawTap:(CGPoint)point onCanvas:(DrawingCanvasView *)canvas {
    CanvasTouchSample *touch = [self touchAt:point time:1];
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
}

- (void)waitForInterval:(NSTimeInterval)interval {
    XCTestExpectation *elapsed = [self expectationWithDescription:@"Run loop interval elapsed"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(interval * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [elapsed fulfill];
    });
    [self waitForExpectations:@[elapsed] timeout:interval + 2];
}

- (void)testTapCreatesVisibleInkAndOneUndoableStroke {
    DrawingCanvasView *canvas = [self canvas];
    [self drawTap:CGPointMake(40, 40) onCanvas:canvas];
    XCTAssertEqual(canvas.strokeCount, 1u);
    XCTAssertTrue(canvas.canUndo);
    XCTAssertEqualObjects(canvas.accessibilityValue, @"已畫 1 筆");

    // Check rendered pixels, not just the presence of a move-only Bezier path.
    const size_t width = 200, height = 200, bytesPerRow = width * 4;
    unsigned char *pixels = calloc(height, bytesPerRow);
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(pixels, width, height, 8, bytesPerRow, space,
                                                 kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    XCTAssertNotEqual(context, NULL);
    if (context) {
        [canvas.layer renderInContext:context];
        NSUInteger inkPixelCount = 0;
        for (size_t i = 0; i < width * height; i++) if (pixels[i * 4 + 3] > 0) inkPixelCount++;
        XCTAssertGreaterThan(inkPixelCount, 0u);
        CGContextRelease(context);
    }
    CGColorSpaceRelease(space);
    free(pixels);
    [canvas undoLastStroke];
    XCTAssertEqual(canvas.strokeCount, 0u);
    XCTAssertFalse(canvas.canUndo);
}

- (void)testEndedTouchIncludesItsFinalPointWithoutAMoveEvent {
    DrawingCanvasView *canvas = [self canvas];
    CanvasTouchSample *touch = [self touchAt:CGPointMake(10, 20) time:1];
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    touch.point = CGPointMake(80, 90);
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
    CAShapeLayer *ink = (CAShapeLayer *)canvas.layer.sublayers.firstObject;
    XCTAssertTrue(CGPointEqualToPoint(CGPathGetCurrentPoint(ink.path), CGPointMake(80, 90)));
    XCTAssertNotEqual(ink.strokeColor, NULL);
    XCTAssertEqual(canvas.strokeCount, 1u);
}

- (void)testSecondFingerCannotAppendOrEndThePrimaryStroke {
    DrawingCanvasView *canvas = [self canvas];
    XCTAssertFalse(canvas.multipleTouchEnabled);
    CanvasTouchSample *first = [self touchAt:CGPointMake(10, 10) time:1];
    CanvasTouchSample *second = [self touchAt:CGPointMake(150, 150) time:2];
    [canvas touchesBegan:[self touchSet:first] withEvent:nil];
    [canvas touchesBegan:[self touchSet:second] withEvent:nil];
    second.point = CGPointMake(190, 190);
    [canvas touchesMoved:[self touchSet:second] withEvent:nil];
    [canvas touchesEnded:[self touchSet:second] withEvent:nil];
    first.point = CGPointMake(30, 40);
    [canvas touchesEnded:[self touchSet:first] withEvent:nil];
    CAShapeLayer *ink = (CAShapeLayer *)canvas.layer.sublayers.firstObject;
    XCTAssertEqual(canvas.strokeCount, 1u);
    XCTAssertTrue(CGPointEqualToPoint(CGPathGetCurrentPoint(ink.path), CGPointMake(30, 40)));
    XCTAssertLessThanOrEqual(CGRectGetMaxX(CGPathGetPathBoundingBox(ink.path)), 30.0);
    XCTAssertLessThanOrEqual(CGRectGetMaxY(CGPathGetPathBoundingBox(ink.path)), 40.0);
}

- (void)testSimultaneousBeginChoosesOnlyTheEarliestTouch {
    DrawingCanvasView *canvas = [self canvas];
    CanvasTouchSample *first = [self touchAt:CGPointMake(10, 10) time:1];
    CanvasTouchSample *second = [self touchAt:CGPointMake(150, 150) time:2];
    NSSet<UITouch *> *touches = [NSSet setWithObjects:(UITouch *)(id)first, (UITouch *)(id)second, nil];
    [canvas touchesBegan:touches withEvent:nil];
    first.point = CGPointMake(20, 20);
    [canvas touchesEnded:touches withEvent:nil];
    XCTAssertEqual(canvas.strokeCount, 1u);
    CAShapeLayer *ink = (CAShapeLayer *)canvas.layer.sublayers.firstObject;
    XCTAssertTrue(CGPointEqualToPoint(CGPathGetCurrentPoint(ink.path), CGPointMake(20, 20)));
}

- (void)testClearIsOneUndoableActionAndEarlierStrokeUndoStillWorks {
    DrawingCanvasView *canvas = [self canvas];
    [self drawTap:CGPointMake(10, 10) onCanvas:canvas];
    [self drawTap:CGPointMake(20, 20) onCanvas:canvas];
    [canvas clearCanvas];
    XCTAssertEqual(canvas.strokeCount, 0u);
    XCTAssertTrue(canvas.canUndo);
    [canvas clearCanvas]; // Empty clear must not hide the useful undo action.
    [canvas undoLastStroke];
    XCTAssertEqual(canvas.strokeCount, 2u);
    [canvas undoLastStroke];
    XCTAssertEqual(canvas.strokeCount, 1u);
    [canvas undoLastStroke];
    XCTAssertEqual(canvas.strokeCount, 0u);
    XCTAssertFalse(canvas.canUndo);
}

- (void)testDrawingAfterClearUndoesInOrder {
    DrawingCanvasView *canvas = [self canvas];
    [self drawTap:CGPointMake(10, 10) onCanvas:canvas];
    [canvas clearCanvas];
    [self drawTap:CGPointMake(20, 20) onCanvas:canvas];
    [canvas undoLastStroke];
    XCTAssertEqual(canvas.strokeCount, 0u);
    [canvas undoLastStroke];
    XCTAssertEqual(canvas.strokeCount, 1u);
    CAShapeLayer *ink = (CAShapeLayer *)canvas.layer.sublayers.firstObject;
    CGRect mark = CGPathGetPathBoundingBox(ink.path);
    XCTAssertTrue(CGPointEqualToPoint(CGPointMake(CGRectGetMidX(mark), CGRectGetMidY(mark)), CGPointMake(10, 10)));
}

- (void)testClearDuringDrawingDoesNotResurrectLateEndEvents {
    DrawingCanvasView *canvas = [self canvas];
    CanvasTouchSample *touch = [self touchAt:CGPointMake(10, 10) time:1];
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    touch.point = CGPointMake(40, 40);
    [canvas touchesMoved:[self touchSet:touch] withEvent:nil];
    [canvas clearCanvas];
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
    XCTAssertEqual(canvas.strokeCount, 0u);
    [canvas undoLastStroke];
    XCTAssertEqual(canvas.strokeCount, 1u);
}

- (void)testNextQuestionStartsOnAnIndependentCanvasWithEmptyUndoHistory {
    SettingsManager *settings = SettingsManager.sharedInstance;
    AnswerMode previousMode = settings.answerMode;
    settings.answerMode = AnswerModeWriting;
    PracticeViewController *controller = [[PracticeViewController alloc] init];
    [controller loadViewIfNeeded];
    settings.answerMode = previousMode;
    DrawingCanvasView *previous = [controller valueForKey:@"canvas"];
    [self drawTap:CGPointMake(10, 10) onCanvas:previous];
    [previous clearCanvas];
    XCTAssertTrue(previous.canUndo);
    UIButton *compare = [controller valueForKey:@"nextButton"];
    [compare sendActionsForControlEvents:UIControlEventTouchUpInside];
    [compare sendActionsForControlEvents:UIControlEventTouchUpInside];
    DrawingCanvasView *current = [controller valueForKey:@"canvas"];
    XCTAssertNotEqual(previous, current);
    XCTAssertEqual(current.strokeCount, 0u);
    XCTAssertFalse(current.canUndo);
    XCTAssertEqualObjects(current.accessibilityValue, @"空白");
}

- (void)testCancellationKeepsExistingInkWithoutAddingAnUnobservedTail {
    DrawingCanvasView *canvas = [self canvas];
    CanvasTouchSample *touch = [self touchAt:CGPointMake(10, 10) time:1];
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    touch.point = CGPointMake(50, 50);
    [canvas touchesMoved:[self touchSet:touch] withEvent:nil];
    touch.point = CGPointMake(100, 100);
    [canvas touchesCancelled:[self touchSet:touch] withEvent:nil];
    CAShapeLayer *ink = (CAShapeLayer *)canvas.layer.sublayers.firstObject;
    XCTAssertEqual(canvas.strokeCount, 1u);
    XCTAssertTrue(CGPointEqualToPoint(CGPathGetCurrentPoint(ink.path), CGPointMake(50, 50)));
    [canvas undoLastStroke];
    XCTAssertEqual(canvas.strokeCount, 0u);
}

- (void)testScratchpadExplainsItsPurposeAndOffersOnlyAvailableActions {
    DrawingCanvasView *canvas = [self canvas];
    XCTAssertEqualObjects(canvas.accessibilityLabel, @"計算草稿板");
    XCTAssertTrue([canvas.accessibilityHint containsString:@"不會辨識或檢查答案"]);
    XCTAssertEqual(canvas.accessibilityCustomActions.count, 0u);
    [self drawTap:CGPointMake(10, 10) onCanvas:canvas];
    XCTAssertEqual(canvas.accessibilityCustomActions.count, 2u);
    [canvas clearCanvas];
    XCTAssertEqual(canvas.accessibilityCustomActions.count, 1u);
    XCTAssertEqualObjects(canvas.accessibilityCustomActions.firstObject.name, @"復原上一個動作");
}

- (void)testResizedCanvasRestoresClearedInkAtTheSameAbsolutePaperCoordinates {
    DrawingCanvasView *canvas = [self canvas];
    [self drawTap:CGPointMake(40, 60) onCanvas:canvas];
    [canvas clearCanvas];
    canvas.bounds = CGRectMake(0, 0, 400, 100);
    [canvas undoLastStroke];
    [self drawTap:CGPointMake(200, 50) onCanvas:canvas];
    XCTAssertEqual(canvas.strokeCount, 2u);
    CAShapeLayer *ink = (CAShapeLayer *)canvas.layer.sublayers.lastObject;
    CGRect mark = CGPathGetPathBoundingBox(ink.path);
    XCTAssertTrue(CGPointEqualToPoint(CGPointMake(CGRectGetMidX(mark), CGRectGetMidY(mark)), CGPointMake(200, 50)));

    const size_t width = 400, height = 100, bytesPerRow = width * 4;
    unsigned char *pixels = calloc(height, bytesPerRow);
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(pixels, width, height, 8, bytesPerRow, space,
        (CGBitmapInfo)kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    XCTAssertNotEqual(context, NULL);
    if (context) {
        CGContextTranslateCTM(context, 0, height);
        CGContextScaleCTM(context, 1, -1);
        [canvas.layer renderInContext:context];
        XCTAssertGreaterThan(pixels[60 * bytesPerRow + 40 * 4 + 3], 0);
        XCTAssertGreaterThan(pixels[50 * bytesPerRow + 200 * 4 + 3], 0);
        CGContextRelease(context);
    }
    CGColorSpaceRelease(space);
    free(pixels);
    [canvas undoLastStroke];
    XCTAssertEqual(canvas.strokeCount, 1u);
}

- (void)testResizingDuringAnActiveStrokeKeepsTheSameLogicalPaper {
    DrawingCanvasView *canvas = [self canvas];
    CanvasTouchSample *touch = [self touchAt:CGPointMake(40, 40) time:1];
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    canvas.bounds = CGRectMake(0, 0, 400, 100);
    touch.point = CGPointMake(200, 40);
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
    CAShapeLayer *ink = (CAShapeLayer *)canvas.layer.sublayers.firstObject;
    XCTAssertTrue(CGPointEqualToPoint(CGPathGetCurrentPoint(ink.path), CGPointMake(200, 40)));
    XCTAssertEqual(canvas.strokeCount, 1u);
}

- (void)testGuideFilteringKeepsInkGeometryAndCanonicalProgress {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:345 number2:87 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    [self drawTap:CGPointMake(20, 20) onCanvas:canvas];
    while (![canvas.guideStepID isEqualToString:@"addition.column.0.carry"]) XCTAssertTrue([canvas advanceGuide]);
    CGSize paper = canvas.paperSize;
    canvas.guideOptions = HandwritingGuideOptionAll & ~HandwritingGuideOptionCarry;
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.1.result");
    XCTAssertEqual(canvas.strokeCount, 1u);
    XCTAssertTrue(CGSizeEqualToSize(canvas.paperSize, paper));
    NSString *identifier = canvas.guideStepID;
    CGRect target = canvas.guideFocusRect;
    canvas.guideOptions = 0;
    XCTAssertEqual(canvas.guideStepCount, 0u);
    XCTAssertEqualObjects(canvas.guidePrompt, @"");
    XCTAssertFalse([canvas advanceGuide]);
    XCTAssertFalse([canvas previousGuide]);
    XCTAssertEqual(canvas.strokeCount, 1u);
    canvas.guideOptions = HandwritingGuideOptionAll;
    XCTAssertEqualObjects(canvas.guideStepID, identifier);
    XCTAssertTrue(CGRectEqualToRect(canvas.guideFocusRect, target));
    [canvas undoLastStroke];
    XCTAssertEqual(canvas.strokeCount, 0u);
}

- (void)testPartialProfileKeepsTheWorksheetWhenThisQuestionNeedsNoMatchingStep {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:canvas.bounds.size]];
    canvas.guideOptions = HandwritingGuideOptionBorrow;
    XCTAssertEqual(canvas.guideStepCount, 0u);
    NSUInteger (^paintedPixels)(void) = ^NSUInteger {
        const size_t width = 200, height = 200, bytesPerRow = width * 4;
        unsigned char *pixels = calloc(height, bytesPerRow);
        CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
        CGContextRef context = CGBitmapContextCreate(pixels, width, height, 8, bytesPerRow, space,
            (CGBitmapInfo)kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
        XCTAssertNotEqual(context, NULL);
        NSUInteger count = 0;
        if (context) {
            UIGraphicsPushContext(context);
            [canvas drawRect:canvas.bounds];
            UIGraphicsPopContext();
            for (size_t index = 0; index < width * height; index++) if (pixels[index * 4 + 3]) count++;
            CGContextRelease(context);
        }
        CGColorSpaceRelease(space);
        free(pixels);
        return count;
    };
    XCTAssertGreaterThan(paintedPixels(), 0u);
    canvas.guideOptions = 0;
    XCTAssertEqual(paintedPixels(), 0u);
}


- (void)testTargetContactAdvancesAfterOneSecondWhileTheStrokeRemainsActive {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    DrawingCanvasView *reference = [self canvas];
    [reference applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    XCTAssertTrue([reference advanceGuide]);
    CGRect nextTarget = reference.guideFocusRect;
    CanvasGuideObserver *observer = [[CanvasGuideObserver alloc] init];
    canvas.delegate = observer;
    CGRect initialTarget = canvas.guideFocusRect;
    CanvasTouchSample *touch = [self touchAt:CGPointMake(CGRectGetMidX(initialTarget), CGRectGetMidY(initialTarget)) time:1];
    NSTimeInterval contactTime = NSProcessInfo.processInfo.systemUptime;
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    XCTAssertTrue(canvas.hasActiveStroke);
    XCTAssertEqualObjects(canvas.guideStepID, @"operator");
    XCTAssertEqual(observer.advanceCount, 0u);
    XCTAssertFalse(canvas.guideTargetTriggered);
    [self waitForInterval:0.7];
    XCTAssertEqualObjects(canvas.guideStepID, @"operator");
    XCTAssertEqual(observer.advanceCount, 0u);
    [self waitForInterval:0.4];
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    XCTAssertEqual(observer.advanceCount, 1u);
    XCTAssertGreaterThanOrEqual(observer.advanceTime - contactTime, 0.99);
    XCTAssertTrue(observer.activeWhenAdvanced);
    XCTAssertTrue(canvas.hasActiveStroke);
    XCTAssertTrue(CGRectEqualToRect(observer.previousTarget, initialTarget));
    touch.point = CGPointMake(CGRectGetMidX(nextTarget), CGRectGetMidY(nextTarget));
    [canvas touchesMoved:[self touchSet:touch] withEvent:nil];
    [self waitForInterval:1.1];
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    XCTAssertEqual(observer.advanceCount, 1u);
    touch.point = CGPointMake(-30, -40);
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    XCTAssertEqual(observer.advanceCount, 1u);
    XCTAssertEqual(observer.finishCount, 1u);
    XCTAssertFalse(observer.activeWhenFinished);
    XCTAssertFalse(canvas.hasActiveStroke);
    XCTAssertEqual(canvas.strokeCount, 1u);
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
    XCTAssertEqual(observer.advanceCount, 1u);
    XCTAssertEqual(observer.finishCount, 1u);
}

- (void)testWritingViewportKeepsGesturesDisabledAndUpdatesThePromptDuringAStroke {
    SettingsManager *settings = SettingsManager.sharedInstance;
    AnswerMode previousMode = settings.answerMode;
    settings.answerMode = AnswerModeWriting;
    PracticeViewController *controller = [[PracticeViewController alloc] init];
    [controller loadViewIfNeeded];
    settings.answerMode = previousMode;

    DrawingCanvasView *canvas = [controller valueForKey:@"canvas"];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:99999 number2:1 operator:@"÷" minimumSize:CGSizeZero]];
    canvas.guideOptions = HandwritingGuideOptionAll;
    controller.view.frame = CGRectMake(0, 0, 390, 600);
    [controller.view layoutIfNeeded];
    UIScrollView *viewport = (UIScrollView *)canvas.superview;
    XCTAssertGreaterThan(viewport.contentSize.height, viewport.bounds.size.height);
    XCTAssertFalse(viewport.panGestureRecognizer.enabled);
    XCTAssertFalse(viewport.pinchGestureRecognizer.enabled);

    CGPoint offset = viewport.contentOffset;
    CGRect target = canvas.guideFocusRect;
    CanvasTouchSample *touch = [self touchAt:CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target)) time:1];
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    [self waitForInterval:1.1];
    UILabel *prompt = [controller valueForKey:@"guideLabel"];
    XCTAssertEqual(canvas.guideStepIndex, 1u);
    XCTAssertEqualObjects(prompt.text, canvas.guidePrompt);
    XCTAssertTrue(CGPointEqualToPoint(viewport.contentOffset, offset));
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
}

- (void)testMovingIntoTheTargetAdvancesOneSecondAfterFirstEntryEvenAfterRelease {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    CanvasGuideObserver *observer = [[CanvasGuideObserver alloc] init];
    canvas.delegate = observer;
    CanvasTouchSample *touch = [self touchAt:CGPointMake(4, 4) time:1];
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    [self waitForInterval:0.7];
    XCTAssertEqual(observer.advanceCount, 0u);
    touch.point = CGPointMake(CGRectGetMidX(canvas.guideFocusRect), CGRectGetMidY(canvas.guideFocusRect));
    NSTimeInterval contactTime = NSProcessInfo.processInfo.systemUptime;
    [canvas touchesMoved:[self touchSet:touch] withEvent:nil];
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
    XCTAssertEqualObjects(canvas.guideStepID, @"operator");
    XCTAssertFalse(canvas.guideTargetTriggered);
    XCTAssertEqual(observer.advanceCount, 0u);
    XCTAssertEqual(observer.finishCount, 1u);
    XCTAssertEqual(canvas.strokeCount, 1u);
    [self waitForInterval:0.7];
    XCTAssertEqual(observer.advanceCount, 0u);
    [self waitForInterval:0.4];
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    XCTAssertEqual(observer.advanceCount, 1u);
    XCTAssertFalse(observer.activeWhenAdvanced);
    XCTAssertGreaterThanOrEqual(observer.advanceTime - contactTime, 0.99);
}

- (void)testCrossingBetweenOutsideSamplesIsDetectedDuringMovementAndAtStrokeEnd {
    for (NSUInteger variant = 0; variant < 2; variant++) {
        DrawingCanvasView *canvas = [self canvas];
        [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
        CGRect target = canvas.guideFocusRect;
        CanvasTouchSample *touch = [self touchAt:CGPointMake(CGRectGetMinX(target) - 10, CGRectGetMidY(target)) time:1];
        [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
        touch.point = CGPointMake(CGRectGetMaxX(target) + 10, CGRectGetMidY(target));
        if (variant == 0) [canvas touchesMoved:[self touchSet:touch] withEvent:nil];
        [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
        XCTAssertEqualObjects(canvas.guideStepID, @"operator");
        [self waitForInterval:1.1];
        XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
        XCTAssertEqual(canvas.strokeCount, 1u);
    }
}

- (void)testDiagonalPassingNearTheCornerDoesNotTriggerFromItsBoundingBox {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    CGRect target = canvas.guideFocusRect;
    CanvasTouchSample *touch = [self touchAt:CGPointMake(CGRectGetMinX(target) - 10, CGRectGetMinY(target) + 10) time:1];
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    touch.point = CGPointMake(CGRectGetMinX(target) + 10, CGRectGetMinY(target) - 20);
    [canvas touchesMoved:[self touchSet:touch] withEvent:nil];
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
    [self waitForInterval:1.1];
    XCTAssertEqualObjects(canvas.guideStepID, @"operator");
    XCTAssertFalse(canvas.guideTargetTriggered);
}

- (void)testCoalescedSamplesCanEnterTheTargetWhenTheFinalPositionRemainsOutside {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    CGRect target = canvas.guideFocusRect;
    CanvasTouchSample *touch = [self touchAt:CGPointMake(CGRectGetMinX(target) - 10, CGRectGetMinY(target) - 10) time:1];
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    CanvasTouchSample *inside = [self touchAt:CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target)) time:2];
    CanvasTouchEvent *event = [[CanvasTouchEvent alloc] init];
    event.samples = @[(UITouch *)(id)inside];
    touch.point = CGPointMake(CGRectGetMaxX(target) + 10, CGRectGetMinY(target) - 10);
    [canvas touchesMoved:[self touchSet:touch] withEvent:(UIEvent *)(id)event];
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
    [self waitForInterval:1.1];
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    XCTAssertEqual(canvas.strokeCount, 1u);
}

- (void)testReenteringTheTargetDoesNotRestartTheOriginalDelay {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    CanvasGuideObserver *observer = [[CanvasGuideObserver alloc] init];
    canvas.delegate = observer;
    CGRect target = canvas.guideFocusRect;
    CGPoint center = CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target));
    CanvasTouchSample *touch = [self touchAt:center time:1];
    NSTimeInterval contactTime = NSProcessInfo.processInfo.systemUptime;
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    touch.point = CGPointMake(CGRectGetMaxX(target) + 10, CGRectGetMidY(target));
    [canvas touchesMoved:[self touchSet:touch] withEvent:nil];
    [self waitForInterval:0.6];
    touch.point = center;
    [canvas touchesMoved:[self touchSet:touch] withEvent:nil];
    [self waitForInterval:0.5];
    XCTAssertEqual(observer.advanceCount, 1u);
    XCTAssertGreaterThanOrEqual(observer.advanceTime - contactTime, 0.99);
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
}

- (void)testAdditionalStrokesInTheTargetKeepTheOriginalDeadline {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    CanvasGuideObserver *observer = [[CanvasGuideObserver alloc] init];
    canvas.delegate = observer;
    CGRect target = canvas.guideFocusRect;
    CGPoint center = CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target));
    [self drawTap:center onCanvas:canvas];
    [self waitForInterval:0.6];
    [self drawTap:center onCanvas:canvas];
    [self waitForInterval:0.5];
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    XCTAssertEqual(observer.advanceCount, 1u);
    XCTAssertEqual(canvas.strokeCount, 2u);
    [self waitForInterval:0.6];
    XCTAssertEqual(observer.advanceCount, 1u);
}

- (void)testTapAndBoundaryHitsUseTheInitialTargetWithoutReadingInk {
    for (NSUInteger sample = 0; sample < 4; sample++) {
        DrawingCanvasView *canvas = [self canvas];
        [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
        CGRect target = canvas.guideFocusRect;
        CGPoint point = sample == 0 ? CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target))
            : sample == 1 ? target.origin
            : sample == 2 ? CGPointMake(CGRectGetMaxX(target), CGRectGetMidY(target))
            : CGPointMake(CGRectGetMaxX(target) + 0.25, CGRectGetMidY(target));
        BOOL expected = CGRectContainsPoint(target, point);
        [self drawTap:point onCanvas:canvas];
        [self waitForInterval:1.1];
        XCTAssertEqualObjects(canvas.guideStepID, expected ? @"addition.column.0.result" : @"operator");
        XCTAssertEqual(canvas.strokeCount, 1u);
        XCTAssertFalse(canvas.hasActiveStroke);
    }
}

- (void)testSecondaryTouchCannotArmOrFinishThePrimaryGuideTarget {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    CanvasGuideObserver *observer = [[CanvasGuideObserver alloc] init];
    canvas.delegate = observer;
    CanvasTouchSample *primary = [self touchAt:CGPointMake(4, 4) time:1];
    [canvas touchesBegan:[self touchSet:primary] withEvent:nil];
    CGRect target = canvas.guideFocusRect;
    CanvasTouchSample *secondary = [self touchAt:CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target)) time:2];
    [canvas touchesBegan:[self touchSet:secondary] withEvent:nil];
    [canvas touchesEnded:[self touchSet:secondary] withEvent:nil];
    XCTAssertTrue(canvas.hasActiveStroke);
    XCTAssertEqualObjects(canvas.guideStepID, @"operator");
    XCTAssertEqual(observer.advanceCount, 0u);
    [canvas touchesEnded:[self touchSet:primary] withEvent:nil];
    [self waitForInterval:1.1];
    XCTAssertEqual(observer.finishCount, 1u);
    XCTAssertEqual(canvas.strokeCount, 1u);
    XCTAssertEqualObjects(canvas.guideStepID, @"operator");
}

- (void)testConsumedFrameDoesNotTriggerAgainAfterPreviousUndoClearOrProfileChanges {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    CanvasGuideObserver *observer = [[CanvasGuideObserver alloc] init];
    canvas.delegate = observer;
    CGRect target = canvas.guideFocusRect;
    CGPoint point = CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target));
    [self drawTap:point onCanvas:canvas];
    [self waitForInterval:1.1];
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    XCTAssertTrue([canvas previousGuide]);
    XCTAssertTrue(canvas.guideTargetTriggered);
    XCTAssertTrue(canvas.guideAdvancesOnTouch);
    [self drawTap:point onCanvas:canvas];
    [self waitForInterval:1.1];
    XCTAssertEqualObjects(canvas.guideStepID, @"operator");
    XCTAssertEqual(observer.advanceCount, 1u);
    [canvas undoLastStroke];
    XCTAssertTrue(canvas.guideTargetTriggered);
    [canvas clearCanvas];
    XCTAssertTrue(canvas.guideTargetTriggered);
    [canvas undoLastStroke];
    XCTAssertTrue(canvas.guideTargetTriggered);
    canvas.guideOptions = 0;
    canvas.guideOptions = HandwritingGuideOptionAll;
    XCTAssertTrue(canvas.guideTargetTriggered);
    [self drawTap:point onCanvas:canvas];
    [self waitForInterval:1.1];
    XCTAssertEqualObjects(canvas.guideStepID, @"operator");
    XCTAssertEqual(observer.advanceCount, 1u);
    XCTAssertTrue([canvas advanceGuide]);
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    XCTAssertFalse(canvas.guideTargetTriggered);
}

- (void)testLastWritingContactCompletesAfterTheDelayAndRevisitedFrameNeedsManualNavigation {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    canvas.guideOptions = HandwritingGuideOptionOperator;
    CanvasGuideObserver *observer = [[CanvasGuideObserver alloc] init];
    canvas.delegate = observer;
    CGRect last = canvas.guideFocusRect;
    CanvasTouchSample *touch = [self touchAt:CGPointMake(CGRectGetMidX(last), CGRectGetMidY(last)) time:1];
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    XCTAssertFalse(canvas.guideCompleted);
    XCTAssertEqual(observer.advanceCount, 0u);
    touch.point = CGPointMake(0, 0);
    [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
    XCTAssertFalse(canvas.guideCompleted);
    [self waitForInterval:1.1];
    XCTAssertTrue(canvas.guideCompleted);
    XCTAssertTrue(CGRectEqualToRect(canvas.guideFocusRect, CGRectZero));
    XCTAssertFalse(canvas.guideAdvancesOnTouch);
    XCTAssertTrue([canvas.guidePrompt containsString:@"引導完成"]);
    XCTAssertEqual(observer.advanceCount, 1u);
    XCTAssertFalse(observer.activeWhenAdvanced);
    XCTAssertFalse([canvas advanceGuide]);
    XCTAssertTrue([canvas previousGuide]);
    XCTAssertFalse(canvas.guideCompleted);
    XCTAssertEqualObjects(canvas.guideStepID, @"operator");
    XCTAssertTrue(canvas.guideTargetTriggered);
    [self drawTap:CGPointMake(CGRectGetMidX(last), CGRectGetMidY(last)) onCanvas:canvas];
    [self waitForInterval:1.1];
    XCTAssertFalse(canvas.guideCompleted);
    XCTAssertEqual(observer.advanceCount, 1u);
    XCTAssertTrue([canvas advanceGuide]);
    XCTAssertTrue(canvas.guideCompleted);
}

- (void)testReviewIsReadOnlyAndManualCompletionDoesNotConsumeAFrame {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    canvas.guideOptions = HandwritingGuideOptionReview;
    CanvasGuideObserver *observer = [[CanvasGuideObserver alloc] init];
    canvas.delegate = observer;
    CGRect review = canvas.guideFocusRect;
    [self drawTap:CGPointMake(CGRectGetMidX(review), CGRectGetMidY(review)) onCanvas:canvas];
    [self waitForInterval:1.1];
    XCTAssertEqualObjects(canvas.guideStepID, @"review");
    XCTAssertFalse(canvas.guideCompleted);
    XCTAssertFalse(canvas.guideAdvancesOnTouch);
    XCTAssertFalse([canvas advanceGuide]);
    XCTAssertEqual(observer.advanceCount, 0u);
    canvas.guideOptions = HandwritingGuideOptionCalculation;
    XCTAssertFalse(canvas.guideTargetTriggered);
    XCTAssertTrue([canvas advanceGuide]);
    XCTAssertTrue(canvas.guideCompleted);
    XCTAssertEqual(observer.advanceCount, 0u);
    XCTAssertTrue([canvas previousGuide]);
    XCTAssertFalse(canvas.guideTargetTriggered);
}

- (void)testAllOffAndCompletedProfilesKeepTheirCanonicalState {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    CGRect target = canvas.guideFocusRect;
    canvas.guideOptions = 0;
    [self drawTap:CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target)) onCanvas:canvas];
    [self waitForInterval:1.1];
    XCTAssertFalse(canvas.guideCompleted);
    canvas.guideOptions = HandwritingGuideOptionOperator;
    XCTAssertEqualObjects(canvas.guideStepID, @"operator");
    XCTAssertFalse(canvas.guideTargetTriggered);
    NSArray<NSString *> *operatorPrompts = canvas.guidePromptsForLayout;
    XCTAssertEqual(operatorPrompts.count, 2u);
    XCTAssertTrue([canvas advanceGuide]);
    XCTAssertEqualObjects(canvas.guidePromptsForLayout, operatorPrompts);
    XCTAssertTrue(canvas.guideCompleted);
    canvas.guideOptions = 0;
    XCTAssertTrue(canvas.guideCompleted);
    XCTAssertEqualObjects(canvas.guidePrompt, @"");
    XCTAssertEqual(canvas.guidePromptsForLayout.count, 0u);
    canvas.guideOptions = HandwritingGuideOptionOperator;
    XCTAssertTrue(canvas.guideCompleted);
    canvas.guideOptions = HandwritingGuideOptionAll;
    XCTAssertFalse(canvas.guideCompleted);
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    XCTAssertEqual(canvas.guidePromptsForLayout.count, canvas.guideStepCount + 1);
    XCTAssertTrue([canvas.guidePromptsForLayout[canvas.guidePromptsForLayout.count - 2] containsString:@"檢查"]);
    XCTAssertEqualObjects(canvas.guidePromptsForLayout.lastObject, @"引導完成，算好再對照。");
}

- (void)testSystemCancellationPreservesInkWithoutConsumingTheTarget {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    CanvasGuideObserver *observer = [[CanvasGuideObserver alloc] init];
    canvas.delegate = observer;
    CGRect target = canvas.guideFocusRect;
    CanvasTouchSample *touch = [self touchAt:CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target)) time:1];
    [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
    [canvas touchesCancelled:[self touchSet:touch] withEvent:nil];
    [self waitForInterval:1.1];
    XCTAssertEqualObjects(canvas.guideStepID, @"operator");
    XCTAssertFalse(canvas.guideTargetTriggered);
    XCTAssertEqual(canvas.strokeCount, 1u);
    XCTAssertEqual(observer.advanceCount, 0u);
    XCTAssertEqual(observer.finishCount, 1u);
    [self drawTap:CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target)) onCanvas:canvas];
    [self waitForInterval:1.1];
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    XCTAssertEqual(observer.advanceCount, 1u);
    [canvas undoLastStroke];
    XCTAssertTrue([canvas previousGuide]);
    XCTAssertTrue(canvas.guideTargetTriggered);
}

- (void)testStepOrProfileChangesInvalidateThePendingOriginalStep {
    for (NSUInteger variant = 0; variant < 3; variant++) {
        DrawingCanvasView *canvas = [self canvas];
        [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
        CanvasGuideObserver *observer = [[CanvasGuideObserver alloc] init];
        canvas.delegate = observer;
        CGRect target = canvas.guideFocusRect;
        CanvasTouchSample *touch = [self touchAt:CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target)) time:1];
        [canvas touchesBegan:[self touchSet:touch] withEvent:nil];
        if (variant == 0) {
            XCTAssertTrue([canvas advanceGuide]);
            XCTAssertTrue([canvas previousGuide]);
        } else if (variant == 1) {
            canvas.guideOptions = HandwritingGuideOptionCalculation;
            canvas.guideOptions = HandwritingGuideOptionAll;
            XCTAssertTrue([canvas previousGuide]);
        } else {
            canvas.guideOptions = HandwritingGuideOptionAll;
        }
        [canvas touchesEnded:[self touchSet:touch] withEvent:nil];
        [self waitForInterval:1.1];
        XCTAssertEqualObjects(canvas.guideStepID, variant == 2 ? @"addition.column.0.result" : @"operator");
        XCTAssertEqual(observer.advanceCount, variant == 2 ? 1u : 0u);
    }
}

- (void)testNewConfigurationResetsOneShotHistoryWithoutErasingInk {
    DrawingCanvasView *canvas = [self canvas];
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    CGRect target = canvas.guideFocusRect;
    CGPoint point = CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target));
    [self drawTap:point onCanvas:canvas];
    [self waitForInterval:1.1];
    XCTAssertTrue([canvas previousGuide]);
    XCTAssertTrue(canvas.guideTargetTriggered);
    [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
    XCTAssertFalse(canvas.guideTargetTriggered);
    XCTAssertEqual(canvas.strokeCount, 1u);
    [self drawTap:point onCanvas:canvas];
    [self waitForInterval:1.1];
    XCTAssertEqualObjects(canvas.guideStepID, @"addition.column.0.result");
    XCTAssertEqual(canvas.strokeCount, 2u);
}

- (void)testCanvasChangesInvalidateAnAlreadyReleasedPendingAdvance {
    for (NSUInteger variant = 0; variant < 5; variant++) {
        DrawingCanvasView *canvas = [self canvas];
        [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]];
        CanvasGuideObserver *observer = [[CanvasGuideObserver alloc] init];
        canvas.delegate = observer;
        UIWindow *window = [[UIWindow alloc] initWithFrame:canvas.bounds];
        [window addSubview:canvas];
        CGRect target = canvas.guideFocusRect;
        [self drawTap:CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target)) onCanvas:canvas];
        switch (variant) {
            case 0: [canvas clearCanvas]; break;
            case 1: [canvas undoLastStroke]; break;
            case 2: [canvas applyGuide:[HandwritingGuide guideWithNumber1:1 number2:1 operator:@"+" minimumSize:CGSizeMake(378, 420)]]; break;
            case 3: canvas.hidden = YES; break;
            case 4: [canvas removeFromSuperview]; break;
        }
        [self waitForInterval:1.1];
        XCTAssertEqualObjects(canvas.guideStepID, @"operator", @"variant %lu", (unsigned long)variant);
        XCTAssertEqual(observer.advanceCount, 0u, @"variant %lu", (unsigned long)variant);
        XCTAssertFalse(canvas.guideTargetTriggered, @"variant %lu", (unsigned long)variant);
        [canvas removeFromSuperview];
    }
}

@end
