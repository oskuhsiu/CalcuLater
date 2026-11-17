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

@interface CLWritingPaperScrollView : UIScrollView
@property (nonatomic, weak) DrawingCanvasView *canvas;
@end

@implementation CLWritingPaperScrollView
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer == self.panGestureRecognizer) {
        if (gestureRecognizer.numberOfTouches < 2) return NO;
        [self.canvas cancelActiveStroke];
    }
    return [super gestureRecognizerShouldBegin:gestureRecognizer];
}
@end

@interface CLWritingPaper : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, strong) DrawingCanvasView *canvas;
@property (nonatomic, strong) CLWritingPaperScrollView *viewport;
@property (nonatomic) CGSize fittedViewportSize;
@end

@implementation CLWritingPaper
@end

@interface PracticeViewController () <MultipleChoiceAnswerViewDelegate, LessonIntroViewDelegate, DrawingCanvasViewDelegate, UIScrollViewDelegate>
@property (nonatomic) PracticeKind kind;
@property (nonatomic, strong) Lesson *lesson;
@property (nonatomic) NSInteger grade;
@property (nonatomic, copy) NSString *prefix;
@property (nonatomic, strong) PracticeSession *session;
@property (nonatomic) BOOL reviewRun;
@property (nonatomic) BOOL writingMode;
@property (nonatomic) BOOL equationRevealed;
@property (nonatomic) BOOL showingSummary;
@property (nonatomic) NSInteger correctStreak;
@property (nonatomic, strong) UIView *toolbar;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *progressLabel;
@property (nonatomic, strong) ChildButton *helpButton;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) UIStackView *questionStack;
@property (nonatomic, strong) UILabel *detailLabel;
@property (nonatomic, strong) UILabel *problemLabel;
@property (nonatomic, strong) UILabel *storyLabel;
@property (nonatomic, strong) UILabel *equationLabel;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIProgressView *progress;
@property (nonatomic, strong) UIStackView *storyActions;
@property (nonatomic, strong) ChildButton *equationButton;
@property (nonatomic, strong) UIView *mascotHost;
@property (nonatomic, strong) MascotView *mascot;
@property (nonatomic, strong) DrawingCanvasView *canvas;
@property (nonatomic, strong) UIView *paperHost;
@property (nonatomic, strong) UIView *guideTarget;
@property (nonatomic) BOOL pendingAutoGuideFocus;
@property (nonatomic) CGRect previousAutoGuideTarget;
@property (nonatomic, strong) ChildButton *paperButton;
@property (nonatomic, strong) UIButton *writingSpeakButton;
@property (nonatomic, strong) NSMutableArray<CLWritingPaper *> *writingPapers;
@property (nonatomic, strong) CLWritingPaper *activeWritingPaper;
@property (nonatomic, strong) UIAlertController *writingSetupAlert;
@property (nonatomic, strong) NSNumber *writingNumber1;
@property (nonatomic, strong) NSNumber *writingNumber2;
@property (nonatomic, copy) NSString *writingSetupOperation;
@property (nonatomic, strong) UIAlertAction *writingStartAction;
@property (nonatomic, strong) UIStackView *writingTools;
@property (nonatomic, strong) ChildButton *writingClear;
@property (nonatomic, strong) ChildButton *writingUndo;
@property (nonatomic, strong) NSLayoutConstraint *writingToolsWidth;
@property (nonatomic, strong) NSLayoutConstraint *writingPaperWidth;
@property (nonatomic) BOOL writingControlsConfigured;
@property (nonatomic) BOOL compactWritingControls;
@property (nonatomic, strong) UIView *guideBar;
@property (nonatomic, strong) UILabel *guideLabel;
@property (nonatomic, strong) UIScrollView *guidePromptScroll;
@property (nonatomic, strong) ChildButton *guideToggle;
@property (nonatomic, copy) NSArray<UIAction *> *guideOptionActions;
@property (nonatomic, strong) UIButton *guidePrevious;
@property (nonatomic, strong) UIButton *guideNext;
@property (nonatomic, strong) NSLayoutConstraint *writingQuestionHeight;
@property (nonatomic, strong) NSLayoutConstraint *writingGuideHeight;
@property (nonatomic, strong) UIView *tray;
@property (nonatomic, strong) MultipleChoiceAnswerView *mcq;
@property (nonatomic, strong) UIStackView *feedback;
@property (nonatomic, strong) UIScrollView *feedbackScroll;
@property (nonatomic, strong) UILabel *feedbackTitle;
@property (nonatomic, strong) UILabel *feedbackDetail;
@property (nonatomic, strong) ChildButton *nextButton;
@property (nonatomic, strong) ChildButton *reviewButton;
@property (nonatomic, strong) ChildButton *checkWritingButton;
@property (nonatomic, strong) LessonIntroView *intro;
@property (nonatomic, strong) UIScrollView *summaryScroll;
@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *verticalConstraints;
@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *wideConstraints;
@property (nonatomic, strong) NSLayoutConstraint *trayHeight;
@property (nonatomic) BOOL wideLayout;
#if DEBUG
@property (nonatomic) BOOL helpPresentationDiagnosticsEnabled;
@property (nonatomic, strong) NSMutableArray<NSString *> *helpPresentationEvents;
@property (nonatomic) NSUInteger helpPresentationSequence;
@property (nonatomic) NSUInteger helpPresentationDroppedEvents;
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

- (UILabel *)labelWithSize:(CGFloat)size weight:(UIFontWeight)weight {
    UILabel *label = [[ChildWrappingLabel alloc] init];
    label.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody]
        scaledFontForFont:[ChildUI roundedFontOfSize:size weight:weight] maximumPointSize:size * 1.5];
    label.adjustsFontForContentSizeCategory = YES;
    label.textColor = ChildUI.brownText;
    label.numberOfLines = 0;
    return label;
}
- (ChildButton *)button:(NSString *)title color:(UIColor *)color action:(SEL)action {
    ChildButton *button = [ChildButton buttonWithTitle:title backgroundColor:color];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    NSLayoutConstraint *height = [button.heightAnchor constraintGreaterThanOrEqualToConstant:self.writingMode ? 44 : 60];
    height.priority = 999; // A hidden arranged subview must be allowed to collapse.
    height.active = YES;
    return button;
}
- (UIStackView *)verticalStack {
    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 16;
    return stack;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.writingMode = self.kind != PracticeKindLesson && SettingsManager.sharedInstance.answerMode == AnswerModeWriting;
    [DecorativeBackgroundView installInViewController:self
        theme:self.kind == PracticeKindDrill ? BackgroundThemeDrill : BackgroundThemeLessons];
    [self setupInterface];
    if (self.writingMode) [self.view layoutIfNeeded];
#if DEBUG
    self.helpPresentationDiagnosticsEnabled = [NSProcessInfo.processInfo.arguments
        containsObject:@"-CalcuLaterHelpPresentationDiagnostics"];
    if (self.helpPresentationDiagnosticsEnabled) {
        self.helpPresentationEvents = [NSMutableArray array];
        [self recordHelpPresentationEvent:@"armed" destination:nil];
    }
#endif
    [self beginNewRun];
    if (self.lesson && self.lesson.kind != LessonKindMultiplication) [self showIntro];
}

