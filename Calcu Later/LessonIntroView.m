#import "LessonIntroView.h"
#import "Lesson.h"
#import "ArithmeticProblem.h"
#import "SpeechManager.h"
#import "ChildUIKit.h"
#import "SoundManager.h"
#import <math.h>
#import <stddef.h>
#import <QuartzCore/QuartzCore.h>
#import "TeachingMotion.h"
#import "TeachingBoardDrawing.h"

@interface CLIntroStageView : UIView
@property (nonatomic, copy) void (^sceneResized)(void);
@property (nonatomic) CGSize lastLaidOutSize;
@property (nonatomic) CGRect requiredActionBounds;
@end

@implementation CLIntroStageView
- (CGRect)accessibilityFrame {
    if (!CGRectIsEmpty(self.requiredActionBounds) && !CGRectIsNull(self.requiredActionBounds)) {
        return UIAccessibilityConvertFrameToScreenCoordinates(self.requiredActionBounds, self);
    }
    return [super accessibilityFrame];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    if (CGSizeEqualToSize(self.lastLaidOutSize, self.bounds.size)) return;
    self.lastLaidOutSize = self.bounds.size;
    self.sceneResized();
}
@end

@interface CLIntroMark : UIView
@property (nonatomic) NSInteger capacity;
@property (nonatomic, strong, readonly) UIColor *fillColor;
@property (nonatomic, readonly) BOOL crossedOut;
@property (nonatomic, readonly) BOOL selectedForTen;
- (void)showColor:(UIColor *)color crossedOut:(BOOL)crossedOut selectedForTen:(BOOL)selectedForTen;
@end

static CGPoint IntroCellCenter(CGRect frame, NSInteger capacity, NSInteger index) {
    CGFloat cellWidth = frame.size.width / 5, cellHeight = frame.size.height / (capacity == 10 ? 2 : 1);
    return CGPointMake(frame.origin.x + (index % 5 + 0.5) * cellWidth,
                       frame.origin.y + (index / 5 + 0.5) * cellHeight);
}

@implementation CLIntroMark
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.contentMode = UIViewContentModeRedraw;
        self.backgroundColor = UIColor.clearColor;
        self.opaque = self.isAccessibilityElement = self.userInteractionEnabled = NO;
    }
    return self;
}
- (void)setCapacity:(NSInteger)capacity {
    if (_capacity == capacity) return;
    _capacity = capacity;
    [self setNeedsDisplay];
}
- (void)showColor:(UIColor *)color crossedOut:(BOOL)crossedOut selectedForTen:(BOOL)selectedForTen {
    if (_crossedOut == crossedOut && _selectedForTen == selectedForTen && [_fillColor isEqual:color]) return;
    _fillColor = color;
    _crossedOut = crossedOut;
    _selectedForTen = selectedForTen;
    [self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect {
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGRect bounds = self.bounds;
    CGFloat width = bounds.size.width, height = bounds.size.height;
    if (self.capacity) {
        [[ChildUI.brownText colorWithAlphaComponent:0.25] setStroke];
        CGContextSetLineWidth(context, 2);
        CGContextAddPath(context, [UIBezierPath bezierPathWithRoundedRect:CGRectInset(bounds, 1, 1) cornerRadius:12].CGPath);
        CGContextStrokePath(context);
        CGContextSetLineWidth(context, 1);
        for (NSInteger column = 1; column < 5; column++) {
            CGFloat x = column * width / 5;
            TeachingAddLine(context, x, 2, x, height - 2);
        }
        if (self.capacity == 10) TeachingAddLine(context, 2, height / 2, width - 2, height / 2);
        CGContextStrokePath(context);
        return;
    }
    [(self.crossedOut ? ChildUI.creamBackground : self.fillColor) setFill];
    [ChildUI.brownText setStroke];
    CGContextSetLineWidth(context, 1.4);
    CGContextAddEllipseInRect(context, CGRectInset(bounds, 2, 2));
    CGContextDrawPath(context, kCGPathFillStroke);
    if (self.selectedForTen) CGContextStrokeEllipseInRect(context, CGRectInset(bounds, 5, 5));
    if (self.crossedOut) {
        CGContextSetLineWidth(context, 2.2);
        TeachingAddLine(context, 4, height - 4, width - 4, 4);
        CGContextStrokePath(context);
    }
}
@end

typedef struct {
    CGFloat width, height, minimumWidth;
} CLIntroActionTitle;

@interface CLIntroActionButton : ChildButton
@property (nonatomic) BOOL requiresCompactSymbol;
@property (nonatomic, readonly) CLIntroActionTitle actionTitle;
@end
@implementation CLIntroActionButton {
    UIFont *_actionFont;
    UIFont *_measuredFont;
    NSString *_measuredTitle;
    CLIntroActionTitle _actionTitle;
}
+ (instancetype)buttonWithTitle:(NSString *)title backgroundColor:(UIColor *)color {
    CLIntroActionButton *button = [super buttonWithTitle:title backgroundColor:color];
    button.tintColor = ChildUI.brownText;
    [button updateTitleFont];
    button.titleLabel.adjustsFontForContentSizeCategory = YES;
    button.titleLabel.textAlignment = NSTextAlignmentCenter;
    button.titleLabel.adjustsFontSizeToFitWidth = NO;
    button.titleLabel.minimumScaleFactor = 0;
    [button registerForTraitChanges:@[UITraitPreferredContentSizeCategory.class] withAction:@selector(updateTitleFont)];
    return button;
}
- (void)setRequiresCompactSymbol:(BOOL)requiresCompactSymbol {
    if (_requiresCompactSymbol == requiresCompactSymbol) return;
    _requiresCompactSymbol = requiresCompactSymbol;
    [self setNeedsLayout];
}
- (CLIntroActionTitle)actionTitle {
    UIFont *displayFont = self.titleLabel.font;
    NSString *title = self.currentTitle ?: @"";
    if (![_measuredTitle isEqualToString:title] || ![_measuredFont isEqual:displayFont]) {
        CGFloat width = [title sizeWithAttributes:@{NSFontAttributeName:displayFont}].width;
        CGFloat fitWidth = [_actionFont isEqual:displayFont] ? width : [title sizeWithAttributes:@{NSFontAttributeName:_actionFont}].width;
        _actionTitle = (CLIntroActionTitle){width, displayFont.lineHeight, title.length ? ceil(fitWidth) + 16 : CGFLOAT_MAX};
        _measuredTitle = title;
        _measuredFont = displayFont;
    }
    return _actionTitle;
}
- (BOOL)showsSymbolAtWidth:(CGFloat)width {
    return self.requiresCompactSymbol || self.actionTitle.minimumWidth > width;
}
- (CGRect)titleRectForContentRect:(CGRect)contentRect {
    if (!self.currentImage) return [super titleRectForContentRect:contentRect];
    return [self showsSymbolAtWidth:contentRect.size.width] ? CGRectZero : CGRectInset(contentRect, 8, 8);
}
- (CGRect)imageRectForContentRect:(CGRect)contentRect {
    if (!self.currentImage || ![self showsSymbolAtWidth:contentRect.size.width]) return CGRectZero;
    return CGRectMake(CGRectGetMidX(contentRect) - 12, CGRectGetMidY(contentRect) - 12, 24, 24);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    BOOL symbol = self.currentImage && [self showsSymbolAtWidth:self.bounds.size.width];
    self.titleLabel.hidden = symbol;
    self.imageView.hidden = !symbol;
}
- (void)updateTitleFont {
    _actionFont = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody]
        scaledFontForFont:[ChildUI roundedFontOfSize:18 weight:UIFontWeightBold] compatibleWithTraitCollection:self.traitCollection];
    self.titleLabel.font = _actionFont;
    _measuredFont = nil;
    [self invalidateIntrinsicContentSize];
    [self setNeedsLayout];
}
@end

