#import "PracticeViewController.h"
#import "ArithmeticProblem.h"
#import "WordProblem.h"
#import "WordProblemGenerator.h"
#import "ProblemGenerator.h"
#import "Lesson.h"
#import "LessonIntroView.h"
#import "LessonProgressStore.h"
#import "PracticeSession.h"
#import "PracticeProgressStore.h"
#import "MultipleChoiceAnswerView.h"
#import "DistractorGenerator.h"
#import "DrawingCanvasView.h"
#import "HandwritingGuide.h"
#import "ExplanationViewController.h"
#import "VerticalTeachingViewController.h"
#import "GroupingTeachingViewController.h"
#import "GroupingStoryContext.h"
#import "ChildUIKit.h"
#import "DecorativeBackgroundView.h"
#import "MascotView.h"
#import "SettingsManager.h"
#import "SoundManager.h"
#import "SpeechManager.h"
#import "TeachingBoardDrawing.h"

static UILabel *PracticeLabel(CGFloat size, UIFontWeight weight, NSString *identifier) {
    UIFont *font = [ChildUI scaledRoundedFontOfSize:size weight:weight textStyle:UIFontTextStyleBody maximumPointSize:size * 1.5];
    UILabel *label = [ChildWrappingLabel labelWithFont:font text:nil];
    label.accessibilityIdentifier = identifier;
    return label;
}

static UIMenu *PracticeInlineMenu(NSArray<UIMenuElement *> *items) {
    return [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:items];
}

static CGFloat WritingControlWidth(CGSize viewport) {
    return viewport.width < 700 || viewport.height < 500 ? 44 : 88;
}

@interface CLWritingPaper : UIScrollView
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, strong, readonly) DrawingCanvasView *canvas;
@property (nonatomic) CGSize fittedViewportSize;
@property (nonatomic, readonly) CGRect guideRect;
@property (nonatomic, readonly) BOOL showsGuideTarget;
@property (nonatomic, readonly) BOOL needsGuideReveal;
- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame;
- (void)fitCanvas;
@property (nonatomic, readonly) NSUInteger pageCount;
@property (nonatomic, readonly) NSUInteger pageIndex;
- (void)showPage:(NSUInteger)index;
- (void)revealGuide;
@end

@implementation CLWritingPaper

- (instancetype)initWithTitle:(NSString *)title frame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _title = [title copy];
        _canvas = [[DrawingCanvasView alloc] initWithFrame:CGRectZero];
        _canvas.backgroundColor = UIColor.whiteColor;
        _canvas.freeWriting = SettingsManager.sharedInstance.freeWriting;
        _canvas.guideOptions = SettingsManager.sharedInstance.handwritingGuideOptions;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.accessibilityIdentifier = @"writing.paper.viewport";
        self.delaysContentTouches = NO;
        self.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
        self.scrollEnabled = NO;
        [self addSubview:_canvas];
    }
    return self;
}

- (BOOL)showsGuideTarget { return self.canvas.guideStepCount > 0 && !self.canvas.guideCompleted; }
- (CGRect)guideRect { return [self.canvas convertRect:self.canvas.guideFocusRect toView:self]; }
- (NSUInteger)pageCount {
    CGFloat height = self.bounds.size.height;
    CGFloat overflow = self.canvas.paperSize.height * self.zoomScale - height;
    if (height <= 0 || overflow <= 1) return 1;
    CGFloat overlap = MIN(height * 0.5, 96 * self.zoomScale);
    return 1 + (NSUInteger)ceil(overflow / (height - overlap));
}

- (CGFloat)pageStride {
    if (self.pageCount == 1) return 0;
    return (self.canvas.paperSize.height * self.zoomScale - self.bounds.size.height) / (self.pageCount - 1);
}

- (NSUInteger)pageIndex {
    return self.pageCount == 1 ? 0 : lround(self.contentOffset.y / self.pageStride);
}

- (void)showPage:(NSUInteger)index {
    self.contentOffset = CGPointMake(0, index * self.pageStride);
}

- (NSUInteger)guidePage {
    CGRect target = self.guideRect;
    if (self.pageCount == 1 || CGRectContainsRect(self.bounds, target)) return self.pageIndex;
    CGFloat position = (CGRectGetMidY(target) - self.bounds.size.height * 0.5) / self.pageStride;
    return (NSUInteger)MAX(0, MIN(round(position), (CGFloat)self.pageCount - 1));
}

- (BOOL)needsGuideReveal {
    return self.showsGuideTarget && self.guidePage != self.pageIndex;
}

- (void)revealGuide {
    if (self.needsGuideReveal) [self showPage:self.guidePage];
}

- (void)fitCanvas {
    CGSize viewport = self.bounds.size;
    if (viewport.width <= 0 || viewport.height <= 0 || self.canvas.hasActiveStroke
        || CGSizeEqualToSize(viewport, self.fittedViewportSize)) {
        return;
    }
    CGSize page = self.canvas.paperSize;
    CGFloat widthScale = viewport.width / MAX(320, page.width);
    CGFloat heightScale = viewport.height / MAX(360, page.height + 96);
    CGFloat scale = MIN(widthScale, MAX(44.0 / 56.0, heightScale));
    CGFloat top = self.contentOffset.y / self.zoomScale;
    CGSize retained = self.canvas.canUndo ? self.canvas.bounds.size : CGSizeZero;
    CGSize size = CGSizeMake(MAX(retained.width, MAX(page.width, viewport.width / scale)),
        MAX(retained.height, MAX(page.height, viewport.height / scale)));
    CGFloat inset = viewport.width > viewport.height ? MAX(0, (viewport.width / scale - page.width) * 0.5) : 0;
    self.canvas.bounds = (CGRect){CGPointMake(-inset, 0), size};
    self.minimumZoomScale = MIN(1, scale);
    self.maximumZoomScale = MAX(1, scale);
    [self setZoomScale:scale animated:NO];
    self.pinchGestureRecognizer.enabled = NO;
    self.canvas.center = CGPointMake(size.width * scale * 0.5, size.height * scale * 0.5);
    self.canvas.contentScaleFactor = self.traitCollection.displayScale * MAX(1, scale);
    [self.canvas setNeedsDisplay];
    self.contentSize = CGSizeMake(size.width * scale, size.height * scale);
    NSUInteger index = self.pageCount == 1 ? 0 : lround(top * scale / self.pageStride);
    [self showPage:MIN(index, self.pageCount - 1)];
    self.fittedViewportSize = viewport;
    [self revealGuide];
}

@end

@interface PracticeViewController () <MultipleChoiceAnswerViewDelegate, LessonIntroViewDelegate, DrawingCanvasViewDelegate, UIScrollViewDelegate>
@property (nonatomic) PracticeKind kind;
@property (nonatomic, strong) Lesson *lesson;
@property (nonatomic) NSInteger grade;
@property (nonatomic, copy) NSString *prefix;
@property (nonatomic, strong) PracticeSession *session;
@property (nonatomic, strong) WordProblem *wordProblem;
@property (nonatomic, strong) ArithmeticProblem *preparedProblem;
@property (nonatomic) BOOL reviewRun;
@property (nonatomic) BOOL writingMode;
@property (nonatomic) BOOL equationRevealed;
@property (nonatomic, readonly) BOOL showingSummary;
@property (nonatomic) NSInteger correctStreak;
@property (nonatomic, strong) UIView *toolbar;
@property (nonatomic, strong) UILabel *progressLabel;
@property (nonatomic, strong) ChildButton *helpButton;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *questionStack;
@property (nonatomic, strong) UILabel *detailLabel;
@property (nonatomic, strong) UILabel *storyLabel;
@property (nonatomic, strong) UILabel *equationLabel;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIProgressView *progress;
@property (nonatomic, strong) ChildButton *equationButton;
@property (nonatomic, strong) MascotView *mascot;
@property (nonatomic, readonly) DrawingCanvasView *canvas;
@property (nonatomic, strong) UIStackView *workspace;
@property (nonatomic, strong) UIView *paperHost;
@property (nonatomic, strong) UIView *guideTarget;
@property (nonatomic) CGRect pendingGuideFocus;
@property (nonatomic, strong) ChildButton *paperButton;
@property (nonatomic, strong) UIButton *pageButton;
@property (nonatomic, strong) UIStackView *paperTools;
@property (nonatomic, strong) NSMutableArray<CLWritingPaper *> *writingPapers;
@property (nonatomic, strong) CLWritingPaper *activeWritingPaper;
@property (nonatomic, strong) UIStackView *writingTools;
@property (nonatomic, strong) NSLayoutConstraint *writingControlWidth;
@property (nonatomic, strong) UIView *guideBar;
@property (nonatomic, strong) UILabel *guideLabel;
@property (nonatomic, strong) UIScrollView *guidePromptScroll;
@property (nonatomic, strong) ChildButton *guideToggle;
@property (nonatomic, copy) NSArray<UIAction *> *guideOptionActions;
@property (nonatomic, strong) UIButton *guidePrevious;
@property (nonatomic, strong) UIButton *guideNext;
@property (nonatomic) BOOL writingGuideCanAdvance;
@property (nonatomic, strong) NSLayoutConstraint *writingQuestionLimit;
@property (nonatomic, strong) NSLayoutConstraint *writingGuideHeight;
@property (nonatomic, copy) NSArray<NSString *> *measuredGuidePrompts;
@property (nonatomic, strong) UIFont *measuredGuideFont;
@property (nonatomic) CGFloat measuredGuideWidth;
@property (nonatomic, strong) UILayoutGuide *answerTray;
@property (nonatomic, strong) MultipleChoiceAnswerView *mcq;
@property (nonatomic, strong) UIScrollView *feedbackScroll;
@property (nonatomic, strong) UILabel *feedbackTitle;
@property (nonatomic, strong) UILabel *feedbackDetail;
@property (nonatomic, strong) ChildButton *nextButton;
@property (nonatomic) NSInteger writtenMistake;
@property (nonatomic, copy) NSString *writtenMistakeHint;
@property (nonatomic, strong) LessonIntroView *intro;
@property (nonatomic) BOOL showedMultiplicationExample;
@property (nonatomic, strong) UIScrollView *summaryScroll;
@property (nonatomic, strong) NSLayoutConstraint *wideTrayWidth;
@property (nonatomic, strong) NSLayoutConstraint *trayHeight;
#if DEBUG
@property (nonatomic, strong) NSMutableArray<NSString *> *helpPresentationEvents;
@property (nonatomic) NSUInteger helpPresentationSequence;
@property (nonatomic, weak) ExplanationViewController *helpDiagnosticExplanation;
#endif
@end

