#import "VerticalTeachingViewController.h"
#import "ArithmeticTeachingSequence.h"
#import "VerticalArithmeticBoardView.h"
#import "WordProblem.h"
#import "SpeechManager.h"
#import <math.h>

typedef NS_ENUM(NSInteger, VTInspectionAnchor) {
    VTInspectionAnchorHeading, VTInspectionAnchorAction, VTInspectionAnchorWritten,
    VTInspectionAnchorFeedback, VTInspectionAnchorChoices, VTInspectionAnchorNotice
};

/// VoiceOver scrolling is deliberate inspection too, but need not begin a pan.
@interface VTInspectionScrollView : UIScrollView
@property (nonatomic, copy) void (^inspectionBegan)(void);
@end
@implementation VTInspectionScrollView
- (BOOL)accessibilityScroll:(UIAccessibilityScrollDirection)direction {
    if (self.inspectionBegan) self.inspectionBegan();
    return [super accessibilityScroll:direction];
}
@end

@interface VerticalTeachingViewController () <UIScrollViewDelegate>
@property (nonatomic, strong) ArithmeticTeachingSequence *sequence;
@property (nonatomic, strong) WordProblem *wordProblem;
@property (nonatomic, strong) VerticalArithmeticBoardView *board;
@property (nonatomic, strong) ChildButton *focusButton;
@property (nonatomic, strong) UILabel *playbackNotice;
@property (nonatomic) VTInspectionAnchor inspectionAnchor;
@property (nonatomic) BOOL hasManualInspection;
@property (nonatomic) BOOL framingContent;
@property (nonatomic) BOOL needsSemanticReframe;
@property (nonatomic) CGSize lastViewportSize;
@property (nonatomic) BOOL hasMeasuredContentGeometry;
@property (nonatomic) CGRect lastBoardFrameInScroll;
@property (nonatomic) CGSize lastContentSize;
@property (nonatomic) NSUInteger semanticReframeGeneration;
#if DEBUG
@property (nonatomic, strong) NSMutableArray<NSString *> *playbackLayoutObservations;
#endif
- (BOOL)frameCurrentTransformation;
- (void)beginManualInspection;
- (void)recordPlaybackLayoutEvent:(NSString *)event;
@end

