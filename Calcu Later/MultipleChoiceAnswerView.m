#import "MultipleChoiceAnswerView.h"
#import "DistractorGenerator.h"
#import "ArithmeticProblem.h"
#import "ChildUIKit.h"
#import "SoundManager.h"

static const NSTimeInterval MCQWrongFeedbackDuration = 0.35;

typedef NS_ENUM(NSUInteger, ChoiceState) {
    ChoiceStateAnswering, ChoiceStateDisabled, ChoiceStateRevealed, ChoiceStateCorrect
};

@interface CLChoiceButton : ChildButton
@property (nonatomic, strong) UILabel *feedback;
@property (nonatomic, strong) UIColor *unansweredColor;
@end

@implementation CLChoiceButton
@end

@interface MultipleChoiceAnswerView ()
@property (nonatomic, copy) NSArray<CLChoiceButton *> *choiceButtons;
@property (nonatomic) BOOL numericChoices;
@property (nonatomic) NSUInteger attemptedWrongChoices;
@property (nonatomic, assign) NSInteger correctChoiceIndex;
@property (nonatomic) ChoiceState choiceState;
@property (nonatomic, strong, nullable) NSTimer *feedbackTimer;
@end

@implementation MultipleChoiceAnswerView

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.backgroundColor = UIColor.clearColor;
    self.isAccessibilityElement = NO;
    self.shouldGroupAccessibilityChildren = YES;
    self.correctChoiceIndex = NSNotFound;
    NSArray<UIColor *> *colors = @[ChildUI.pinkAccent, ChildUI.skyBlue, ChildUI.mintGreen, ChildUI.eggYolk];
    NSMutableArray<CLChoiceButton *> *buttons = [NSMutableArray arrayWithCapacity:colors.count];
    for (NSInteger i = 0; i < 4; i++) {
        CLChoiceButton *button = [CLChoiceButton buttonWithTitle:@"" backgroundColor:ChildUI.creamBackground];
        button.unansweredColor = colors[i];
        button.layer.cornerRadius = 24.0;
        button.layer.borderColor = ChildUI.brownText.CGColor;
        button.titleLabel.font = [ChildUI scaledRoundedMonoFontOfSize:42.0 weight:UIFontWeightBold
                                                         textStyle:UIFontTextStyleLargeTitle maximumPointSize:52.0];
        button.titleLabel.adjustsFontForContentSizeCategory = YES;
        button.titleLabel.adjustsFontSizeToFitWidth = YES;
        button.titleLabel.minimumScaleFactor = 0.55;
        button.contentEdgeInsets = UIEdgeInsetsMake(8, 12, 26, 12);
        button.tag = i;
        button.accessibilityIdentifier = [NSString stringWithFormat:@"answer.%ld", (long)i];
        button.accessibilityLanguage = @"zh-TW";
        [button addTarget:self action:@selector(choiceTapped:) forControlEvents:UIControlEventTouchUpInside];
        [button addTarget:self action:@selector(touchDown:) forControlEvents:UIControlEventTouchDown];

        UILabel *feedback = [[UILabel alloc] init];
        feedback.font = [ChildUI scaledRoundedFontOfSize:14.0 weight:UIFontWeightSemibold
                                              textStyle:UIFontTextStyleCaption1 maximumPointSize:18.0];
        feedback.adjustsFontForContentSizeCategory = YES;
        feedback.adjustsFontSizeToFitWidth = YES;
        feedback.minimumScaleFactor = 0.8;
        feedback.textColor = ChildUI.brownText;
        feedback.textAlignment = NSTextAlignmentCenter;
        feedback.isAccessibilityElement = NO;
        feedback.userInteractionEnabled = NO;
        button.feedback = feedback;
        [button addSubview:feedback];
        [self addSubview:button];
        [buttons addObject:button];
    }
    self.choiceButtons = buttons;
    [self configureWithChoiceTitles:@[] correctIndex:NSNotFound];
    return self;
}

- (void)dealloc {
    [_feedbackTimer invalidate];
}