- (void)setupInterface {
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    self.toolbar = [[UIView alloc] init];
    self.toolbar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.toolbar];
    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    [close setImage:[UIImage systemImageNamed:@"chevron.backward"] forState:UIControlStateNormal];
    if (self.kind != PracticeKindLesson) {
        [close setImage:nil forState:UIControlStateNormal];
        [close setTitle:@"休息" forState:UIControlStateNormal];
        close.titleLabel.font = [ChildUI roundedFontOfSize:self.writingMode ? 17 : 20 weight:UIFontWeightSemibold];
    }
    [close setPreferredSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:23 weight:UIImageSymbolWeightBold] forImageInState:UIControlStateNormal];
    close.tintColor = ChildUI.brownText;
    close.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:0.8];
    close.layer.cornerRadius = self.writingMode ? 12 : 20;
    close.accessibilityLabel = @"先休息，離開練習";
    close.accessibilityIdentifier = [self.prefix stringByAppendingString:@".close"];
    close.translatesAutoresizingMaskIntoConstraints = NO;
    [close addTarget:self action:@selector(closeTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.toolbar addSubview:close];
    self.titleLabel = [self labelWithSize:23 weight:UIFontWeightBold];
    self.titleLabel.text = self.kind == PracticeKindLesson ? @"學一學" : self.kind == PracticeKindStory ? @"想一想" : @"練一練";
    self.titleLabel.accessibilityTraits |= UIAccessibilityTraitHeader;
    self.titleLabel.hidden = self.writingMode;
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.toolbar addSubview:self.titleLabel];
    self.helpButton = [self button:@"看怎麼算" color:ChildUI.lavender action:@selector(helpTapped)];
    self.helpButton.titleLabel.font = [ChildUI roundedFontOfSize:self.writingMode ? 17 : 18 weight:UIFontWeightSemibold];
    self.helpButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.toolbar addSubview:self.helpButton];
    [NSLayoutConstraint activateConstraints:@[
        [self.toolbar.topAnchor constraintEqualToAnchor:safe.topAnchor constant:self.writingMode ? 2 : 6],
        [self.toolbar.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:self.writingMode ? 8 : 16],
        [self.toolbar.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:self.writingMode ? -8 : -16],
        [self.toolbar.heightAnchor constraintEqualToConstant:self.writingMode ? 44 : 60],
        [close.leadingAnchor constraintEqualToAnchor:self.toolbar.leadingAnchor],
        [close.centerYAnchor constraintEqualToAnchor:self.toolbar.centerYAnchor],
        [close.widthAnchor constraintEqualToConstant:56], [close.heightAnchor constraintEqualToConstant:self.writingMode ? 44 : 60],
        [self.helpButton.centerYAnchor constraintEqualToAnchor:self.toolbar.centerYAnchor],
        [self.helpButton.widthAnchor constraintEqualToConstant:self.writingMode ? 104 : 116],
    ]];

    if (self.writingMode) {
        self.helpButton.layer.cornerRadius = 12;
        self.helpButton.layer.shadowOpacity = 0;
        [NSLayoutConstraint activateConstraints:@[
            [self.helpButton.leadingAnchor constraintEqualToAnchor:close.trailingAnchor constant:8],
            [self.helpButton.heightAnchor constraintEqualToConstant:44],
        ]];
        [self setupWritingWorkspace];
        return;
    }

    [NSLayoutConstraint activateConstraints:@[
        [self.helpButton.trailingAnchor constraintEqualToAnchor:self.toolbar.trailingAnchor],
        [self.titleLabel.leadingAnchor constraintEqualToAnchor:close.trailingAnchor constant:12],
        [self.titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.helpButton.leadingAnchor constant:-8],
        [self.titleLabel.centerYAnchor constraintEqualToAnchor:self.toolbar.centerYAnchor],
    ]];

    self.scroll = [[UIScrollView alloc] init];
    self.scroll.delaysContentTouches = NO;
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.scroll.alwaysBounceVertical = YES;
    self.scroll.accessibilityIdentifier = @"practice.content";
    [self.view addSubview:self.scroll];
    self.questionStack = [self verticalStack];
    self.questionStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scroll addSubview:self.questionStack];
    NSLayoutConstraint *columnWidth = [self.questionStack.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor constant:-8];
    columnWidth.priority = 999;
    [NSLayoutConstraint activateConstraints:@[
        [self.scroll.contentLayoutGuide.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor],
        [self.questionStack.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor constant:8],
        [self.questionStack.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor constant:-16],
        [self.questionStack.centerXAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.centerXAnchor],
        [self.questionStack.widthAnchor constraintLessThanOrEqualToConstant:680], columnWidth,
        [self.questionStack.widthAnchor constraintLessThanOrEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor constant:-8],
    ]];
    self.progressLabel = [self labelWithSize:17 weight:UIFontWeightSemibold];
    self.progressLabel.accessibilityIdentifier = @"session.progress";
    [self.questionStack addArrangedSubview:self.progressLabel];
    self.progress = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.progress.progressTintColor = ChildUI.calmGreen;
    self.progress.trackTintColor = [ChildUI.mintGreen colorWithAlphaComponent:0.3];
    self.progress.accessibilityElementsHidden = YES;
    NSLayoutConstraint *progressHeight = [self.progress.heightAnchor constraintEqualToConstant:8];
    progressHeight.priority = 999;
    progressHeight.active = YES;
    [self.questionStack addArrangedSubview:self.progress];
    self.detailLabel = [self labelWithSize:19 weight:UIFontWeightSemibold];
    [self.questionStack addArrangedSubview:self.detailLabel];

    UIView *card = [[UIView alloc] init];
    card.backgroundColor = UIColor.whiteColor;
    card.layer.cornerRadius = 28;
    [ChildUI applySoftShadowOnLayer:card.layer];
    UIStackView *questionContent = [self verticalStack];
    questionContent.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:questionContent];
    [NSLayoutConstraint activateConstraints:@[
        [questionContent.topAnchor constraintEqualToAnchor:card.topAnchor constant:20],
        [questionContent.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-20],
        [questionContent.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:20],
        [questionContent.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-20],
    ]];
    self.problemLabel = [self labelWithSize:48 weight:UIFontWeightBold];
    self.problemLabel.font = [ChildUI roundedMonoFontOfSize:48 weight:UIFontWeightBold];
    self.problemLabel.textAlignment = NSTextAlignmentCenter;
    self.problemLabel.adjustsFontSizeToFitWidth = YES;
    self.problemLabel.minimumScaleFactor = 0.7;
    self.problemLabel.accessibilityIdentifier = [self.prefix stringByAppendingString:@".problem"];
    [questionContent addArrangedSubview:self.problemLabel];
    self.storyLabel = [self labelWithSize:23 weight:UIFontWeightMedium];
    self.storyLabel.accessibilityIdentifier = @"story.text";
    self.storyLabel.hidden = self.kind != PracticeKindStory;
    self.problemLabel.hidden = self.kind == PracticeKindStory;
    [questionContent addArrangedSubview:self.storyLabel];
    self.equationLabel = [self labelWithSize:27 weight:UIFontWeightSemibold];
    self.equationLabel.accessibilityIdentifier = @"story.equation";
    self.equationLabel.hidden = YES;
    [questionContent addArrangedSubview:self.equationLabel];
    [self.questionStack addArrangedSubview:card];

    self.storyActions = [[UIStackView alloc] init];
    self.storyActions.axis = UILayoutConstraintAxisHorizontal;
    self.storyActions.distribution = UIStackViewDistributionFillEqually;
    self.storyActions.spacing = 12;
    ChildButton *speak = [self button:@"讀題目" color:ChildUI.skyBlue action:@selector(speakQuestion)];
    speak.accessibilityLabel = @"再讀一次題目";
    self.equationButton = [self button:@"🧮 看算式" color:ChildUI.lavender action:@selector(revealEquation)];
    self.equationButton.titleLabel.font = [ChildUI roundedFontOfSize:19 weight:UIFontWeightSemibold];
    [self.storyActions addArrangedSubview:speak];
    [self.storyActions addArrangedSubview:self.equationButton];
    self.storyActions.hidden = self.kind != PracticeKindStory;
    [self.questionStack addArrangedSubview:self.storyActions];
    self.statusLabel = [self labelWithSize:20 weight:UIFontWeightSemibold];
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    self.statusLabel.accessibilityIdentifier = self.kind == PracticeKindDrill ? @"practice.streak" : @"session.feedback";
    [self.questionStack addArrangedSubview:self.statusLabel];

    self.mascotHost = [[UIView alloc] init];
    NSLayoutConstraint *mascotHeight = [self.mascotHost.heightAnchor constraintEqualToConstant:132];
    mascotHeight.priority = 999;
    mascotHeight.active = YES;
    self.mascot = [[MascotView alloc] initWithVariant:MascotVariantPortrait];
    self.mascot.translatesAutoresizingMaskIntoConstraints = NO;
    [self.mascotHost addSubview:self.mascot];
    [NSLayoutConstraint activateConstraints:@[
        [self.mascot.centerXAnchor constraintEqualToAnchor:self.mascotHost.centerXAnchor],
        [self.mascot.centerYAnchor constraintEqualToAnchor:self.mascotHost.centerYAnchor],
        [self.mascot.widthAnchor constraintEqualToConstant:124],
        [self.mascot.heightAnchor constraintEqualToConstant:124],
    ]];
    self.mascotHost.hidden = self.writingMode || !SettingsManager.sharedInstance.mascotEnabled;
    [self.questionStack addArrangedSubview:self.mascotHost];

    self.tray = [[UIView alloc] init];
    self.tray.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tray];
    self.mcq = [[MultipleChoiceAnswerView alloc] initWithFrame:CGRectZero];
    self.mcq.delegate = self;
    self.mcq.translatesAutoresizingMaskIntoConstraints = NO;
    [self.tray addSubview:self.mcq];
    NSLayoutConstraint *choiceHeight = [self.mcq.heightAnchor constraintEqualToAnchor:self.tray.heightAnchor];
    choiceHeight.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [self.mcq.leadingAnchor constraintEqualToAnchor:self.tray.leadingAnchor],
        [self.mcq.trailingAnchor constraintEqualToAnchor:self.tray.trailingAnchor],
        [self.mcq.centerYAnchor constraintEqualToAnchor:self.tray.centerYAnchor],
        [self.mcq.heightAnchor constraintLessThanOrEqualToConstant:320], choiceHeight,
    ]];
    self.feedback = [self verticalStack];
    self.feedback.spacing = 10;
    self.feedback.translatesAutoresizingMaskIntoConstraints = NO;
    self.feedbackTitle = [self labelWithSize:27 weight:UIFontWeightBold];
    self.feedbackTitle.textAlignment = NSTextAlignmentCenter;
    self.feedbackDetail = [self labelWithSize:18 weight:UIFontWeightMedium];
    self.feedbackDetail.textAlignment = NSTextAlignmentCenter;
    self.nextButton = [self button:@"下一題" color:ChildUI.mintGreen action:@selector(nextTapped)];
    self.nextButton.accessibilityIdentifier = @"session.next";
    self.reviewButton = [self button:@"再看做法" color:ChildUI.lavender action:@selector(helpTapped)];
    [self.feedback addArrangedSubview:self.feedbackTitle];
    [self.feedback addArrangedSubview:self.feedbackDetail];
    [self.feedback addArrangedSubview:self.nextButton];
    [self.feedback addArrangedSubview:self.reviewButton];
    self.feedbackScroll = [[UIScrollView alloc] init];
    self.feedbackScroll.accessibilityIdentifier = @"practice.feedback";
    self.feedbackScroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.feedbackScroll.alwaysBounceVertical = YES;
    [self.tray addSubview:self.feedbackScroll];
    [self.feedbackScroll addSubview:self.feedback];
    [NSLayoutConstraint activateConstraints:@[
        [self.feedbackScroll.leadingAnchor constraintEqualToAnchor:self.tray.leadingAnchor],
        [self.feedbackScroll.trailingAnchor constraintEqualToAnchor:self.tray.trailingAnchor],
        [self.feedbackScroll.topAnchor constraintEqualToAnchor:self.tray.topAnchor],
        [self.feedbackScroll.bottomAnchor constraintEqualToAnchor:self.tray.bottomAnchor],
        [self.feedbackScroll.contentLayoutGuide.widthAnchor constraintEqualToAnchor:self.feedbackScroll.frameLayoutGuide.widthAnchor],
        [self.feedback.leadingAnchor constraintEqualToAnchor:self.feedbackScroll.contentLayoutGuide.leadingAnchor],
        [self.feedback.trailingAnchor constraintEqualToAnchor:self.feedbackScroll.contentLayoutGuide.trailingAnchor],
        [self.feedback.topAnchor constraintEqualToAnchor:self.feedbackScroll.contentLayoutGuide.topAnchor constant:4],
        [self.feedback.bottomAnchor constraintEqualToAnchor:self.feedbackScroll.contentLayoutGuide.bottomAnchor constant:-12],
    ]];
    self.trayHeight = [self.tray.heightAnchor constraintEqualToConstant:264];
    NSLayoutConstraint *trayWidth = [self.tray.widthAnchor constraintEqualToAnchor:safe.widthAnchor constant:-32];
    trayWidth.priority = UILayoutPriorityDefaultHigh;
    self.verticalConstraints = @[
        [self.scroll.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:8],
        [self.scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [self.scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [self.scroll.bottomAnchor constraintEqualToAnchor:self.tray.topAnchor constant:-12],
        [self.tray.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [self.tray.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-12],
        [self.tray.widthAnchor constraintLessThanOrEqualToConstant:640], trayWidth, self.trayHeight,
    ];
    self.wideConstraints = @[
        [self.scroll.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:12],
        [self.scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:20],
        [self.scroll.trailingAnchor constraintEqualToAnchor:self.tray.leadingAnchor constant:-24],
        [self.scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-12],
        [self.tray.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:12],
        [self.tray.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-20],
        [self.tray.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-12],
        [self.tray.widthAnchor constraintEqualToAnchor:safe.widthAnchor multiplier:0.44 constant:-24],
    ];
    [NSLayoutConstraint activateConstraints:self.verticalConstraints];
}

- (void)setupWritingWorkspace {
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    self.scroll = [[UIScrollView alloc] init];
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.scroll.accessibilityIdentifier = @"practice.content";
    [self.view addSubview:self.scroll];
    self.questionStack = [self verticalStack];
    self.questionStack.spacing = 1;
    self.questionStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scroll addSubview:self.questionStack];
    [NSLayoutConstraint activateConstraints:@[
        [self.scroll.contentLayoutGuide.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor],
        [self.questionStack.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],
        [self.questionStack.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor],
        [self.questionStack.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],
        [self.questionStack.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],
    ]];
    self.progressLabel = [self labelWithSize:12 weight:UIFontWeightMedium];
    self.progressLabel.accessibilityIdentifier = @"session.progress";
    [self.questionStack addArrangedSubview:self.progressLabel];
    if (self.kind == PracticeKindStory) {
        self.writingSpeakButton = [UIButton buttonWithType:UIButtonTypeSystem];
        UIButton *speak = self.writingSpeakButton;
        [speak setImage:[UIImage systemImageNamed:@"speaker.wave.2.fill"] forState:UIControlStateNormal];
        speak.tintColor = ChildUI.brownText;
        speak.accessibilityLabel = @"再讀一次題目";
        speak.accessibilityIdentifier = @"story.speak";
        speak.translatesAutoresizingMaskIntoConstraints = NO;
        [speak addTarget:self action:@selector(speakQuestion) forControlEvents:UIControlEventTouchUpInside];
        [self.toolbar addSubview:speak];
        self.paperButton = [ChildButton buttonWithTitle:@"計算紙" backgroundColor:ChildUI.lavender];
        self.paperButton.translatesAutoresizingMaskIntoConstraints = NO;
        self.paperButton.accessibilityIdentifier = @"writing.paper";
        self.paperButton.accessibilityLabel = @"計算紙";
        self.paperButton.showsMenuAsPrimaryAction = YES;
        [self.toolbar addSubview:self.paperButton];
        self.writingPaperWidth = [self.paperButton.widthAnchor constraintEqualToConstant:44];
        [NSLayoutConstraint activateConstraints:@[
            [self.paperButton.trailingAnchor constraintEqualToAnchor:self.toolbar.trailingAnchor],
            [self.paperButton.centerYAnchor constraintEqualToAnchor:self.toolbar.centerYAnchor],
            self.writingPaperWidth,
            [self.paperButton.heightAnchor constraintEqualToConstant:44],
            [speak.trailingAnchor constraintEqualToAnchor:self.paperButton.leadingAnchor constant:-4],
            [speak.centerYAnchor constraintEqualToAnchor:self.toolbar.centerYAnchor],
            [speak.widthAnchor constraintEqualToConstant:44],
            [speak.heightAnchor constraintEqualToConstant:44],
            [self.helpButton.trailingAnchor constraintLessThanOrEqualToAnchor:speak.leadingAnchor constant:-4],
        ]];
    }
    self.problemLabel = [self labelWithSize:18 weight:UIFontWeightSemibold];
    self.problemLabel.font = [ChildUI scaledRoundedMonoFontOfSize:18 weight:UIFontWeightSemibold
        textStyle:UIFontTextStyleBody maximumPointSize:24];
    self.problemLabel.accessibilityIdentifier = [self.prefix stringByAppendingString:@".problem"];
    self.problemLabel.hidden = self.kind == PracticeKindStory;
    [self.questionStack addArrangedSubview:self.problemLabel];
    self.storyLabel = [self labelWithSize:16 weight:UIFontWeightMedium];
    self.storyLabel.accessibilityIdentifier = @"story.text";
    self.storyLabel.hidden = self.kind != PracticeKindStory;
    [self.questionStack addArrangedSubview:self.storyLabel];
    self.equationLabel = [self labelWithSize:16 weight:UIFontWeightSemibold];
    self.equationLabel.accessibilityIdentifier = @"story.equation";
    self.equationLabel.hidden = YES;
    [self.questionStack addArrangedSubview:self.equationLabel];

    self.paperHost = [[UIView alloc] init];
    self.paperHost.translatesAutoresizingMaskIntoConstraints = NO;
    self.paperHost.backgroundColor = UIColor.whiteColor;
    self.paperHost.layer.cornerRadius = 12;
    self.paperHost.layer.borderWidth = 1;
    self.paperHost.layer.borderColor = [ChildUI.brownText colorWithAlphaComponent:0.15].CGColor;
    self.paperHost.clipsToBounds = YES;
    [self.view addSubview:self.paperHost];
    self.guideTarget = [[UIView alloc] init];
    self.guideTarget.userInteractionEnabled = NO;
    self.guideTarget.isAccessibilityElement = YES;
    self.guideTarget.accessibilityIdentifier = @"writing.guide.target";
    self.guideTarget.hidden = YES;
    [self.paperHost addSubview:self.guideTarget];

    self.guideBar = [[UIView alloc] init];
    self.guideBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.guideBar];
    self.guidePromptScroll = [[UIScrollView alloc] init];
    self.guidePromptScroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.guidePromptScroll.accessibilityIdentifier = @"writing.guide.content";
    [self.guideBar addSubview:self.guidePromptScroll];
    self.guideLabel = [self labelWithSize:16 weight:UIFontWeightSemibold];
    self.guideLabel.textAlignment = NSTextAlignmentCenter;
    self.guideLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.guideLabel.accessibilityIdentifier = @"writing.guide.prompt";
    [self.guidePromptScroll addSubview:self.guideLabel];
    self.guidePrevious = [UIButton buttonWithType:UIButtonTypeSystem];
    self.guideNext = [UIButton buttonWithType:UIButtonTypeSystem];
    NSArray<UIButton *> *stepButtons = @[self.guidePrevious, self.guideNext];
    NSArray<NSString *> *symbols = @[@"chevron.backward", @"chevron.forward"];
    NSArray<NSString *> *stepNames = @[@"引導上一步", @"引導下一步"];
    for (NSUInteger i = 0; i < stepButtons.count; i++) {
        UIButton *button = stepButtons[i];
        button.translatesAutoresizingMaskIntoConstraints = NO;
        button.tintColor = ChildUI.brownText;
        [button setImage:[UIImage systemImageNamed:symbols[i]] forState:UIControlStateNormal];
        [button setPreferredSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold]
            forImageInState:UIControlStateNormal];
        button.accessibilityLabel = stepNames[i];
        button.accessibilityIdentifier = i == 0 ? @"writing.guide.previous" : @"writing.guide.next";
        [button addTarget:self action:i == 0 ? @selector(previousWritingGuide) : @selector(nextWritingGuide)
            forControlEvents:UIControlEventTouchUpInside];
        [self.guideBar addSubview:button];
        [button.widthAnchor constraintEqualToConstant:44].active = YES;
        [button.heightAnchor constraintEqualToConstant:44].active = YES;
        [button.centerYAnchor constraintEqualToAnchor:self.guideBar.centerYAnchor].active = YES;
    }
    [NSLayoutConstraint activateConstraints:@[
        [self.guidePrevious.leadingAnchor constraintEqualToAnchor:self.guideBar.leadingAnchor],
        [self.guideNext.trailingAnchor constraintEqualToAnchor:self.guideBar.trailingAnchor],
        [self.guidePromptScroll.leadingAnchor constraintEqualToAnchor:self.guidePrevious.trailingAnchor constant:4],
        [self.guidePromptScroll.trailingAnchor constraintEqualToAnchor:self.guideNext.leadingAnchor constant:-4],
        [self.guidePromptScroll.topAnchor constraintEqualToAnchor:self.guideBar.topAnchor],
        [self.guidePromptScroll.bottomAnchor constraintEqualToAnchor:self.guideBar.bottomAnchor],
        [self.guidePromptScroll.contentLayoutGuide.widthAnchor constraintEqualToAnchor:self.guidePromptScroll.frameLayoutGuide.widthAnchor],
        [self.guideLabel.leadingAnchor constraintEqualToAnchor:self.guidePromptScroll.contentLayoutGuide.leadingAnchor],
        [self.guideLabel.trailingAnchor constraintEqualToAnchor:self.guidePromptScroll.contentLayoutGuide.trailingAnchor],
        [self.guideLabel.topAnchor constraintEqualToAnchor:self.guidePromptScroll.contentLayoutGuide.topAnchor constant:4],
        [self.guideLabel.bottomAnchor constraintEqualToAnchor:self.guidePromptScroll.contentLayoutGuide.bottomAnchor constant:-4],
    ]];

    self.writingTools = [[UIStackView alloc] init];
    self.writingTools.translatesAutoresizingMaskIntoConstraints = NO;
    self.writingTools.axis = UILayoutConstraintAxisHorizontal;
    self.writingTools.distribution = UIStackViewDistributionFillEqually;
    self.writingTools.spacing = 4;
    self.guideToggle = [ChildButton buttonWithTitle:@"引導設定" backgroundColor:ChildUI.eggYolk];
    self.guideToggle.showsMenuAsPrimaryAction = YES;
    self.guideToggle.accessibilityIdentifier = @"writing.guide.toggle";
    [self buildWritingGuideMenu];
    self.writingClear = [self button:@"清除" color:ChildUI.skyBlue action:@selector(clear)];
    self.writingClear.accessibilityIdentifier = @"writing.clear";
    self.writingUndo = [self button:@"復原" color:ChildUI.lavender action:@selector(undo)];
    self.writingUndo.accessibilityIdentifier = @"writing.undo";
    for (ChildButton *button in @[self.guideToggle, self.writingClear, self.writingUndo]) {
        [self.writingTools addArrangedSubview:button];
    }
    self.tray = [[UIView alloc] init];
    self.tray.translatesAutoresizingMaskIntoConstraints = NO;
    [self.writingTools addArrangedSubview:self.tray];
    self.checkWritingButton = [self button:@"看答案" color:ChildUI.mintGreen action:@selector(checkWriting)];
    self.checkWritingButton.accessibilityIdentifier = @"writing.compare";
    self.nextButton = [self button:@"下一題" color:ChildUI.mintGreen action:@selector(nextTapped)];
    self.nextButton.accessibilityIdentifier = @"session.next";
    for (ChildButton *button in @[self.checkWritingButton, self.nextButton]) {
        button.translatesAutoresizingMaskIntoConstraints = NO;
        [self.tray addSubview:button];
        [NSLayoutConstraint activateConstraints:@[
            [button.leadingAnchor constraintEqualToAnchor:self.tray.leadingAnchor],
            [button.trailingAnchor constraintEqualToAnchor:self.tray.trailingAnchor],
            [button.topAnchor constraintEqualToAnchor:self.tray.topAnchor],
            [button.bottomAnchor constraintEqualToAnchor:self.tray.bottomAnchor],
        ]];
    }
    [self.view addSubview:self.writingTools];
    self.writingQuestionHeight = [self.scroll.heightAnchor constraintEqualToConstant:44];
    self.writingGuideHeight = [self.guideBar.heightAnchor constraintEqualToConstant:52];
    self.writingToolsWidth = [self.writingTools.widthAnchor constraintEqualToConstant:188];
    [NSLayoutConstraint activateConstraints:@[
        [self.scroll.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:4],
        [self.scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [self.scroll.trailingAnchor constraintEqualToAnchor:self.writingTools.leadingAnchor constant:-8],
        self.writingQuestionHeight,
        [self.writingTools.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
        [self.writingTools.centerYAnchor constraintEqualToAnchor:self.scroll.centerYAnchor],
        [self.writingTools.heightAnchor constraintEqualToConstant:44],
        self.writingToolsWidth,
        [self.guideBar.topAnchor constraintEqualToAnchor:self.scroll.bottomAnchor constant:4],
        [self.guideBar.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [self.guideBar.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
        self.writingGuideHeight,
        [self.paperHost.topAnchor constraintEqualToAnchor:self.guideBar.bottomAnchor constant:4],
        [self.paperHost.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [self.paperHost.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
        [self.paperHost.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-4],
    ]];
}

- (void)updateWritingControls {
    CGRect available = self.view.safeAreaLayoutGuide.layoutFrame;
    BOOL compact = available.size.width < 700 || available.size.height < 500;
    self.compactWritingControls = compact;
    self.writingControlsConfigured = YES;
    self.writingTools.spacing = compact ? 4 : 8;
    self.writingToolsWidth.constant = compact ? 188 : 376;
    BOOL last = !self.session.unlimited && self.session.currentIndex + 1 == self.session.questions.count;
    NSArray<ChildButton *> *buttons = @[self.guideToggle, self.writingClear, self.writingUndo,
        self.checkWritingButton, self.nextButton];
    NSArray<NSString *> *titles = @[@"引導設定", @"清除", @"復原", @"看答案", last ? @"看收穫" : @"下一題"];
    NSArray<NSString *> *labels = @[@"手寫引導設定", @"清除", @"復原", @"看答案", last ? @"看看這次收穫" : @"下一題"];
    NSArray<NSString *> *symbols = @[@"slider.horizontal.3", @"eraser", @"arrow.uturn.backward", @"eye", last ? @"checkmark" : @"arrow.right"];
    for (NSUInteger index = 0; index < buttons.count; index++) {
        ChildButton *button = buttons[index];
        [button setTitle:compact ? nil : titles[index] forState:UIControlStateNormal];
        [button setImage:compact ? [UIImage systemImageNamed:symbols[index]] : nil forState:UIControlStateNormal];
        [button setPreferredSymbolConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:21 weight:UIImageSymbolWeightSemibold]
            forImageInState:UIControlStateNormal];
        button.titleLabel.font = [ChildUI roundedFontOfSize:17 weight:UIFontWeightSemibold];
        button.tintColor = ChildUI.brownText;
        button.layer.cornerRadius = 10;
        button.layer.shadowOpacity = 0;
        button.accessibilityLabel = labels[index];
    }
    if (self.paperButton) {
        [self.paperButton setTitle:compact ? nil : @"計算紙" forState:UIControlStateNormal];
        [self.paperButton setImage:compact ? [UIImage systemImageNamed:@"doc.on.doc"] : nil forState:UIControlStateNormal];
        self.paperButton.titleLabel.font = [ChildUI roundedFontOfSize:17 weight:UIFontWeightSemibold];
        self.paperButton.tintColor = ChildUI.brownText;
        self.paperButton.layer.cornerRadius = 10;
        self.paperButton.layer.shadowOpacity = 0;
        self.writingPaperWidth.constant = compact ? 44 : 88;
    }
}

- (CLWritingPaper *)writingPaperWithTitle:(NSString *)title {
    CLWritingPaper *paper = [[CLWritingPaper alloc] init];
    paper.title = title;
    paper.viewport = [[CLWritingPaperScrollView alloc] initWithFrame:self.paperHost.bounds];
    paper.viewport.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    paper.viewport.accessibilityIdentifier = @"writing.paper.viewport";
    paper.viewport.delaysContentTouches = NO;
    paper.viewport.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    paper.viewport.panGestureRecognizer.minimumNumberOfTouches = 2;
    paper.viewport.pinchGestureRecognizer.enabled = NO;
    paper.viewport.delegate = self;
    paper.canvas = [[DrawingCanvasView alloc] initWithFrame:CGRectZero];
    paper.canvas.backgroundColor = UIColor.whiteColor;
    paper.canvas.delegate = self;
    paper.canvas.guideOptions = SettingsManager.sharedInstance.handwritingGuideOptions;
    paper.viewport.canvas = paper.canvas;
    [paper.viewport addSubview:paper.canvas];
    return paper;
}
- (void)layoutWritingPaper {
    CLWritingPaper *paper = self.activeWritingPaper;
    if (!paper) return;
    paper.viewport.frame = self.paperHost.bounds;
    CGSize viewport = paper.viewport.bounds.size;
    if (viewport.width <= 0 || viewport.height <= 0 || paper.canvas.hasActiveStroke
        || CGSizeEqualToSize(viewport, paper.fittedViewportSize)) {
        [self updateWritingTargetAndNavigation];
        return;
    }
    CGSize page = paper.canvas.paperSize;
    CGFloat widthScale = viewport.width / page.width;
    CGFloat heightScale = viewport.height / page.height;
    CGFloat scale = MAX(MIN(widthScale, 44.0 / 56.0), MIN(widthScale, heightScale));
    CGFloat previousScale = paper.viewport.zoomScale;
    CGPoint origin = paper.viewport.contentOffset;
    CGSize retained = paper.canvas.canUndo ? paper.canvas.bounds.size : CGSizeZero;
    CGSize size = CGSizeMake(MAX(retained.width, MAX(page.width, viewport.width / scale)),
        MAX(retained.height, MAX(page.height, viewport.height / scale)));
    paper.canvas.bounds = (CGRect){CGPointZero, size};
    paper.viewport.minimumZoomScale = MIN(1, scale);
    paper.viewport.maximumZoomScale = MAX(1, scale);
    [paper.viewport setZoomScale:scale animated:NO];
    paper.canvas.center = CGPointMake(size.width * scale * 0.5, size.height * scale * 0.5);
    paper.canvas.contentScaleFactor = self.traitCollection.displayScale * MAX(1, scale);
    [paper.canvas setNeedsDisplay];
    paper.viewport.contentSize = CGSizeMake(size.width * scale, size.height * scale);
    paper.viewport.contentOffset = CGPointMake(MAX(0, MIN(origin.x * scale / previousScale, paper.viewport.contentSize.width - viewport.width)),
        MAX(0, MIN(origin.y * scale / previousScale, paper.viewport.contentSize.height - viewport.height)));
    paper.fittedViewportSize = viewport;
    if (paper.canvas.guideStepCount > 0 && !paper.canvas.guideCompleted) {
        CGRect target = [paper.canvas convertRect:paper.canvas.guideFocusRect toView:paper.viewport];
        [paper.viewport scrollRectToVisible:CGRectInset(target, -12, -12) animated:NO];
    }
    [self updateWritingTargetAndNavigation];
}
- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView {
    return scrollView == self.activeWritingPaper.viewport ? self.canvas : nil;
}
- (void)selectWritingPaper:(CLWritingPaper *)paper {
    self.pendingAutoGuideFocus = NO;
    [self.activeWritingPaper.viewport removeFromSuperview];
    self.activeWritingPaper = paper;
    self.canvas = paper.canvas;
    [self.paperHost addSubview:paper.viewport];
    [self updateWritingGuide];
    [self layoutWritingPaper];
    [self updateWritingPaperMenu];
}
- (void)resetWritingPapers {
    [self.activeWritingPaper.viewport removeFromSuperview];
    self.writingPapers = [NSMutableArray array];
    CLWritingPaper *paper = [self writingPaperWithTitle:self.wordProblem ? @"題目草稿" : @"計算紙"];
    [paper.canvas configureGuideForProblem:self.arithmeticProblem wordProblem:self.wordProblem minimumSize:CGSizeZero];
    [self.writingPapers addObject:paper];
    [self selectWritingPaper:paper];
}
- (void)revealWritingTarget {
    if (self.canvas.guideStepCount == 0 || self.canvas.guideCompleted) return;
    [self.view layoutIfNeeded];
    CGRect target = [self.canvas convertRect:self.canvas.guideFocusRect toView:self.activeWritingPaper.viewport];
    [self.activeWritingPaper.viewport scrollRectToVisible:CGRectInset(target, -12, -12)
        animated:ChildUI.motionEnabled];
}
- (BOOL)writingTargetNeedsReveal {
    if (!self.activeWritingPaper || self.canvas.guideCompleted || self.canvas.guideStepCount == 0) return NO;
    CGRect visible = self.activeWritingPaper.viewport.bounds;
    CGRect focus = [self.canvas convertRect:self.canvas.guideFocusRect toView:self.activeWritingPaper.viewport];
    CGRect intersection = CGRectIntersection(visible, focus);
    return CGRectIsNull(intersection) || intersection.size.width < MIN(44, focus.size.width)
        || intersection.size.height < MIN(40, focus.size.height);
}
- (void)updateWritingTargetAndNavigation {
    self.guideTarget.hidden = self.canvas.guideStepCount == 0 || self.canvas.guideCompleted;
    if (!self.guideTarget.hidden) {
        self.guideTarget.frame = [self.canvas convertRect:self.canvas.guideFocusRect toView:self.paperHost];
        self.guideTarget.accessibilityLabel = !self.canvas.guideAdvancesOnTouch ? @"檢查範圍"
            : self.canvas.guideTargetTriggered ? @"已觸發書寫區" : @"目前書寫區";
        self.guideTarget.accessibilityValue = self.canvas.guidePrompt;
        self.guideTarget.accessibilityHint = !self.canvas.guideAdvancesOnTouch ? @"寫好後可自行對照答案"
            : self.canvas.guideTargetTriggered ? @"可繼續補寫，此框不會再次自動推進"
            : @"在框內起筆，抬起後會進到下一個引導位置，抬起位置不限";
        [self.paperHost bringSubviewToFront:self.guideTarget];
    }
    BOOL reveal = [self writingTargetNeedsReveal];
    self.guidePrevious.enabled = self.canvas.guideStepCount > 0 && (self.canvas.guideCompleted || self.canvas.guideStepIndex > 0);
    self.guideNext.enabled = reveal || (!self.canvas.guideCompleted &&
        (self.canvas.guideStepIndex + 1 < self.canvas.guideStepCount || self.canvas.guideAdvancesOnTouch));
    [self.guideNext setImage:[UIImage systemImageNamed:reveal ? @"scope" : @"chevron.forward"] forState:UIControlStateNormal];
    self.guideNext.accessibilityLabel = reveal ? @"顯示目前書寫格" : @"引導下一步";
    self.guidePrevious.alpha = self.guidePrevious.enabled ? 1 : 0.35;
    self.guideNext.alpha = self.guideNext.enabled ? 1 : 0.35;
}
- (void)publishWritingGuideAdvanceFromRect:(CGRect)previous automatically:(BOOL)automatically {
    if (self.canvas.hasActiveStroke) {
        self.pendingAutoGuideFocus = YES;
        self.previousAutoGuideTarget = previous;
        [self updateWritingTargetAndNavigation];
        return;
    }
    [self updateWritingGuide];
    if (!automatically) {
        [self revealWritingTarget];
    } else if (!self.canvas.guideCompleted && self.canvas.guideStepCount > 0) {
        [self.view layoutIfNeeded];
        CGRect oldTarget = [self.canvas convertRect:previous toView:self.activeWritingPaper.viewport];
        CGRect nextTarget = [self.canvas convertRect:self.canvas.guideFocusRect toView:self.activeWritingPaper.viewport];
        CGRect both = CGRectInset(CGRectUnion(oldTarget, nextTarget), -12, -12);
        CGSize viewport = self.activeWritingPaper.viewport.bounds.size;
        if (both.size.width <= viewport.width && both.size.height <= viewport.height) {
            [self.activeWritingPaper.viewport scrollRectToVisible:both animated:ChildUI.motionEnabled];
        }
    }
    [self updateWritingTargetAndNavigation];
}
- (void)drawingCanvas:(DrawingCanvasView *)canvas didAdvanceGuideFromRect:(CGRect)previousTarget {
    if (canvas != self.canvas) return;
    [self publishWritingGuideAdvanceFromRect:previousTarget automatically:YES];
}
- (void)drawingCanvasDidFinishStroke:(DrawingCanvasView *)canvas {
    if (canvas != self.canvas) return;
    [self layoutWritingPaper];
    if (!self.pendingAutoGuideFocus) return;
    self.pendingAutoGuideFocus = NO;
    [self publishWritingGuideAdvanceFromRect:self.previousAutoGuideTarget automatically:YES];
}
- (void)drawingCanvasDidCancelGuideAdvance:(DrawingCanvasView *)canvas {
    if (canvas != self.canvas) return;
    self.pendingAutoGuideFocus = NO;
    [self updateWritingGuide];
}
- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    if (scrollView == self.activeWritingPaper.viewport) [self updateWritingTargetAndNavigation];
}
- (void)buildWritingGuideMenu {
    NSArray<NSString *> *titles = @[@"數量與列式", @"運算符號", @"計算步驟", @"進位記號", @"借位記號", @"檢查"];
    NSMutableArray<UIAction *> *options = [NSMutableArray array];
    __weak typeof(self) weakSelf = self;
    for (NSUInteger index = 0; index < titles.count; index++) {
        HandwritingGuideOptions option = 1 << index;
        UIAction *action = [UIAction actionWithTitle:titles[index] image:nil
            identifier:[NSString stringWithFormat:@"writing.guide.option.%lu", (unsigned long)index]
            handler:^(UIAction *selected) {
                [weakSelf applyWritingGuideOptions:SettingsManager.sharedInstance.handwritingGuideOptions ^ option];
            }];
        action.attributes = UIMenuElementAttributesKeepsMenuPresented;
        action.state = SettingsManager.sharedInstance.handwritingGuideOptions & option ? UIMenuElementStateOn : UIMenuElementStateOff;
        [options addObject:action];
    }
    self.guideOptionActions = options;
    UIAction *all = [UIAction actionWithTitle:@"全部開啟" image:[UIImage systemImageNamed:@"checkmark.circle"] identifier:nil
        handler:^(UIAction *action) { [weakSelf applyWritingGuideOptions:HandwritingGuideOptionAll]; }];
    UIAction *none = [UIAction actionWithTitle:@"全部關閉" image:[UIImage systemImageNamed:@"circle"] identifier:nil
        handler:^(UIAction *action) { [weakSelf applyWritingGuideOptions:0]; }];
    all.attributes = UIMenuElementAttributesKeepsMenuPresented;
    none.attributes = UIMenuElementAttributesKeepsMenuPresented;
    self.guideToggle.menu = [UIMenu menuWithTitle:@"手寫引導" children:@[
        [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:@[all, none]],
        [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:options],
    ]];
}
- (void)applyWritingGuideOptions:(HandwritingGuideOptions)options {
    CGRect previous = self.canvas.guideFocusRect;
    SettingsManager.sharedInstance.handwritingGuideOptions = options;
    [SettingsManager.sharedInstance saveSettings];
    for (CLWritingPaper *paper in self.writingPapers) paper.canvas.guideOptions = options;
    for (NSUInteger index = 0; index < self.guideOptionActions.count; index++) {
        self.guideOptionActions[index].state = options & (1 << index) ? UIMenuElementStateOn : UIMenuElementStateOff;
    }
    if (self.canvas.hasActiveStroke) [self publishWritingGuideAdvanceFromRect:previous automatically:YES];
    else [self updateWritingGuide];
}
- (void)updateWritingPaperMenu {
    if (!self.paperButton) return;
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
    [items addObject:[UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:papers]];
    NSArray<NSString *> *operators = @[@"+", @"-", @"×", @"÷"];
    NSArray<NSString *> *names = @[@"加法", @"減法", @"乘法", @"除法"];
    NSMutableArray<UIAction *> *methods = [NSMutableArray array];
    for (NSUInteger index = 0; index < operators.count; index++) {
        NSString *operation = operators[index];
        [methods addObject:[UIAction actionWithTitle:names[index] image:nil identifier:nil handler:^(UIAction *action) {
            [weakSelf presentCalculationPaperSetupForOperator:operation];
        }]];
    }
    [items addObject:[UIMenu menuWithTitle:@"新增計算紙" image:[UIImage systemImageNamed:@"plus"] identifier:nil options:0 children:methods]];
    self.paperButton.menu = [UIMenu menuWithTitle:@"計算紙" children:items];
    self.paperButton.accessibilityValue = self.activeWritingPaper.title;
}
- (void)presentCalculationPaperSetupForOperator:(NSString *)operation {
    if (self.presentedViewController) return;
    NSDictionary<NSString *, NSString *> *names = @{@"+": @"加法", @"-": @"減法", @"×": @"乘法", @"÷": @"除法"};
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[names[operation] stringByAppendingString:@"計算紙"]
        message:@"填入你想試算的兩個數。" preferredStyle:UIAlertControllerStyleAlert];
    self.writingSetupAlert = alert;
    self.writingSetupOperation = operation;
    self.writingNumber1 = nil;
    self.writingNumber2 = nil;
    for (NSUInteger index = 0; index < 2; index++) {
        [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.placeholder = index == 0 ? @"第一個數" : @"第二個數";
            field.accessibilityIdentifier = index == 0 ? @"writing.paper.number1" : @"writing.paper.number2";
            field.keyboardType = UIKeyboardTypeNumberPad;
            [field addTarget:self action:@selector(updateCalculationInputs) forControlEvents:UIControlEventEditingChanged];
        }];
    }
    __weak typeof(self) weakSelf = self;
    self.writingStartAction = [UIAlertAction actionWithTitle:@"開始試算" style:UIAlertActionStyleDefault
        handler:^(UIAlertAction *selected) { [weakSelf createCalculationPaperForOperator:operation]; }];
    self.writingStartAction.enabled = NO;
    [alert addAction:self.writingStartAction];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
        weakSelf.writingSetupAlert = nil;
        weakSelf.writingStartAction = nil;
        weakSelf.writingSetupOperation = nil;
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)updateCalculationInputs {
    NSNumber *(^number)(NSString *) = ^NSNumber *(NSString *text) {
        if (text.length == 0) return nil;
        NSInteger value;
        NSScanner *scanner = [NSScanner scannerWithString:text];
        return [scanner scanInteger:&value] && scanner.isAtEnd && value >= 0 && value <= 99999 ? @(value) : nil;
    };
    self.writingNumber1 = number(self.writingSetupAlert.textFields[0].text);
    self.writingNumber2 = number(self.writingSetupAlert.textFields[1].text);
    BOOL valid = self.writingNumber1 != nil && self.writingNumber2 != nil;
    BOOL subtracting = [self.writingSetupOperation isEqualToString:@"-"];
    BOOL dividing = [self.writingSetupOperation isEqualToString:@"÷"];
    self.writingStartAction.enabled = valid && (!subtracting || self.writingNumber1.integerValue >= self.writingNumber2.integerValue)
        && (!dividing || self.writingNumber2.integerValue > 0);
    if (!valid) self.writingSetupAlert.message = @"填入兩個0～99999的整數。";
    else if (dividing && self.writingNumber2.integerValue == 0) self.writingSetupAlert.message = @"除數要大於0。";
    else if (subtracting && self.writingNumber1.integerValue < self.writingNumber2.integerValue)
        self.writingSetupAlert.message = @"這裡練習非負數減法，第一個數要不小於第二個數。";
    else self.writingSetupAlert.message = @"準備好就開始試算。";
}
- (void)createCalculationPaperForOperator:(NSString *)operation {
    NSAssert(self.writingNumber1 && self.writingNumber2, @"計算紙需要兩個數。");
    NSInteger first = self.writingNumber1.integerValue;
    NSInteger second = self.writingNumber2.integerValue;
    NSDictionary<NSString *, NSString *> *names = @{@"+": @"加法", @"-": @"減法", @"×": @"乘法", @"÷": @"除法"};
    NSString *title = [NSString stringWithFormat:@"%@紙 %lu：%ld %@ %ld", names[operation],
        (unsigned long)self.writingPapers.count, (long)first, [operation isEqualToString:@"-"] ? @"−" : operation, (long)second];
    CLWritingPaper *paper = [self writingPaperWithTitle:title];
    [paper.canvas configureGuideWithNumber1:first number2:second operator:operation minimumSize:CGSizeZero];
    [self.writingPapers addObject:paper];
    [self selectWritingPaper:paper];
    [self revealWritingTarget];
    self.writingSetupAlert = nil;
    self.writingStartAction = nil;
    self.writingSetupOperation = nil;
    self.writingNumber1 = nil;
    self.writingNumber2 = nil;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.writingMode) {
        CGRect available = self.view.safeAreaLayoutGuide.layoutFrame;
        BOOL compact = available.size.width < 700 || available.size.height < 500;
        if (!self.writingControlsConfigured || compact != self.compactWritingControls) [self updateWritingControls];
        CGSize size = [self.questionStack systemLayoutSizeFittingSize:CGSizeMake(MAX(1, self.scroll.bounds.size.width), 0)
            withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
        BOOL largeText = UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory);
        CGFloat limit = MIN(self.kind == PracticeKindStory ? (largeText ? 112 : 88) : 72, available.size.height * 0.25);
        CGFloat questionHeight = MAX(44, MIN(ceil(size.height), limit));
        if (self.writingQuestionHeight.constant != questionHeight) self.writingQuestionHeight.constant = questionHeight;
        CGFloat guideHeight = 0;
        CGFloat guideWidth = MAX(1, self.guidePromptScroll.bounds.size.width);
        for (NSString *prompt in self.canvas.guidePromptsForLayout) {
            CGRect text = [prompt boundingRectWithSize:CGSizeMake(guideWidth, CGFLOAT_MAX)
                options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                attributes:@{NSFontAttributeName:self.guideLabel.font} context:nil];
            guideHeight = MAX(guideHeight, text.size.height);
        }
        CGFloat height = self.canvas.guideStepCount ? MAX(44, MIN(largeText ? 88 : 64, ceil(guideHeight) + 8)) : 0;
        if (self.writingGuideHeight.constant != height) self.writingGuideHeight.constant = height;
        [self layoutWritingPaper];
        return;
    }
    BOOL wide = self.view.bounds.size.width > self.view.bounds.size.height;
    if (wide != self.wideLayout) {
        [NSLayoutConstraint deactivateConstraints:self.wideLayout ? self.wideConstraints : self.verticalConstraints];
        self.wideLayout = wide;
        [NSLayoutConstraint activateConstraints:wide ? self.wideConstraints : self.verticalConstraints];
    }
    BOOL largeText = UIContentSizeCategoryIsAccessibilityCategory(self.traitCollection.preferredContentSizeCategory);
    CGFloat height = largeText ? 328 : 264;
    if (self.trayHeight.constant != height) self.trayHeight.constant = height;
}

