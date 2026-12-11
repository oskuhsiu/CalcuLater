#import "TeachingViewController.h"
#import "SoundManager.h"
#import "SpeechManager.h"
#import <math.h>

UILabel *TeachingLabel(CGFloat size, UIFontWeight weight, NSString *identifier) {
    UIFont *font = [ChildUI scaledRoundedFontOfSize:size weight:weight textStyle:UIFontTextStyleBody maximumPointSize:size * 1.65];
    UILabel *label = [ChildWrappingLabel labelWithFont:font text:nil];
    label.accessibilityIdentifier = identifier;
    return label;
}

ChildButton *TeachingButton(NSString *title, UIColor *color, id target, SEL action, NSString *identifier) {
    ChildButton *button = [ChildButton buttonWithTitle:title backgroundColor:color identifier:identifier target:target action:action];
    button.titleLabel.font = [ChildUI scaledRoundedFontOfSize:20 weight:UIFontWeightBold textStyle:UIFontTextStyleBody maximumPointSize:27];
    button.titleLabel.adjustsFontForContentSizeCategory = YES;
    ChildConstraintWithPriority([button.heightAnchor constraintGreaterThanOrEqualToConstant:60], 999).active = YES;
    return button;
}

UIStackView *TeachingContentStack(NSArray<UIView *> *views) {
    return ChildStack(views, UILayoutConstraintAxisVertical, 14);
}

static UIStackView *TeachingButtonRow(NSArray<UIView *> *buttons) {
    UIStackView *row = ChildStack(buttons, UILayoutConstraintAxisHorizontal, 12);
    row.distribution = UIStackViewDistributionFillEqually;
    return row;
}

void TeachingConfigureSheet(UIViewController *controller) {
    UISheetPresentationController *sheet = controller.sheetPresentationController;
    sheet.detents = @[UISheetPresentationControllerDetent.largeDetent];
    sheet.prefersGrabberVisible = YES;
    sheet.preferredCornerRadius = 28;
}

NSArray<NSNumber *> *TeachingPredictionValues(NSInteger answer, NSUInteger stepIndex, NSArray<NSNumber *> *candidates) {
    NSMutableArray<NSNumber *> *values = [NSMutableArray arrayWithObject:@(answer)];
    for (NSNumber *candidate in candidates ?: @[@(MAX(0, answer - 1)), @(answer + 1), @(answer + 2)]) {
        if (![values containsObject:candidate]) [values addObject:candidate];
        if (values.count == 3) break;
    }
    [values exchangeObjectAtIndex:0 withObjectAtIndex:stepIndex % values.count];
    return values;
}

@interface TeachingViewController ()
@property (nonatomic, strong) UIView *toolbar;
@property (nonatomic, weak) UIView *boardContainer;
@property (nonatomic, strong) ChildButton *closeButton;
@property (nonatomic, strong) ChildButton *readButton;
@property (nonatomic, copy) NSString *identifierPrefix;
@property (nonatomic, copy) NSString *narrationIdentifier;
@property (nonatomic, copy) NSString *correctPredictionText;
@end

@implementation TeachingViewController

- (instancetype)initWithPrefix:(NSString *)prefix narrationIdentifier:(NSString *)narrationIdentifier correctPredictionText:(NSString *)correctText {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _identifierPrefix = [prefix copy];
        _narrationIdentifier = [narrationIdentifier copy];
        _correctPredictionText = [correctText copy];
        _attemptedValues = [NSMutableDictionary dictionary];
        _lastPredictedValues = [NSMutableDictionary dictionary];
        _answeredSteps = [NSMutableIndexSet indexSet];
        self.modalPresentationStyle = UIModalPresentationPageSheet;
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(pausePlayback)
            name:UIApplicationWillResignActiveNotification object:nil];
    }
    return self;
}

- (void)dealloc { [NSNotificationCenter.defaultCenter removeObserver:self]; }