@implementation PracticeViewController
- (instancetype)init { return [self initWithKind:PracticeKindDrill lesson:nil grade:1]; }
- (instancetype)initWithKind:(PracticeKind)kind lesson:(Lesson *)lesson grade:(NSInteger)grade {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _kind = kind;
        _lesson = lesson;
        _grade = MAX(1, MIN(3, grade));
        _prefix = kind == PracticeKindLesson ? @"lesson" : kind == PracticeKindStory ? @"story" : @"practice";
    }
    return self;
}

- (ChildButton *)button:(NSString *)title color:(UIColor *)color action:(SEL)action identifier:(NSString *)identifier {
    ChildButton *button = [ChildButton buttonWithTitle:title backgroundColor:color identifier:identifier target:self action:action];
    if (action) {
        ChildConstraintWithPriority([button.heightAnchor constraintGreaterThanOrEqualToConstant:self.writingMode ? 44 : 60], 999).active = YES;
    } else button.showsMenuAsPrimaryAction = YES;
    return button;
}

- (void)addQuestionLabelsTo:(UIStackView *)stack {
    BOOL story = self.kind == PracticeKindStory;
    CGFloat size = story ? (self.writingMode ? 16 : 27) : (self.writingMode ? 18 : 48);
    UIFontWeight weight = (story || self.writingMode) ? UIFontWeightSemibold : UIFontWeightBold;
    self.equationLabel = PracticeLabel(size, weight, story ? @"story.equation" : [self.prefix stringByAppendingString:@".problem"]);
    if (story) {
        self.storyLabel = PracticeLabel(self.writingMode ? 16 : 23, UIFontWeightMedium, @"story.text");
        [stack addArrangedSubview:self.storyLabel];
        self.equationLabel.hidden = YES;
    } else {
        self.equationLabel.font = [ChildUI scaledRoundedMonoFontOfSize:size weight:weight
            textStyle:UIFontTextStyleBody maximumPointSize:self.writingMode ? 24 : 60];
        if (!self.writingMode) {
            self.equationLabel.textAlignment = NSTextAlignmentCenter;
            self.equationLabel.adjustsFontSizeToFitWidth = YES;
            self.equationLabel.minimumScaleFactor = 0.7;
        }
    }
    [stack addArrangedSubview:self.equationLabel];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.writingMode = self.kind != PracticeKindLesson && SettingsManager.sharedInstance.answerMode == AnswerModeWriting;
    [DecorativeBackgroundView installInViewController:self
        theme:self.kind == PracticeKindDrill ? BackgroundThemeDrill : BackgroundThemeLessons];
    [self setupToolbar];
    BOOL startsWithDemo = self.lesson && self.lesson.kind != LessonKindMultiplication && !self.lesson.usesWrittenMultiplication;
    if (!startsWithDemo) [self setupWorkspace];
    if (self.writingMode) [self.view layoutIfNeeded];
#if DEBUG
    if ([NSProcessInfo.processInfo.arguments containsObject:@"-CalcuLaterHelpPresentationDiagnostics"]) {
        self.helpPresentationEvents = [NSMutableArray array];
        [self recordHelpPresentationEvent:@"armed" destination:nil];
    }
#endif
    if (startsWithDemo) [self showIntro];
    [self beginNewRun];
}

- (UIButton *)symbolButton:(NSString *)symbol label:(NSString *)label identifier:(NSString *)identifier action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    if (symbol) [button setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    button.tintColor = ChildUI.brownText;
    button.accessibilityLabel = label;
    button.accessibilityIdentifier = identifier;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)setupToolbar {
    BOOL lesson = self.kind == PracticeKindLesson;
    UIButton *close = [self symbolButton:lesson ? @"chevron.backward" : nil label:@"先休息，離開練習"
                             identifier:[self.prefix stringByAppendingString:@".close"] action:@selector(closeTapped)];
    if (!lesson) {
        [close setTitle:@"休息" forState:UIControlStateNormal];
        close.titleLabel.font = [ChildUI roundedFontOfSize:self.writingMode ? 17 : 20 weight:UIFontWeightSemibold];
    }
    [close setPreferredSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:23 weight:UIImageSymbolWeightBold]
                              forImageInState:UIControlStateNormal];
    close.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:0.8];
    close.layer.cornerRadius = self.writingMode ? 12 : 20;
    self.helpButton = [self button:@"看怎麼算" color:ChildUI.lavender action:@selector(helpTapped) identifier:nil];
    self.helpButton.titleLabel.font = [ChildUI roundedFontOfSize:self.writingMode ? 17 : 18 weight:UIFontWeightSemibold];
    NSArray<UIView *> *items;
    if (self.writingMode) {
        self.helpButton.layer.cornerRadius = 12;
        self.helpButton.layer.shadowOpacity = 0;
        [self.helpButton.heightAnchor constraintEqualToConstant:44].active = YES;
        items = @[close, self.helpButton, [[UIView alloc] init]];
    } else {
        UILabel *title = PracticeLabel(23, UIFontWeightBold, nil);
        title.text = lesson ? @"學一學" : self.kind == PracticeKindStory ? @"想一想" : @"練一練";
        title.accessibilityTraits |= UIAccessibilityTraitHeader;
        items = @[close, title, self.helpButton];
    }
    UIStackView *bar = ChildStack(items, UILayoutConstraintAxisHorizontal, self.writingMode ? 4 : 8);
    bar.alignment = UIStackViewAlignmentCenter;
    [bar setCustomSpacing:self.writingMode ? 8 : 12 afterView:close];
    if (self.writingMode) {
        self.pageButton = [UIButton buttonWithType:UIButtonTypeSystem];
        self.pageButton.accessibilityIdentifier = @"writing.pages";
        self.pageButton.accessibilityLabel = @"計算紙頁碼";
        self.pageButton.showsMenuAsPrimaryAction = YES;
        self.pageButton.tintColor = ChildUI.brownText;
        self.pageButton.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:15 weight:UIFontWeightSemibold];
        self.pageButton.hidden = YES;
        [bar addArrangedSubview:self.pageButton];
        [self.pageButton.heightAnchor constraintEqualToConstant:44].active = YES;
        ChildConstraintWithPriority([self.pageButton.widthAnchor constraintGreaterThanOrEqualToConstant:44], 999).active = YES;
    }
    if (self.writingMode && self.kind == PracticeKindStory) {
        UIButton *speak = [self symbolButton:@"speaker.wave.2.fill" label:@"再讀一次題目"
                                 identifier:@"story.speak" action:@selector(speakQuestion)];
        self.paperButton = [self button:@"" color:ChildUI.lavender action:NULL identifier:@"writing.paper"];
        self.paperButton.menu = [self writingPaperMenu];
        self.paperTools = ChildStack(@[speak, self.paperButton], UILayoutConstraintAxisHorizontal, 4);
        [bar addArrangedSubview:self.paperTools];
        [NSLayoutConstraint activateConstraints:@[
            [self.paperTools.heightAnchor constraintEqualToConstant:44],
            [speak.widthAnchor constraintEqualToConstant:44],
        ]];
    }
    self.toolbar = bar;
    bar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:bar];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    CGFloat inset = self.writingMode ? 8 : 16;
    CGFloat height = self.writingMode ? 44 : 60;
    [NSLayoutConstraint activateConstraints:@[
        [bar.topAnchor constraintEqualToAnchor:safe.topAnchor constant:self.writingMode ? 2 : 6],
        [bar.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:inset],
        [bar.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-inset],
        [bar.heightAnchor constraintEqualToConstant:height],
        [close.widthAnchor constraintEqualToConstant:56],
        [close.heightAnchor constraintEqualToConstant:height],
        ChildConstraintWithPriority([self.helpButton.widthAnchor constraintEqualToConstant:self.writingMode ? 104 : 116], 999),
    ]];
}

- (void)setupWorkspace {
    [self setupQuestionScroll];
    self.workspace = self.writingMode ? [self buildWritingWorkspace] : [self buildChoiceWorkspace];
    NSDirectionalEdgeInsets insets = self.writingMode ? NSDirectionalEdgeInsetsMake(4, 8, 4, 8) : NSDirectionalEdgeInsetsZero;
    ChildMountView(self.workspace, self.view, self.toolbar.bottomAnchor, self.view.safeAreaLayoutGuide, insets);
    [self.paperButton.widthAnchor constraintEqualToAnchor:self.nextButton.widthAnchor].active = YES;
}