typedef struct {
    NSInteger dotIndex;
    CGPoint from, to;
    NSTimeInterval start, duration;
} CLIntroTransferLeg;

typedef struct {
    CGRect bounds;
    NSUInteger count;
    CLIntroTransferLeg legs[32];
} CLIntroTransferPlan;

static const CGFloat CLIntroCompactSourceY = 184;
static const CGFloat CLIntroAnnotationHeight = 30;
static const CGFloat CLIntroCompactAnnotationGap = 2;
static const NSTimeInterval CLIntroTransferMoveDuration = 0.70;
static const NSTimeInterval CLIntroTransferPauseDuration = 0.12;

static UIImage *TeachingSymbol(NSString *name) {
    return [UIImage systemImageNamed:name withConfiguration:
        [UIImageSymbolConfiguration configurationWithPointSize:24 weight:UIImageSymbolWeightSemibold]];
}

typedef struct {
    CGRect counters;
    CGRect frames;
    CGRect scene;
    NSInteger first, second, crossed;
} CLIntroSnapshot;

enum { CLIntroBeforeFirstStep = -1, CLIntroMaximumStepCount = 5 };

typedef struct {
    __strong NSArray<NSString *> *narration;
    __strong NSArray<NSString *> *firstCounts;
    __strong NSArray<NSString *> *secondCounts;
} CLIntroLessonText;

static CLIntroLessonText LessonText(LessonKind kind, NSInteger a, NSInteger b, NSInteger answer) {
    NSString *start = [NSString stringWithFormat:@"先有 %ld", (long)a];
    NSString *incoming = [NSString stringWithFormat:@"再加 %ld", (long)b];
    switch (kind) {
        case LessonKindAddSimple: {
            NSString *sum = [NSString stringWithFormat:@"%ld + %ld，一共 %ld", (long)a, (long)b, (long)answer];
            return (CLIntroLessonText){
                @[[NSString stringWithFormat:@"先數一數，有 %ld 個點點。", (long)a],
                  [NSString stringWithFormat:@"再放進 %ld 個藍色點點。", (long)b], @"把兩邊合起來，一格放一個。",
                  [NSString stringWithFormat:@"一共 %ld 個！換你試試看。", (long)answer]],
                @[start, start, sum, sum], @[incoming, incoming, incoming, incoming]
            };
        }
        case LessonKindSubSimple:
            return (CLIntroLessonText){
                @[@"先數一數，這裡有 7 個點點。", @"劃掉 3 個，表示要拿走 3 個。", @"把劃掉的拿走，再數留下的。", @"剩下 4 個，所以 7 − 3 = 4。"],
                @[@"原來有 7", @"原來有 7", @"拿走 3，剩下 4", @"拿走 3，剩下 4"], @[incoming, incoming, incoming, incoming]
            };
        case LessonKindMakeTen: {
            NSInteger need = 10 - a, rest = b - need;
            NSString *space = [NSString stringWithFormat:@"%ld，還差 %ld 就滿十格", (long)a, (long)need];
            NSString *ten = [NSString stringWithFormat:@"%ld + %ld = 10", (long)a, (long)need];
            NSString *split = [NSString stringWithFormat:@"%ld 拆成 %ld 和 %ld", (long)b, (long)need, (long)rest];
            NSString *remaining = [NSString stringWithFormat:@"留下 %ld", (long)rest];
            return (CLIntroLessonText){
                @[[NSString stringWithFormat:@"%ld 還差 %ld，就能填滿十格。", (long)a, (long)need],
                  [NSString stringWithFormat:@"再加 %ld 個，一起數一數。要拿幾個去補十呢？", (long)b],
                  [NSString stringWithFormat:@"把 %ld 拆成 %ld 和 %ld。有雙圈的 %ld 個要去補十，其餘 %ld 個留下。", (long)b, (long)need, (long)rest, (long)need, (long)rest],
                  [NSString stringWithFormat:@"把 %ld 個移到空格，%ld + %ld = 10。留下的 %ld 個還在。", (long)need, (long)a, (long)need, (long)rest],
                  [NSString stringWithFormat:@"10 加留下的 %ld，10 + %ld = %ld！", (long)rest, (long)rest, (long)answer]],
                @[space, space, space, ten, ten], @[incoming, incoming, split, remaining, remaining]
            };
        }
        case LessonKindBreakTen: {
            NSInteger ones = a % 10, left = 10 - b;
            NSString *difference = [NSString stringWithFormat:@"10 − %ld = %ld", (long)b, (long)left];
            NSString *kept = [NSString stringWithFormat:@"原本的 %ld，留著不動", (long)ones];
            return (CLIntroLessonText){
                @[[NSString stringWithFormat:@"先把 %ld 拆成 10 和 %ld。原本的 %ld 個不夠拿走 %ld 個，可以先留著，從 10 裡拿走 %ld 個。", (long)a, (long)ones, (long)ones, (long)b, (long)b],
                  [NSString stringWithFormat:@"從 10 裡劃掉 %ld 個，原本的 %ld 個留著。", (long)b, (long)ones],
                  [NSString stringWithFormat:@"只拿走劃掉的 %ld 個。10 − %ld = %ld，原本的 %ld 個不動。", (long)b, (long)b, (long)left, (long)ones],
                  [NSString stringWithFormat:@"留下的 %ld 加原本的 %ld，%ld + %ld = %ld！", (long)left, (long)ones, (long)left, (long)ones, (long)answer]],
                @[@"先看這 10 個", @"先看這 10 個", difference, difference], @[kept, kept, kept, kept]
            };
        }
        default:
            [NSException raise:NSInvalidArgumentException format:@"Unsupported ten-frame lesson kind %ld", (long)kind];
            __builtin_unreachable();
    }
}

@interface LessonIntroView () <UIScrollViewDelegate>
@property (nonatomic) LessonKind lessonKind;
@property (nonatomic) NSInteger a;
@property (nonatomic) NSInteger b;
@property (nonatomic) NSInteger answer;
@property (nonatomic) BOOL currentProblem;
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) NSLayoutConstraint *scrollBottomSpacing;
@property (nonatomic, strong) UILabel *headerLabel;
@property (nonatomic, strong) UILabel *progressLabel;
@property (nonatomic, strong) UILabel *problemLabel;
@property (nonatomic, strong) CLIntroStageView *stage;
@property (nonatomic, strong) NSLayoutConstraint *stageHeight;
@property (nonatomic, strong) UILabel *narration;
@property (nonatomic, strong) UILabel *visibilityInstruction;
@property (nonatomic, strong) UIStackView *buttonStack;
@property (nonatomic, strong) NSLayoutConstraint *buttonStackHeight;
@property (nonatomic, strong) CLIntroActionButton *previousButton;
@property (nonatomic, strong) CLIntroActionButton *nextButton;
@property (nonatomic, strong) CLIntroActionButton *replayButton;
@property (nonatomic, strong) CLIntroActionButton *startButton;
@property (nonatomic, strong) ChildButton *readButton;
@property (nonatomic, strong) NSLayoutConstraint *readButtonHeight;
@property (nonatomic, strong) CLIntroActionButton *pinnedReadButton;
@property (nonatomic, copy) NSArray<CLIntroActionButton *> *footerActions;
@property (nonatomic, strong) CLIntroMark *firstFrame;
@property (nonatomic, strong) CLIntroMark *secondFrame;
@property (nonatomic, strong) UILabel *firstCountLabel;
@property (nonatomic, strong) UILabel *secondCountLabel;
@property (nonatomic, strong) NSMutableArray<CLIntroMark *> *dots;
@property (nonatomic, strong, nullable) UIViewPropertyAnimator *stepAnimator;
@property (nonatomic) LessonIntroPlaybackState playbackState;
@property (nonatomic) NSUInteger playbackGeneration;
@property (nonatomic) NSInteger playbackStepIndex;
@property (nonatomic) CGRect requiredActionBounds;
@property (nonatomic, strong, nullable) CADisplayLink *visibilityDisplayLink;
@property (nonatomic) BOOL finished;
@property (nonatomic) BOOL hasPresentedInitialScene;
@property (nonatomic) NSInteger step;
@property (nonatomic) NSInteger textStep;
@property (nonatomic) CGSize lastBoundsSize;
@property (nonatomic, copy) NSData *transferPlan;
- (BOOL)prepareStageDots;
- (void)settleStageAfterLayout;
- (void)validatePlaybackVisibility;
- (SpeechManager *)speechManager;
@end

