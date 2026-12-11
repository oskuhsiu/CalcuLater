#import "WordProblemHomeViewController.h"
#import "ChildUIKit.h"
#import "DecorativeBackgroundView.h"
#import "PracticeViewController.h"

@implementation WordProblemHomeViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"想一想";
    [DecorativeBackgroundView installInViewController:self theme:BackgroundThemeLessons];

    UIStackView *column = [ChildUI scrollingColumnInView:self.view below:self.view.safeAreaLayoutGuide.topAnchor];
    const struct { __unsafe_unretained NSString *detail, *symbol; __strong UIColor *accent; } grades[] = {
        {@"100 以內加減、找出未知數", @"plus.forwardslash.minus", ChildUI.mintGreen},
        {@"1000 以內加減、九九乘法", @"multiply", ChildUI.pumpkinOrange},
        {@"大數、乘除、分數與單位", @"ruler", ChildUI.lavender}
    };
    for (NSUInteger index = 0; index < sizeof(grades) / sizeof(grades[0]); index++) {
        NSInteger grade = (NSInteger)index + 1;
        ChildButton *card = [ChildButton navigationCardWithTitle:[NSString stringWithFormat:@"%ld 年級", (long)grade]
            detail:grades[index].detail symbol:grades[index].symbol accent:grades[index].accent
            identifier:[NSString stringWithFormat:@"stories.grade.%ld", (long)grade] target:self action:@selector(openGrade:)];
        card.tag = grade;
        [column addArrangedSubview:card];
    }
}

- (void)openGrade:(UIButton *)card {
    PracticeViewController *practice = [[PracticeViewController alloc] initWithKind:PracticeKindStory lesson:nil grade:card.tag];
    practice.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:practice animated:YES completion:nil];
}

@end