- (UIStackView *)buildChoiceWorkspace {
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    self.progress = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.progress.progressTintColor = ChildUI.calmGreen;
    self.progress.trackTintColor = [ChildUI.mintGreen colorWithAlphaComponent:0.3];
    self.progress.accessibilityElementsHidden = YES;
    ChildConstraintWithPriority([self.progress.heightAnchor constraintEqualToConstant:8], 999).active = YES;
    [self.questionStack addArrangedSubview:self.progress];
    self.detailLabel = PracticeLabel(19, UIFontWeightSemibold, nil);
    [self.questionStack addArrangedSubview:self.detailLabel];

    UIStackView *card = ChildStack(@[], UILayoutConstraintAxisVertical, 16);
    card.backgroundColor = UIColor.whiteColor;
    card.layer.cornerRadius = 28;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderWidth = 1;
    card.layer.borderColor = [ChildUI.brownText colorWithAlphaComponent:0.10].CGColor;
    card.layoutMarginsRelativeArrangement = YES;
    card.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(20, 20, 20, 20);
    [self addQuestionLabelsTo:card];
    [self.questionStack addArrangedSubview:card];

    if (self.kind == PracticeKindStory) {
        ChildButton *speak = [self button:@"讀題目" color:ChildUI.skyBlue action:@selector(speakQuestion) identifier:@"story.speak"];
        speak.accessibilityLabel = @"再讀一次題目";
        self.equationButton = [self button:@"🧮 看算式" color:ChildUI.lavender action:@selector(revealEquation) identifier:nil];
        self.equationButton.titleLabel.font = [ChildUI roundedFontOfSize:19 weight:UIFontWeightSemibold];
        UIStackView *actions = ChildStack(@[speak, self.equationButton], UILayoutConstraintAxisHorizontal, 12);
        actions.distribution = UIStackViewDistributionFillEqually;
        [self.questionStack addArrangedSubview:actions];
    }
    self.statusLabel = PracticeLabel(20, UIFontWeightSemibold, self.kind == PracticeKindDrill ? @"practice.streak" : @"session.feedback");
    UIStackView *encouragement = ChildStack(@[self.statusLabel], UILayoutConstraintAxisHorizontal, 12);
    encouragement.alignment = UIStackViewAlignmentCenter;
    if (SettingsManager.sharedInstance.mascotEnabled) {
        self.mascot = [[MascotView alloc] initWithVariant:MascotVariantPortrait];
        [encouragement insertArrangedSubview:self.mascot atIndex:0];
        [self.mascot.widthAnchor constraintEqualToConstant:56].active = YES;
        [self.mascot.heightAnchor constraintEqualToAnchor:self.mascot.widthAnchor].active = YES;
    }
    [self.questionStack addArrangedSubview:encouragement];

    UIView *slot = [[UIView alloc] init];
    UILayoutGuide *tray = self.answerTray = [[UILayoutGuide alloc] init];
    [slot addLayoutGuide:tray];
    self.mcq = [[MultipleChoiceAnswerView alloc] initWithFrame:CGRectZero];
    self.mcq.delegate = self;
    self.mcq.translatesAutoresizingMaskIntoConstraints = NO;
    [slot addSubview:self.mcq];
    self.trayHeight = [slot.heightAnchor constraintEqualToConstant:264];
    self.wideTrayWidth = [slot.widthAnchor constraintEqualToAnchor:safe.widthAnchor multiplier:0.44 constant:-24];
    UIStackView *body = ChildStack(@[self.scroll, slot], UILayoutConstraintAxisVertical, 12);
    body.layoutMarginsRelativeArrangement = YES;
    body.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(8, 16, 12, 16);
    [NSLayoutConstraint activateConstraints:@[
        [tray.topAnchor constraintEqualToAnchor:slot.topAnchor], [tray.bottomAnchor constraintEqualToAnchor:slot.bottomAnchor],
        [tray.centerXAnchor constraintEqualToAnchor:slot.centerXAnchor], [tray.widthAnchor constraintLessThanOrEqualToConstant:640],
        ChildConstraintWithPriority([tray.widthAnchor constraintEqualToAnchor:slot.widthAnchor], UILayoutPriorityDefaultHigh), self.trayHeight,
        [self.mcq.leadingAnchor constraintEqualToAnchor:tray.leadingAnchor], [self.mcq.trailingAnchor constraintEqualToAnchor:tray.trailingAnchor],
        [self.mcq.centerYAnchor constraintEqualToAnchor:tray.centerYAnchor], [self.mcq.heightAnchor constraintLessThanOrEqualToConstant:320],
        ChildConstraintWithPriority([self.mcq.heightAnchor constraintEqualToAnchor:tray.heightAnchor], UILayoutPriorityDefaultHigh),
    ]];
    return body;
}

- (void)buildAnswerFeedback {
    self.feedbackTitle = PracticeLabel(27, UIFontWeightBold, nil);
    self.feedbackTitle.textAlignment = NSTextAlignmentCenter;
    self.feedbackDetail = PracticeLabel(18, UIFontWeightMedium, nil);
    self.feedbackDetail.textAlignment = NSTextAlignmentCenter;
    self.nextButton = [self button:@"下一題" color:ChildUI.mintGreen action:@selector(primaryAnswerTapped) identifier:@"session.next"];
    ChildButton *review = [self button:@"再看做法" color:ChildUI.lavender action:@selector(helpTapped) identifier:nil];
    UIStackView *feedback = ChildStack(@[self.feedbackTitle, self.feedbackDetail, self.nextButton, review],
        UILayoutConstraintAxisVertical, 10);
    self.feedbackScroll = ChildScroll(feedback, @"practice.feedback", NSDirectionalEdgeInsetsMake(4, 0, 12, 0), 0);
    self.feedbackScroll.alwaysBounceVertical = YES;
    UILayoutGuide *tray = self.answerTray;
    ChildMountView(self.feedbackScroll, tray.owningView, tray.topAnchor, tray, NSDirectionalEdgeInsetsZero);
}

- (void)setupQuestionScroll {
    self.questionStack = ChildStack(@[], UILayoutConstraintAxisVertical, self.writingMode ? 1 : 12);
    NSDirectionalEdgeInsets insets = self.writingMode ? NSDirectionalEdgeInsetsZero : NSDirectionalEdgeInsetsMake(8, 4, 16, 4);
    self.scroll = ChildScroll(self.questionStack, @"practice.content", insets, self.writingMode ? 0 : 680);
    self.scroll.delaysContentTouches = self.writingMode;
    self.scroll.alwaysBounceVertical = !self.writingMode;
    self.progressLabel = PracticeLabel(self.writingMode ? 12 : 17,
        self.writingMode ? UIFontWeightMedium : UIFontWeightSemibold, @"session.progress");
    [self.questionStack addArrangedSubview:self.progressLabel];
}

- (UIStackView *)buildWritingWorkspace {
    [self addQuestionLabelsTo:self.questionStack];

    self.paperHost = [[UIView alloc] init];
    self.paperHost.backgroundColor = UIColor.whiteColor;
    self.paperHost.layer.cornerRadius = 12;
    self.paperHost.layer.borderWidth = 1;
    self.paperHost.layer.borderColor = [ChildUI.brownText colorWithAlphaComponent:0.15].CGColor;
    self.paperHost.clipsToBounds = YES;
    self.guideTarget = [[UIView alloc] init];
    self.guideTarget.userInteractionEnabled = NO;
    self.guideTarget.isAccessibilityElement = YES;
    self.guideTarget.accessibilityIdentifier = @"writing.guide.target";
    self.guideTarget.hidden = YES;
    [self.paperHost addSubview:self.guideTarget];

    self.guideLabel = PracticeLabel(16, UIFontWeightSemibold, @"writing.guide.prompt");
    self.guideLabel.textAlignment = NSTextAlignmentCenter;
    self.guidePromptScroll = ChildScroll(self.guideLabel, @"writing.guide.content", NSDirectionalEdgeInsetsMake(4, 0, 4, 0), 0);
    self.guidePrevious = [self symbolButton:@"chevron.backward" label:@"引導上一步"
                                 identifier:@"writing.guide.previous" action:@selector(writingGuideTapped:)];
    self.guideNext = [self symbolButton:@"chevron.forward" label:@"引導下一步"
                             identifier:@"writing.guide.next" action:@selector(writingGuideTapped:)];
    UIStackView *guide = ChildStack(@[self.guidePrevious, self.guidePromptScroll, self.guideNext], UILayoutConstraintAxisHorizontal, 4);
    guide.alignment = UIStackViewAlignmentCenter;
    self.guideBar = guide;
    UIImageSymbolConfiguration *arrowSize = [UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold];
    for (UIButton *button in @[self.guidePrevious, self.guideNext]) {
        [button setPreferredSymbolConfiguration:arrowSize forImageInState:UIControlStateNormal];
        [button.widthAnchor constraintEqualToConstant:44].active = YES;
        ChildConstraintWithPriority([button.heightAnchor constraintEqualToConstant:44], 999).active = YES;
    }

    self.guideToggle = [self button:@"" color:ChildUI.eggYolk action:NULL identifier:@"writing.guide.toggle"];
    [self buildWritingGuideMenu];
    ChildButton *clear = [self button:@"" color:ChildUI.skyBlue action:@selector(clear) identifier:@"writing.clear"];
    ChildButton *undo = [self button:@"" color:ChildUI.lavender action:@selector(undo) identifier:@"writing.undo"];
    self.nextButton = [self button:@"" color:ChildUI.mintGreen action:@selector(primaryAnswerTapped) identifier:@"writing.compare"];
    self.writingTools = ChildStack(@[self.guideToggle, clear, undo, self.nextButton], UILayoutConstraintAxisHorizontal, 4);
    self.writingTools.distribution = UIStackViewDistributionFillEqually;

    UIStackView *questionRow = ChildStack(@[self.scroll, self.writingTools], UILayoutConstraintAxisHorizontal, 8);
    questionRow.alignment = UIStackViewAlignmentCenter;
    questionRow.layoutMarginsRelativeArrangement = YES;
    questionRow.directionalLayoutMargins = NSDirectionalEdgeInsetsZero;
    self.writingQuestionLimit = [self.scroll.heightAnchor constraintLessThanOrEqualToConstant:44];
    self.writingGuideHeight = ChildConstraintWithPriority([guide.heightAnchor constraintEqualToConstant:52], 999);
    self.writingControlWidth = [self.nextButton.widthAnchor constraintEqualToConstant:44];
    [NSLayoutConstraint activateConstraints:@[
        [self.scroll.heightAnchor constraintGreaterThanOrEqualToConstant:44], self.writingQuestionLimit,
        ChildConstraintWithPriority([self.scroll.heightAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.heightAnchor], UILayoutPriorityDefaultLow + 1),
        [self.guidePromptScroll.heightAnchor constraintEqualToAnchor:guide.heightAnchor],
        self.writingGuideHeight, self.writingControlWidth,
        [self.writingTools.heightAnchor constraintEqualToConstant:44]
    ]];
    return ChildStack(@[questionRow, guide, self.paperHost], UILayoutConstraintAxisVertical, 4);
}