#if DEBUG
// Explicit launch-only fixtures exercise the same native rendering and answer
// paths as generated content, without hoping a random draw reaches a defect.
- (NSArray *)debugFixtureQuestions {
    NSArray<NSString *> *arguments = NSProcessInfo.processInfo.arguments;
    NSUInteger index = [arguments indexOfObject:@"-CalcuLaterScenario"];
    if (index == NSNotFound || index + 1 >= arguments.count) return nil;
    NSString *scenario = arguments[index + 1];
    if (self.kind == PracticeKindLesson && self.lesson.kind == LessonKindMakeTen
        && ([scenario isEqualToString:@"make-ten-nine"] || [scenario isEqualToString:@"make-ten-eighteen"])) {
        NSInteger a = [scenario isEqualToString:@"make-ten-nine"] ? 2 : 9;
        return @[[[ArithmeticProblem alloc] initWithNumber1:a number2:9 operator:@"+" answer:a + 9]];
    }
    if (self.kind == PracticeKindLesson && self.lesson.kind == LessonKindBreakTen
        && [scenario isEqualToString:@"break-ten-nine"]) {
        return @[[[ArithmeticProblem alloc] initWithNumber1:18 number2:9 operator:@"-" answer:9]];
    }
    if (self.kind == PracticeKindStory && [scenario isEqualToString:@"remainder"]) {
        return @[[[WordProblem alloc] initWithStory:@"有 23 顆糖果，每 4 顆裝成一包，可以裝滿幾包？"
            templateID:@"quality.remainder" grade:3 number1:23 number2:4 operator:@"÷" answer:5 unit:@"包"
            missingAddend:NO missingSubtrahend:NO missingMinuend:NO remainder:3
            number3:0 operator2:nil intermediate:0 isFractionAnswer:NO answerNumerator:0 answerDenominator:0]];
    }
    if (self.kind == PracticeKindStory && ([scenario isEqualToString:@"sharing"] || [scenario isEqualToString:@"packing"]
        || [scenario isEqualToString:@"groups"])) {
        BOOL build = [scenario isEqualToString:@"groups"];
        BOOL share = [scenario isEqualToString:@"sharing"];
        GroupingStoryContext *context = [[GroupingStoryContext alloc]
            initWithMeaning:build ? GroupingStoryMeaningBuildEqualGroups
                : share ? GroupingStoryMeaningShareEqually : GroupingStoryMeaningMakeGroupsOf
            itemName:@"糖果" itemUnit:@"顆" groupName:share ? @"個小朋友" : @"包"
            answerUnit:build || share ? @"顆" : @"包"];
        NSString *story = build ? @"每包有 3 顆糖果，4 包糖果一共有幾顆？"
            : share ? @"有 23 顆糖果，平均分給 4 個小朋友，每個小朋友最多可以分到幾顆？"
                    : @"有 23 顆糖果，每 4 顆裝成一包，可以裝滿幾包？";
        return @[[[WordProblem alloc] initWithStory:story templateID:[@"quality." stringByAppendingString:scenario]
            grade:build ? 2 : 3 number1:build ? 3 : 23 number2:4 operator:build ? @"×" : @"÷"
            answer:build ? 12 : 5 unit:build || share ? @"顆" : @"包"
            missingAddend:NO missingSubtrahend:NO missingMinuend:NO remainder:build ? 0 : 3
            number3:0 operator2:nil intermediate:0 isFractionAnswer:NO answerNumerator:0 answerDenominator:0
            groupingContext:context strategyText:nil]];
    }
    if (self.kind == PracticeKindDrill && [scenario isEqualToString:@"division-meanings"]) {
        return @[[[ArithmeticProblem alloc] initWithNumber1:12 number2:3 operator:@"÷" answer:4]];
    }
    if (self.kind == PracticeKindDrill && [scenario isEqualToString:@"writing-four-operations"]) {
        NSArray<NSArray *> *rows = @[
            @[@345, @87, @"+", @432], @[@500, @128, @"-", @372],
            @[@98, @7, @"×", @686], @[@34, @12, @"×", @408], @[@9, @1000, @"×", @9000],
            @[@156, @3, @"÷", @52], @[@1005, @5, @"÷", @201], @[@540, @60, @"÷", @9],
        ];
        NSMutableArray<ArithmeticProblem *> *questions = [NSMutableArray array];
        for (NSArray *row in rows) {
            [questions addObject:[[ArithmeticProblem alloc] initWithNumber1:[row[0] integerValue]
                number2:[row[1] integerValue] operator:row[2] answer:[row[3] integerValue]]];
        }
        return questions;
    }
    if (self.kind == PracticeKindStory && [scenario isEqualToString:@"fraction"]) {
        return @[[[WordProblem alloc] initWithStory:@"一張色紙平均分成 4 等份，塗上其中 1 份。塗色的部分是整張色紙的幾分之幾？"
            templateID:@"quality.fraction" grade:3 number1:1 number2:4 operator:@"/" answer:1 unit:@""
            missingAddend:NO missingSubtrahend:NO missingMinuend:NO remainder:0
            number3:0 operator2:nil intermediate:0 isFractionAnswer:YES answerNumerator:1 answerDenominator:4]];
    }
    if (self.kind == PracticeKindStory && [scenario isEqualToString:@"writing-relations"]) {
        return @[
            [[WordProblem alloc] initWithStory:@"有 27 顆糖果，又拿到 15 顆，一共有幾顆？"
                templateID:@"writing.ordinary" grade:1 number1:27 number2:15 operator:@"+" answer:42 unit:@"顆"],
            [[WordProblem alloc] initWithStory:@"原本有一些糖果，又拿到 5 顆，現在有 13 顆。原本有幾顆？"
                templateID:@"writing.missing-addend" grade:1 number1:13 number2:5 operator:@"-" answer:8 unit:@"顆"
                missingAddend:YES missingSubtrahend:NO missingMinuend:NO remainder:0 number3:0 operator2:nil
                intermediate:0 isFractionAnswer:NO answerNumerator:0 answerDenominator:0],
            [[WordProblem alloc] initWithStory:@"原本有 13 顆糖果，送出一些，還有 5 顆。送出幾顆？"
                templateID:@"writing.missing-subtrahend" grade:1 number1:13 number2:5 operator:@"-" answer:8 unit:@"顆"
                missingAddend:NO missingSubtrahend:YES missingMinuend:NO remainder:0 number3:0 operator2:nil
                intermediate:0 isFractionAnswer:NO answerNumerator:0 answerDenominator:0],
            [[WordProblem alloc] initWithStory:@"原本有一些糖果，送出 5 顆後還有 8 顆。原本有幾顆？"
                templateID:@"writing.missing-minuend" grade:1 number1:5 number2:8 operator:@"+" answer:13 unit:@"顆"
                missingAddend:NO missingSubtrahend:NO missingMinuend:YES remainder:0 number3:0 operator2:nil
                intermediate:0 isFractionAnswer:NO answerNumerator:0 answerDenominator:0],
            [[WordProblem alloc] initWithStory:@"有 100 元，買文具花了 30 元，再買點心花了 20 元。還有幾元？"
                templateID:@"writing.two-step" grade:2 number1:100 number2:30 operator:@"-" answer:50 unit:@"元"
                missingAddend:NO missingSubtrahend:NO missingMinuend:NO remainder:0 number3:20 operator2:@"-"
                intermediate:70 isFractionAnswer:NO answerNumerator:0 answerDenominator:0],
        ];
    }
    if (self.kind == PracticeKindDrill && [scenario isEqualToString:@"carry"]) {
        return @[[[ArithmeticProblem alloc] initWithNumber1:27 number2:15 operator:@"+" answer:42]];
    }
    if (self.kind == PracticeKindDrill && [scenario isEqualToString:@"borrow"]) {
        return @[[[ArithmeticProblem alloc] initWithNumber1:500 number2:128 operator:@"-" answer:372]];
    }
    return nil;
}
#endif

