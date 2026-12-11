#import "ExplanationViewController.h"
#import "ArithmeticProblem.h"
#import "WordProblem.h"
#import "Lesson.h"
#import "ChildUIKit.h"
#import "LessonIntroView.h"
#import "MathConceptView.h"
#import "SpeechManager.h"
#import "VerticalTeachingViewController.h"
#import "WrittenArithmetic.h"

typedef NS_ENUM(NSUInteger, MultiplicationRow) {
    MultiplicationCarry, MultiplicationFirst, MultiplicationSecond, MultiplicationRule,
    MultiplicationOnes, MultiplicationTens, MultiplicationSumRule, MultiplicationResult,
};

static void MarkMultiplicationText(UILabel *label, NSRange range, NSAttributedStringKey attribute, UIColor *color) {
    NSMutableAttributedString *text = label.attributedText ? [label.attributedText mutableCopy]
        : [[NSMutableAttributedString alloc] initWithString:label.text];
    [text addAttribute:attribute value:color range:range];
    label.attributedText = text;
}

@interface ExplanationViewController () <LessonIntroViewDelegate>
@property (nonatomic, strong) ArithmeticProblem *problem;
@property (nonatomic, strong) WordProblem *wordProblem;
@property (nonatomic, strong) Lesson *lesson;
@property (nonatomic, strong) UILabel *heading;
@property (nonatomic, strong) UILabel *explanation;
@property (nonatomic, strong) MathConceptView *concept;
@property (nonatomic, strong) LessonIntroView *tenFrameTeaching;
@property (nonatomic, strong) ArithmeticTeachingSequence *verticalSequence;
@property (nonatomic, copy) NSArray<NSString *> *multiplicationSteps;
@property (nonatomic, copy) NSDictionary<NSNumber *, UILabel *> *multiplicationRows;
@property (nonatomic) NSUInteger multiplicationStep;
@property (nonatomic, strong) ChildButton *multiplicationModeButton;
@property (nonatomic, strong) UIStackView *multiplicationNavigation;
@property (nonatomic, strong) UILabel *multiplicationProgress;
@property (nonatomic, strong) ChildButton *multiplicationPrevious;
@property (nonatomic, strong) ChildButton *multiplicationNext;
@property (nonatomic) BOOL closing;
@end

@implementation ExplanationViewController
- (instancetype)initWithArithmeticProblem:(ArithmeticProblem *)problem
                              wordProblem:(WordProblem *)wordProblem lesson:(Lesson *)lesson {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _problem = problem;
        _wordProblem = wordProblem;
        _lesson = lesson;
        self.modalPresentationStyle = UIModalPresentationPageSheet;
    }
    return self;
}

- (UILabel *)label:(NSString *)text size:(CGFloat)size weight:(UIFontWeight)weight {
    UIFont *font = [ChildUI scaledRoundedFontOfSize:size weight:weight textStyle:UIFontTextStyleBody maximumPointSize:size * 1.6];
    return [ChildWrappingLabel labelWithFont:font text:text];
}

- (ChildButton *)button:(NSString *)title color:(UIColor *)color identifier:(NSString *)identifier action:(SEL)action {
    ChildButton *button = [ChildButton buttonWithTitle:title backgroundColor:color identifier:identifier target:self action:action];
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:60].active = YES;
    return button;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = ChildUI.creamBackground;
    self.view.accessibilityIdentifier = @"explanation.screen";
#if DEBUG
    if (self.helpPresentationObservation) self.helpPresentationObservation(self, @"explanation-viewDidLoad");