- (void)updateWritingControlsForWidth:(CGFloat)width {
    BOOL compact = width == 44;
    self.writingTools.spacing = compact ? 4 : 8;
    self.writingControlWidth.constant = width;
    BOOL last = [self isLastQuestion];
    BOOL comparing = !self.session.awaitingNext;
    self.nextButton.accessibilityIdentifier = comparing ? @"writing.compare" : @"session.next";
    NSString *title = comparing ? @"看答案" : last ? @"看收穫" : @"下一題";
    NSString *symbol = comparing ? @"eye" : last ? @"checkmark" : @"arrow.right";
    NSArray<UIView *> *buttons = self.writingTools.arrangedSubviews;
    if (self.paperButton) buttons = [buttons arrayByAddingObject:self.paperButton];
    const struct { __unsafe_unretained NSString *title, *symbol, *label; } controls[] = {
        {@"引導設定", @"slider.horizontal.3", @"手寫引導設定"}, {@"清除", @"eraser", nil}, {@"復原", @"arrow.uturn.backward", nil},
        {title, symbol, !comparing && last ? @"看看這次收穫" : title}, {@"計算紙", @"doc.on.doc", nil}
    };
    UIImageSymbolConfiguration *symbolSize = [UIImageSymbolConfiguration configurationWithPointSize:21 weight:UIImageSymbolWeightSemibold];
    UIFont *font = [ChildUI roundedFontOfSize:17 weight:UIFontWeightSemibold];
    for (NSUInteger index = 0; index < buttons.count; index++) {
        ChildButton *button = (ChildButton *)buttons[index];
        [button setTitle:compact ? @"" : controls[index].title forState:UIControlStateNormal];
        [button setImage:compact ? [UIImage systemImageNamed:controls[index].symbol withConfiguration:symbolSize] : nil
                 forState:UIControlStateNormal];
        button.titleLabel.hidden = compact;
        button.titleLabel.accessibilityElementsHidden = compact;
        button.titleLabel.font = font;
        button.tintColor = ChildUI.brownText;
        button.layer.cornerRadius = 10;
        button.layer.shadowOpacity = 0;
        button.accessibilityLabel = controls[index].label ?: controls[index].title;
    }
}

- (CLWritingPaper *)writingPaperWithTitle:(NSString *)title {
    CLWritingPaper *paper = [[CLWritingPaper alloc] initWithTitle:title frame:self.paperHost.bounds];
    paper.delegate = self;
    paper.canvas.delegate = self;
    return paper;
}
- (DrawingCanvasView *)canvas { return self.activeWritingPaper.canvas; }

- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView {
    return scrollView == self.activeWritingPaper ? self.canvas : nil;
}
- (void)selectWritingPaper:(CLWritingPaper *)paper {
    self.pendingGuideFocus = CGRectNull;
    [self.activeWritingPaper removeFromSuperview];
    self.activeWritingPaper = paper;
    paper.frame = self.paperHost.bounds;
    [self.paperHost insertSubview:paper belowSubview:self.guideTarget];
    self.paperButton.accessibilityValue = paper.title;
    [paper fitCanvas];
    [self updateWritingGuideFrom:CGRectNull];
}
- (void)resetWritingPapers {
    WordProblem *word = self.wordProblem;
    CLWritingPaper *paper = [self writingPaperWithTitle:word ? @"題目草稿" : @"計算紙"];
    ArithmeticProblem *problem = word ? nil : self.arithmeticProblem;
    SettingsManager *settings = SettingsManager.sharedInstance;
    [paper.canvas applyGuide:word ? [HandwritingGuide guideForWordProblem:word minimumSize:CGSizeZero]
        : [HandwritingGuide guideWithNumber1:problem.number1 number2:problem.number2 operator:problem.operatorSymbol minimumSize:CGSizeZero
            style:settings.multiplicationStyle padZeros:settings.padMultiplicationZeros]];
    self.writingPapers = [NSMutableArray arrayWithObject:paper];
    [self selectWritingPaper:paper];
}
- (void)revealWritingGuide {
    [self.view layoutIfNeeded];
    [self.activeWritingPaper revealGuide];
    [self updateWritingViewport];
}
- (void)updateWritingTargetAndNavigation {
    DrawingCanvasView *canvas = self.canvas;
    BOOL complete = canvas.guideCompleted, writes = canvas.guideAdvancesOnTouch;
    NSUInteger count = canvas.guideStepCount, index = canvas.guideStepIndex;
    self.guideTarget.hidden = !count || complete;
    if (count && !complete) {
        BOOL triggered = writes && canvas.guideTargetTriggered;
        self.guideTarget.accessibilityLabel = !writes ? @"檢查範圍" : triggered ? @"已觸發書寫區" : @"目前書寫區";
        self.guideTarget.accessibilityValue = canvas.guidePrompt;
        self.guideTarget.accessibilityHint = !writes ? @"寫好後可自行對照答案" : triggered
            ? @"可繼續補寫，此框不會再次自動推進" : @"筆跡碰到亮框後，1 秒就會進入下一步";
    }
    self.guidePrevious.enabled = count > 0 && (complete || index > 0);
    self.guidePrevious.alpha = self.guidePrevious.enabled ? 1 : 0.35;
    self.writingGuideCanAdvance = !complete && (index + 1 < count || writes);
    [self updateWritingViewport];
}
- (void)updateWritingViewport {
    CLWritingPaper *paper = self.activeWritingPaper;
    NSUInteger count = paper.pageCount;
    self.pageButton.hidden = count < 2;
    if (count > 1) {
        NSUInteger current = paper.pageIndex;
        NSString *title = [NSString stringWithFormat:@"%lu/%lu", (unsigned long)current + 1, (unsigned long)count];
        if (![title isEqualToString:self.pageButton.currentTitle]) {
            [self.pageButton setTitle:title forState:UIControlStateNormal];
            self.pageButton.accessibilityValue = title;
            NSMutableArray<UIAction *> *pages = [NSMutableArray array];
            __weak typeof(self) weakSelf = self;
            for (NSUInteger index = 0; index < count; index++) {
                NSString *name = [NSString stringWithFormat:@"第 %lu 頁", (unsigned long)index + 1];
                UIAction *choice = [UIAction actionWithTitle:name image:nil identifier:nil handler:^(UIAction *action) {
                    [weakSelf.activeWritingPaper showPage:index];
                    [weakSelf updateWritingViewport];
                }];
                choice.state = index == current ? UIMenuElementStateOn : UIMenuElementStateOff;
                [pages addObject:choice];
            }
            self.pageButton.menu = [UIMenu menuWithTitle:@"計算紙" children:pages];
        }
    }
    if (!self.guideTarget.hidden) self.guideTarget.frame = [self.canvas convertRect:self.canvas.guideFocusRect toView:self.paperHost];
    BOOL reveal = self.activeWritingPaper.needsGuideReveal;
    self.guideNext.enabled = reveal || self.writingGuideCanAdvance;
    NSString *nextLabel = reveal ? @"顯示目前書寫格" : @"引導下一步";
    if (![self.guideNext.accessibilityLabel isEqualToString:nextLabel]) {
        self.guideNext.accessibilityLabel = nextLabel;
        [self.guideNext setImage:[UIImage systemImageNamed:reveal ? @"scope" : @"chevron.forward"] forState:UIControlStateNormal];
    }
    self.guideNext.alpha = self.guideNext.enabled ? 1 : 0.35;
}
- (void)drawingCanvas:(DrawingCanvasView *)canvas didAdvanceGuideFromRect:(CGRect)previousTarget {
    if (canvas == self.canvas) [self updateWritingGuideFrom:previousTarget];
}
- (void)drawingCanvasDidFinishStroke:(DrawingCanvasView *)canvas {
    if (canvas != self.canvas) return;
    [self.activeWritingPaper fitCanvas];
    CGRect pending = self.pendingGuideFocus;
    self.pendingGuideFocus = CGRectNull;
    if (CGRectIsNull(pending)) [self updateWritingTargetAndNavigation];
    else [self updateWritingGuideFrom:pending];
}
- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    if (scrollView == self.activeWritingPaper) [self updateWritingViewport];
}
- (void)buildWritingGuideMenu {
    NSArray<NSString *> *titles = @[@"數量與列式", @"運算符號", @"計算步驟", @"進位記號", @"借位記號", @"檢查", @"全部開啟", @"全部關閉"];
    NSUInteger optionCount = titles.count - 2;
    NSMutableArray<UIAction *> *options = [NSMutableArray array];
    NSMutableArray<UIAction *> *presets = [NSMutableArray array];
    __weak typeof(self) weakSelf = self;
    for (NSUInteger index = 0; index < titles.count; index++) {
        BOOL toggle = index < optionCount;
        HandwritingGuideOptions mask = toggle ? 1 << index : index == optionCount ? HandwritingGuideOptionAll : 0;
        NSString *identifier = toggle ? [NSString stringWithFormat:@"writing.guide.option.%lu", (unsigned long)index] : nil;
        UIImage *image = toggle ? nil : [UIImage systemImageNamed:mask ? @"checkmark.circle" : @"circle"];
        UIAction *action = [UIAction actionWithTitle:titles[index] image:image identifier:identifier handler:^(UIAction *selected) {
            [weakSelf applyWritingGuideOptions:toggle ? SettingsManager.sharedInstance.handwritingGuideOptions ^ mask : mask];
        }];
        action.attributes = UIMenuElementAttributesKeepsMenuPresented;
        if (toggle) action.state = SettingsManager.sharedInstance.handwritingGuideOptions & mask ? UIMenuElementStateOn : UIMenuElementStateOff;
        [toggle ? options : presets addObject:action];
    }
    self.guideOptionActions = options;
    SettingsManager *settings = SettingsManager.sharedInstance;
    UIAction *mode = [UIAction actionWithTitle:settings.freeWriting ? @"切換為引導書寫" : @"切換為自由書寫"
        image:[UIImage systemImageNamed:@"pencil"] identifier:nil handler:^(UIAction *selected) {
            settings.freeWriting = !settings.freeWriting;
            if (!settings.freeWriting && !settings.handwritingGuideOptions) settings.handwritingGuideOptions = HandwritingGuideOptionAll;
            [weakSelf buildWritingGuideMenu];
            [weakSelf applyWritingGuideOptions:settings.handwritingGuideOptions];
        }];
    NSArray *items = settings.freeWriting ? @[mode] : @[mode, PracticeInlineMenu(presets), PracticeInlineMenu(options)];
    self.guideToggle.menu = [UIMenu menuWithTitle:@"手寫引導" children:items];
}
- (void)applyWritingGuideOptions:(HandwritingGuideOptions)options {
    CGRect previous = self.canvas.guideFocusRect;
    SettingsManager.sharedInstance.handwritingGuideOptions = options;
    [SettingsManager.sharedInstance saveSettings];
    for (CLWritingPaper *paper in self.writingPapers) {
        paper.canvas.freeWriting = SettingsManager.sharedInstance.freeWriting;
        paper.canvas.guideOptions = options;
    }
    for (NSUInteger index = 0; index < self.guideOptionActions.count; index++) {
        self.guideOptionActions[index].state = options & (1 << index) ? UIMenuElementStateOn : UIMenuElementStateOff;
    }
    [self updateWritingGuideFrom:previous];
}
- (NSArray<UIMenuElement *> *)writingPaperChoices {
    NSMutableArray<UIMenuElement *> *items = [NSMutableArray array];
    __weak typeof(self) weakSelf = self;
    if (!self.equationRevealed && !self.session.awaitingNext) {
        [items addObject:[UIAction actionWithTitle:@"看題目的算式" image:[UIImage systemImageNamed:@"equal"] identifier:nil
            handler:^(UIAction *action) { [weakSelf revealEquation]; }]];
    }
    NSMutableArray<UIAction *> *papers = [NSMutableArray array];
    for (CLWritingPaper *paper in self.writingPapers) {
        UIAction *action = [UIAction actionWithTitle:paper.title image:nil identifier:nil handler:^(UIAction *selected) {
            [weakSelf selectWritingPaper:paper];
        }];
        action.state = paper == self.activeWritingPaper ? UIMenuElementStateOn : UIMenuElementStateOff;
        [papers addObject:action];
    }
    [items addObject:PracticeInlineMenu(papers)];
    return items;
}

