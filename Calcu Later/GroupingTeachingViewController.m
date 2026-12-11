#import "GroupingTeachingViewController.h"
#import "GroupingTeachingSequence.h"
#import "GroupingTeachingBoardView.h"
#import "GroupingTeachingFocusView.h"
#import "WordProblem.h"
#import "SpeechManager.h"
#import <math.h>

typedef struct {
    __strong GroupingTeachingSequence *primary;
    __strong GroupingTeachingSequence *alternative;
} GroupingSequenceChoice;

static GroupingSequenceChoice SequencesForProblem(ArithmeticProblem *problem, WordProblem *wordProblem) {
    if (wordProblem) return (GroupingSequenceChoice){[GroupingTeachingSequence sequenceForWordProblem:wordProblem], nil};
    if (ArithmeticOperationForSymbol(problem.operatorSymbol) == ArithmeticOperationMultiply)
        return (GroupingSequenceChoice){[GroupingTeachingSequence sequenceForArithmeticProblem:problem meaning:GroupingStoryMeaningBuildEqualGroups], nil};
    GroupingTeachingSequence *sharing = [GroupingTeachingSequence sequenceForArithmeticProblem:problem meaning:GroupingStoryMeaningShareEqually];
    GroupingTeachingSequence *packing = [GroupingTeachingSequence sequenceForArithmeticProblem:problem meaning:GroupingStoryMeaningMakeGroupsOf];
    return sharing.isSupported ? (GroupingSequenceChoice){sharing, packing.isSupported ? packing : nil} : (GroupingSequenceChoice){packing, nil};
}

@interface GroupingTeachingViewController ()
@property (nonatomic, strong) GroupingTeachingSequence *sequence;
@property (nonatomic, strong) GroupingTeachingSequence *alternativeSequence;
@property (nonatomic, strong) ChildButton *meaningButton;
@property (nonatomic, strong) WordProblem *wordProblem;
@property (nonatomic, strong) GroupingTeachingBoardView *board;
@property (nonatomic, strong) UIView *boardSlot;
@property (nonatomic, strong) GroupingTeachingFocusView *focusView;
@property (nonatomic, strong) GroupingTeachingAction *selectedAction;
@property (nonatomic, copy) NSArray<GroupingTeachingAction *> *focusedActions;
@property (nonatomic) NSInteger actionIndex;
@property (nonatomic) BOOL enterActionAtEnd;
@property (nonatomic) BOOL showingOverview;
@property (nonatomic) BOOL inspectingPrediction;
@property (nonatomic) BOOL inspectingBefore;
@property (nonatomic) CGPoint overviewOffset;
@property (nonatomic) CGSize lastViewportSize;
@property (nonatomic, strong) UILabel *toolbarTitle;
@property (nonatomic, strong) ChildButton *viewModeButton;
@property (nonatomic, strong) UIStackView *actionTools;
@property (nonatomic, strong) UILabel *visibilityNotice;
@property (nonatomic, strong) ChildButton *compareButton;
@property (nonatomic, strong) ChildButton *skipRoundButton;
@property (nonatomic, strong) ChildButton *splitRoundButton;
- (instancetype)initWithSequences:(GroupingSequenceChoice)sequences;
- (BOOL)frameCurrentTransformation;
@end