#endif
    TeachingConfigureSheet(self);
    self.verticalSequence = [VerticalTeachingViewController sequenceForSupportedProblem:self.problem wordProblem:self.wordProblem];

    BOOL writtenMultiplication = self.lesson.usesWrittenMultiplication;
    if (!self.wordProblem && self.lesson && !writtenMultiplication) {
        self.tenFrameTeaching = [[LessonIntroView alloc] initWithProblem:self.problem lesson:self.lesson];
    }
    ChildButton *vertical = self.verticalSequence ? [self button:self.tenFrameTeaching ? @"也可以一步一步看直式" : @"一步一步看直式"
        color:ChildUI.skyBlue identifier:@"explanation.vertical" action:@selector(showVerticalTeaching)] : nil;
    if (self.tenFrameTeaching) {
        [self setupTenFrameTeachingWithVerticalButton:vertical];
        return;
    }

    ChildButton *back = [self button:self.introductoryExample ? @"開始練習" : @"回到題目"
        color:ChildUI.mintGreen identifier:self.introductoryExample ? @"multiplication.example.start" : @"explanation.close"
        action:@selector(close)];
    back.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:back];

    UIStackView *stack = ChildStack(@[], UILayoutConstraintAxisVertical, 20);
    UIScrollView *scroll = ChildScroll(stack, @"explanation.content", NSDirectionalEdgeInsetsMake(12, 16, 24, 16), 680);
    scroll.alwaysBounceVertical = YES;
    [self.view addSubview:scroll];
    [NSLayoutConstraint activateConstraints:@[
        [back.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:20],
        [back.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-20],
        [back.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12],
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:20],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:back.topAnchor constant:-12],
    ]];

    self.heading = [self label:writtenMultiplication ? self.lesson.title : @"一起想一想" size:30 weight:UIFontWeightBold];
    self.heading.accessibilityTraits |= UIAccessibilityTraitHeader;
    [stack addArrangedSubview:self.heading];
    if (self.wordProblem) {
        [stack addArrangedSubview:[self label:self.wordProblem.storyText size:21 weight:UIFontWeightMedium]];
    }

    if (vertical) [stack addArrangedSubview:vertical];
    NSString *text;
    if (writtenMultiplication) {
        NSUInteger first = (NSUInteger)self.problem.number1, second = (NSUInteger)self.problem.number2;
        WrittenProductRow ones = WrittenProductRowMake(first, ArithmeticUnitsDigit(second), 1);
        WrittenProductRow tens = WrittenProductRowMake(first, second / 10, 10);
        [self addMultiplicationNavigationToStack:stack];
        [stack addArrangedSubview:[self writtenMultiplicationWithOnes:ones tens:tens]];
        text = [self multiplicationStepsWithOnes:ones tens:tens];
        self.multiplicationSteps = [text componentsSeparatedByString:@"\n"];
    } else {
        self.concept = [self makeVisual];
        if (self.concept) [stack addArrangedSubview:self.concept];
        text = self.wordProblem ? self.wordProblem.workedExplanationText : [self arithmeticExplanation];
    }
    self.explanation = [self label:text size:23 weight:UIFontWeightSemibold];
    self.explanation.accessibilityIdentifier = @"explanation.steps";
    [stack addArrangedSubview:self.explanation];

    if (self.concept) [stack addArrangedSubview:[self button:@"再看一次" color:ChildUI.lavender
        identifier:@"explanation.replay" action:@selector(replay)]];
    [stack addArrangedSubview:[self button:@"朗讀做法" color:ChildUI.skyBlue identifier:nil action:@selector(speak)]];
}

- (void)setupTenFrameTeachingWithVerticalButton:(ChildButton *)vertical {
    self.tenFrameTeaching.delegate = self;
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    NSLayoutYAxisAnchor *top = safe.topAnchor;
    CGFloat spacing = 12;
    if (vertical) {
        vertical.translatesAutoresizingMaskIntoConstraints = NO;
        vertical.titleLabel.font = [ChildUI scaledRoundedFontOfSize:18 weight:UIFontWeightSemibold
            textStyle:UIFontTextStyleBody maximumPointSize:22];
        vertical.titleLabel.adjustsFontForContentSizeCategory = YES;
        [self.view addSubview:vertical];
        [NSLayoutConstraint activateConstraints:@[
            [vertical.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],
            [vertical.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:20],
            [vertical.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-20],
        ]];
        top = vertical.bottomAnchor;
        spacing = 8;
    }
    ChildMountView(self.tenFrameTeaching, self.view, top, safe, NSDirectionalEdgeInsetsMake(spacing, 8, 8, 8));
    [self.view sendSubviewToBack:self.tenFrameTeaching];
}

- (void)lessonIntroDidFinish:(LessonIntroView *)introView { [self close]; }