- (UIMenu *)writingPaperMenu {
    __weak typeof(self) weakSelf = self;
    UIDeferredMenuElement *choices = [UIDeferredMenuElement elementWithUncachedProvider:^(void (^completion)(NSArray<UIMenuElement *> *)) {
        completion([weakSelf writingPaperChoices] ?: @[]);
    }];
    NSMutableArray<UIAction *> *methods = [NSMutableArray array];
    for (NSArray<NSString *> *entry in @[@[@"+", @"加法"], @[@"-", @"減法"], @[@"×", @"乘法"], @[@"÷", @"除法"]]) {
        [methods addObject:[UIAction actionWithTitle:entry.lastObject image:nil identifier:nil handler:^(UIAction *action) {
            [weakSelf presentCalculationPaperForOperator:entry.firstObject name:entry.lastObject];
        }]];
    }
    UIMenu *newPaper = [UIMenu menuWithTitle:@"新增計算紙" image:[UIImage systemImageNamed:@"plus"] identifier:nil options:0 children:methods];
    return [UIMenu menuWithTitle:@"計算紙" children:@[choices, newPaper]];
}
static NSInteger CalculationOperand(NSString *text) {
    if (!text.length) return NSNotFound;
    NSInteger value;
    NSScanner *scanner = [NSScanner scannerWithString:text];
    return [scanner scanInteger:&value] && scanner.isAtEnd && value >= 0 && value <= 99999 ? value : NSNotFound;
}

- (void)presentCalculationPaperForOperator:(NSString *)operation name:(NSString *)name {
    if (self.presentedViewController) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[name stringByAppendingString:@"計算紙"]
        message:@"填入你想試算的兩個數。" preferredStyle:UIAlertControllerStyleAlert];
    __block NSInteger first = NSNotFound, second = NSNotFound;
    __weak typeof(self) weakSelf = self;
    UIAlertAction *start = [UIAlertAction actionWithTitle:@"開始試算" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSAssert(first != NSNotFound && second != NSNotFound, @"計算紙需要兩個數。");
        [weakSelf createCalculationPaperWithNumber:first second:second operation:operation name:name];
    }];
    start.enabled = NO;
    __weak UIAlertController *weakAlert = alert;
    for (NSUInteger index = 0; index < 2; index++) {
        [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.placeholder = index == 0 ? @"第一個數" : @"第二個數";
            field.accessibilityIdentifier = index == 0 ? @"writing.paper.number1" : @"writing.paper.number2";
            field.keyboardType = UIKeyboardTypeNumberPad;
            [field addAction:[UIAction actionWithHandler:^(__kindof UIAction *action) {
                UIAlertController *form = weakAlert;
                first = CalculationOperand(form.textFields[0].text);
                second = CalculationOperand(form.textFields[1].text);
                NSString *error = nil;
                if (first == NSNotFound || second == NSNotFound) error = @"填入兩個0～99999的整數。";
                else if ([operation isEqualToString:@"÷"] && second == 0) error = @"除數要大於0。";
                else if ([operation isEqualToString:@"-"] && first < second)
                    error = @"這裡練習非負數減法，第一個數要不小於第二個數。";
                start.enabled = error == nil;
                form.message = error ?: @"準備好就開始試算。";
            }] forControlEvents:UIControlEventEditingChanged];
        }];
    }
    [alert addAction:start];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)createCalculationPaperWithNumber:(NSInteger)first second:(NSInteger)second
                               operation:(NSString *)operation name:(NSString *)name {
    NSString *title = [NSString stringWithFormat:@"%@紙 %lu：%ld %@ %ld", name,
        (unsigned long)self.writingPapers.count, (long)first, ArithmeticOperatorGlyph(operation), (long)second];
    CLWritingPaper *paper = [self writingPaperWithTitle:title];
    SettingsManager *settings = SettingsManager.sharedInstance;
    [paper.canvas applyGuide:[HandwritingGuide guideWithNumber1:first number2:second operator:operation minimumSize:CGSizeZero
        style:settings.multiplicationStyle padZeros:settings.padMultiplicationZeros]];
    [self.writingPapers addObject:paper];
    [self selectWritingPaper:paper];
    [self revealWritingGuide];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (!self.workspace) return;
    BOOL largeText = UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory);
    if (self.writingMode) {
        CGSize available = self.view.safeAreaLayoutGuide.layoutFrame.size;
        CGFloat controlWidth = WritingControlWidth(available);
        if (self.writingControlWidth.constant != controlWidth) [self updateWritingControlsForWidth:controlWidth];
        UIStackView *row = (UIStackView *)self.scroll.superview;
        CGFloat toolsWidth = CGRectGetWidth(self.writingTools.bounds) + row.spacing;
        BOOL center = self.kind != PracticeKindStory && available.width > available.height
            && CGRectGetWidth(row.bounds) - 2 * toolsWidth >= 240;
        CGFloat leading = center ? toolsWidth : 0;
        if (row.directionalLayoutMargins.leading != leading) {
            row.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(0, leading, 0, 0);
            self.progressLabel.textAlignment = self.equationLabel.textAlignment = center ? NSTextAlignmentCenter : NSTextAlignmentNatural;
        }
        CGFloat limit = MAX(44, MIN(self.kind == PracticeKindStory ? (largeText ? 112 : 88) : 72, available.height * 0.25));
        if (self.writingQuestionLimit.constant != limit) self.writingQuestionLimit.constant = limit;
        CGFloat guideWidth = MAX(1, self.guidePromptScroll.bounds.size.width);
        NSArray<NSString *> *prompts = self.canvas.guidePromptsForLayout;
        UIFont *font = self.guideLabel.font;
        if (guideWidth != self.measuredGuideWidth || prompts != self.measuredGuidePrompts || ![font isEqual:self.measuredGuideFont]) {
            CGFloat guideHeight = TeachingBoardMaximumTextHeight(prompts, font, guideWidth, NO);
            self.writingGuideHeight.constant = self.canvas.guideStepCount
                ? MAX(44, MIN(largeText ? 88 : 64, guideHeight + 8)) : 0;
            self.measuredGuidePrompts = prompts;
            self.measuredGuideFont = font;
            self.measuredGuideWidth = guideWidth;
        }
        if (self.activeWritingPaper) {
            [self.activeWritingPaper fitCanvas];
            [self updateWritingTargetAndNavigation];
        }
        return;
    }
    BOOL wide = self.view.bounds.size.width > self.view.bounds.size.height;
    UILayoutConstraintAxis axis = wide ? UILayoutConstraintAxisHorizontal : UILayoutConstraintAxisVertical;
    if (self.workspace.axis != axis) {
        self.trayHeight.active = NO;
        self.wideTrayWidth.active = NO;
        self.workspace.axis = axis;
        self.workspace.spacing = wide ? 24 : 12;
        self.workspace.directionalLayoutMargins = wide ? NSDirectionalEdgeInsetsMake(12, 20, 12, 20)
                                                               : NSDirectionalEdgeInsetsMake(8, 16, 12, 16);
        self.trayHeight.active = !wide;
        self.wideTrayWidth.active = wide;
    }
    CGFloat height = largeText ? 328 : 264;
    if (self.trayHeight.constant != height) self.trayHeight.constant = height;
}