@implementation LessonIntroView {
    CLIntroLessonText _lessonText;
    CLIntroSnapshot _snapshot;
    CLIntroSnapshot _stepSnapshots[CLIntroMaximumStepCount - CLIntroBeforeFirstStep];
    CGFloat _snapshotWidth;
    NSUInteger _availableSnapshots;
    UIFont *_measuredReadFont;
    CGFloat _measuredReadWidth;
}

+ (BOOL)supportsProblem:(ArithmeticProblem *)problem lesson:(Lesson *)lesson {
    if (!problem || !lesson || problem.isMultiStep) return NO;
    NSInteger a = problem.number1, b = problem.number2;
    if (b < 1 || b > 9) return NO;
    ArithmeticOperation operation = ArithmeticOperationForSymbol(problem.operatorSymbol);
    if (lesson.kind == LessonKindMakeTen) return a >= 2 && a <= 9 && a + b > 10
        && operation == ArithmeticOperationAdd && problem.answer == a + b;
    return lesson.kind == LessonKindBreakTen && operation == ArithmeticOperationSubtract
        && a >= 11 && a <= 18 && b > a % 10 && problem.answer == a - b;
}

- (instancetype)initWithProblem:(ArithmeticProblem *)problem lesson:(Lesson *)lesson {
    if (![LessonIntroView supportsProblem:problem lesson:lesson]) return nil;
    return [self initWithLessonKind:lesson.kind first:problem.number1 second:problem.number2 currentProblem:YES];
}

- (instancetype)initWithLesson:(Lesson *)lesson {
    static const NSInteger examples[][2] = {
        [LessonKindAddSimple] = {4, 5},
        [LessonKindSubSimple] = {7, 3},
        [LessonKindMakeTen] = {8, 5},
        [LessonKindBreakTen] = {12, 5},
    };
    LessonKind kind = lesson.kind;
    if (kind < LessonKindAddSimple || kind > LessonKindBreakTen) return nil;
    BOOL first = kind == LessonKindAddSimple && [lesson.lessonID isEqualToString:@"L1"];
    return [self initWithLessonKind:kind first:first ? 2 : examples[kind][0] second:first ? 3 : examples[kind][1] currentProblem:NO];
}

- (instancetype)initWithLessonKind:(LessonKind)kind first:(NSInteger)a second:(NSInteger)b currentProblem:(BOOL)currentProblem {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _lessonKind = kind;
    _a = a;
    _b = b;
    _answer = [self isAddition] ? a + b : a - b;
    _currentProblem = currentProblem;
    _lessonText = LessonText(kind, a, b, _answer);
    _dots = [NSMutableArray array];
    _textStep = NSIntegerMin;
    self.backgroundColor = ChildUI.creamBackground;
    self.layer.cornerRadius = 28;
    [ChildUI applySoftShadowOnLayer:self.layer];
    [self setupUI];
    TeachingObservePlayback(self, @selector(applicationWillResignActive:), @selector(motionPreferenceChanged:), NULL, NO);
    [self registerForTraitChanges:@[UITraitPreferredContentSizeCategory.class] withAction:@selector(setNeedsLayout)];
    return self;
}