- (ChildButton *)multiplicationArrow:(NSString *)symbol label:(NSString *)label identifier:(NSString *)identifier {
    ChildButton *button = [ChildButton buttonWithTitle:@"" backgroundColor:UIColor.whiteColor identifier:identifier
        target:self action:@selector(moveMultiplicationStep:)];
    [button setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    button.tintColor = ChildUI.brownText;
    button.accessibilityLabel = label;
    [button.widthAnchor constraintEqualToConstant:52].active = YES;
    ChildConstraintWithPriority([button.heightAnchor constraintGreaterThanOrEqualToConstant:52], 999).active = YES;
    return button;
}

- (void)addMultiplicationNavigationToStack:(UIStackView *)stack {
    self.multiplicationStep = NSNotFound;
    self.multiplicationModeButton = [self button:@"一步一步看" color:ChildUI.skyBlue
        identifier:@"multiplication.steps.mode" action:@selector(toggleMultiplicationMode)];
    [stack addArrangedSubview:self.multiplicationModeButton];
    self.multiplicationPrevious = [self multiplicationArrow:@"chevron.backward" label:@"上一步" identifier:@"multiplication.steps.previous"];
    self.multiplicationNext = [self multiplicationArrow:@"chevron.forward" label:@"下一步" identifier:@"multiplication.steps.next"];
    self.multiplicationProgress = [self label:nil size:18 weight:UIFontWeightSemibold];
    self.multiplicationProgress.accessibilityIdentifier = @"multiplication.steps.progress";
    self.multiplicationProgress.textAlignment = NSTextAlignmentCenter;
    self.multiplicationNavigation = ChildStack(@[self.multiplicationPrevious, self.multiplicationProgress, self.multiplicationNext],
        UILayoutConstraintAxisHorizontal, 8);
    self.multiplicationNavigation.alignment = UIStackViewAlignmentCenter;
    self.multiplicationNavigation.hidden = YES;
    [stack addArrangedSubview:self.multiplicationNavigation];
    [stack setCustomSpacing:8 afterView:self.multiplicationModeButton];
}

- (void)toggleMultiplicationMode {
    self.multiplicationStep = self.multiplicationStep == NSNotFound ? 0 : NSNotFound;
    [self updateMultiplicationStep];
}

- (void)moveMultiplicationStep:(UIButton *)sender {
    if (self.multiplicationStep == NSNotFound || !sender.enabled) return;
    self.multiplicationStep = sender == self.multiplicationNext ? self.multiplicationStep + 1 : self.multiplicationStep - 1;
    [self updateMultiplicationStep];
}

- (void)updateMultiplicationStep {
    [SpeechManager.sharedInstance stop];
    NSUInteger step = self.multiplicationStep, count = self.multiplicationSteps.count;
    BOOL guided = step != NSNotFound;
    [self.multiplicationModeButton setTitle:guided ? @"看完整做法" : @"一步一步看" forState:UIControlStateNormal];
    self.multiplicationNavigation.hidden = !guided;
    NSDictionary<NSNumber *, UILabel *> *rows = self.multiplicationRows;
    for (NSNumber *key in rows) {
        UILabel *row = rows[key];
        row.alpha = 1;
        if (key.unsignedIntegerValue != MultiplicationCarry && row.attributedText) {
            NSString *plain = row.text;
            row.attributedText = nil;
            row.text = plain;
        }
    }
    if (!guided) {
        self.explanation.text = [self.multiplicationSteps componentsJoinedByString:@"\n"];
        return;
    }
    self.multiplicationPrevious.enabled = step > 0;
    self.multiplicationNext.enabled = step + 1 < count;
    self.multiplicationPrevious.alpha = self.multiplicationPrevious.enabled ? 1 : 0.45;
    self.multiplicationNext.alpha = self.multiplicationNext.enabled ? 1 : 0.45;
    self.multiplicationProgress.text = [NSString stringWithFormat:@"第 %lu 步，共 %lu 步", (unsigned long)step + 1, (unsigned long)count];
    self.explanation.text = self.multiplicationSteps[step];
    UIColor *highlight = [ChildUI.eggYolk colorWithAlphaComponent:0.5];
    UILabel *answer = rows[@(MultiplicationResult)];
    UILabel *operand = rows[@(rows[@(MultiplicationTens)] ? MultiplicationSecond : MultiplicationFirst)];
    if (step < 2) MarkMultiplicationText(operand, NSMakeRange(operand.text.length - 1 - step, 1), NSBackgroundColorAttributeName, highlight);
    if (rows[@(MultiplicationTens)]) {
        rows[@(MultiplicationTens)].alpha = step >= 1;
        rows[@(MultiplicationSumRule)].alpha = answer.alpha = step >= 2;
        UILabel *focused = step == 0 ? rows[@(MultiplicationOnes)] : step == 1 ? rows[@(MultiplicationTens)] : answer;
        MarkMultiplicationText(focused, NSMakeRange(0, focused.text.length), NSBackgroundColorAttributeName, highlight);
    } else if (step == 0) {
        NSUInteger leading = answer.text.length - 1;
        MarkMultiplicationText(answer, NSMakeRange(0, leading), NSForegroundColorAttributeName, UIColor.clearColor);
        MarkMultiplicationText(answer, NSMakeRange(leading, 1), NSBackgroundColorAttributeName, highlight);
    } else {
        NSUInteger length = answer.text.length - (step == 1);
        MarkMultiplicationText(answer, NSMakeRange(0, length), NSBackgroundColorAttributeName, highlight);
    }
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, self.explanation.text);
}