#if DEBUG
static id PracticeFixtureQuestion(NSDictionary *entry) {
    NSArray *equation = entry[@"equation"];
    NSCAssert(equation.count == 4, @"A practice fixture requires two operands, an operator and an answer.");
    NSInteger first = [equation[0] integerValue], second = [equation[1] integerValue], answer = [equation[3] integerValue];
    NSString *operation = equation[2];
    if (!entry[@"story"]) return [[ArithmeticProblem alloc] initWithNumber1:first number2:second operator:operation answer:answer];

    NSDictionary *group = entry[@"grouping"];
    GroupingStoryContext *context = nil;
    if (group) {
        NSArray<NSString *> *meanings = @[@"buildEqualGroups", @"shareEqually", @"makeGroupsOf"];
        NSUInteger meaning = [meanings indexOfObject:group[@"meaning"]];
        NSCAssert(meaning != NSNotFound, @"Unknown practice fixture grouping.");
        context = [[GroupingStoryContext alloc] initWithMeaning:(GroupingStoryMeaning)meaning itemName:group[@"item"]
            itemUnit:group[@"itemUnit"] groupName:group[@"group"] answerUnit:entry[@"unit"]];
    }
    NSArray<NSNumber *> *fraction = entry[@"fraction"];
    NSString *unknown = entry[@"unknown"];
    return [[WordProblem alloc] initWithStory:entry[@"story"] templateID:entry[@"id"] grade:[entry[@"grade"] integerValue]
        number1:first number2:second operator:operation answer:answer unit:entry[@"unit"] details:(WordProblemDetails){
            .missingAddend = [unknown isEqualToString:@"addend"], .missingSubtrahend = [unknown isEqualToString:@"subtrahend"],
            .missingMinuend = [unknown isEqualToString:@"minuend"], .remainder = [entry[@"remainder"] integerValue],
            .number3 = [entry[@"third"] integerValue], .operator2 = entry[@"secondOperation"], .intermediate = [entry[@"intermediate"] integerValue],
            .isFractionAnswer = fraction != nil, .answerNumerator = fraction[0].integerValue, .answerDenominator = fraction[1].integerValue,
            .groupingContext = context
        }];
}

- (NSArray *)debugFixtureQuestions {
    NSArray<NSString *> *arguments = NSProcessInfo.processInfo.arguments;
    NSUInteger index = [arguments indexOfObject:@"-CalcuLaterScenario"];
    if (index == NSNotFound || index + 1 >= arguments.count) return nil;
    NSString *mode;
    if (self.kind == PracticeKindStory) mode = @"story";
    else if (self.kind == PracticeKindDrill) mode = @"drill";
    else if (self.lesson.kind == LessonKindMakeTen) mode = @"makeTen";
    else if (self.lesson.kind == LessonKindBreakTen) mode = @"breakTen";
    else return nil;

    static NSDictionary *catalog;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURL *url = [NSBundle.mainBundle URLForResource:@"PracticeFixtures" withExtension:@"plist"];
        NSAssert(url, @"Debug builds require PracticeFixtures.plist.");
        catalog = [NSDictionary dictionaryWithContentsOfURL:url error:nil];
        NSAssert(catalog, @"Unable to load the practice fixtures.");
    });
    NSArray<NSDictionary *> *fixtures = catalog[mode][arguments[index + 1]];
    if (!fixtures) return nil;
    NSMutableArray *questions = [NSMutableArray arrayWithCapacity:fixtures.count];
    for (NSDictionary *entry in fixtures) [questions addObject:PracticeFixtureQuestion(entry)];
    return questions;
}
#endif

- (id (^)(id))questionProvider {
    if (self.kind == PracticeKindStory) return [WordProblemGenerator questionProviderForGrade:self.grade];
    SettingsManager *settings = SettingsManager.sharedInstance;
    return [ProblemGenerator questionProviderForTier:(DrillTier)settings.drillTier
        allowAddition:settings.operationAddition allowSubtraction:settings.operationSubtraction
        allowMultiplication:settings.operationMultiplication allowDivision:settings.operationDivision];
}

- (void)beginNewRun {
    NSArray *questions = nil;
#if DEBUG
    questions = [self debugFixtureQuestions];
#endif
    if (!questions && self.lesson) questions = [self.lesson generateSessionProblems];
    if (questions) {
        [self beginSession:[[PracticeSession alloc] initWithQuestions:questions] review:NO];
        return;
    }
    id (^provider)(id) = [self questionProvider];
    if (SettingsManager.sharedInstance.unlimitedPractice) {
        [self beginSession:[[PracticeSession alloc] initWithQuestionProvider:provider] review:NO];
        return;
    }
    NSMutableArray *batch = [NSMutableArray arrayWithCapacity:10];
    for (NSUInteger i = 0; i < 10; i++) [batch addObject:provider(batch.lastObject)];
    [self beginSession:[[PracticeSession alloc] initWithQuestions:batch] review:NO];
}

- (void)beginSession:(PracticeSession *)session review:(BOOL)review {
    self.session = session;
    self.reviewRun = review;
    self.correctStreak = 0;
    [self.summaryScroll removeFromSuperview];
    self.summaryScroll = nil;
    [self updateWorkspaceVisibility];
    if (!self.intro) [self loadCurrentQuestion];
}

- (ArithmeticProblem *)arithmeticProblem {
    if (!self.preparedProblem) self.preparedProblem = self.wordProblem ? self.wordProblem.toArithmeticProblem : self.session.currentQuestion;
    return self.preparedProblem;
}
- (NSString *)equationRevealing:(BOOL)reveal {
    if (self.wordProblem) return [self.wordProblem equationTextRevealingAnswer:reveal];
    ArithmeticProblem *p = self.arithmeticProblem;
    return ArithmeticEquation(p.number1, p.operatorSymbol, p.number2, reveal ? @(p.answer).stringValue : @"?");
}
- (BOOL)isLastQuestion {
    return !self.session.unlimited && self.session.currentIndex + 1 == self.session.questions.count;
}

- (void)updateAnswerPresentationAfterResult:(NSNumber *)correct {
    if (correct && !self.writingMode) {
        if (!self.feedbackScroll) [self buildAnswerFeedback];
        BOOL success = correct.boolValue;
        if (!success) [self.mcq revealCorrectChoice];
        [self.feedbackScroll setContentOffset:CGPointZero animated:NO];
        self.feedbackTitle.text = success ? @"答對了！" : @"這一題，一起學會了";
        self.feedbackDetail.text = self.session.usedHelp ? @"會找方法，也是一種進步。準備好再往下走。"
            : self.session.attempts > 1 ? @"你再試了一次，找到答案了。" : @"把答案看清楚，準備好了再繼續。";
        self.statusLabel.text = success ? [NSString stringWithFormat:@"答對了！連對 ×%ld", (long)self.correctStreak]
            : @"慢慢來，做法可以再看一次。";
        [self.nextButton setTitle:[self isLastQuestion] ? @"看看這次收穫" : @"我懂了，下一題" forState:UIControlStateNormal];
    }
    BOOL resolved = self.session.awaitingNext;
    BOOL showsEquation = !self.wordProblem || self.equationRevealed || resolved;
    self.equationLabel.text = showsEquation ? [self equationRevealing:resolved] : @"";
    self.equationLabel.hidden = !showsEquation;
    self.equationButton.hidden = showsEquation;
    if (self.mcq.hidden != resolved) self.mcq.hidden = resolved;
    self.feedbackScroll.hidden = !resolved;
    if (self.writingMode) [self updateWritingControlsForWidth:WritingControlWidth(self.view.safeAreaLayoutGuide.layoutFrame.size)];
    [self.view setNeedsLayout];
    if (correct) UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification,
        self.writingMode ? self.equationLabel : self.feedbackTitle);
}