- (void)dealloc {
    [_visibilityDisplayLink invalidate];
    if (_stepAnimator.state == UIViewAnimatingStateActive) [_stepAnimator stopAnimation:YES];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (BOOL)isAddition { return self.lessonKind == LessonKindAddSimple || self.lessonKind == LessonKindMakeTen; }
- (BOOL)isTenStrategy { return self.lessonKind == LessonKindMakeTen || self.lessonKind == LessonKindBreakTen; }
- (NSInteger)currentStepIndex { return self.step; }
- (NSInteger)numberOfSteps { return _lessonText.narration.count; }
- (NSInteger)lastStep { return self.numberOfSteps - 1; }
- (NSString *)currentNarration { return self.narration.text ?: @""; }
- (NSString *)currentSpokenNarration {
    if (![self isTenStrategy]) return self.currentNarration;
    return [NSString stringWithFormat:@"原來的題目是 %ld %@ %ld。%@",
        (long)self.a, [self isAddition] ? @"加" : @"減", (long)self.b, self.currentNarration];
}

- (UILabel *)labelWithFont:(UIFont *)font identifier:(NSString *)identifier lines:(NSInteger)lines {
    UILabel *label = [ChildWrappingLabel labelWithFont:font text:nil];
    label.adjustsFontForContentSizeCategory = lines != 1;
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = lines;
    label.accessibilityIdentifier = identifier;
    return label;
}

- (UILabel *)labelWithSize:(CGFloat)size weight:(UIFontWeight)weight identifier:(NSString *)identifier {
    return [self labelWithFont:[ChildUI scaledRoundedFontOfSize:size weight:weight textStyle:UIFontTextStyleBody
        maximumPointSize:size * 1.65] identifier:identifier lines:0];
}

- (CLIntroActionButton *)lessonButton:(NSString *)title color:(UIColor *)color symbol:(NSString *)symbol
    action:(SEL)action identifier:(NSString *)identifier {
    CLIntroActionButton *button = [CLIntroActionButton buttonWithTitle:title backgroundColor:color identifier:identifier target:self action:action];
    if (symbol) {
        [button setImage:TeachingSymbol(symbol) forState:UIControlStateNormal];
        button.imageView.contentMode = UIViewContentModeScaleAspectFit;
        button.showsLargeContentViewer = YES;
        button.largeContentTitle = title;
        [button addInteraction:[[UILargeContentViewerInteraction alloc] init]];
    } else {
        button.titleLabel.numberOfLines = 0;
        button.titleLabel.lineBreakMode = NSLineBreakByWordWrapping;
        button.contentEdgeInsets = UIEdgeInsetsMake(12, 12, 12, 12);
    }
    button.accessibilityLabel = title;
    return button;
}

- (void)setupUI {
    self.headerLabel = [self labelWithSize:20 weight:UIFontWeightSemibold identifier:nil];
    self.headerLabel.text = self.currentProblem ? @"一起看這一題" : @"先看梅西老師示範一次";
    self.headerLabel.accessibilityTraits |= UIAccessibilityTraitHeader;
    self.progressLabel = [self labelWithSize:17 weight:UIFontWeightMedium identifier:@"lessonIntro.progress"];
    self.problemLabel = [self labelWithFont:[ChildUI roundedMonoFontOfSize:48 weight:UIFontWeightBold]
        identifier:@"lessonIntro.equation" lines:1];
    self.problemLabel.adjustsFontForContentSizeCategory = YES;
    self.problemLabel.adjustsFontSizeToFitWidth = YES;
    self.problemLabel.minimumScaleFactor = 0.65;
    self.narration = [self labelWithFont:[ChildUI scaledRoundedFontOfSize:20 weight:UIFontWeightMedium
        textStyle:UIFontTextStyleBody maximumPointSize:CGFLOAT_MAX] identifier:@"lessonIntro.narration" lines:0];
    CLIntroStageView *stage = [[CLIntroStageView alloc] init];
    __weak typeof(self) weakSelf = self;
    stage.sceneResized = ^{ [weakSelf settleStageAfterLayout]; };
    self.stage = stage;
    self.stage.isAccessibilityElement = YES;
    self.stage.accessibilityIdentifier = @"lessonIntro.stage";
    self.stage.accessibilityLabel = @"一格一個的點點圖";
    self.readButton = [self lessonButton:@"聽聽這一步" color:ChildUI.skyBlue symbol:nil
        action:@selector(readCurrentStep) identifier:@"lessonIntro.read"];
    UIStackView *content = ChildStack(@[self.headerLabel, self.progressLabel, self.problemLabel, self.stage, self.narration, self.readButton],
        UILayoutConstraintAxisVertical, 12);
    self.scrollView = ChildScroll(content, @"lessonIntro.content", NSDirectionalEdgeInsetsMake(4, 16, 12, 16), 0);
    self.scrollView.delegate = self;
    self.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self addSubview:self.scrollView];
    [self.problemLabel.heightAnchor constraintEqualToConstant:62].active = YES;
    self.stageHeight = [self.stage.heightAnchor constraintEqualToConstant:[self isTenStrategy] ? 292 : 244];
    self.stageHeight.active = YES;
    self.readButtonHeight = [self.readButton.heightAnchor constraintEqualToConstant:60];
    self.readButtonHeight.active = YES;

    self.firstFrame = [[CLIntroMark alloc] initWithFrame:CGRectZero];
    self.secondFrame = [[CLIntroMark alloc] initWithFrame:CGRectZero];
    self.firstFrame.capacity = self.secondFrame.capacity = 10;
    UIFont *countFont = [ChildUI roundedFontOfSize:18 weight:UIFontWeightSemibold];
    self.firstCountLabel = [self labelWithFont:countFont identifier:nil lines:1];
    self.secondCountLabel = [self labelWithFont:countFont identifier:nil lines:1];
    for (UIView *view in @[self.firstFrame, self.secondFrame, self.firstCountLabel, self.secondCountLabel]) {
        view.isAccessibilityElement = NO;
        [self.stage addSubview:view];
    }

    self.previousButton = [self lessonButton:@"上一步" color:ChildUI.lavender symbol:@"chevron.left" action:@selector(goToPreviousStep) identifier:@"lessonIntro.previous"];
    self.previousButton.adjustsImageWhenDisabled = NO;
    self.nextButton = [self lessonButton:@"下一步" color:ChildUI.mintGreen symbol:@"chevron.right" action:@selector(goToNextStep) identifier:@"lessonIntro.next"];
    self.replayButton = [self lessonButton:@"重看這步" color:ChildUI.lavender symbol:@"arrow.counterclockwise" action:@selector(replayCurrentStep) identifier:@"lessonIntro.replay"];
    self.replayButton.accessibilityLabel = @"重看這一步";
    self.replayButton.largeContentTitle = self.replayButton.accessibilityLabel;
    self.startButton = [self lessonButton:self.currentProblem ? @"回到題目" : @"開始練習" color:ChildUI.skyBlue
        symbol:self.currentProblem ? @"arrow.uturn.backward" : @"play.fill" action:@selector(startTapped) identifier:@"lessonIntro.start"];
    self.pinnedReadButton = [self lessonButton:@"" color:ChildUI.skyBlue symbol:@"speaker.wave.2.fill"
        action:@selector(readCurrentStep) identifier:@"lessonIntro.readPinned"];
    self.pinnedReadButton.accessibilityLabel = @"聽聽這一步";
    self.pinnedReadButton.accessibilityHint = @"朗讀這一步，不會換步或移動畫面。";
    self.pinnedReadButton.largeContentTitle = self.pinnedReadButton.accessibilityLabel;
    self.footerActions = @[self.previousButton, self.nextButton, self.replayButton, self.startButton];
    UIStackView *navigation = ChildStack(@[self.previousButton, self.pinnedReadButton, self.nextButton], UILayoutConstraintAxisHorizontal, 12);
    UIStackView *actions = ChildStack(@[self.replayButton, self.startButton], UILayoutConstraintAxisHorizontal, 12);
    self.buttonStack = ChildStack(@[navigation, actions], UILayoutConstraintAxisVertical, 12);
    navigation.distribution = actions.distribution = self.buttonStack.distribution = UIStackViewDistributionFillEqually;
    self.buttonStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:self.buttonStack];
    self.buttonStackHeight = [self.buttonStack.heightAnchor constraintEqualToConstant:132];
    self.scrollBottomSpacing = [self.scrollView.bottomAnchor constraintEqualToAnchor:self.buttonStack.topAnchor constant:-12];
    [NSLayoutConstraint activateConstraints:@[
        [self.buttonStack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16],
        [self.buttonStack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16],
        [self.buttonStack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-16],
        self.buttonStackHeight,
        [self.scrollView.topAnchor constraintEqualToAnchor:self.topAnchor constant:16],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        self.scrollBottomSpacing
    ]];
    self.visibilityInstruction = [self labelWithSize:18 weight:UIFontWeightSemibold identifier:@"lessonIntro.visibilityInstruction"];
    self.visibilityInstruction.text = @"滑動看圖，前後步比一比。";
    self.visibilityInstruction.accessibilityLabel = @"滑動看圖，按喇叭聽這一步，用前後步比一比。";
    self.visibilityInstruction.backgroundColor = ChildUI.creamBackground;
    self.visibilityInstruction.layer.cornerRadius = 12;
    self.visibilityInstruction.hidden = YES;
    self.visibilityInstruction.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:self.visibilityInstruction];
    [NSLayoutConstraint activateConstraints:@[
        [self.visibilityInstruction.leadingAnchor constraintEqualToAnchor:self.scrollView.leadingAnchor constant:16],
        [self.visibilityInstruction.trailingAnchor constraintEqualToAnchor:self.scrollView.trailingAnchor constant:-16],
        [self.visibilityInstruction.bottomAnchor constraintEqualToAnchor:self.buttonStack.topAnchor constant:-8],
    ]];
    [self updateStepText];
}

#pragma mark - Layout and lifecycle

- (BOOL)usesSideBySideTenFramesAtWidth:(CGFloat)width {
    return [self isTenStrategy] && width >= 512;
}

