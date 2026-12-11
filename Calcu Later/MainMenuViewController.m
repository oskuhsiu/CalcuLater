#import "MainMenuViewController.h"
#import "ChildUIKit.h"
#import "DecorativeBackgroundView.h"
#import "LessonsHomeViewController.h"
#import "MascotView.h"
#import "PracticeViewController.h"
#import "SettingsManager.h"
#import "SettingsViewController.h"
#import "WordProblemHomeViewController.h"

@interface MainMenuViewController ()
@property (nonatomic, strong) UIStackView *header;
@property (nonatomic, strong) MascotView *mascot;
@end

@implementation MainMenuViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    [DecorativeBackgroundView installInViewController:self theme:BackgroundThemeMainMenu];

    UIFont *font = [ChildUI scaledRoundedFontOfSize:38 weight:UIFontWeightHeavy textStyle:UIFontTextStyleLargeTitle maximumPointSize:52];
    ChildWrappingLabel *title = [ChildWrappingLabel labelWithFont:font text:@"Calcu Later"];
    title.accessibilityTraits |= UIAccessibilityTraitHeader;

    UIButton *settings = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *symbol = [UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightSemibold];
    [settings setImage:[UIImage systemImageNamed:@"gearshape.fill" withConfiguration:symbol] forState:UIControlStateNormal];
    [settings addTarget:self action:@selector(settingsTapped) forControlEvents:UIControlEventTouchUpInside];
    settings.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:0.9];
    settings.tintColor = ChildUI.brownText;
    settings.layer.cornerRadius = 16;
    settings.accessibilityLabel = @"設定";
    settings.accessibilityIdentifier = @"home.settings";

    self.header = ChildStack(@[title, settings], UILayoutConstraintAxisHorizontal, 12);
    self.header.alignment = UIStackViewAlignmentCenter;
    self.header.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.header];

    UIStackView *column = [ChildUI scrollingColumnInView:self.view below:self.header.bottomAnchor];
    [NSLayoutConstraint activateConstraints:@[
        [self.header.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:10],
        [self.header.leadingAnchor constraintEqualToAnchor:column.leadingAnchor],
        [self.header.trailingAnchor constraintEqualToAnchor:column.trailingAnchor],
        [settings.widthAnchor constraintEqualToConstant:48],
        [settings.heightAnchor constraintEqualToAnchor:settings.widthAnchor]
    ]];

    const struct { __unsafe_unretained NSString *title, *detail, *symbol, *identifier; __strong UIColor *accent; SEL action; } cards[] = {
        {@"學一學", @"課程、動畫和運算表", @"book.fill", @"home.lessons", ChildUI.mintGreen, @selector(openLessons)},
        {@"練一練", @"加減乘除，隨時開始與休息", @"pencil", @"home.practice", ChildUI.pumpkinOrange, @selector(openDrill)},
        {@"想一想", @"生活應用題 · 1～3 年級", @"text.bubble.fill", @"home.stories", ChildUI.lavender, @selector(openStories)}
    };
    for (NSUInteger index = 0; index < sizeof(cards) / sizeof(cards[0]); index++) {
        ChildButton *card = [ChildButton navigationCardWithTitle:cards[index].title detail:cards[index].detail
            symbol:cards[index].symbol accent:cards[index].accent identifier:cards[index].identifier target:self action:cards[index].action];
        [column addArrangedSubview:card];
    }

    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(settingsChanged:)
        name:NSUserDefaultsDidChangeNotification object:NSUserDefaults.standardUserDefaults];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self settingsChanged:nil];
    [self.mascot startIdleAnimation];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    [self.mascot stopAllAnimations];
}

- (void)settingsChanged:(NSNotification *)notification {
    if (SettingsManager.sharedInstance.mascotEnabled) {
        if (self.mascot) return;
        self.mascot = [[MascotView alloc] initWithVariant:MascotVariantDesk];
        [self.header insertArrangedSubview:self.mascot atIndex:0];
        [NSLayoutConstraint activateConstraints:@[
            [self.mascot.widthAnchor constraintEqualToConstant:76],
            [self.mascot.heightAnchor constraintEqualToAnchor:self.mascot.widthAnchor]
        ]];
    } else if (self.mascot) {
        [self.mascot removeFromSuperview];
        self.mascot = nil;
    }
}

- (void)presentNavigationFor:(UIViewController *)controller style:(UIModalPresentationStyle)style {
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:controller];
    if (style == UIModalPresentationFullScreen) {
        UIBarButtonItem *close = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"xmark.circle.fill"]
            style:UIBarButtonItemStylePlain target:self action:@selector(dismissPresented)];
        close.tintColor = ChildUI.brownText;
        close.accessibilityLabel = @"回到首頁";
        close.accessibilityIdentifier = @"navigation.home";
        controller.navigationItem.leftBarButtonItem = close;
        navigation.navigationBar.titleTextAttributes = @{NSFontAttributeName:[ChildUI roundedFontOfSize:22 weight:UIFontWeightBold],
            NSForegroundColorAttributeName:ChildUI.brownText};
    }
    navigation.modalPresentationStyle = style;
    [self presentViewController:navigation animated:YES completion:nil];
}

- (void)openLessons { [self presentNavigationFor:[LessonsHomeViewController new] style:UIModalPresentationFullScreen]; }
- (void)openStories { [self presentNavigationFor:[WordProblemHomeViewController new] style:UIModalPresentationFullScreen]; }

- (void)openDrill {
    PracticeViewController *practice = [[PracticeViewController alloc] initWithKind:PracticeKindDrill lesson:nil grade:1];
    practice.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:practice animated:YES completion:nil];
}

- (void)dismissPresented {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)settingsTapped {
    [self presentNavigationFor:[SettingsViewController new] style:UIModalPresentationFormSheet];
}

@end