- (id (^)(id))questionProvider {
    SettingsManager *settings = SettingsManager.sharedInstance;
    BOOL story = self.kind == PracticeKindStory;
    NSInteger grade = self.grade;
    DrillTier tier = (DrillTier)settings.drillTier;
    BOOL addition = settings.operationAddition;
    BOOL subtraction = settings.operationSubtraction;
    BOOL multiplication = settings.operationMultiplication;
    BOOL division = settings.operationDivision;
    return ^id(id previous) {
        if (story) {
            WordProblem *last = previous;
            return [WordProblemGenerator generateForGrade:grade excludingTemplate:last.templateID];
        }
        ArithmeticProblem *last = previous;
        ArithmeticProblem *problem;
        for (NSUInteger attempt = 0; attempt < 12; attempt++) {
            problem = [ProblemGenerator generateForTier:tier allowAddition:addition allowSubtraction:subtraction
                allowMultiplication:multiplication allowDivision:division];
            if (!last || problem.number1 != last.number1 || problem.number2 != last.number2
                || ![problem.operatorSymbol isEqualToString:last.operatorSymbol]) {
                break;
            }
        }
        return problem;
    };
}
- (NSArray *)newQuestions {
    if (self.lesson) return [self.lesson generateSessionProblems];
    NSMutableArray *questions = [NSMutableArray arrayWithCapacity:10];
    id (^provider)(id) = [self questionProvider];
    for (NSUInteger i = 0; i < 10; i++) {
        [questions addObject:provider(questions.lastObject)];
    }
    return questions;
}
- (void)beginNewRun {
    self.reviewRun = NO;
#if DEBUG
    NSArray *fixture = [self debugFixtureQuestions];
    if (fixture) {
        [self beginQuestions:fixture];
        return;
    }
#endif
    if (!self.lesson && SettingsManager.sharedInstance.unlimitedPractice) {
        self.session = [[PracticeSession alloc] initWithQuestionProvider:[self questionProvider]];
        [self beginSession];
    } else {
        [self beginQuestions:[self newQuestions]];
    }
}
- (void)beginQuestions:(NSArray *)questions {
    self.session = [[PracticeSession alloc] initWithQuestions:questions];
    [self beginSession];
}
- (void)beginSession {
    self.correctStreak = 0;
    self.showingSummary = NO;
    [self.summaryScroll removeFromSuperview]; self.summaryScroll = nil;
    self.scroll.hidden = NO;
    self.tray.hidden = NO;
    self.helpButton.hidden = NO;
    if (self.writingMode) {
        self.paperHost.hidden = NO;
        self.writingTools.hidden = NO;
        self.paperButton.hidden = NO;
        self.writingSpeakButton.hidden = NO;
    }
    [self loadCurrentQuestion];
}
- (WordProblem *)wordProblem {
    id question = self.session.currentQuestion;
    return [question isKindOfClass:WordProblem.class] ? question : nil;
}
- (ArithmeticProblem *)arithmeticProblem {
    return self.wordProblem ? self.wordProblem.toArithmeticProblem : self.session.currentQuestion;
}
- (NSString *)equationRevealing:(BOOL)reveal {
    if (self.wordProblem) return [self.wordProblem equationTextRevealingAnswer:reveal];
    ArithmeticProblem *p = self.arithmeticProblem;
    NSString *op = [p.operatorSymbol isEqualToString:@"-"] ? @"−" : p.operatorSymbol;
    return [NSString stringWithFormat:@"%ld %@ %ld = %@", (long)p.number1, op, (long)p.number2,
        reveal ? [@(p.answer) stringValue] : @"?"];
}
- (void)loadCurrentQuestion {
    if (self.session.finished) { [self showSummary]; return; }
    [SpeechManager.sharedInstance stop];
    self.equationRevealed = NO;
    self.progressLabel.text = self.session.unlimited
        ? [NSString stringWithFormat:@"第 %lu 題 · ∞", (unsigned long)self.session.currentIndex + 1]
        : [NSString stringWithFormat:@"%@第 %lu 題 · 共 %lu 題", self.reviewRun ? @"再練一次 · " : @"",
            (unsigned long)self.session.currentIndex + 1, (unsigned long)self.session.questions.count];
    if (!self.writingMode) {
        self.progress.hidden = self.session.unlimited;
        if (!self.session.unlimited) self.progress.progress = (float)self.session.currentIndex / self.session.questions.count;
        self.detailLabel.text = self.lesson ? self.lesson.title : self.kind == PracticeKindStory
            ? [NSString stringWithFormat:@"%ld 年級 · 把數學用在生活裡", (long)self.grade]
            : [ProblemGenerator titleForTier:(DrillTier)SettingsManager.sharedInstance.drillTier];
        self.statusLabel.text = @"自己試試，不急著猜。";
        [self.mascot setEmotion:MascotEmotionIdle];
        self.feedbackScroll.hidden = YES;
        self.mcq.hidden = NO;
    } else {
        [self resetWritingPapers];
        self.nextButton.hidden = YES;
    }
    self.problemLabel.text = [self equationRevealing:NO];
    self.storyLabel.text = self.wordProblem.storyText;
    self.equationLabel.text = @"";
    self.equationLabel.hidden = YES;
    if (!self.writingMode) self.equationButton.hidden = NO;
    if (self.writingMode) self.checkWritingButton.hidden = NO;
    if (!self.writingMode) {
        WordProblem *word = self.wordProblem;
        if (word.isFractionAnswer) {
            NSInteger index = NSNotFound;
            NSArray *choices = [DistractorGenerator fractionChoicesForNumerator:word.answerNumerator
                denominator:word.answerDenominator outCorrectIndex:&index];
            [self.mcq configureWithChoiceTitles:choices correctIndex:index];
        } else {
            [self.mcq configureWithProblem:self.arithmeticProblem];
        }
    }
    [self.scroll setContentOffset:CGPointZero animated:NO];
    [self.view setNeedsLayout];
    if (self.wordProblem && SettingsManager.sharedInstance.soundEffectsEnabled && !UIAccessibilityIsVoiceOverRunning()) {
        [self speakQuestion];
    }
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,
        self.wordProblem ? self.storyLabel : self.problemLabel);
}