- (void)layoutVisibilityInstruction {
    if (self.visibilityInstruction.hidden) {
        self.scrollBottomSpacing.constant = -12;
        return;
    }
    NSString *text = @"滑動看圖，前後步比一比。";
    CGFloat width = MAX(1, self.bounds.size.width - 32);
    CGFloat fullHeight = TeachingBoardTextHeight(text, self.visibilityInstruction.font, width, NO) + 8;
    CGFloat available = self.bounds.size.height - self.buttonStackHeight.constant - 44;
    if (fullHeight > MAX(0, available - 32)) text = @"滑動看圖";
    if (![self.visibilityInstruction.text isEqualToString:text]) self.visibilityInstruction.text = text;
    self.scrollBottomSpacing.constant = -20 - ceil([self.visibilityInstruction sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height);
}
- (void)layoutSubviews {
    CGFloat titleWidth = 0;
    for (CLIntroActionButton *button in self.footerActions) titleWidth = MAX(titleWidth, button.actionTitle.width);
    CGFloat footerWidth = MAX(1, self.bounds.size.width - 32);
    BOOL stackVertically = footerWidth < 4 * MAX(112, titleWidth + 24) + 36;
    CGFloat groupWidth = stackVertically ? footerWidth : (footerWidth - 12) / 2;
    CGFloat buttonHeight = 60;
    for (CLIntroActionButton *button in self.footerActions) {
        CLIntroActionTitle title = button.actionTitle;
        BOOL navigation = button == self.previousButton || button == self.nextButton;
        CGFloat width = navigation ? (groupWidth - 24) / 3 : (groupWidth - 12) / 2;
        if (title.minimumWidth <= width) buttonHeight = MAX(buttonHeight, ceil(title.height) + 24);
    }
    CGFloat footerHeight = stackVertically ? buttonHeight * 2 + 12 : buttonHeight;
    BOOL forceSymbols = footerHeight > self.bounds.size.height - 124;
    for (CLIntroActionButton *button in self.footerActions) button.requiresCompactSymbol = forceSymbols;
    if (forceSymbols) footerHeight = stackVertically ? 132 : 60;
    self.buttonStack.axis = stackVertically ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal;
    self.buttonStackHeight.constant = footerHeight;
    [self layoutVisibilityInstruction];
    CGFloat readWidth = MAX(1, self.bounds.size.width - 32 - 24);
    UIFont *readFont = self.readButton.titleLabel.font;
    if (readWidth != _measuredReadWidth || ![_measuredReadFont isEqual:readFont]) {
        _measuredReadWidth = readWidth;
        _measuredReadFont = readFont;
        self.readButtonHeight.constant = MAX(60, TeachingBoardTextHeight(self.readButton.currentTitle, readFont, readWidth, NO) + 24);
    }
    BOOL sideBySide = [self usesSideBySideTenFramesAtWidth:self.bounds.size.width - 32];
    BOOL compactMakeTen = self.lessonKind == LessonKindMakeTen && !sideBySide;
    CGFloat compactHeight = compactMakeTen
        ? CLIntroCompactSourceY + 100 + CLIntroCompactAnnotationGap + CLIntroAnnotationHeight + 4 : 292;
    self.stageHeight.constant = [self isTenStrategy] ? (sideBySide ? 138 : compactHeight) : 244;
    [super layoutSubviews];
    if (!CGSizeEqualToSize(self.lastBoundsSize, self.bounds.size)) {
        self.lastBoundsSize = self.bounds.size;
        [self stopPlayback];
    } else {
        [self validatePlaybackVisibility];
    }
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self stopPlayback];
}
- (void)setHidden:(BOOL)hidden {
    [super setHidden:hidden];
    if (hidden) [self stopPlayback];
}
- (void)setAlpha:(CGFloat)alpha {
    [super setAlpha:alpha];
    if (alpha <= 0.01) [self stopPlayback];
}
- (BOOL)inspectStageForViewport:(CGRect *)viewport requiredRect:(CGRect)rect {
    UIWindow *window = self.window;
    return window && TeachingInspectHierarchy(self.stage ?: self, window, rect, 0.5, TeachingCheckVisibility, viewport);
}

- (BOOL)isEffectivelyVisible { return [self inspectStageForViewport:NULL requiredRect:CGRectNull]; }
- (CGRect)visibleStageRect {
    CGRect viewport;
    return [self inspectStageForViewport:&viewport requiredRect:CGRectNull] ? viewport : CGRectNull;
}
- (BOOL)stageRectIsFullyVisible:(CGRect)rect {
    return !CGRectIsEmpty(rect) && !CGRectIsNull(rect) && [self inspectStageForViewport:NULL requiredRect:rect];
}
- (BOOL)isRequiredActionVisible { return [self stageRectIsFullyVisible:self.requiredActionBounds]; }
- (CGRect)requiredActionBounds { return self.stage.requiredActionBounds; }
- (void)setRequiredActionBounds:(CGRect)bounds { self.stage.requiredActionBounds = bounds; }
- (void)validatePlaybackVisibility {
    if (self.playbackState != LessonIntroPlaybackStateRunning || ![self isTenStrategy]
        || [self isRequiredActionVisible]) return;
    [self interruptPlayback];
    self.playbackState = [self isEffectivelyVisible] ? LessonIntroPlaybackStateVisibilityPaused : LessonIntroPlaybackStateCancelled;
    [self settleCurrentSceneUpdatingBounds:NO];
}
- (void)scrollViewDidScroll:(UIScrollView *)scrollView { [self validatePlaybackVisibility]; }
- (NSUInteger)activeAnimationGeneration { return self.stepAnimator ? self.playbackGeneration : 0; }
- (void)clearAnimatorTracking {
    [self.visibilityDisplayLink invalidate];
    self.visibilityDisplayLink = nil;
    self.stepAnimator = nil;
}
- (void)interruptPlayback {
    UIViewPropertyAnimator *animator = self.stepAnimator;
    [self clearAnimatorTracking];
    if (self.playbackState == LessonIntroPlaybackStateRunning) self.playbackState = LessonIntroPlaybackStateCancelled;
    if (animator.state == UIViewAnimatingStateActive) [animator stopAnimation:YES];
    [self.stage.layer removeAllAnimations];
    for (UIView *view in self.stage.subviews) [view.layer removeAllAnimations];
    [[self speechManager] stop];
}
- (void)stopPlayback {
    [self renderStepAnimated:NO frameNewStep:NO];
}
- (void)reframeSelectedSceneAfterTransition:(id<UIViewControllerTransitionCoordinator>)coordinator {
    if (![self isTenStrategy] || self.step == 0 || self.playbackState == LessonIntroPlaybackStateVisibilityPaused) return;
    [self stopPlayback];
    [coordinator animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> context) {
        if (context.isCancelled || !self.window || self.finished || self.step == 0
            || self.playbackState == LessonIntroPlaybackStateVisibilityPaused) return;
        [self.superview layoutIfNeeded];
        [self.scrollView layoutIfNeeded];
        [self frameNewStepScene:self->_snapshot.scene frames:CGRectNull counters:CGRectNull];
    }];
}
- (void)settleStageAfterLayout {
    [self interruptPlayback];
    if ([self prepareStageDots]) [self settleCurrentSceneUpdatingBounds:YES];
}
- (void)applicationWillResignActive:(NSNotification *)notification { [self stopPlayback]; }
- (BOOL)prefersReducedMotion { return UIAccessibilityIsReduceMotionEnabled(); }
- (void)motionPreferenceChanged:(NSNotification *)notification {
    BOOL wasRunning = self.playbackState == LessonIntroPlaybackStateRunning;
    [self stopPlayback];
    if (wasRunning && [self prefersReducedMotion]) {
        self.playbackState = LessonIntroPlaybackStateReducedMotion;
        [self updateStageAccessibility];
    }
}

- (void)completeStepAnimation:(UIViewPropertyAnimator *)animator generation:(NSUInteger)generation
    step:(NSInteger)step position:(UIViewAnimatingPosition)position {
    if (!animator || animator != self.stepAnimator || generation != self.playbackGeneration
        || step != self.playbackStepIndex || step != self.step
        || self.playbackState != LessonIntroPlaybackStateRunning) return;
    [self validatePlaybackVisibility];
    if (self.playbackState != LessonIntroPlaybackStateRunning) return;
    [self clearAnimatorTracking];
    self.playbackState = position == UIViewAnimatingPositionEnd
        ? LessonIntroPlaybackStateCompleted : LessonIntroPlaybackStateCancelled;
    if (position == UIViewAnimatingPositionEnd) [self updateStageAccessibility];
    else [self settleCurrentSceneUpdatingBounds:NO];
}

- (void)startStepAnimator:(UIViewPropertyAnimator *)animator {
    self.stepAnimator = animator;
    NSUInteger generation = self.playbackGeneration;
    NSInteger step = self.playbackStepIndex;
    __weak typeof(self) weakSelf = self;
    __weak UIViewPropertyAnimator *weakAnimator = animator;
    [animator addCompletion:^(UIViewAnimatingPosition position) {
        [weakSelf completeStepAnimation:weakAnimator generation:generation step:step position:position];
    }];
    if ([self isTenStrategy]) self.visibilityDisplayLink = TeachingStartDisplayLink(self, ^(id intro, __unused CADisplayLink *link) { [intro validatePlaybackVisibility]; });
    [animator startAnimation];
}