- (BOOL)isAcceptingAnswers {
    return self.correctChoiceIndex != NSNotFound && self.choiceState == ChoiceStateAnswering && !self.feedbackTimer;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat gap = MIN(16.0, MAX(0.0, CGRectGetWidth(self.bounds) * 0.04));
    CGFloat width = MAX(0.0, (CGRectGetWidth(self.bounds) - gap) * 0.5);
    CGFloat height = MAX(0.0, (CGRectGetHeight(self.bounds) - gap) * 0.5);
    CGRect bounds = CGRectMake(0, 0, width, height);
    CGRect feedback = CGRectMake(8, MAX(0.0, height - 27), MAX(0.0, width - 16), 22);
    UIBezierPath *shadow = nil;
    for (NSUInteger i = 0; i < self.choiceButtons.count; i++) {
        CLChoiceButton *button = self.choiceButtons[i];
        // Bounds/center remain well-defined if the press animation is in flight.
        if (!CGRectEqualToRect(button.bounds, bounds) || !button.layer.shadowPath) {
            if (!shadow) shadow = [UIBezierPath bezierPathWithRoundedRect:bounds cornerRadius:24];
            button.bounds = bounds;
            button.layer.shadowPath = shadow.CGPath;
        }
        button.center = CGPointMake((i % 2) * (width + gap) + width * 0.5,
                                    (i / 2) * (height + gap) + height * 0.5);
        button.feedback.frame = feedback;
    }
}

- (void)configureWithProblem:(ArithmeticProblem *)problem {
    NSArray<NSNumber *> *choices = problem ? [DistractorGenerator choicesForProblem:problem] : @[];
    self.numericChoices = YES;
    [self configureChoiceCount:choices.count correctIndex:[choices indexOfObject:@(problem.answer)]
        titleAt:^NSString *(NSUInteger index) { return choices[index].stringValue; }];
}

- (void)configureWithChoiceTitles:(NSArray<NSString *> *)titles correctIndex:(NSInteger)correctIndex {
    self.numericChoices = NO;
    [self configureChoiceCount:titles.count correctIndex:correctIndex titleAt:^NSString *(NSUInteger index) { return titles[index]; }];
}

- (void)configureChoiceCount:(NSUInteger)count correctIndex:(NSInteger)correctIndex
                      titleAt:(NSString *(NS_NOESCAPE ^)(NSUInteger))titleAt {
    self.correctChoiceIndex = NSNotFound;
    for (NSUInteger i = 0; i < self.choiceButtons.count; i++) {
        UIButton *button = self.choiceButtons[i];
        NSString *title = i < count ? titleAt(i) : @"";
        button.hidden = title.length == 0;
        if (!button.hidden && (NSInteger)i == correctIndex) self.correctChoiceIndex = correctIndex;
        button.isAccessibilityElement = !button.hidden;
        [button setTitle:title forState:UIControlStateNormal];
        NSString *spoken = self.numericChoices ? title : [self spokenChoiceTitle:title];
        button.accessibilityLabel = [NSString stringWithFormat:@"選項 %lu，%@", (unsigned long)i + 1, spoken];
    }
    [self reset];
}

- (void)reset {
    self.choiceState = ChoiceStateAnswering;
    self.attemptedWrongChoices = 0;
    [self settleFeedbackPreservingCorrectAnimation:NO];
}

- (void)disableAllChoices {
    if (self.choiceState == ChoiceStateAnswering) self.choiceState = ChoiceStateDisabled;
    [self settleFeedbackPreservingCorrectAnimation:YES];
}

- (void)revealCorrectChoice {
    if (self.correctChoiceIndex == NSNotFound) return;
    if (self.choiceState != ChoiceStateCorrect) self.choiceState = ChoiceStateRevealed;
    [self disableAllChoices];
}

- (void)updateChoiceAppearance {
    BOOL revealed = self.choiceState == ChoiceStateRevealed;
    BOOL accepting = self.isAcceptingAnswers;
    for (NSUInteger i = 0; i < self.choiceButtons.count; i++) {
        CLChoiceButton *button = self.choiceButtons[i];
        BOOL wrong = (self.attemptedWrongChoices & (1u << i)) != 0;
        BOOL correct = (NSInteger)i == self.correctChoiceIndex && (revealed || self.choiceState == ChoiceStateCorrect);
        BOOL enabled = !button.hidden && accepting && !wrong;
        if (button.enabled != enabled) button.enabled = enabled;
        button.selected = correct;
        button.backgroundColor = correct ? ChildUI.correctGreen : wrong ? ChildUI.wrongPink : button.unansweredColor;
        button.layer.borderWidth = (correct || wrong) ? 2.5 : 0.0;
        NSString *feedback = @"";
        NSString *value = self.choiceState == ChoiceStateAnswering ? @"尚未作答" : @"未選擇";
        if (wrong) {
            feedback = @"↻ 再想一想";
            value = @"已試過，還不是答案";
        } else if (correct) {
            feedback = revealed ? @"✓ 正確答案" : @"✓ 答對了！";
            value = revealed ? @"正確答案" : @"答對了";
        }
        button.feedback.text = feedback;
        button.accessibilityValue = value;
        button.accessibilityHint = button.enabled ? @"點兩下選擇這個答案" : nil;
        button.accessibilityTraits = UIAccessibilityTraitButton
                                   | (button.enabled ? 0 : UIAccessibilityTraitNotEnabled)
                                   | (correct ? UIAccessibilityTraitSelected : 0);
    }
}