- (UIStackView *)writtenMultiplicationWithOnes:(WrittenProductRow)ones tens:(WrittenProductRow)tens {
    long first = self.problem.number1;
    long second = self.problem.number2;
    UIStackView *work = ChildStack(@[], UILayoutConstraintAxisVertical, 0);
    work.alignment = UIStackViewAlignmentCenter;
    work.layoutMarginsRelativeArrangement = YES;
    work.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(12, 16, 12, 16);
    work.backgroundColor = UIColor.whiteColor;
    work.layer.cornerRadius = 20;
    work.accessibilityIdentifier = @"multiplication.work";
    work.accessibilityElementsHidden = YES;
    long carry = tens.factor ? 0 : ones.units.carry;
    NSString *texts[] = {
        [MultiplicationCarry] = carry ? [NSString stringWithFormat:@"%ld0", carry] : nil,
        [MultiplicationFirst] = [NSString stringWithFormat:@"%ld", first],
        [MultiplicationSecond] = [NSString stringWithFormat:@"× %ld", second],
        [MultiplicationRule] = @"",
        [MultiplicationOnes] = tens.factor ? @(ones.product).stringValue : nil,
        [MultiplicationTens] = tens.factor ? [NSString stringWithFormat:@"+ %lu", (unsigned long)tens.product] : nil,
        [MultiplicationSumRule] = tens.factor ? @"" : nil,
        [MultiplicationResult] = @(self.problem.answer).stringValue,
    };
    UIFont *font = [ChildUI scaledRoundedMonoFontOfSize:30 weight:UIFontWeightSemibold
        textStyle:UIFontTextStyleTitle2 maximumPointSize:39];
    NSMutableDictionary<NSNumber *, UILabel *> *rows = [NSMutableDictionary dictionary];
    for (NSUInteger index = 0; index < sizeof(texts) / sizeof(*texts); index++) {
        NSString *text = texts[index];
        if (!text) continue;
        UILabel *row = [[UILabel alloc] init];
        row.textColor = ChildUI.brownText;
        row.textAlignment = NSTextAlignmentRight;
        row.font = font;
        row.adjustsFontForContentSizeCategory = YES;
        row.text = text;
        if (index == MultiplicationCarry) {
            row.textColor = ChildUI.calmGreen;
            MarkMultiplicationText(row, NSMakeRange(text.length - 1, 1), NSForegroundColorAttributeName, UIColor.clearColor);
        }
        rows[@(index)] = row;
        [work addArrangedSubview:row];
        [row.widthAnchor constraintEqualToConstant:168].active = YES;
        if (!text.length) {
            row.backgroundColor = [ChildUI.brownText colorWithAlphaComponent:0.3];
            [row.heightAnchor constraintEqualToConstant:2].active = YES;
        }
    }
    self.multiplicationRows = rows;
    return work;
}

- (NSString *)multiplicationStepsWithOnes:(WrittenProductRow)ones tens:(WrittenProductRow)tens {
    long first = self.problem.number1;
    long second = self.problem.number2;
    long product = self.problem.answer;
    if (tens.factor) {
        return [NSString stringWithFormat:@"先乘個位，%ld × %ld = %ld。\n再乘十位，%ld 個十是 %ld，%ld × %ld = %ld。這一列從十位寫起，個位補 0。\n最後把兩列相加，得到 %ld。",
                first, (long)ones.factor, (long)ones.product, (long)tens.factor / 10, (long)tens.factor, first,
                (long)tens.factor, (long)tens.product, product];
    }
    long carry = ones.units.carry;
    NSString *carrying = carry ? [NSString stringWithFormat:@"，向十位進 %ld", carry] : @"";
    NSString *addition = carry ? [NSString stringWithFormat:@"，加上進位的 %ld 個十", carry] : @"";
    NSString *hundreds = product >= 100 ? [NSString stringWithFormat:@"換成 %ld 個百和 %ld 個十。", product / 100, product / 10 % 10] : @"";
    return [NSString stringWithFormat:@"先算個位，%ld × %ld = %ld，個位寫 %ld%@。\n再算十位，%ld 個十乘 %ld%@，得到 %ld 個十。%@\n答案是 %ld。",
            first % 10, second, (long)ones.units.total, (long)ones.units.digit, carrying, first / 10, second,
            addition, product / 10, hundreds, product];
}