#pragma mark - Child-controlled steps

- (void)startTapped {
    if (self.finished) return;
    self.finished = YES;
    for (UIButton *button in self.footerActions) button.enabled = NO;
    self.readButton.enabled = self.pinnedReadButton.enabled = NO;
    [self showPreviousAsAvailable:NO];
    [self stopPlayback];
    [self.delegate lessonIntroDidFinish:self];
}
- (void)play {
    if (self.finished) return;
    [self setNeedsLayout];
    [self layoutIfNeeded];
    [self stopPlayback];
    if (self.hasPresentedInitialScene || ![self isTenStrategy] || ![self isEffectivelyVisible]
        || CGRectIsEmpty(self.stage.bounds) || CGRectIsEmpty(self.scrollView.bounds)) return;
    self.hasPresentedInitialScene = YES;
    if (self.step != 0) return;
    [self.scrollView layoutIfNeeded];
    [self frameNewStepScene:_snapshot.scene frames:_snapshot.frames counters:_snapshot.counters];
}
- (void)goToPreviousStep { [self navigateBy:-1]; }
- (void)goToNextStep { [self navigateBy:1]; }
- (void)replayCurrentStep { [self navigateBy:0]; }

- (void)navigateBy:(NSInteger)offset {
    NSInteger destination = self.step + offset;
    if (self.finished || destination < 0) return;
    if (destination >= self.numberOfSteps) { [self startTapped]; return; }
    if (offset) self.step = destination;
    [self renderStepAnimated:offset >= 0 frameNewStep:offset > 0];
    if (offset > 0) [SoundManager.sharedInstance play:destination == [self lastStep] ? SoundEffectCheer : SoundEffectReveal];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, self.currentSpokenNarration);
}
- (SpeechManager *)speechManager { return SpeechManager.sharedInstance; }
- (void)readCurrentStep {
    if (!self.finished) [[self speechManager] speak:self.currentSpokenNarration];
}

#pragma mark - One countable renderer

- (void)showPreviousAsAvailable:(BOOL)available {
    self.previousButton.enabled = available;
    self.previousButton.backgroundColor = available ? ChildUI.lavender : [UIColor colorWithWhite:0.90 alpha:1.0];
    if (available) [ChildUI applySoftShadowOnLayer:self.previousButton.layer];
    else self.previousButton.layer.shadowOpacity = 0;
}

- (void)updateStepText {
    if (self.textStep == self.step) return;
    self.textStep = self.step;
    BOOL last = self.step == [self lastStep];
    self.problemLabel.text = ArithmeticEquation(self.a, [self isAddition] ? @"+" : @"−", self.b, last ? @(self.answer).stringValue : @"?");
    self.progressLabel.text = [NSString stringWithFormat:@"第 %ld 小步 · 共 %ld 步 · 不用急", (long)self.step + 1, (long)self.numberOfSteps];
    [self showPreviousAsAvailable:self.step > 0 && !self.finished];
    NSString *next = last ? @"完成" : @"下一步";
    if (![self.nextButton.currentTitle isEqualToString:next]) {
        [self.nextButton setTitle:next forState:UIControlStateNormal];
        self.nextButton.accessibilityLabel = self.nextButton.largeContentTitle = next;
        [self.nextButton setImage:TeachingSymbol(last ? @"checkmark" : @"chevron.right") forState:UIControlStateNormal];
        [self setNeedsLayout];
    }
    self.firstCountLabel.text = _lessonText.firstCounts[self.step];
    self.secondCountLabel.text = _lessonText.secondCounts[self.step];
    self.narration.text = _lessonText.narration[self.step];
}

- (CLIntroSnapshot)snapshotForStep:(NSInteger)step paint:(BOOL)paint {
    CGFloat width = self.stage.bounds.size.width;
    if (_snapshotWidth != width) { _snapshotWidth = width; _availableSnapshots = 0; }
    NSUInteger slot = (NSUInteger)(step - CLIntroBeforeFirstStep);
    NSParameterAssert(slot < sizeof(_stepSnapshots) / sizeof(*_stepSnapshots));
    NSUInteger mask = 1u << slot;
    BOOL measured = (_availableSnapshots & mask) != 0;
    if (!paint && measured) return _stepSnapshots[slot];
    BOOL addition = [self isAddition], strategy = [self isTenStrategy];
    BOOL makeTen = self.lessonKind == LessonKindMakeTen, breakTen = self.lessonKind == LessonKindBreakTen;
    BOOL merged = self.lessonKind == LessonKindAddSimple && step >= 2;
    BOOL singleFrame = merged || self.lessonKind == LessonKindSubSimple;
    BOOL wide = [self usesSideBySideTenFramesAtWidth:width], compactMakeTen = makeTen && !wide;
    CGFloat frameWidth = MIN(280, wide ? (width - 32) / 2 : width - (compactMakeTen ? 48 : 8));
    CGFloat x = wide ? (width - frameWidth * 2 - 24) / 2
        : compactMakeTen ? 44 + (width - 48 - frameWidth) / 2 : (width - frameWidth) / 2;
    NSInteger firstCapacity = strategy || singleFrame ? 10 : 5, secondCapacity = strategy ? 10 : 5;
    CGRect first = strategy ? CGRectMake(x, 34, frameWidth, 100)
        : CGRectMake(x, singleFrame ? 82 : 46, frameWidth, firstCapacity == 10 ? 84 : 44);
    CGRect second = strategy ? CGRectMake(wide ? x + frameWidth + 24 : x,
        wide ? 34 : compactMakeTen ? CLIntroCompactSourceY : 188, frameWidth, 100) : CGRectMake(x, 168, frameWidth, 44);
    CGFloat labelWidth = wide ? frameWidth : width;
    CGRect firstLabel = CGRectMake(wide ? x : 0, singleFrame ? 52 : 0, labelWidth, CLIntroAnnotationHeight);
    CGRect secondLabel = CGRectMake(wide ? CGRectGetMinX(second) : 0,
        wide ? 0 : compactMakeTen ? CGRectGetMaxY(second) + CLIntroCompactAnnotationGap : strategy ? 154 : 132,
        labelWidth, CLIntroAnnotationHeight);
    BOOL showFirst = step >= 0, showSecond = showFirst && !singleFrame && (step > 0 || breakTen);
    if (paint) {
        if (!CGRectEqualToRect(self.firstFrame.frame, first) || !CGRectEqualToRect(self.secondFrame.frame, second)) {
            self.transferPlan = nil;
            self.firstFrame.frame = first;
            self.secondFrame.frame = second;
            self.firstCountLabel.frame = firstLabel;
            self.secondCountLabel.frame = secondLabel;
        }
        self.firstFrame.capacity = firstCapacity;
        self.secondFrame.capacity = secondCapacity;
        self.firstFrame.alpha = self.firstCountLabel.alpha = showFirst;
        self.secondFrame.alpha = self.secondCountLabel.alpha = showSecond;
    }
    UIColor *blue = ChildUI.skyBlue, *yellow = ChildUI.eggYolk, *green = ChildUI.mintGreen;
    UIColor *firstColor = breakTen ? blue : ChildUI.pinkAccent;
    NSInteger subtractFrom = breakTen ? 10 : self.a;
    CLIntroSnapshot snapshot = {.counters = CGRectNull};
    for (NSInteger index = 0; index < (NSInteger)self.dots.count; index++) {
        CLIntroMark *dot = self.dots[index];
        BOOL added = addition && index >= self.a, keptOnes = breakTen && index >= 10;
        BOOL selected = makeTen && added && index < 10 && step >= 2;
        BOOL removing = !addition && index < subtractFrom && index >= subtractFrom - self.b;
        BOOL crossed = removing && step >= 1;
        BOOL visible = step >= (added ? 1 : 0) && !(removing && step >= 2);
        BOOL inSecond = keptOnes || (added && !merged && !(selected && step >= 3));
        NSInteger slot = inSecond ? index - (keptOnes ? 10 : self.a) : index;
        CGPoint center = IntroCellCenter(inSecond ? second : first, inSecond ? secondCapacity : firstCapacity, slot);
        if (paint) {
            [dot showColor:keptOnes ? green : selected ? yellow : added ? blue : firstColor crossedOut:crossed selectedForTen:selected];
            dot.alpha = visible;
            dot.center = center;
        }
        if (!visible || measured) continue;
        CGSize size = dot.bounds.size;
        snapshot.counters = CGRectUnion(snapshot.counters, CGRectMake(center.x - size.width / 2, center.y - size.height / 2, size.width, size.height));
        snapshot.first += CGRectContainsPoint(first, center);
        snapshot.second += CGRectContainsPoint(second, center);
        snapshot.crossed += crossed;
    }
    if (measured) return _stepSnapshots[slot];
    snapshot.frames = showFirst ? CGRectUnion(snapshot.counters, first) : snapshot.counters;
    if (showSecond) snapshot.frames = CGRectUnion(snapshot.frames, second);
    snapshot.scene = showFirst ? CGRectUnion(snapshot.frames, firstLabel) : snapshot.frames;
    if (showSecond) snapshot.scene = CGRectUnion(snapshot.scene, secondLabel);
    _availableSnapshots |= mask;
    return _stepSnapshots[slot] = snapshot;
}