@implementation GroupingTeachingViewController
+ (instancetype)controllerForProblem:(ArithmeticProblem *)problem wordProblem:(WordProblem *)wordProblem {
    ArithmeticOperation operation = ArithmeticOperationForSymbol(problem.operatorSymbol);
    if (wordProblem ? !wordProblem.groupingContext : (operation != ArithmeticOperationMultiply && operation != ArithmeticOperationDivide)) return nil;
    GroupingSequenceChoice sequences = SequencesForProblem(problem, wordProblem);
    return sequences.primary.isSupported ? [[self alloc] initWithSequences:sequences] : nil;
}
- (instancetype)initWithSequences:(GroupingSequenceChoice)sequences {
    self = [super initWithPrefix:@"grouping" narrationIdentifier:@"grouping.explanation"
            correctPredictionText:@"對，想通這一步了"];
    if (self) {
        _sequence = sequences.primary;
        _alternativeSequence = sequences.alternative;
        _wordProblem = _sequence.wordProblem;
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self buildTeachingScreenWithScroll:[[UIScrollView alloc] init]];

    UILabel *title = TeachingLabel(22, UIFontWeightBold, nil);
    title.text = @"一起分一分";
    title.font = [ChildUI scaledRoundedFontOfSize:22 weight:UIFontWeightBold textStyle:UIFontTextStyleHeadline maximumPointSize:26];
    title.numberOfLines = 1;
    self.toolbarTitle = title;
    [self addLeadingToolbarView:title fillsAvailableWidth:NO];
    self.viewModeButton = TeachingButton(@"看全部", ChildUI.lavender, self, @selector(changeViewMode), @"grouping.viewMode");
    self.viewModeButton.hidden = YES;
    [self addLeadingToolbarView:self.viewModeButton fillsAvailableWidth:NO];
    [self.viewModeButton.widthAnchor constraintEqualToConstant:120].active = YES;

    self.board = [[GroupingTeachingBoardView alloc] initWithFrame:CGRectZero];
    self.boardSlot = [[UIView alloc] init];
    self.focusView = [[GroupingTeachingFocusView alloc] initWithFrame:CGRectZero];
    for (UIView *diagram in @[self.board, self.focusView]) {
        diagram.translatesAutoresizingMaskIntoConstraints = NO; [self.boardSlot addSubview:diagram];
        [NSLayoutConstraint activateConstraints:@[[diagram.topAnchor constraintEqualToAnchor:self.boardSlot.topAnchor],
            [diagram.bottomAnchor constraintEqualToAnchor:self.boardSlot.bottomAnchor],
            [diagram.leadingAnchor constraintEqualToAnchor:self.boardSlot.leadingAnchor],
            [diagram.trailingAnchor constraintEqualToAnchor:self.boardSlot.trailingAnchor]]];
    }
    self.focusView.hidden = YES; self.focusView.accessibilityElementsHidden = YES;
    [self insertBoard:self.boardSlot];

    ChildButton *inspectPrediction = TeachingButton(@"看圖再想", ChildUI.skyBlue, self, @selector(inspectPrediction), @"grouping.inspectPrediction");
    [self.predictionStack addArrangedSubview:inspectPrediction];

    self.visibilityNotice = TeachingLabel(18, UIFontWeightSemibold, @"grouping.visibilityNotice");
    self.compareButton = TeachingButton(@"看動作前", ChildUI.skyBlue, self, @selector(compareBeforeAfter), @"grouping.compare");
    self.skipRoundButton = TeachingButton(@"直接看這輪結果", ChildUI.eggYolk, self, @selector(skipToRoundResult), @"grouping.skipRound");
    self.splitRoundButton = TeachingButton(@"重看這輪，一位一位分", ChildUI.lavender, self, @selector(splitRound), @"grouping.splitRound");
    self.actionTools = TeachingContentStack(@[self.visibilityNotice, self.compareButton, self.skipRoundButton, self.splitRoundButton]);

    if (self.alternativeSequence) {
        self.meaningButton = TeachingButton(@"用另一種分法看", ChildUI.lavender, self, @selector(changeMeaning), @"grouping.changeMeaning");
        [self.content addArrangedSubview:self.meaningButton];
    }
    [self appendStory:self.wordProblem.storyText];
    [self showCurrentStepAnimated:NO];
}