- (void)buildTeachingScreenWithScroll:(UIScrollView *)scroll {
    self.scroll = scroll;
    NSString *prefix = self.identifierPrefix;
    UIView *root = self.view;
    root.backgroundColor = ChildUI.creamBackground;
    root.accessibilityIdentifier = [prefix stringByAppendingString:@".screen"];
    TeachingConfigureSheet(self);

    NSDirectionalEdgeInsets buttonMargins = NSDirectionalEdgeInsetsMake(0, 16, 0, 16);
    _toolbar = [[UIView alloc] init];
    _toolbar.insetsLayoutMarginsFromSafeArea = NO;
    _toolbar.directionalLayoutMargins = buttonMargins;
    _closeButton = TeachingButton(@"回到題目", ChildUI.skyBlue, self, @selector(close), @"explanation.close");
    _closeButton.translatesAutoresizingMaskIntoConstraints = NO;
    [_toolbar addSubview:_closeButton];

    _previousButton = TeachingButton(@"上一步", ChildUI.lavender, self, @selector(previous), [prefix stringByAppendingString:@".previous"]);
    _replayButton = TeachingButton(@"重看", ChildUI.skyBlue, self, @selector(replay), [prefix stringByAppendingString:@".replay"]);
    _replayButton.accessibilityLabel = @"重看這一步";
    _nextButton = TeachingButton(@"下一小步", ChildUI.mintGreen, self, @selector(next), [prefix stringByAppendingString:@".next"]);
    UIStackView *navigation = TeachingButtonRow(@[_previousButton, _replayButton, _nextButton]);
    navigation.insetsLayoutMarginsFromSafeArea = NO;
    navigation.directionalLayoutMargins = buttonMargins;
    navigation.layoutMarginsRelativeArrangement = YES;

    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.alwaysBounceVertical = YES;
    scroll.accessibilityIdentifier = [prefix stringByAppendingString:@".content"];
    UILayoutGuide *safe = root.safeAreaLayoutGuide;
    UIStackView *page = ChildStack(@[_toolbar, scroll, navigation], UILayoutConstraintAxisVertical, 12);
    [page setCustomSpacing:8 afterView:_toolbar];
    ChildMountView(page, root, safe.topAnchor, safe, NSDirectionalEdgeInsetsMake(12, 0, 12, 0));
    [NSLayoutConstraint activateConstraints:@[
        [_toolbar.heightAnchor constraintEqualToConstant:60],
        [_closeButton.trailingAnchor constraintEqualToAnchor:_toolbar.layoutMarginsGuide.trailingAnchor],
        [_closeButton.centerYAnchor constraintEqualToAnchor:_toolbar.centerYAnchor],
        [_closeButton.widthAnchor constraintEqualToConstant:120],
    ]];

    _progressLabel = TeachingLabel(17, UIFontWeightSemibold, [prefix stringByAppendingString:@".progress"]);
    _heading = TeachingLabel(27, UIFontWeightBold, [prefix stringByAppendingString:@".heading"]);
    _heading.accessibilityTraits |= UIAccessibilityTraitHeader;
    _narration = TeachingLabel(21, UIFontWeightMedium, self.narrationIdentifier);
    _prompt = TeachingLabel(22, UIFontWeightSemibold, [prefix stringByAppendingString:@".prompt"]);
    _choices = TeachingButtonRow(@[]);
    _choiceFeedback = TeachingLabel(18, UIFontWeightMedium, [prefix stringByAppendingString:@".feedback"]);
    _predictionStack = TeachingContentStack(@[_prompt, _choices, _choiceFeedback]);

    _readButton = TeachingButton(@"聽聽這一步", ChildUI.skyBlue, self, @selector(readStep), [prefix stringByAppendingString:@".read"]);
    ChildButton *restart = TeachingButton(@"從頭再看", ChildUI.eggYolk, self, @selector(restart), [prefix stringByAppendingString:@".restart"]);
    _content = TeachingContentStack(@[_progressLabel, _heading, _narration, _predictionStack, _readButton, restart]);
    [ChildUI installContent:_content inScrollView:scroll insets:NSDirectionalEdgeInsetsMake(12, 16, 24, 16) maximumWidth:680];
}