- (void)applyDotStateForStep:(NSInteger)step {
    _snapshot = [self snapshotForStep:step paint:YES];
}

- (NSData *)makeTenTransferPlan {
    if (self.transferPlan) return self.transferPlan;
    CLIntroTransferPlan plan = {.bounds = CGRectNull};
    BOOL sideBySide = [self usesSideBySideTenFramesAtWidth:self.stage.bounds.size.width];
    CGRect first = self.firstFrame.frame, second = self.secondFrame.frame;
    CGFloat laneX = sideBySide ? (CGRectGetMaxX(first) + CGRectGetMinX(second)) / 2 : CGRectGetMinX(first) - 24;
    CGFloat gapY = (CGRectGetMaxY(first) + CGRectGetMinY(second)) / 2;
    NSUInteger pointCount = sideBySide ? 4 : 5;
    for (NSInteger offset = 0; offset < 10 - self.a; offset++) {
        NSInteger dotIndex = self.a + offset;
        CGPoint source = IntroCellCenter(second, self.secondFrame.capacity, offset);
        CGPoint target = IntroCellCenter(first, self.firstFrame.capacity, dotIndex);
        CGSize dot = self.dots[dotIndex].bounds.size;
        CGFloat laneY = sideBySide ? target.y : gapY;
        CGPoint points[] = {source, CGPointMake(laneX, source.y), CGPointMake(laneX, laneY), CGPointMake(target.x, laneY), target};
        CGFloat length = fabs(laneX - source.x) + fabs(laneY - source.y) + fabs(target.x - laneX) + fabs(target.y - laneY);
        NSTimeInterval start = CLIntroTransferPauseDuration + offset * (CLIntroTransferMoveDuration + CLIntroTransferPauseDuration);
        for (NSUInteger index = 0; index + 1 < pointCount; index++) {
            CGPoint from = points[index], to = points[index + 1];
            CGSize delta = CGSizeMake(fabs(to.x - from.x), fabs(to.y - from.y));
            if (delta.width == 0 && delta.height == 0) continue;
            NSTimeInterval duration = CLIntroTransferMoveDuration * (delta.width + delta.height) / length;
            plan.legs[plan.count++] = (CLIntroTransferLeg){dotIndex, from, to, start, duration};
            start += duration;
            CGRect route = (CGRect){CGPointMake(MIN(from.x, to.x), MIN(from.y, to.y)), delta};
            plan.bounds = CGRectUnion(plan.bounds, CGRectInset(route, -dot.width / 2, -dot.height / 2));
        }
    }
    self.transferPlan = [NSData dataWithBytes:&plan length:offsetof(CLIntroTransferPlan, legs) + plan.count * sizeof(plan.legs[0])];
    return self.transferPlan;
}

- (NSTimeInterval)makeTenTransferDuration {
    return CLIntroTransferPauseDuration + (10 - self.a) * (CLIntroTransferMoveDuration + CLIntroTransferPauseDuration);
}

- (CGRect)makeTenTransferBounds:(NSData *)data {
    return ((const CLIntroTransferPlan *)data.bytes)->bounds;
}

- (void)enumerateTransferPlan:(NSData *)data usingBlock:(void (^)(NSInteger, CGPoint, CGPoint, NSTimeInterval, NSTimeInterval, BOOL))visit {
    const CLIntroTransferPlan *plan = data.bytes;
    for (NSUInteger index = 0; index < plan->count; index++) {
        CLIntroTransferLeg leg = plan->legs[index];
        visit(leg.dotIndex, leg.from, leg.to, leg.start, leg.duration, index + 1 == plan->count);
    }
}

- (void)animateMakeTenTransfer:(NSData *)plan {
    NSTimeInterval duration = [self makeTenTransferDuration];
    __weak typeof(self) weakSelf = self;
    UIViewPropertyAnimator *animator = [[UIViewPropertyAnimator alloc] initWithDuration:duration curve:UIViewAnimationCurveLinear animations:^{
        [UIView animateKeyframesWithDuration:duration delay:0 options:UIViewKeyframeAnimationOptionCalculationModeLinear animations:^{
            [weakSelf enumerateTransferPlan:plan usingBlock:^(NSInteger index, __unused CGPoint from, CGPoint to,
                NSTimeInterval start, NSTimeInterval moveDuration, BOOL last) {
                [UIView addKeyframeWithRelativeStartTime:start / duration relativeDuration:moveDuration / duration animations:^{
                    if (last) [weakSelf applyDotStateForStep:3];
                    else weakSelf.dots[index].center = to;
                }];
            }];
        } completion:nil];
    }];
    [self startStepAnimator:animator];
}

- (void)updateStageAccessibility {
    BOOL paused = self.playbackState == LessonIntroPlaybackStateVisibilityPaused && self.playbackStepIndex == self.step;
    if (self.visibilityInstruction.hidden == paused) {
        self.visibilityInstruction.hidden = !paused;
        [self layoutVisibilityInstruction];
        [self setNeedsLayout];
    }
    self.replayButton.accessibilityHint = paused
        ? @"可滑動看圖，或用上一步和下一步比較。完整點點圖能顯示時，再按重看這一步。"
        : @"重看目前這一步，不會跳到下一步。";
    NSString *quantityPrefix = self.playbackState == LessonIntroPlaybackStateRunning ? @"這一步完成後：" : @"";
    self.stage.accessibilityValue = [NSString stringWithFormat:@"%@第一框 %ld 個，第二框 %ld 個；劃掉 %ld 個。%@",
        quantityPrefix, (long)_snapshot.first, (long)_snapshot.second, (long)_snapshot.crossed, self.currentSpokenNarration];
    NSString *state;
    switch (self.playbackState) {
        case LessonIntroPlaybackStateRunning: state = @"動態播放中"; break;
        case LessonIntroPlaybackStateCompleted: state = @"動態播放完成"; break;
        case LessonIntroPlaybackStateCancelled: state = @"動態已停止，顯示目前這一步"; break;
        case LessonIntroPlaybackStateReducedMotion: state = @"減少動態，直接顯示這一步"; break;
        case LessonIntroPlaybackStateVisibilityPaused: state = @"點點圖未完整顯示，先看圖再重播"; break;
        default: state = @"靜止圖示，尚未播放"; break;
    }
    if (self.playbackStepIndex == self.step) {
        self.progressLabel.accessibilityValue = [NSString stringWithFormat:@"第 %lu 次播放，第 %ld 小步，%@",
            (unsigned long)self.playbackGeneration, (long)self.playbackStepIndex + 1, state];
    } else {
        NSString *pastState = self.playbackState == LessonIntroPlaybackStateCompleted ? @"動態播放完成"
            : self.playbackState == LessonIntroPlaybackStateCancelled ? @"動態已停止" : @"已直接顯示圖示";
        self.progressLabel.accessibilityValue = [NSString stringWithFormat:@"第 %lu 次播放是先前第 %ld 小步（%@）；目前第 %ld 小步是靜止圖示",
            (unsigned long)self.playbackGeneration, (long)self.playbackStepIndex + 1, pastState, (long)self.step + 1];
    }
}