- (GroupingTeachingStep *)currentStep {
    return self.stepIndex < self.stepCount ? self.sequence.steps[self.stepIndex] : nil;
}
- (void)showCurrentStepAnimated:(BOOL)animated {
    [[self speechManager] stop];
    GroupingTeachingStep *step = self.currentStep;
    if (![self presentStepTitle:step.title narration:step.explanation
        unavailable:@"這一題先用故事裡的關係一起想，不把不同的問題畫成一樣的圖。"]) return;
    if (self.meaningButton) {
        NSInteger divisor = self.sequence.problem.number2;
        NSString *otherMeaning = self.alternativeSequence.context.meaning == GroupingStoryMeaningShareEqually
            ? [NSString stringWithFormat:@"換成平均分給 %ld 組", (long)divisor]
            : [NSString stringWithFormat:@"換成每組放 %ld 個", (long)divisor];
        [self.meaningButton setTitle:otherMeaning forState:UIControlStateNormal];
    }
    [self.focusView cancelPlayback]; self.selectedAction = nil; self.focusedActions = @[]; self.actionIndex = NSNotFound;
    _showingOverview = NO; self.inspectingPrediction = NO; self.inspectingBefore = NO; self.overviewOffset = CGPointZero;
    self.board.hidden = NO; self.board.accessibilityElementsHidden = NO;
    self.focusView.hidden = YES; self.focusView.accessibilityElementsHidden = YES;
    [self.actionTools removeFromSuperview];
    [self.board configureWithSequence:self.sequence stepIndex:self.stepIndex animated:NO];
    BOOL prediction = step.kind == GroupingTeachingStepKindPredict;
    [self updateControlsForPrediction:prediction completion:step.kind == GroupingTeachingStepKindCompletion
                   replayEnabled:step.kind != GroupingTeachingStepKindObserve];
    self.toolbarTitle.hidden = prediction; self.viewModeButton.hidden = !prediction;
    [self.viewModeButton setTitle:@"看數量" forState:UIControlStateNormal];
    [self.scroll setContentOffset:CGPointZero animated:NO];
    // Fit the selected snapshot before animation. A later size change rightly
    // cancels board motion, so animation must start only after final layout.
    [self.view setNeedsLayout];
    [self settleBoardLayout];
    GroupingTeachingAction *full = [GroupingTeachingAction fullActionForSequence:self.sequence stepIndex:self.stepIndex];
    if (full) {
        self.focusedActions = [GroupingTeachingAction focusedActionsForSequence:self.sequence stepIndex:self.stepIndex];
        [self.focusView configureWithAction:full];
        CGFloat fullHeight = [self.focusView requiredActionSizeThatFits:CGSizeMake(self.boardSlot.bounds.size.width, CGFLOAT_MAX)].height;
        BOOL fits = fullHeight <= self.scroll.bounds.size.height - 8;
        self.actionIndex = fits ? NSNotFound : (self.enterActionAtEnd ? self.focusedActions.count - 1 : 0);
        self.enterActionAtEnd = NO;
        self.selectedAction = fits ? full : self.focusedActions[self.actionIndex];
        [self showSelectedActionAnimated:animated]; return;
    }
    self.enterActionAtEnd = NO;
    BOOL framedTransformation = animated && [self frameCurrentTransformation];
    if (framedTransformation) [self.board showStepAtIndex:self.stepIndex animated:YES];
    // Do not move VoiceOver back to an offscreen heading after deliberately
    // framing a transfer. The board describes only this selected snapshot.
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification,
        framedTransformation ? self.board : self.heading);
}
- (BOOL)frameCurrentTransformation {
    CGRect focus = self.board.currentTransformationRect;
    if (CGRectIsNull(focus) || CGRectIsEmpty(focus)) return NO;
    CGRect inContent = [self.board convertRect:focus toView:self.scroll];
    CGFloat viewportHeight = self.scroll.bounds.size.height;
    if (viewportHeight <= 0 || focus.size.height > viewportHeight - 8) return NO;
    [self scrollToRect:inContent centered:YES];
    return YES;
}
- (NSArray<NSNumber *> *)choiceValuesForStep:(GroupingTeachingStep *)step {
    if (step.predictionKind == GroupingTeachingPredictionKindCanContinue) return @[@YES, @NO];
    return TeachingPredictionValues(step.expectedAnswer.integerValue, self.stepIndex, nil);
}
- (NSString *)choiceTitle:(NSInteger)value {
    return self.currentStep.predictionKind == GroupingTeachingPredictionKindCanContinue
        ? (value ? @"還可以" : @"不夠了") : [super choiceTitle:value];
}
- (NSUInteger)stepCount { return self.sequence.isSupported ? self.sequence.steps.count : 0; }
- (NSNumber *)predictionAnswer {
    GroupingTeachingStep *step = self.currentStep;
    return step.kind == GroupingTeachingStepKindPredict ? step.expectedAnswer : nil;
}
- (void)configurePrediction {
    GroupingTeachingStep *step = self.currentStep;
    [self showPredictionPrompt:step.prompt values:[self choiceValuesForStep:step]];
}
- (NSString *)feedbackForSelection:(NSNumber *)selection answered:(BOOL)answered {
    return selection ? [GroupingPredictionFeedback feedbackForSequence:self.sequence stepIndex:self.stepIndex chosenValue:selection.integerValue]
        : @"可以先想想，也可以直接看示範。這裡不計分。";
}
- (void)choosePrediction:(UIButton *)button {
    if (![self acceptPrediction:button beforeFeedback:nil]) return;
    [self.view setNeedsLayout]; [self.view layoutIfNeeded]; [self revealView:self.choiceFeedback];
    self.inspectingPrediction = NO; [self.viewModeButton setTitle:@"看數量" forState:UIControlStateNormal];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.choiceFeedback);
}
- (void)moveBy:(NSInteger)direction {
    BOOL forward = direction > 0;
    if (self.selectedAction && self.actionIndex != NSNotFound) {
        NSInteger index = self.actionIndex + direction;
        if (index >= 0 && index < (NSInteger)self.focusedActions.count) {
            self.actionIndex = index;
            self.selectedAction = self.focusedActions[index];
            [self showSelectedActionAnimated:forward];
            return;
        }
    }
    if (!forward && self.stepIndex > 0) self.enterActionAtEnd = YES;
    [super moveBy:direction];
}
- (void)setShowingOverview:(BOOL)showingOverview {
    if (_showingOverview && !showingOverview) self.overviewOffset = self.scroll.contentOffset;
    _showingOverview = showingOverview;
}
- (void)replay {
    [[self speechManager] stop];
    if (self.selectedAction) {
        self.showingOverview = NO; [self presentSelectedAction]; [self playSelectedAction]; return;
    }
    if (self.currentStep.kind == GroupingTeachingStepKindPredict) {
        [self revealView:self.lastPredictedValues[@(self.stepIndex)] ? self.choiceFeedback : self.prompt]; return;
    }
    if ([self frameCurrentTransformation]) [self.board showStepAtIndex:self.stepIndex animated:YES];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.board);
}
- (void)revealView:(UIView *)view {
    [self.view layoutIfNeeded];
    [self scrollToRect:[view convertRect:view.bounds toView:self.scroll] centered:NO];
}
- (void)presentSelectedAction {
    self.board.hidden = !self.showingOverview; self.board.accessibilityElementsHidden = !self.showingOverview;
    self.focusView.hidden = self.showingOverview; self.focusView.accessibilityElementsHidden = self.showingOverview;
    [self.viewModeButton setTitle:self.showingOverview ? @"看動作" : @"看全部" forState:UIControlStateNormal];
    self.visibilityNotice.hidden = YES;
    self.skipRoundButton.hidden = self.sequence.context.meaning != GroupingStoryMeaningShareEqually || self.selectedAction.isRoundComplete;
    self.splitRoundButton.hidden = self.sequence.context.meaning != GroupingStoryMeaningShareEqually || !self.selectedAction.isFullAction || self.focusedActions.count < 2;
    self.compareButton.hidden = self.showingOverview;
    [self.compareButton setTitle:self.inspectingBefore ? @"看動作後" : @"看動作前" forState:UIControlStateNormal];
    [self.view setNeedsLayout]; [self settleBoardLayout];
}
- (void)showSelectedActionAnimated:(BOOL)animated {
    [[self speechManager] stop]; self.inspectingBefore = NO;
    self.showingOverview = NO;
    [self.board configureWithAction:self.selectedAction]; [self.focusView configureWithAction:self.selectedAction];
    self.narration.text = self.selectedAction.snapshot.explanation;
    self.toolbarTitle.hidden = YES; self.viewModeButton.hidden = NO;
    [self insertAboveBoard:self.actionTools];
    self.previousButton.enabled = self.stepIndex > 0;
    [self.nextButton setTitle:!self.selectedAction.isRoundComplete ? @"下一位" : @"下一小步" forState:UIControlStateNormal];
    [self presentSelectedAction];
    if (animated) [self playSelectedAction];
    else if (self.focusView.requiredActionRect.size.height > self.scroll.bounds.size.height - 8) {
        [self.focusView pauseForVisibility]; [self revealVisibilityNotice];
    } else { [self revealView:self.focusView]; UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.focusView); }
}
- (void)prepareVisibilityNotice {
    self.visibilityNotice.text = @"畫面放不下完整動作，先不播放。可以上下查看、看全部，或轉直後按重看。";
    self.visibilityNotice.hidden = NO;
}
- (void)revealVisibilityNotice {
    [self prepareVisibilityNotice]; [self revealView:self.visibilityNotice];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.visibilityNotice);
}
- (void)playSelectedAction {
    self.inspectingBefore = NO; [self.compareButton setTitle:@"看動作前" forState:UIControlStateNormal];
    [self.focusView showAfterState]; [self.view layoutIfNeeded];
    CGRect required = self.focusView.requiredActionRect;
    if (CGRectIsNull(required) || required.size.height > self.scroll.bounds.size.height - 8) {
        [self.focusView pauseForVisibility]; [self revealVisibilityNotice]; return;
    }
    [self revealView:self.focusView];
    CGRect visible = [self.scroll convertRect:self.scroll.bounds toView:self.focusView];
    BOOL playing = [self.focusView playInVisibleRect:visible];
    if (!playing && [self.focusView.playbackState isEqualToString:@"paused-visibility"]) { [self revealVisibilityNotice]; return; }
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.focusView);
}
- (void)changeViewMode {
    if (!self.selectedAction) {
        if (self.currentStep.kind == GroupingTeachingStepKindPredict) {
            if (self.inspectingPrediction) {
                self.inspectingPrediction = NO; [self.viewModeButton setTitle:@"看數量" forState:UIControlStateNormal]; [self revealView:self.choices];
            } else [self inspectPrediction];
        }
        return;
    }
    [self.focusView cancelPlayback];
    self.showingOverview = !self.showingOverview;
    [self presentSelectedAction];
    if (self.showingOverview) [self scrollToY:self.overviewOffset.y];
    else [self revealView:self.focusView];
}
- (void)inspectPrediction {
    if (self.currentStep.kind != GroupingTeachingStepKindPredict) return;
    self.inspectingPrediction = YES; [self.viewModeButton setTitle:@"回選項" forState:UIControlStateNormal];
    [self revealView:self.board]; UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.board);
}
- (void)compareBeforeAfter {
    if (!self.selectedAction) return;
    self.inspectingBefore = !self.inspectingBefore;
    if (self.inspectingBefore) [self.focusView showBeforeState]; else [self.focusView showAfterState];
    [self.compareButton setTitle:self.inspectingBefore ? @"看動作後" : @"看動作前" forState:UIControlStateNormal];
    [self revealView:self.focusView]; UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.focusView);
}
- (void)skipToRoundResult {
    if (!self.selectedAction || self.sequence.context.meaning != GroupingStoryMeaningShareEqually || !self.focusedActions.count) return;
    self.actionIndex = self.focusedActions.count - 1; self.selectedAction = self.focusedActions.lastObject;
    [self showSelectedActionAnimated:NO];
    self.showingOverview = YES; [self presentSelectedAction];
    self.visibilityNotice.text = @"現在只看這輪分完的結果。剛才沒播放的動作不算看過；可以回上一位，或準備好再看下一小步。";
    self.visibilityNotice.hidden = NO; [self revealView:self.visibilityNotice];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.visibilityNotice);
}
- (void)splitRound {
    if (!self.selectedAction || !self.focusedActions.count) return;
    self.actionIndex = 0; self.selectedAction = self.focusedActions.firstObject; [self showSelectedActionAnimated:YES];
}
- (NSString *)stepSpeech {
    if (!self.selectedAction) return self.currentStep.spokenExplanation;
    return self.showingOverview ? self.selectedAction.snapshot.spokenExplanation : self.focusView.spokenDescription;
}
- (void)changeMeaning {
    if (!self.alternativeSequence) return;
    [self pausePlayback];
    GroupingTeachingSequence *previous = self.sequence;
    self.sequence = self.alternativeSequence;
    self.alternativeSequence = previous;
    [self restart];
}
- (void)cancelTeachingPlayback {
    [self.board cancelAnimations];
    [self.focusView cancelPlayback];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGSize viewport = self.scroll.bounds.size;
    BOOL resized = !CGSizeEqualToSize(self.lastViewportSize, CGSizeZero) && !CGSizeEqualToSize(viewport, self.lastViewportSize);
    self.lastViewportSize = viewport;
    if (resized && self.selectedAction) [self.focusView cancelPlayback];
    [self updateBoardHeight];
    if ((resized || [self.focusView.playbackState isEqualToString:@"cancelled"]) && self.selectedAction && !self.showingOverview && [self.focusView requiredActionSizeThatFits:CGSizeMake(self.boardSlot.bounds.size.width, CGFLOAT_MAX)].height > viewport.height - 8) {
        BOOL newlyPaused = ![self.focusView.playbackState isEqualToString:@"paused-visibility"];
        [self.focusView pauseForVisibility]; [self prepareVisibilityNotice];
        if (newlyPaused) {
            GroupingTeachingAction *selected = self.selectedAction;
            __weak typeof(self) weakSelf = self;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (weakSelf.selectedAction == selected && !weakSelf.showingOverview && [weakSelf.focusView.playbackState isEqualToString:@"paused-visibility"]) [weakSelf revealVisibilityNotice];
            });
        }
    }
    [self updateChoiceLayout];
}
- (UIView *)boardForLayout {
    return self.selectedAction && !self.showingOverview ? self.focusView : self.board;
}
@end