- (void)addLeadingToolbarView:(UIView *)view fillsAvailableWidth:(BOOL)fillsAvailableWidth {
    view.translatesAutoresizingMaskIntoConstraints = NO;
    [self.toolbar addSubview:view];
    NSLayoutXAxisAnchor *closeLeading = self.closeButton.leadingAnchor;
    NSLayoutConstraint *trailing = fillsAvailableWidth
        ? [view.trailingAnchor constraintEqualToAnchor:closeLeading constant:-12]
        : [view.trailingAnchor constraintLessThanOrEqualToAnchor:closeLeading constant:-12];
    [NSLayoutConstraint activateConstraints:@[
        [view.leadingAnchor constraintEqualToAnchor:self.toolbar.layoutMarginsGuide.leadingAnchor],
        [view.centerYAnchor constraintEqualToAnchor:self.toolbar.centerYAnchor],
        trailing,
    ]];
}

- (void)insertBoard:(UIView *)board {
    self.boardContainer = board;
    _boardHeight = [board.heightAnchor constraintEqualToConstant:370];
    _boardHeight.active = YES;
    [self.content insertArrangedSubview:board atIndex:[self.content.arrangedSubviews indexOfObject:self.readButton]];
}

- (void)insertAboveBoard:(UIView *)view {
    if (!view.superview) [self.content insertArrangedSubview:view atIndex:[self.content.arrangedSubviews indexOfObject:self.boardContainer]];
}

- (void)appendStory:(NSString *)story {
    if (!story) return;
    UILabel *label = TeachingLabel(18, UIFontWeightMedium, nil);
    label.text = [@"回頭看看題目：\n" stringByAppendingString:story];
    [self.content addArrangedSubview:label];
}

- (UIView *)boardForLayout { return self.boardContainer; }

- (void)updateBoardHeight {
    CGFloat width = self.boardContainer.bounds.size.width;
    if (width <= 0) return;
    CGFloat height = MAX(240, [self.boardForLayout sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height);
    if (fabs(self.boardHeight.constant - height) > 0.5) self.boardHeight.constant = height;
}

- (void)settleBoardLayout {
    [self.view layoutIfNeeded];
    [self updateBoardHeight];
    [self.view layoutIfNeeded];
}

- (void)updateChoiceLayout {
    BOOL largeText = UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory);
    self.choices.axis = largeText ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal;
}

- (void)scrollToY:(CGFloat)y {
    CGFloat maximum = MAX(0, self.scroll.contentSize.height - self.scroll.bounds.size.height);
    [self.scroll setContentOffset:CGPointMake(0, MIN(maximum, MAX(0, y))) animated:NO];
}

- (void)scrollToRect:(CGRect)rect centered:(BOOL)centered {
    CGFloat padding = centered ? MAX(8, (self.scroll.bounds.size.height - rect.size.height) / 2) : 8;
    [self scrollToY:CGRectGetMinY(rect) - padding];
}

- (BOOL)presentStepTitle:(NSString *)title narration:(NSString *)narration unavailable:(NSString *)unavailable {
    self.heading.text = title ?: @"先回到題目看看";
    self.narration.text = title ? narration : unavailable;
    if (!title) {
        [self.predictionStack removeFromSuperview];
        self.previousButton.enabled = NO;
        [self.nextButton setTitle:@"回到題目" forState:UIControlStateNormal];
        return NO;
    }
    self.progressLabel.text = [NSString stringWithFormat:@"第 %lu 小步 · 共 %lu 步 · 不用急",
        (unsigned long)self.stepIndex + 1, (unsigned long)self.stepCount];
    return YES;
}

- (void)updateControlsForPrediction:(BOOL)prediction completion:(BOOL)completion replayEnabled:(BOOL)replayEnabled {
    self.previousButton.enabled = self.stepIndex > 0;
    if (prediction) [self insertAboveBoard:self.predictionStack];
    else [self.predictionStack removeFromSuperview];
    self.replayButton.enabled = replayEnabled;
    BOOL unanswered = prediction && ![self.answeredSteps containsIndex:self.stepIndex];
    [self.nextButton setTitle:completion ? @"回到題目" : unanswered ? @"先看示範" : @"下一小步" forState:UIControlStateNormal];
    if (prediction) [self configurePrediction];
}

- (NSString *)choiceTitle:(NSInteger)value {
    return [NSString stringWithFormat:@"%ld", (long)value];
}