static BOOL FitsViewport(CGRect rect, CGRect viewport) {
    return !CGRectIsEmpty(rect) && rect.size.width <= viewport.size.width && rect.size.height <= viewport.size.height;
}

- (void)frameNewStepScene:(CGRect)scene frames:(CGRect)frames counters:(CGRect)counters {
    CGRect actualViewport = [self visibleStageRect], explanation = CGRectNull;
    if (CGRectIsEmpty(actualViewport)) return;
    if ([self isTenStrategy] && !CGRectIsEmpty(scene)) {
        CGRect question = CGRectUnion(scene, [self.problemLabel convertRect:self.problemLabel.bounds toView:self.stage]);
        CGRect narration = CGRectUnion(scene, [self.narration convertRect:self.narration.bounds toView:self.stage]);
        CGRect read = CGRectUnion(narration, [self.readButton convertRect:self.readButton.bounds toView:self.stage]);
        CGRect withQuestion = CGRectUnion(narration, question);
        CGRect choices[] = {CGRectUnion(withQuestion, read), withQuestion, read, narration, question};
        for (NSUInteger index = 0; index < sizeof(choices) / sizeof(choices[0]); index++) {
            if (!FitsViewport(choices[index], actualViewport)) continue;
            explanation = choices[index];
            break;
        }
    }
    if ([self stageRectIsFullyVisible:CGRectIsNull(explanation) ? scene : explanation]) return;
    CGRect candidates[] = {explanation, scene, frames, counters};
    for (NSUInteger index = 0; index < sizeof(candidates) / sizeof(candidates[0]); index++) {
        CGRect bounds = candidates[index];
        if (!FitsViewport(bounds, actualViewport)) continue;
        CGRect padded = CGRectInset(bounds, -4, -4);
        if (FitsViewport(padded, actualViewport)) bounds = padded;
        CGRect target = [self.stage convertRect:bounds toView:self.scrollView];
        CGRect viewport = [self.stage convertRect:actualViewport toView:self.scrollView];
        CGFloat dx = CGRectGetMinX(target) < CGRectGetMinX(viewport) ? CGRectGetMinX(target) - CGRectGetMinX(viewport)
            : MAX(0, CGRectGetMaxX(target) - CGRectGetMaxX(viewport));
        CGFloat dy = CGRectGetMinY(target) < CGRectGetMinY(viewport) ? CGRectGetMinY(target) - CGRectGetMinY(viewport)
            : MAX(0, CGRectGetMaxY(target) - CGRectGetMaxY(viewport));
        UIEdgeInsets insets = self.scrollView.adjustedContentInset;
        CGPoint offset = self.scrollView.contentOffset;
        offset.x = MAX(-insets.left, MIN(offset.x + dx,
            MAX(-insets.left, self.scrollView.contentSize.width - self.scrollView.bounds.size.width + insets.right)));
        offset.y = MAX(-insets.top, MIN(offset.y + dy,
            MAX(-insets.top, self.scrollView.contentSize.height - self.scrollView.bounds.size.height + insets.bottom)));
        [self.scrollView setContentOffset:offset animated:NO];
        return;
    }
}

- (void)showStillStep:(NSInteger)step {
    [UIView performWithoutAnimation:^{ [self applyDotStateForStep:step]; }];
}

- (void)settleCurrentSceneUpdatingBounds:(BOOL)updateBounds {
    [self showStillStep:self.step];
    if (updateBounds) self.requiredActionBounds = _snapshot.scene;
    [self updateStageAccessibility];
}

- (void)renderStepAnimated:(BOOL)animated frameNewStep:(BOOL)frameNewStep {
    [self interruptPlayback];
    [self updateStepText];
    if (animated) {
        self.visibilityInstruction.hidden = YES;
        [self setNeedsLayout];
        [self layoutIfNeeded];
        [self.scrollView layoutIfNeeded];
        self.playbackGeneration++;
        self.playbackStepIndex = self.step;
        self.playbackState = LessonIntroPlaybackStateCancelled;
    }
    if (![self prepareStageDots]) { [self updateStageAccessibility]; return; }
    if (!animated) { [self settleCurrentSceneUpdatingBounds:YES]; return; }

    CLIntroSnapshot destination = [self snapshotForStep:self.step paint:NO];
    [self showStillStep:self.step - 1];
    CLIntroSnapshot source = _snapshot;
    CGRect scene = CGRectUnion(destination.scene, source.scene);
    NSData *plan = self.lessonKind == LessonKindMakeTen && self.step == 3 ? [self makeTenTransferPlan] : nil;
    if (plan) scene = CGRectUnion(scene, [self makeTenTransferBounds:plan]);
    self.requiredActionBounds = scene;

    BOOL tenStrategy = [self isTenStrategy];
    if (frameNewStep || (tenStrategy && ![self isRequiredActionVisible])) {
        [self frameNewStepScene:scene frames:tenStrategy ? CGRectNull : CGRectUnion(destination.frames, source.frames)
            counters:tenStrategy ? CGRectNull : CGRectUnion(destination.counters, source.counters)];
    }
    if ([self prefersReducedMotion]) self.playbackState = LessonIntroPlaybackStateReducedMotion;
    else if ([self isEffectivelyVisible]) {
        self.playbackState = tenStrategy && ![self isRequiredActionVisible]
            ? LessonIntroPlaybackStateVisibilityPaused : LessonIntroPlaybackStateRunning;
    }
    if (self.playbackState == LessonIntroPlaybackStateRunning && tenStrategy) {
        [CATransaction flush];
        [self validatePlaybackVisibility];
    }
    if (self.playbackState != LessonIntroPlaybackStateRunning) {
        [self settleCurrentSceneUpdatingBounds:NO];
        return;
    }
    if (plan) [self animateMakeTenTransfer:plan];
    else {
        __weak typeof(self) weakSelf = self;
        NSInteger selectedStep = self.step;
        [self startStepAnimator:[[UIViewPropertyAnimator alloc] initWithDuration:0.85 dampingRatio:0.9 animations:^{
            [weakSelf applyDotStateForStep:selectedStep];
        }]];
    }
    [self updateStageAccessibility];
}

- (BOOL)prepareStageDots {
    if (self.stage.bounds.size.width <= 0) return NO;
    NSUInteger count = (NSUInteger)([self isAddition] ? self.a + self.b : self.a);
    while (self.dots.count < count) {
        CLIntroMark *dot = [[CLIntroMark alloc] initWithFrame:CGRectMake(0, 0, 32, 32)];
        dot.accessibilityIdentifier = [NSString stringWithFormat:@"lessonIntro.dot.%lu", (unsigned long)self.dots.count];
        [self.stage addSubview:dot];
        [self.dots addObject:dot];
    }
    return YES;
}

@end