- (void)mcqView:(MultipleChoiceAnswerView *)view didChoose:(NSInteger)value result:(MCQResult)result {
    if (![self.session submitCorrect:result == MCQResultCorrect]) return;
    if (result == MCQResultCorrect) {
        self.correctStreak++;
        [SoundManager.sharedInstance play:self.correctStreak % 5 == 0 ? SoundEffectCheer : SoundEffectCorrect];
        [self.mascot setEmotion:MascotEmotionHappy];
        [self showResolvedCorrect:YES];
        return;
    }
    self.correctStreak = 0;
    [SoundManager.sharedInstance play:SoundEffectWrong];
    [self.mascot setEmotion:MascotEmotionThinking];
    self.statusLabel.text = @"沒關係，再想想看。";
    if (self.session.awaitingNext) {
        [self showResolvedCorrect:NO];
    } else if (self.session.attempts == 2) {
        self.statusLabel.text = @"我們一起看看做法，再回來試試。";
        [self helpTapped];
    } else {
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, self.statusLabel.text);
    }
}
- (void)showResolvedCorrect:(BOOL)correct {
    if (self.writingMode) {
        self.checkWritingButton.hidden = YES;
        self.nextButton.hidden = NO;
        [self updateWritingControls];
        self.problemLabel.text = [self equationRevealing:YES];
        if (self.wordProblem) {
            self.equationLabel.text = [self equationRevealing:YES];
            self.equationLabel.hidden = NO;
            [self updateWritingPaperMenu];
        }
        [self.view setNeedsLayout];
        UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification,
            self.wordProblem ? self.equationLabel : self.problemLabel);
        return;
    }
    [self.mcq revealCorrectChoice];
    self.mcq.hidden = YES;
    self.feedbackScroll.hidden = NO;
    [self.feedbackScroll setContentOffset:CGPointZero animated:NO];
    self.feedbackTitle.text = correct ? @"答對了！" : @"這一題，一起學會了";
    self.feedbackDetail.text = self.session.usedHelp ? @"會找方法，也是一種進步。準備好再往下走。"
        : self.session.attempts > 1 ? @"你再試了一次，找到答案了。" : @"把答案看清楚，準備好了再繼續。";
    self.statusLabel.text = correct ? [NSString stringWithFormat:@"答對了！連對 ×%ld", (long)self.correctStreak]
        : @"慢慢來，做法可以再看一次。";
    NSString *next = !self.session.unlimited && self.session.currentIndex + 1 == self.session.questions.count
        ? @"看看這次收穫" : @"我懂了，下一題";
    [self.nextButton setTitle:next forState:UIControlStateNormal];
    self.problemLabel.text = [self equationRevealing:YES];
    if (self.wordProblem) {
        self.equationLabel.text = [self equationRevealing:YES];
        self.equationLabel.hidden = NO;
        self.equationButton.hidden = YES;
    }
    [self.view setNeedsLayout];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.feedbackTitle);
}
- (void)nextTapped {
    if (![self.session advance]) return;
    [self loadCurrentQuestion];
}
#if DEBUG
- (NSString *)helpPresentationIdentity:(UIViewController *)controller {
    return controller ? [NSString stringWithFormat:@"%@:%p", NSStringFromClass(controller.class),
        (__bridge void *)controller] : @"none";
}
- (void)recordHelpPresentationEvent:(NSString *)event destination:(UIViewController *)destination {
    if (!self.helpPresentationDiagnosticsEnabled) return;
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
        self.helpPresentationDroppedEvents += 1;
    }
    NSString *trace;
    while (YES) {
        trace = [NSString stringWithFormat:
            @"help-presentation-trace-v1 seen=%lu retained=%lu dropped=%lu status=%@\n%@",
            (unsigned long)self.helpPresentationSequence, (unsigned long)self.helpPresentationEvents.count,
            (unsigned long)self.helpPresentationDroppedEvents,
            self.helpPresentationDroppedEvents ? @"truncated-inconclusive" : @"retained-events-only",
            [self.helpPresentationEvents componentsJoinedByString:@"\n"]];
        if ([trace lengthOfBytesUsingEncoding:NSUTF8StringEncoding] <= 16 * 1024) break;
        [self.helpPresentationEvents removeObjectAtIndex:0];
        self.helpPresentationDroppedEvents += 1;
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
    if (!self.session.currentQuestion || self.presentedViewController || self.showingSummary) {
#if DEBUG
        [self recordHelpPresentationEvent:@"guard-rejected" destination:nil];
#endif
        return;
    }
#if DEBUG
    [self recordHelpPresentationEvent:@"guard-passed" destination:nil];
#endif
    [self.session markHelpUsed];
    [SpeechManager.sharedInstance stop];
    ArithmeticProblem *problem = self.arithmeticProblem;
    BOOL strategyLesson = self.lesson && (self.lesson.kind == LessonKindMakeTen || self.lesson.kind == LessonKindBreakTen);
    BOOL needsPlaceValue = MAX(problem.number1, MAX(problem.number2, problem.answer)) > 20;
    UIViewController *explanation;
    if ([GroupingTeachingViewController supportsProblem:problem wordProblem:self.wordProblem]) {
        explanation = [[GroupingTeachingViewController alloc] initWithProblem:problem wordProblem:self.wordProblem];
    } else if (needsPlaceValue && !strategyLesson && [VerticalTeachingViewController supportsProblem:problem wordProblem:self.wordProblem]) {
        explanation = [[VerticalTeachingViewController alloc] initWithProblem:problem wordProblem:self.wordProblem];
    } else {
        // Count small sets and retain the lesson's make-ten/break-ten strategy.
        // A secondary entry lets learners connect those pictures to the columns.
        explanation = [[ExplanationViewController alloc]
            initWithArithmeticProblem:problem wordProblem:self.wordProblem lesson:self.lesson];
    }
#if DEBUG
    if (self.helpPresentationDiagnosticsEnabled) {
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
    self.equationLabel.text = [self equationRevealing:self.session.awaitingNext];
    self.equationLabel.hidden = NO;
    if (self.writingMode) [self updateWritingPaperMenu];
    else self.equationButton.hidden = YES;
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, self.equationLabel);
}
- (void)speakQuestion { [SpeechManager.sharedInstance speak:self.wordProblem.storyText ?: [self equationRevealing:NO]]; }
- (void)updateWritingGuide {
    self.guideBar.hidden = self.canvas.guideStepCount == 0;
    BOOL changed = ![self.guideLabel.text isEqualToString:self.canvas.guidePrompt];
    self.guideLabel.text = self.canvas.guidePrompt;
    if (changed) [self.guidePromptScroll setContentOffset:CGPointZero animated:NO];
    self.guideLabel.accessibilityValue = self.canvas.guideCompleted ? @"引導已完成"
        : [NSString stringWithFormat:@"第 %lu 步，共 %lu 步",
            (unsigned long)self.canvas.guideStepIndex + 1, (unsigned long)self.canvas.guideStepCount];
    [self updateWritingTargetAndNavigation];
    BOOL enabled = SettingsManager.sharedInstance.handwritingGuideOptions != 0;
    [self updateWritingControls];
    self.guideToggle.accessibilityValue = enabled ? @"開啟，可調整個別引導" : @"全部關閉";
    self.guideToggle.accessibilityTraits = UIAccessibilityTraitButton
        | (enabled ? UIAccessibilityTraitSelected : 0);
    [self.view setNeedsLayout];
}
- (void)previousWritingGuide {
    CGRect previous = self.canvas.guideFocusRect;
    if (![self.canvas previousGuide]) return;
    [self publishWritingGuideAdvanceFromRect:previous automatically:NO];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, self.canvas.guidePrompt);
}
- (void)nextWritingGuide {
    if ([self writingTargetNeedsReveal]) {
        [self revealWritingTarget];
        return;
    }
    CGRect previous = self.canvas.guideFocusRect;
    if (![self.canvas advanceGuide]) return;
    [self publishWritingGuideAdvanceFromRect:previous automatically:NO];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, self.canvas.guidePrompt);
}
- (void)undo { [self.canvas undoLastStroke]; }
- (void)clear { [self.canvas clearCanvas]; }
- (void)checkWriting {
    if (self.session.awaitingNext || self.session.finished) return;
    [self.session revealAnswer];
    [self showResolvedCorrect:NO];
}