- (void)loadCurrentQuestion {
    if (self.session.finished) { [self showSummary]; return; }
    [SpeechManager.sharedInstance stop];
    id question = self.session.currentQuestion;
    WordProblem *word = self.wordProblem = [question isKindOfClass:WordProblem.class] ? question : nil;
    self.preparedProblem = nil;
    self.equationRevealed = NO;
    self.writtenMistakeHint = nil;
    self.progressLabel.text = self.session.unlimited
        ? [NSString stringWithFormat:@"第 %lu 題 · ∞", (unsigned long)self.session.currentIndex + 1]
        : [NSString stringWithFormat:@"%@第 %lu 題 · 共 %lu 題", self.reviewRun ? @"再練一次 · " : @"",
            (unsigned long)self.session.currentIndex + 1, (unsigned long)self.session.questions.count];
    if (!self.writingMode) {
        self.progress.hidden = self.session.unlimited;
        if (!self.session.unlimited) self.progress.progress = (float)self.session.currentIndex / self.session.questions.count;
        self.detailLabel.text = self.lesson ? self.lesson.title : self.kind == PracticeKindStory
            ? [NSString stringWithFormat:@"%ld 年級", (long)self.grade]
            : [ProblemGenerator titleForTier:(DrillTier)SettingsManager.sharedInstance.drillTier];
        self.statusLabel.text = @"自己試試，不急著猜。";
        [self.mascot setEmotion:MascotEmotionIdle];
        if (word.isFractionAnswer) {
            NSInteger index = NSNotFound;
            NSArray *choices = [DistractorGenerator fractionChoicesForNumerator:word.answerNumerator
                denominator:word.answerDenominator outCorrectIndex:&index];
            [self.mcq configureWithChoiceTitles:choices correctIndex:index];
        } else {
            ArithmeticProblem *problem = self.arithmeticProblem;
            if (self.lesson.usesWrittenMultiplication) {
                problem = [problem copy];
                self.writtenMistake = problem.auxiliaryDistractor = [DistractorGenerator writtenMultiplicationErrorForProblem:problem];
                self.writtenMistakeHint = problem.number2 >= 10 ? @"再看看十位那一列要從哪一欄開始寫。"
                    : ArithmeticUnitsDigit(problem.number1) * problem.number2 >= 10
                    ? @"個位算出的進位，有加進十位嗎？" : @"想想看，十位是幾個十？";
            }
            [self.mcq configureWithProblem:problem];
        }
    } else {
        [self resetWritingPapers];
    }
    self.storyLabel.text = word.storyText;
    [self.scroll setContentOffset:CGPointZero animated:NO];
    [self updateAnswerPresentationAfterResult:nil];
    if (word && SettingsManager.sharedInstance.soundEffectsEnabled && !UIAccessibilityIsVoiceOverRunning()) {
        [self speakQuestion];
    }
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,
        word ? self.storyLabel : self.equationLabel);
}

- (void)mcqView:(MultipleChoiceAnswerView *)view didChoose:(NSInteger)value result:(MCQResult)result {
    BOOL correct = result == MCQResultCorrect;
    if (![self.session submitCorrect:correct]) return;
    self.correctStreak = correct ? self.correctStreak + 1 : 0;
    SoundEffect feedback = !correct ? SoundEffectWrong : self.correctStreak % 5 == 0 ? SoundEffectCheer : SoundEffectCorrect;
    [SoundManager.sharedInstance play:feedback];
    [self.mascot setEmotion:correct ? MascotEmotionHappy : MascotEmotionThinking];
    if (self.session.awaitingNext) {
        [self updateAnswerPresentationAfterResult:@(correct)];
        return;
    }
    BOOL needsHelp = self.session.attempts == 2;
    NSString *hint = value == self.writtenMistake ? self.writtenMistakeHint : nil;
    self.statusLabel.text = needsHelp ? @"我們一起看看做法，再回來試試。" : (hint ?: @"沒關係，再想想看。");
    if (needsHelp) [self helpTapped];
    else UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, self.statusLabel.text);
}

- (void)primaryAnswerTapped {
    if ([self.session advance]) [self loadCurrentQuestion];
    else if (self.writingMode && !self.session.awaitingNext && !self.session.finished) {
        [self.session revealAnswer];
        [self updateAnswerPresentationAfterResult:@NO];
    }
}
#if DEBUG
- (NSString *)helpPresentationIdentity:(UIViewController *)controller {
    return controller ? [NSString stringWithFormat:@"%@:%p", NSStringFromClass(controller.class),
        (__bridge void *)controller] : @"none";
}
- (void)recordHelpPresentationEvent:(NSString *)event destination:(UIViewController *)destination {
    if (!self.helpPresentationEvents) return;
    UIViewController *presented = self.presentedViewController;
    UIViewController *presenting = self.presentingViewController;
    UIView *practiceView = self.viewIfLoaded;
    UIView *destinationView = destination.viewIfLoaded;
    self.helpPresentationSequence += 1;
    NSString *line = [NSString stringWithFormat:
        @"seq=%lu uptime=%.6f event=%@ question=%d summary=%d practice=%@ window=%d "
         "beingPresented=%d beingDismissed=%d presented=%@ presentedBeingPresented=%d presentedBeingDismissed=%d "
         "presenting=%@ presentingBeingPresented=%d presentingBeingDismissed=%d "
         "destination=%@ destinationWindow=%d destinationBeingPresented=%d destinationBeingDismissed=%d "
         "helpEnabled=%d helpHidden=%d",
        (unsigned long)self.helpPresentationSequence, NSProcessInfo.processInfo.systemUptime, event,
        self.session.currentQuestion != nil, self.showingSummary, [self helpPresentationIdentity:self],
        practiceView.window != nil, self.isBeingPresented, self.isBeingDismissed,
        [self helpPresentationIdentity:presented], presented.isBeingPresented, presented.isBeingDismissed,
        [self helpPresentationIdentity:presenting], presenting.isBeingPresented, presenting.isBeingDismissed,
        [self helpPresentationIdentity:destination], destinationView.window != nil,
        destination.isBeingPresented, destination.isBeingDismissed, self.helpButton.enabled, self.helpButton.hidden];
    [self.helpPresentationEvents addObject:line];
    // A bounded, opt-in observation, not a delivery guarantee or a completion signal.
    while (self.helpPresentationEvents.count > 24) {
        [self.helpPresentationEvents removeObjectAtIndex:0];
    }
    NSString *trace;
    while (YES) {
        NSUInteger dropped = self.helpPresentationSequence - self.helpPresentationEvents.count;
        trace = [NSString stringWithFormat:
            @"help-presentation-trace-v1 seen=%lu retained=%lu dropped=%lu status=%@\n%@",
            (unsigned long)self.helpPresentationSequence, (unsigned long)self.helpPresentationEvents.count,
            (unsigned long)dropped, dropped ? @"truncated-inconclusive" : @"retained-events-only",
            [self.helpPresentationEvents componentsJoinedByString:@"\n"]];
        if ([trace lengthOfBytesUsingEncoding:NSUTF8StringEncoding] <= 16 * 1024) break;
        [self.helpPresentationEvents removeObjectAtIndex:0];
    }
    self.scroll.accessibilityValue = trace;
    // Never load a destination view, change accessibility membership, or force layout.
    self.helpDiagnosticExplanation.viewIfLoaded.accessibilityValue = trace;
}
#endif
- (void)helpTapped {
#if DEBUG
    [self recordHelpPresentationEvent:@"helpTapped-entry" destination:nil];
#endif
    BOOL allowed = self.session.currentQuestion && !self.presentedViewController && !self.showingSummary;
#if DEBUG
    [self recordHelpPresentationEvent:allowed ? @"guard-passed" : @"guard-rejected" destination:nil];
#endif
    if (!allowed) return;
    [self.session markHelpUsed];
    [SpeechManager.sharedInstance stop];
    ArithmeticProblem *problem = self.arithmeticProblem;
    BOOL written = self.lesson.usesWrittenMultiplication;
    WordProblem *word = written ? nil : self.wordProblem;
    BOOL needsPlaceValue = MAX(problem.number1, MAX(problem.number2, problem.answer)) > 20;
    UIViewController *explanation = written ? nil : [GroupingTeachingViewController controllerForProblem:problem wordProblem:word];
    if (!explanation && !written && needsPlaceValue) {
        explanation = [[VerticalTeachingViewController alloc] initWithProblem:problem wordProblem:word];
    }
    if (!explanation) {
        explanation = [[ExplanationViewController alloc]
            initWithArithmeticProblem:problem wordProblem:word lesson:self.lesson];
    }
#if DEBUG
    if (self.helpPresentationEvents) {
        if ([explanation isKindOfClass:ExplanationViewController.class]) {
            ExplanationViewController *observedExplanation = (ExplanationViewController *)explanation;
            self.helpDiagnosticExplanation = observedExplanation;
            __weak typeof(self) weakSelf = self;
            observedExplanation.helpPresentationObservation = ^(ExplanationViewController *controller, NSString *event) {
                [weakSelf recordHelpPresentationEvent:event destination:controller];
            };
        }
        [self recordHelpPresentationEvent:@"destination-selected" destination:explanation];
        [self recordHelpPresentationEvent:@"presentation-request" destination:explanation];
    }
#endif
    [self presentViewController:explanation animated:YES completion:nil];
#if DEBUG
    [self recordHelpPresentationEvent:@"presentation-returned" destination:explanation];
#endif
}
- (void)revealEquation {
    if (!self.wordProblem || self.equationRevealed) return;
    self.equationRevealed = YES;
    [self updateAnswerPresentationAfterResult:nil];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.equationLabel);
}
- (void)speakQuestion { [SpeechManager.sharedInstance speak:self.wordProblem.storyText ?: [self equationRevealing:NO]]; }
- (void)updateWritingGuideFrom:(CGRect)previous {
    self.guideBar.hidden = self.canvas.guideStepCount == 0;
    BOOL changed = ![self.guideLabel.text isEqualToString:self.canvas.guidePrompt];
    self.guideLabel.text = self.canvas.guidePrompt;
    if (changed) [self.guidePromptScroll setContentOffset:CGPointZero animated:NO];
    self.guideLabel.accessibilityValue = self.canvas.guideCompleted ? @"引導已完成"
        : [NSString stringWithFormat:@"第 %lu 步，共 %lu 步",
            (unsigned long)self.canvas.guideStepIndex + 1, (unsigned long)self.canvas.guideStepCount];
    BOOL enabled = !self.canvas.freeWriting && self.canvas.guideOptions != 0;
    self.guideToggle.accessibilityValue = self.canvas.freeWriting ? @"自由書寫" : enabled ? @"開啟，可調整個別引導" : @"全部關閉";
    self.guideToggle.accessibilityTraits = UIAccessibilityTraitButton
        | (enabled ? UIAccessibilityTraitSelected : 0);
    [self.view setNeedsLayout];
    if (!CGRectIsNull(previous)) {
        if (self.canvas.hasActiveStroke) self.pendingGuideFocus = previous;
        else [self revealWritingGuide];
    }
    [self updateWritingTargetAndNavigation];
}
- (void)writingGuideTapped:(UIButton *)sender {
    BOOL forward = sender == self.guideNext;
    if (forward && self.activeWritingPaper.needsGuideReveal) {
        [self revealWritingGuide];
        return;
    }
    CGRect previous = self.canvas.guideFocusRect;
    BOOL changed = forward ? [self.canvas advanceGuide] : [self.canvas previousGuide];
    if (!changed) return;
    [self updateWritingGuideFrom:previous];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, self.canvas.guidePrompt);
}
- (void)undo { [self.canvas undoLastStroke]; }
- (void)clear { [self.canvas clearCanvas]; }
- (void)showIntro {
    self.intro = [[LessonIntroView alloc] initWithLesson:self.lesson];
    self.intro.delegate = self;
    ChildMountView(self.intro, self.view, self.toolbar.bottomAnchor, self.view.safeAreaLayoutGuide,
        NSDirectionalEdgeInsetsMake(12, 16, 12, 16));
    [self updateWorkspaceVisibility];
    [self.view layoutIfNeeded];
    [self.intro play];
}
- (void)lessonIntroDidFinish:(LessonIntroView *)introView {
    [introView stopPlayback];
    [introView removeFromSuperview];
    self.intro = nil;
    [self setupWorkspace];
    [self updateWorkspaceVisibility];
    [self loadCurrentQuestion];
#if DEBUG
    [self recordHelpPresentationEvent:@"intro-returned" destination:nil];
#endif
}