- (MathConceptView *)makeVisual {
    WordProblem *word = self.wordProblem;
    if (word && (word.operator2 || word.missingAddend || word.missingSubtrahend || word.missingMinuend)) return nil;
    // A numerical bridge does not preserve the story's grouping meaning.
    // Sharing among four children is NOT the same picture as four per bag.
    // Keep the exact worked text until templates explicitly supply that meaning.
    if (word && ([word.operatorSymbol isEqualToString:@"×"] || [word.operatorSymbol isEqualToString:@"÷"])) return nil;
    MathConceptView *concept = [[MathConceptView alloc] initWithFrame:CGRectZero];
    BOOL configured = word.isFractionAnswer
        ? [concept configureWithNumerator:word.answerNumerator denominator:word.answerDenominator]
        : [concept configureWithNumber1:self.problem.number1 number2:self.problem.number2
                              operator:self.problem.operatorSymbol answer:self.problem.answer remainder:word.remainder];
    return configured ? concept : nil;
}

- (NSString *)arithmeticExplanation {
    ArithmeticProblem *p = self.problem;
    NSString *op = ArithmeticOperatorGlyph(p.operatorSymbol);
    NSString *equation = ArithmeticEquation(p.number1, op, p.number2, @(p.answer).stringValue);
    if ([op isEqualToString:@"÷"] && p.number2 > 0) {
        NSInteger remainder = p.number1 % p.number2;
        NSString *suffix = remainder ? [NSString stringWithFormat:@" 餘 %ld", (long)remainder] : @"";
        NSString *addition = remainder ? [NSString stringWithFormat:@" + %ld", (long)remainder] : @"";
        return [NSString stringWithFormat:@"%@%@\n檢查看看：%ld × %ld%@ = %ld", equation, suffix,
            (long)p.answer, (long)p.number2, addition, (long)p.number1];
    }
    if ([op isEqualToString:@"×"]) return [NSString stringWithFormat:@"每組 %ld 個，有 %ld 組。\n%@",
        (long)p.number1, (long)p.number2, equation];
    return [NSString stringWithFormat:@"%@\n%@", equation,
        [op isEqualToString:@"+"] ? @"把兩邊合起來，看看一共有多少。" : @"從原來的數量拿走一些，看看還剩多少。"];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
#if DEBUG
    if (self.helpPresentationObservation) self.helpPresentationObservation(self, @"explanation-viewDidAppear");
#endif
    if (self.tenFrameTeaching) [self.tenFrameTeaching play];
    else if (self.concept) [self replay];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, self.heading);
}
- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
    [self.tenFrameTeaching reframeSelectedSceneAfterTransition:coordinator];
}
- (void)replay {
    [self.view layoutIfNeeded];
    [self.concept setNeedsDisplay];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, self.concept.accessibilityLabel);
}
- (void)showVerticalTeaching {
    if (!self.verticalSequence || self.presentedViewController) return;
    [SpeechManager.sharedInstance stop];
    [self.tenFrameTeaching stopPlayback];
    VerticalTeachingViewController *teaching = [[VerticalTeachingViewController alloc]
        initWithSequence:self.verticalSequence wordProblem:self.wordProblem];
    __weak typeof(self) weakSelf = self;
    teaching.returnToQuestion = ^{
        // The button promises the question, not another layer of help.
        [weakSelf.presentingViewController dismissViewControllerAnimated:YES completion:nil];
    };
    [self presentViewController:teaching animated:YES completion:nil];
}
- (void)speak { [SpeechManager.sharedInstance speak:self.tenFrameTeaching ? self.tenFrameTeaching.currentNarration : self.explanation.text]; }
- (void)close {
    if (self.closing) return;
    self.closing = YES;
    [self.tenFrameTeaching stopPlayback];
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
#if DEBUG
    if (self.helpPresentationObservation) self.helpPresentationObservation(self, @"explanation-viewWillDisappear");
#endif
    [SpeechManager.sharedInstance stop];
    [self.tenFrameTeaching stopPlayback];
}
#if DEBUG
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.helpPresentationObservation) self.helpPresentationObservation(self, @"explanation-viewDidDisappear");
}
#endif
@end