- (void)showIntro {
    self.intro = [[LessonIntroView alloc] initWithLesson:self.lesson];
    self.intro.delegate = self;
    self.intro.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.intro];
    [NSLayoutConstraint activateConstraints:@[
        [self.intro.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:12],
        [self.intro.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:16],
        [self.intro.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-16],
        [self.intro.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12],
    ]];
    self.scroll.hidden = YES; self.tray.hidden = YES; self.helpButton.hidden = YES;
    [self.view layoutIfNeeded];
    [self.intro play];
}
- (void)lessonIntroDidFinish:(LessonIntroView *)introView {
    [introView stopPlayback];
    [introView removeFromSuperview];
    self.intro = nil;
    self.scroll.hidden = NO; self.tray.hidden = NO; self.helpButton.hidden = NO;
    [self loadCurrentQuestion];
#if DEBUG
    [self recordHelpPresentationEvent:@"intro-returned" destination:nil];
#endif
}

- (void)showSummary {
    if (self.showingSummary) return;
    self.showingSummary = YES;
    [SpeechManager.sharedInstance stop];
    [PracticeProgressStore.sharedInstance recordFinishedSession:self.session];
    if (self.lesson && !self.reviewRun) {
        [LessonProgressStore.sharedInstance recordLessonID:self.lesson.lessonID
            correct:self.session.independentCount outOf:self.session.questions.count];
    }
    self.scroll.hidden = YES; self.tray.hidden = YES; self.helpButton.hidden = YES;
    if (self.writingMode) {
        self.paperHost.hidden = YES;
        self.guideBar.hidden = YES;
        self.writingTools.hidden = YES;
        self.paperButton.hidden = YES;
        self.writingSpeakButton.hidden = YES;
    }
    self.summaryScroll = [[UIScrollView alloc] init];
    self.summaryScroll.translatesAutoresizingMaskIntoConstraints = NO;
    self.summaryScroll.accessibilityIdentifier = @"session.summary";
    [self.view addSubview:self.summaryScroll];
    UIStackView *stack = [self verticalStack];
    stack.spacing = 20;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.summaryScroll addSubview:stack];
    NSLayoutConstraint *width = [stack.widthAnchor constraintEqualToAnchor:self.summaryScroll.frameLayoutGuide.widthAnchor constant:-40];
    width.priority = 999;
    [NSLayoutConstraint activateConstraints:@[
        [self.summaryScroll.topAnchor constraintEqualToAnchor:self.toolbar.bottomAnchor constant:16],
        [self.summaryScroll.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor],
        [self.summaryScroll.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor],
        [self.summaryScroll.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [self.summaryScroll.contentLayoutGuide.widthAnchor constraintEqualToAnchor:self.summaryScroll.frameLayoutGuide.widthAnchor],
        [stack.topAnchor constraintEqualToAnchor:self.summaryScroll.contentLayoutGuide.topAnchor constant:20],
        [stack.bottomAnchor constraintEqualToAnchor:self.summaryScroll.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.centerXAnchor constraintEqualToAnchor:self.summaryScroll.frameLayoutGuide.centerXAnchor],
        [stack.widthAnchor constraintLessThanOrEqualToConstant:600], width,
        [stack.widthAnchor constraintLessThanOrEqualToAnchor:self.summaryScroll.frameLayoutGuide.widthAnchor constant:-40],
    ]];
    UILabel *heading = [self labelWithSize:32 weight:UIFontWeightBold];
    heading.text = self.reviewRun ? @"再練一次，又進步了！" : @"今天又多會了一點！";
    heading.textAlignment = NSTextAlignmentCenter;
    heading.accessibilityTraits |= UIAccessibilityTraitHeader;
    [stack addArrangedSubview:heading];
    UILabel *complete = [self labelWithSize:23 weight:UIFontWeightSemibold];
    complete.text = [NSString stringWithFormat:@"完成 %lu 題，給自己拍拍手。", (unsigned long)self.session.completedCount];
    complete.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:complete];
    UILabel *results = [self labelWithSize:22 weight:UIFontWeightMedium];
    results.text = self.writingMode ? [NSString stringWithFormat:@"對照做法 %lu 題\n手寫答案由你自己確認。", (unsigned long)self.session.completedCount]
        : [NSString stringWithFormat:@"自己解開  %lu 題\n再試成功  %lu 題\n一起學會  %lu 題",
            (unsigned long)self.session.independentCount, (unsigned long)self.session.retriedCount,
            (unsigned long)self.session.guidedCount];
    results.textAlignment = NSTextAlignmentCenter;
    results.accessibilityIdentifier = @"session.results";
    [stack addArrangedSubview:results];
    if (self.lesson) {
        NSInteger best = [LessonProgressStore.sharedInstance starsForLessonID:self.lesson.lessonID];
        UILabel *bestLabel = [self labelWithSize:18 weight:UIFontWeightMedium];
        bestLabel.text = [NSString stringWithFormat:@"最佳紀錄：%ld 顆星\n這次自己解開 %lu / %lu 題", (long)best,
            (unsigned long)self.session.independentCount, (unsigned long)self.session.questions.count];
        bestLabel.textAlignment = NSTextAlignmentCenter;
        [stack addArrangedSubview:bestLabel];
    }
    if (self.session.reviewQuestions.count && !self.writingMode) {
        NSString *title = [NSString stringWithFormat:self.session.unlimited ? @"再練最近 %lu 題" : @"再練這 %lu 題",
            (unsigned long)self.session.reviewQuestions.count];
        ChildButton *review = [self button:title color:ChildUI.lavender action:@selector(retryQuestions)];
        review.accessibilityIdentifier = @"session.review";
        [stack addArrangedSubview:review];
    }
    ChildButton *again = [self button:self.session.unlimited ? @"再來練習" : @"再來一小輪"
        color:ChildUI.mintGreen action:@selector(beginNewRun)];
    again.accessibilityIdentifier = @"session.again";
    [stack addArrangedSubview:again];
    [stack addArrangedSubview:[self button:@"先休息，回去看看" color:ChildUI.skyBlue action:@selector(dismissPractice)]];
    [SoundManager.sharedInstance play:SoundEffectCheer];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, heading);
}
- (void)retryQuestions {
    NSArray *questions = self.session.reviewQuestions;
    if (questions.count == 0) return;
    self.reviewRun = YES;
    [self beginQuestions:questions];
}
- (void)closeTapped {
    if (self.presentedViewController) return;
    if (!self.showingSummary && self.session.unlimited) {
        if (self.session.completedCount == 0) {
            [self dismissPractice];
        } else {
            [self.session finish];
            [self showSummary];
        }
        return;
    }
    if (!self.showingSummary && (self.session.currentIndex > 0 || self.session.attempts > 0 || self.session.usedHelp)) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"先休息一下嗎？"
            message:@"這一輪還沒完成。離開後，下次會開始新的一輪。"
            preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"繼續練習" style:UIAlertActionStyleCancel handler:nil]];
        __weak typeof(self) weakSelf = self;
        [alert addAction:[UIAlertAction actionWithTitle:@"先休息" style:UIAlertActionStyleDefault
            handler:^(UIAlertAction *action) { [weakSelf dismissPractice]; }]];
        [self presentViewController:alert animated:YES completion:nil];
    } else [self dismissPractice];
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
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [SoundManager.sharedInstance prepare];
}
@end