- (void)updateWorkspaceVisibility {
    BOOL visible = !self.intro && !self.showingSummary;
    self.workspace.hidden = !visible;
    self.helpButton.hidden = !visible;
    self.paperTools.alpha = visible ? 1 : 0;
    self.pageButton.alpha = visible ? 1 : 0;
}

- (BOOL)showingSummary { return self.summaryScroll != nil; }

- (UILabel *)appendSummaryLine:(NSString *)text
                          size:(CGFloat)size
                        weight:(UIFontWeight)weight
                         stack:(UIStackView *)stack {
    UILabel *label = PracticeLabel(size, weight, nil);
    label.text = text;
    label.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:label];
    return label;
}

- (void)showSummary {
    if (self.showingSummary) return;
    UIStackView *stack = [ChildUI scrollingColumnInView:self.view below:self.toolbar.bottomAnchor];
    self.summaryScroll = (UIScrollView *)stack.superview;
    self.summaryScroll.accessibilityIdentifier = @"session.summary";
    stack.spacing = 20;

    [SpeechManager.sharedInstance stop];
    [PracticeProgressStore.sharedInstance recordFinishedSession:self.session];
    if (self.lesson && !self.reviewRun) {
        [LessonProgressStore.sharedInstance recordLessonID:self.lesson.lessonID
            correct:self.session.independentCount outOf:self.session.questions.count];
    }
    [self updateWorkspaceVisibility];
    [self.activeWritingPaper removeFromSuperview];
    NSString *headingText = self.reviewRun ? @"再練一次，又進步了！" : @"今天又多會了一點！";
    UILabel *heading = [self appendSummaryLine:headingText size:32 weight:UIFontWeightBold stack:stack];
    heading.accessibilityTraits |= UIAccessibilityTraitHeader;
    [self appendSummaryLine:[NSString stringWithFormat:@"完成 %lu 題，給自己拍拍手。", (unsigned long)self.session.completedCount]
                       size:23 weight:UIFontWeightSemibold stack:stack];
    NSString *resultText = self.writingMode
        ? [NSString stringWithFormat:@"對照做法 %lu 題\n手寫答案由你自己確認。", (unsigned long)self.session.completedCount]
        : [NSString stringWithFormat:@"自己解開  %lu 題\n再試成功  %lu 題\n一起學會  %lu 題",
            (unsigned long)self.session.independentCount, (unsigned long)self.session.retriedCount,
            (unsigned long)self.session.guidedCount];
    UILabel *results = [self appendSummaryLine:resultText size:22 weight:UIFontWeightMedium stack:stack];
    results.accessibilityIdentifier = @"session.results";
    if (self.lesson) {
        NSInteger best = [LessonProgressStore.sharedInstance starsForLessonID:self.lesson.lessonID];
        NSString *record = [NSString stringWithFormat:@"最佳紀錄：%ld 顆星\n這次自己解開 %lu / %lu 題", (long)best,
            (unsigned long)self.session.independentCount, (unsigned long)self.session.questions.count];
        [self appendSummaryLine:record size:18 weight:UIFontWeightMedium stack:stack];
    }
    NSUInteger reviewCount = self.session.reviewQuestions.count;
    if (reviewCount && !self.writingMode) {
        NSString *title = [NSString stringWithFormat:self.session.unlimited ? @"再練最近 %lu 題" : @"再練這 %lu 題",
            (unsigned long)reviewCount];
        [stack addArrangedSubview:[self button:title color:ChildUI.lavender action:@selector(retryQuestions) identifier:@"session.review"]];
    }
    [stack addArrangedSubview:[self button:self.session.unlimited ? @"再來練習" : @"再來一小輪"
        color:ChildUI.mintGreen action:@selector(beginNewRun) identifier:@"session.again"]];
    [stack addArrangedSubview:[self button:@"先休息，回去看看" color:ChildUI.skyBlue action:@selector(dismissPractice) identifier:nil]];
    [SoundManager.sharedInstance play:SoundEffectCheer];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, heading);
}
- (void)retryQuestions {
    NSArray *questions = self.session.reviewQuestions;
    if (questions.count == 0) return;
    [self beginSession:[[PracticeSession alloc] initWithQuestions:questions] review:YES];
}
- (void)closeTapped {
    if (self.presentedViewController) return;
    if (self.showingSummary) { [self dismissPractice]; return; }
    if (self.session.unlimited && self.session.completedCount > 0) {
        [self.session finish];
        [self showSummary];
    } else if (self.session.unlimited || !(self.session.currentIndex || self.session.attempts || self.session.usedHelp)) {
        [self dismissPractice];
    } else {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"先休息一下嗎？"
            message:@"這一輪還沒完成。離開後，下次會開始新的一輪。" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"繼續練習" style:UIAlertActionStyleCancel handler:nil]];
        __weak typeof(self) weakSelf = self;
        [alert addAction:[UIAlertAction actionWithTitle:@"先休息" style:UIAlertActionStyleDefault
            handler:^(UIAlertAction *action) { [weakSelf dismissPractice]; }]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}
- (void)dismissPractice {
    [SpeechManager.sharedInstance stop];
    [self.intro stopPlayback];
    [self.presentingViewController dismissViewControllerAnimated:YES completion:nil];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [SpeechManager.sharedInstance stop];
    [self.intro stopPlayback];
}
- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
    [self.intro reframeSelectedSceneAfterTransition:coordinator];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [SoundManager.sharedInstance prepare];
    if (self.lesson.usesWrittenMultiplication && !self.showedMultiplicationExample) {
        self.showedMultiplicationExample = YES;
        NSInteger multiplier = self.lesson.kind == LessonKindTwoDigitByTwoDigit ? 13 : 3;
        ArithmeticProblem *example = [[ArithmeticProblem alloc] initWithNumber1:24 number2:multiplier
                                                                       operator:@"×" answer:24 * multiplier];
        ExplanationViewController *teaching = [[ExplanationViewController alloc]
            initWithArithmeticProblem:example wordProblem:nil lesson:self.lesson];
        teaching.introductoryExample = YES;
        [self presentViewController:teaching animated:YES completion:nil];
    }
}
@end