@implementation VerticalTeachingViewController
+ (ArithmeticTeachingSequence *)sequenceForSupportedProblem:(ArithmeticProblem *)problem wordProblem:(WordProblem *)wordProblem {
    // A missing-part or two-step story must keep its own reasoning, not a
    // numerically similar but semantically different vertical calculation.
    if (wordProblem && (wordProblem.isFractionAnswer || wordProblem.operator2
        || wordProblem.missingAddend || wordProblem.missingSubtrahend || wordProblem.missingMinuend)) return nil;
    ArithmeticTeachingSequence *sequence = [ArithmeticTeachingSequence sequenceForProblem:problem];
    return sequence.isValid ? sequence : nil;
}
- (instancetype)initWithProblem:(ArithmeticProblem *)problem wordProblem:(WordProblem *)wordProblem {
    ArithmeticTeachingSequence *sequence = [VerticalTeachingViewController sequenceForSupportedProblem:problem wordProblem:wordProblem];
    return sequence ? [self initWithSequence:sequence wordProblem:wordProblem] : nil;
}
- (instancetype)initWithSequence:(ArithmeticTeachingSequence *)sequence wordProblem:(WordProblem *)wordProblem {
    self = [super initWithPrefix:@"teaching" narrationIdentifier:@"explanation.steps"
            correctPredictionText:@"和這一步的數量相同"];
    if (self) {
        _sequence = sequence;
        _wordProblem = wordProblem;
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    VTInspectionScrollView *scroll = [[VTInspectionScrollView alloc] init];
    __weak typeof(self) weakSelf = self;
    scroll.inspectionBegan = ^{ [weakSelf beginManualInspection]; };
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    scroll.delegate = self;
    [self buildTeachingScreenWithScroll:scroll];

    self.focusButton = TeachingButton(@"看直式", ChildUI.eggYolk, self, @selector(focusCurrentContent), @"teaching.focus");
    [self addLeadingToolbarView:self.focusButton fillsAvailableWidth:YES];
    self.board = [[VerticalArithmeticBoardView alloc] initWithFrame:CGRectZero];
    self.playbackNotice = TeachingLabel(18, UIFontWeightSemibold, @"teaching.playbackNotice");
    [self insertBoard:self.board];
    [self appendStory:self.wordProblem.storyText];
    [self showCurrentStepAnimated:NO];
}

- (ArithmeticTeachingStep *)currentStep {
    return self.stepIndex < self.stepCount ? self.sequence.steps[self.stepIndex] : nil;
}
- (void)showCurrentStepAnimated:(BOOL)animated {
    self.semanticReframeGeneration++;
    [[self speechManager] stop];
    [self.playbackNotice removeFromSuperview];
    self.inspectionAnchor = VTInspectionAnchorHeading;
    self.hasManualInspection = NO;
    ArithmeticTeachingStep *step = self.currentStep;
    if (![self presentStepTitle:step.title narration:step.explanation
        unavailable:@"這一題沒有合適的直式步驟，先用題目的做法一起想。"]) return;
    [self.board configureWithSequence:self.sequence stepIndex:self.stepIndex animated:NO];
    [self updateControlsForPrediction:step.kind == ArithmeticTeachingStepKindPrediction
                      completion:step.kind == ArithmeticTeachingStepKindCompletion replayEnabled:step.kind != ArithmeticTeachingStepKindAlignment];
    [self updateFocusButton];
    self.framingContent = YES;
    [self.scroll setContentOffset:CGPointZero animated:NO];
    self.framingContent = NO;
    // Set this snapshot's measured height BEFORE asking the stack to lay out.
    // A genuine later resize must still interrupt motion, not silently replay it.
    [self updateBoardHeight];
    [self.view setNeedsLayout];
    [self settleBoardLayout];
    BOOL framedTransformation = animated && [self playCurrentAction];
    id focus = self.playbackNotice.superview ? self.playbackNotice
        : framedTransformation ? self.board.accessibilityElements.lastObject : self.heading;
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, focus);
}
- (CGRect)unobscuredViewport {
    return UIEdgeInsetsInsetRect(self.scroll.bounds, UIEdgeInsetsMake(8, 0, 8, 0));
}
- (BOOL)viewportContainsBoardRect:(CGRect)rect {
    return !CGRectIsNull(rect) && !CGRectIsEmpty(rect)
        && CGRectContainsRect(self.unobscuredViewport, [self.board convertRect:rect toView:self.scroll]);
}
- (BOOL)frameRect:(CGRect)rect inView:(UIView *)view {
    if (!view || CGRectIsNull(rect) || CGRectIsEmpty(rect) || self.scroll.bounds.size.height <= 16) return NO;
    CGRect target = [view convertRect:rect toView:self.scroll];
    CGRect viewport = self.unobscuredViewport;
    if (CGRectContainsRect(viewport, target)) return NO;
    self.framingContent = YES;
    [self scrollToRect:target centered:YES];
    self.framingContent = NO;
    return YES;
}
- (BOOL)frameCurrentTransformation {
    CGRect focus = self.board.currentTransformationRect;
    if (CGRectIsNull(focus) || CGRectIsEmpty(focus)) return NO;
    // Reframe semantically after inspection/rotation; playback is checked only
    // AFTER scrolling, against the complete action and real clipping ancestors.
    if (focus.size.height > self.unobscuredViewport.size.height || focus.size.width > self.unobscuredViewport.size.width)
        focus = self.board.currentConcreteTransformationRect;
    return [self frameRect:focus inView:self.board];
}
- (void)updateFocusButton {
    BOOL prediction = self.currentStep.kind == ArithmeticTeachingStepKindPrediction;
    BOOL exchange = self.currentStep.kind == ArithmeticTeachingStepKindRegroup;
    NSString *title = prediction ? (self.inspectionAnchor == VTInspectionAnchorWritten ? @"回到選項" : @"看數量")
        : exchange && self.inspectionAnchor != VTInspectionAnchorAction ? @"看交換" : @"看直式";
    [self.focusButton setTitle:title forState:UIControlStateNormal];
    self.focusButton.accessibilityHint = prediction ? @"只換看的位置，不換步驟，也不計分"
        : @"只換看的位置；要播放這一步，請按重看";
}
- (void)focusCurrentContent {
    [self pausePlayback];
    self.hasManualInspection = NO;
    if (self.currentStep.kind == ArithmeticTeachingStepKindPrediction && self.inspectionAnchor == VTInspectionAnchorWritten) {
        self.inspectionAnchor = VTInspectionAnchorChoices;
        [self frameView:self.choices beside:self.prompt];
    } else if (self.currentStep.kind == ArithmeticTeachingStepKindRegroup && self.inspectionAnchor != VTInspectionAnchorAction) {
        self.inspectionAnchor = VTInspectionAnchorAction;
        [self frameRect:self.board.currentConcreteTransformationRect inView:self.board];
    } else {
        self.inspectionAnchor = VTInspectionAnchorWritten;
        [self frameRect:self.board.currentWrittenRect inView:self.board];
    }
    [self updateFocusButton];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification,
        self.inspectionAnchor == VTInspectionAnchorChoices ? self.prompt
            : self.inspectionAnchor == VTInspectionAnchorAction ? self.board.accessibilityElements.lastObject
            : self.board.accessibilityElements.firstObject);
}
- (BOOL)playCurrentAction {
    CGRect action = self.board.currentActionRect;
    if (CGRectIsNull(action) || CGRectIsEmpty(action)) {
        if (self.currentStep.kind == ArithmeticTeachingStepKindWriteAnswer) {
            // Leading zeroes deliberately stay blank. Keep the explanation in
            // view, including when Replay follows inspection of the written work.
            self.hasManualInspection = NO;
            self.inspectionAnchor = VTInspectionAnchorHeading;
            [self frameView:self.narration beside:self.heading];
            [self updateFocusButton];
        }
        return NO;
    }
    self.hasManualInspection = NO;
    self.inspectionAnchor = VTInspectionAnchorAction;
    if (self.currentStep.kind == ArithmeticTeachingStepKindRegroup) [self frameCurrentTransformation];
    else [self frameRect:action inView:self.board];
    CGRect visible = [self.scroll convertRect:self.unobscuredViewport toView:self.board];
    [self recordPlaybackLayoutEvent:@"admission-before"];
    BOOL admitted = [self.board playCurrentActionInVisibleRect:visible];
    [self recordPlaybackLayoutEvent:admitted ? @"admission-accepted" : @"admission-refused"];
    if (admitted) {
        [self updateFocusButton];
        return YES;
    }
    // Never start a partially visible action. Everything remains inspectable.
    self.playbackNotice.text = @"畫面放不下完整動作，先停在這一步。\n直拿手機後按「重看」，或用上方按鈕慢慢看。";
    [self insertAboveBoard:self.playbackNotice];
    self.inspectionAnchor = VTInspectionAnchorNotice;
    [self.view layoutIfNeeded];
    [self frameRect:self.playbackNotice.bounds inView:self.playbackNotice];
    [self updateFocusButton];
    return NO;
}
- (void)frameView:(UIView *)view beside:(UIView *)related {
    CGRect target = [view convertRect:view.bounds toView:self.content];
    CGRect combined = CGRectUnion(target, [related convertRect:related.bounds toView:self.content]);
    [self frameRect:combined.size.height <= self.unobscuredViewport.size.height ? combined : target inView:self.content];
}
- (NSString *)feedbackForSelection:(NSNumber *)selection answered:(BOOL)answered {
    if (!selection) return @"可以先想想，也可以直接看示範。";
    ArithmeticTeachingStep *step = self.currentStep;
    NSInteger column = step.activeColumn;
    NSString *unit = VerticalUnitName(column, self.sequence.columnCount);
    NSString *detail;
    ArithmeticTeachingStep *next = self.stepIndex + 1 < self.sequence.steps.count ? self.sequence.steps[self.stepIndex + 1] : nil;
    if (next.kind == ArithmeticTeachingStepKindRegroup && next) {
        NSString *sourceUnit = VerticalUnitName(next.sourceColumn, self.sequence.columnCount);
        NSString *comparison = answered ? @"" : [NSString stringWithFormat:@"，比 1 個%@%@", sourceUnit,
            selection.integerValue < step.expectedAnswer.integerValue ? @"少" : @"多"];
        detail = [NSString stringWithFormat:@"你選 %@ 個%@%@。1 個%@ = 10 個%@，數量不變。", selection, unit, comparison, sourceUnit, unit];
    } else if ([self.sequence.problem.operatorSymbol isEqualToString:@"+"]) {
        NSInteger first = step.firstDigits[column].integerValue;
        NSInteger second = step.secondDigits[column].integerValue;
        NSInteger carry = step.carryDigits[column].integerValue;
        NSString *expression = carry > 0 ? [NSString stringWithFormat:@"%ld + %ld + %ld", (long)first, (long)second, (long)carry]
            : [NSString stringWithFormat:@"%ld + %ld", (long)first, (long)second];
        detail = answered ? [NSString stringWithFormat:@"%@ = %@ 個%@。", expression, selection, unit]
            : [NSString stringWithFormat:@"你選 %@ 個%@。再看%@的 %@ 個%@，把這些數量合起來。", selection, unit, VerticalPlaceName(column, self.sequence.columnCount), expression, unit];
    } else {
        NSInteger first = step.workingDigits[column].integerValue;
        NSInteger second = step.secondDigits[column].integerValue;
        detail = answered ? [NSString stringWithFormat:@"%ld − %ld = %@ 個%@。", (long)first, (long)second, selection, unit]
            : [NSString stringWithFormat:@"你選 %@ 個%@。%@有 %ld 個%@，拿走 %ld 個%@，再數剩下的。", selection, unit, VerticalPlaceName(column, self.sequence.columnCount), (long)first, unit, (long)second, unit];
    }
    return [detail stringByAppendingString:answered ? @"準備好再看下一步。" : @"可按「看數量」再想想，不計分。"];
}
- (NSArray<NSNumber *> *)choiceValuesForStep:(ArithmeticTeachingStep *)step {
    BOOL exchangeNext = self.stepIndex + 1 < self.sequence.steps.count
        && self.sequence.steps[self.stepIndex + 1].kind == ArithmeticTeachingStepKindRegroup;
    return TeachingPredictionValues(step.expectedAnswer.integerValue, self.stepIndex, exchangeNext ? @[@1, @10, @100, @0] : nil);
}
- (NSUInteger)stepCount { return self.sequence.isValid ? self.sequence.steps.count : 0; }
- (NSNumber *)predictionAnswer {
    ArithmeticTeachingStep *step = self.currentStep;
    return step.kind == ArithmeticTeachingStepKindPrediction ? step.expectedAnswer : nil;
}
- (NSMutableDictionary<NSNumber *, NSNumber *> *)lastAttemptedValues { return self.lastPredictedValues; }
- (void)configurePrediction {
    ArithmeticTeachingStep *step = self.currentStep;
    [self showPredictionPrompt:step.prompt values:[self choiceValuesForStep:step]];
}
- (void)choosePrediction:(UIButton *)button {
    if (![self acceptPrediction:button beforeFeedback:^{ self.semanticReframeGeneration++; }]) return;
    self.inspectionAnchor = VTInspectionAnchorFeedback;
    self.hasManualInspection = NO;
    [self updateFocusButton];
    [self.view layoutIfNeeded];
    [self frameView:self.choiceFeedback beside:self.choices];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.choiceFeedback);
}
- (void)replay {
    self.semanticReframeGeneration++;
    [[self speechManager] stop];
    // Replay recovers semantic focus, not an obsolete numerical offset.
    [self.playbackNotice removeFromSuperview];
    [self.board showStepAtIndex:self.stepIndex animated:NO];
    [self updateBoardHeight];
    [self settleBoardLayout];
    BOOL focused = [self playCurrentAction];
    if (!focused && self.currentStep.kind == ArithmeticTeachingStepKindPrediction) {
        self.inspectionAnchor = VTInspectionAnchorChoices;
        [self frameView:self.choices beside:self.prompt];
        [self updateFocusButton];
    }
    id focus = self.playbackNotice.superview ? self.playbackNotice
        : self.currentStep.kind == ArithmeticTeachingStepKindRegroup ? self.board.accessibilityElements.lastObject
        : self.currentStep.kind == ArithmeticTeachingStepKindPrediction ? self.prompt
        : !focused && self.currentStep.kind == ArithmeticTeachingStepKindWriteAnswer ? self.heading
        : self.board.accessibilityElements.firstObject;
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, focus);
}
- (NSString *)stepSpeech {
    ArithmeticTeachingStep *step = self.currentStep;
    return step.kind == ArithmeticTeachingStepKindPrediction
        ? [NSString stringWithFormat:@"%@。%@。%@", step.title, step.explanation, step.prompt]
        : [NSString stringWithFormat:@"%@。%@", step.title, step.explanation];
}
- (void)cancelTeachingPlayback {
    self.semanticReframeGeneration++;
    [self recordPlaybackLayoutEvent:@"pause-request"];
    [self.board cancelAnimations];
}
- (void)reframeCurrentInspection {
    if (self.hasManualInspection) return;
    if (self.inspectionAnchor == VTInspectionAnchorAction) {
        if (self.currentStep.kind == ArithmeticTeachingStepKindRegroup) [self frameCurrentTransformation];
        else [self frameRect:self.board.currentActionRect inView:self.board];
    } else if (self.inspectionAnchor == VTInspectionAnchorFeedback) [self frameView:self.choiceFeedback beside:self.choices];
    else if (self.inspectionAnchor == VTInspectionAnchorChoices) [self frameView:self.choices beside:self.prompt];
    else if (self.inspectionAnchor == VTInspectionAnchorWritten) [self frameRect:self.board.currentWrittenRect inView:self.board];
    else if (self.inspectionAnchor == VTInspectionAnchorNotice) [self frameRect:self.playbackNotice.bounds inView:self.playbackNotice];
}
- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
    [self pausePlayback];
    NSUInteger generation = self.semanticReframeGeneration;
    __weak typeof(self) weakSelf = self;
    [coordinator animateAlongsideTransition:nil completion:^(__unused id<UIViewControllerTransitionCoordinatorContext> context) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || generation != self.semanticReframeGeneration || self.hasManualInspection || !self.view.window) return;
        // UIKit can finish changing contentOffset after the first size/layout
        // callback, without changing either content-space geometry signature.
        // Own exactly this transition's completion, never every later scroll.
        [self.view layoutIfNeeded];
        [self.scroll layoutIfNeeded];
        [self reframeCurrentInspection];
        [self recordPlaybackLayoutEvent:@"transition-completed-reframe"];
    }];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.board.isPlaying || self.board.playbackState == VerticalArithmeticPlaybackStateInterrupted)
        [self recordPlaybackLayoutEvent:@"layout-observed"];
    [self updateBoardHeight];
    [self updateChoiceLayout];
    if (!CGSizeEqualToSize(self.lastViewportSize, self.scroll.bounds.size)) {
        [self recordPlaybackLayoutEvent:@"viewport-size-changed"];
        self.lastViewportSize = self.scroll.bounds.size;
        self.needsSemanticReframe = YES;
        [self.board cancelAnimations];
    }
    // A fitted board height is not a settled stack: the labels above it can
    // invalidate their wrapped heights on the NEXT layout pass. Observe the
    // board's content-space position too, not just the viewport dimensions.
    // Scrolling does not change these coordinates, so a safe inspection offset
    // is retained and a learner's manual inspection never gets pulled back.
    if (!self.framingContent && fabs(self.board.bounds.size.height - self.boardHeight.constant) < 0.5) {
        [self.board layoutIfNeeded];
        CGRect boardFrame = [self.board convertRect:self.board.bounds toView:self.scroll];
        BOOL boardChanged = self.hasMeasuredContentGeometry
            && !CGRectEqualToRect(self.lastBoardFrameInScroll, boardFrame);
        BOOL contentChanged = !self.hasMeasuredContentGeometry || boardChanged
            || !CGSizeEqualToSize(self.lastContentSize, self.scroll.contentSize);
        if (contentChanged) [self recordPlaybackLayoutEvent:boardChanged ? @"board-geometry-changed" : @"content-size-settled"];
        self.hasMeasuredContentGeometry = YES;
        self.lastBoardFrameInScroll = boardFrame;
        self.lastContentSize = self.scroll.contentSize;
        if (contentChanged) self.needsSemanticReframe = YES;
        if (boardChanged) [self.board cancelAnimations];
        if (self.needsSemanticReframe) {
            self.needsSemanticReframe = NO;
            // A content-size correction may also clamp the offset. Do not hide
            // an already-clipped playback by reframing it before checking.
            [self cancelPlaybackOutsideViewport:@"reframe-playback-outside-viewport"];
            [self reframeCurrentInspection];
        }
    }
    // Wrapping can displace an action without changing the viewport size.
    [self cancelPlaybackOutsideViewport:@"layout-playback-outside-viewport"];
}
- (void)scrollViewWillBeginDragging:(UIScrollView *)scrollView {
    [self beginManualInspection];
}
- (void)beginManualInspection {
    self.hasManualInspection = YES;
    [self pausePlayback];
}
- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    [self cancelPlaybackOutsideViewport:@"scroll-playback-outside-viewport"];
}
- (void)cancelPlaybackOutsideViewport:(NSString *)event {
    if (self.board.isPlaying && ![self viewportContainsBoardRect:self.board.currentPlaybackRect]) {
        [self recordPlaybackLayoutEvent:event];
        [self.board cancelAnimations];
    }
}
- (void)recordPlaybackLayoutEvent:(NSString *)event {
#if DEBUG
    if (![NSProcessInfo.processInfo.arguments containsObject:@"-CalcuLaterVerticalPlaybackDiagnostics"]) return;
    if (!self.playbackLayoutObservations) self.playbackLayoutObservations = [NSMutableArray array];
    [self.playbackLayoutObservations addObject:[NSString stringWithFormat:
        @"uptime=%.6f event=%@ step=%lu state=%ld viewport=%@ board=%@ priorBoard=%@ fittedHeight=%.3f contentSize=%@ priorContentSize=%@ offset=%@ action=%@ manual=%d generation=%lu",
        NSProcessInfo.processInfo.systemUptime, event, (unsigned long)self.stepIndex, (long)self.board.playbackState,
        NSStringFromCGRect(self.unobscuredViewport), NSStringFromCGRect([self.board convertRect:self.board.bounds toView:self.scroll]),
        NSStringFromCGRect(self.lastBoardFrameInScroll), self.boardHeight.constant,
        NSStringFromCGSize(self.scroll.contentSize),
        NSStringFromCGSize(self.lastContentSize), NSStringFromCGPoint(self.scroll.contentOffset),
        NSStringFromCGRect(self.board.currentPlaybackRect), self.hasManualInspection, (unsigned long)self.semanticReframeGeneration]];
    if (self.playbackLayoutObservations.count > 32) [self.playbackLayoutObservations removeObjectAtIndex:0];
    // Opt-in test observations belong to the scroll container, never to the
    // exchange's spoken quantity/lifecycle value or its exact completion suffix.
    self.scroll.accessibilityValue = [self.playbackLayoutObservations componentsJoinedByString:@"\n"];
#endif
}
@end