- (NSString *)spokenChoiceTitle:(NSString *)title {
    NSArray<NSString *> *parts = [title componentsSeparatedByString:@"/"];
    NSCharacterSet *nonDigits = NSCharacterSet.decimalDigitCharacterSet.invertedSet;
    if (parts.count == 2 && parts[0].length > 0 && parts[1].length > 0
        && [parts[0] rangeOfCharacterFromSet:nonDigits].location == NSNotFound
        && [parts[1] rangeOfCharacterFromSet:nonDigits].location == NSNotFound) {
        return [NSString stringWithFormat:@"%@ 分之 %@", parts[1], parts[0]];
    }
    return title;
}

#pragma mark - Accepted input and feedback

- (void)choiceTapped:(UIButton *)button {
    NSInteger index = button.tag;
    // Gate BEFORE mutating cards or invoking the delegate. sendActionsForControlEvents:
    // can bypass UIKit hit testing, so enabled alone is not a sufficient guard.
    if (!self.isAcceptingAnswers || !button.enabled || self.hidden || !self.userInteractionEnabled
        || index < 0 || index >= (NSInteger)self.choiceButtons.count || self.choiceButtons[index] != button) return;

    [self restoreButtonTransforms];
    BOOL correct = index == self.correctChoiceIndex;
    NSInteger value = self.numericChoices ? button.currentTitle.integerValue : index;
    if (correct) {
        self.choiceState = ChoiceStateCorrect;
    } else {
        self.attemptedWrongChoices |= 1u << index;
        [self scheduleFeedbackRelease];
    }
    [self updateChoiceAppearance];
    [self animateFeedbackForButton:button correct:correct];
    [self.delegate mcqView:self didChoose:value result:correct ? MCQResultCorrect : MCQResultWrong];
    // No work after the delegate: it is allowed to configure a new question synchronously.
}

- (void)scheduleFeedbackRelease {
    __weak typeof(self) weakSelf = self;
    self.feedbackTimer = [NSTimer timerWithTimeInterval:MCQWrongFeedbackDuration repeats:NO block:^(NSTimer *timer) {
        __strong typeof(weakSelf) self = weakSelf;
        if (self.feedbackTimer != timer) return;
        self.feedbackTimer = nil;
        [self updateChoiceAppearance];
    }];
    [NSRunLoop.mainRunLoop addTimer:self.feedbackTimer forMode:NSRunLoopCommonModes];
}

- (void)setFeedbackTimer:(NSTimer *)timer {
    [_feedbackTimer invalidate];
    _feedbackTimer = timer;
}

- (void)animateFeedbackForButton:(UIButton *)button correct:(BOOL)correct {
    if (!ChildUI.motionEnabled || !self.window) return;
    // Core Animation affects presentation only: no stale completion can resize a reused card.
    CAKeyframeAnimation *animation = [CAKeyframeAnimation animationWithKeyPath:correct ? @"transform.scale" : @"transform.translation.x"];
    animation.values = correct ? @[@1.0, @1.08, @0.99, @1.0] : @[@0, @-7, @7, @-4, @4, @0];
    animation.duration = correct ? 0.42 : MCQWrongFeedbackDuration;
    [button.layer addAnimation:animation forKey:@"answerFeedback"];
}

- (void)touchDown:(UIButton *)button {
    if (self.isAcceptingAnswers && button.enabled) [SoundManager.sharedInstance play:SoundEffectTap];
}

- (void)restoreButtonTransforms {
    for (UIButton *button in self.choiceButtons) {
        [button.layer removeAllAnimations];
        button.transform = CGAffineTransformIdentity;
    }
}

- (void)setHidden:(BOOL)hidden {
    [super setHidden:hidden];
    if (hidden) [self settleFeedbackPreservingCorrectAnimation:NO];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) [self settleFeedbackPreservingCorrectAnimation:NO];
}

- (void)settleFeedbackPreservingCorrectAnimation:(BOOL)preserve {
    self.feedbackTimer = nil;
    if (!preserve || self.choiceState != ChoiceStateCorrect) [self restoreButtonTransforms];
    [self updateChoiceAppearance];
}

@end