- (void)showPredictionPrompt:(NSString *)prompt values:(NSArray<NSNumber *> *)values {
    self.prompt.text = prompt;
    for (UIView *view in self.choices.arrangedSubviews.copy) [view removeFromSuperview];
    for (NSNumber *value in values) {
        NSString *text = [self choiceTitle:value.integerValue];
        NSString *identifier = [NSString stringWithFormat:@"%@.choice.%@", self.identifierPrefix, value];
        ChildButton *button = TeachingButton(text, ChildUI.eggYolk, self, @selector(choosePrediction:), identifier);
        button.tag = value.integerValue;
        button.layer.borderColor = ChildUI.brownText.CGColor;
        button.accessibilityLabel = [@"我想是 " stringByAppendingString:text];
        [self.choices addArrangedSubview:button];
    }
    [self updatePredictionFeedback];
}

- (void)updatePredictionFeedback {
    BOOL answered = [self.answeredSteps containsIndex:self.stepIndex];
    NSInteger expected = self.predictionAnswer.integerValue;
    NSNumber *key = @(self.stepIndex);
    NSSet<NSNumber *> *attempts = self.attemptedValues[key];
    for (ChildButton *button in self.choices.arrangedSubviews) {
        BOOL correct = answered && button.tag == expected;
        BOOL tried = [attempts containsObject:@(button.tag)];
        button.enabled = !answered && !tried;
        button.layer.borderWidth = correct || tried ? 2 : 0;
        button.backgroundColor = correct ? ChildUI.mintGreen : tried ? ChildUI.wrongPink : ChildUI.eggYolk;
        button.accessibilityValue = correct ? self.correctPredictionText : tried ? @"再想一想" : @"還沒選擇";
        NSString *marker = correct ? @"✓ " : tried ? @"↻ " : @"";
        [button setTitle:[marker stringByAppendingString:[self choiceTitle:button.tag]] forState:UIControlStateNormal];
    }
    self.choiceFeedback.text = [self feedbackForSelection:self.lastPredictedValues[key] answered:answered];
}

- (BOOL)acceptPrediction:(UIButton *)button beforeFeedback:(void (^)(void))beforeFeedback {
    NSNumber *expected = self.predictionAnswer;
    if (!expected || !button.enabled || ![self.choices.arrangedSubviews containsObject:button]
        || [self.answeredSteps containsIndex:self.stepIndex]) return NO;
    [self.speechManager stop];
    if (beforeFeedback) beforeFeedback();
    NSNumber *key = @(self.stepIndex);
    NSMutableSet<NSNumber *> *attempts = self.attemptedValues[key];
    if (!attempts) self.attemptedValues[key] = attempts = [NSMutableSet set];
    NSNumber *value = @(button.tag);
    [attempts addObject:value];
    self.lastPredictedValues[key] = value;
    if (button.tag == expected.integerValue) {
        [self.answeredSteps addIndex:self.stepIndex];
        [SoundManager.sharedInstance play:SoundEffectCorrect];
        [self.nextButton setTitle:@"下一小步" forState:UIControlStateNormal];
    }
    [self updatePredictionFeedback];
    return YES;
}

- (void)next { [self moveBy:1]; }
- (void)previous { [self moveBy:-1]; }

- (void)moveBy:(NSInteger)direction {
    BOOL forward = direction > 0;
    if (forward && self.stepIndex + 1 >= self.stepCount) { [self close]; return; }
    if (!forward && self.stepIndex == 0) return;
    self.stepIndex = forward ? self.stepIndex + 1 : self.stepIndex - 1;
    [self showCurrentStepAnimated:forward];
}

- (void)restart {
    [self.answeredSteps removeAllIndexes];
    [self.attemptedValues removeAllObjects];
    [self.lastPredictedValues removeAllObjects];
    self.stepIndex = 0;
    [self showCurrentStepAnimated:NO];
}

- (SpeechManager *)speechManager { return SpeechManager.sharedInstance; }

- (void)readStep {
    NSString *speech = self.stepSpeech;
    if (!speech) return;
    if (self.predictionAnswer && self.lastPredictedValues[@(self.stepIndex)]) {
        speech = [NSString stringWithFormat:@"%@ %@", speech, self.choiceFeedback.text];
    }
    [self.speechManager speak:speech];
}

- (void)close {
    [self pausePlayback];
    if (self.returnToQuestion) self.returnToQuestion();
    else [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)pausePlayback {
    [self cancelTeachingPlayback];
    [self.speechManager stop];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self pausePlayback];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, self.heading);
}

@end
