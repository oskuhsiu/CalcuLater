#import "OperationTableViewController.h"
#import "ChildUIKit.h"
#import "DecorativeBackgroundView.h"
#import "Lesson.h"
#import "LessonProgressStore.h"
#import "PracticeViewController.h"
#import "SpeechManager.h"

NSString *OperationTableTitle(OperationTableKind kind) {
    return @[@"加法表", @"減法表", @"九九乘法表"][kind];
}

typedef struct {
    NSInteger base, index, first, second, answer;
} OperationTableRow;

static OperationTableRow TableRow(OperationTableKind kind, NSInteger base, NSInteger index) {
    NSInteger sum = base + index;
    if (kind == OperationTableKindSubtraction) return (OperationTableRow){base, index, sum, base, index};
    return (OperationTableRow){base, index, base, index, kind == OperationTableKindMultiplication ? base * index : sum};
}

static NSString *TableEquation(OperationTableRow row, OperationTableKind kind, BOOL spoken) {
    static NSString *const symbols[] = {@"+", @"−", @"×"};
    static NSString *const words[] = {@"加", @"減", @"乘"};
    return [NSString stringWithFormat:spoken ? @"%ld %@ %ld 等於 %ld" : @"%ld %@ %ld = %ld",
        (long)row.first, spoken ? words[kind] : symbols[kind], (long)row.second, (long)row.answer];
}

@interface OperationTableViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic) OperationTableKind kind;
@property (nonatomic, strong) NSArray<Lesson *> *lessons;
@property (nonatomic, strong) UITableView *table;
@end

@implementation OperationTableViewController

- (instancetype)initWithKind:(OperationTableKind)kind {
    self = [super initWithNibName:nil bundle:nil];
    if (self) _kind = kind;
    return self;
}

- (BOOL)isMultiplication {
    return self.kind == OperationTableKindMultiplication;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    if (self.isMultiplication) self.lessons = [LessonCatalog multiplicationLessons];
    [DecorativeBackgroundView installInViewController:self theme:self.isMultiplication ? BackgroundThemeMultiplication : BackgroundThemeLessons];
    self.title = OperationTableTitle(self.kind);

    UINavigationBar *navigation = [[UINavigationBar alloc] init];
    navigation.tintColor = ChildUI.brownText;
    UINavigationItem *item = [[UINavigationItem alloc] initWithTitle:self.title];
    __weak typeof(self) weakSelf = self;
    UIAction *dismiss = [UIAction actionWithTitle:@"" image:[UIImage systemImageNamed:@"xmark.circle.fill"] identifier:nil
        handler:^(UIAction *action) { [weakSelf dismissViewControllerAnimated:YES completion:nil]; }];
    UIBarButtonItem *close = [[UIBarButtonItem alloc] initWithPrimaryAction:dismiss];
    close.accessibilityLabel = @"關閉";
    item.leftBarButtonItem = close;
    [navigation setItems:@[item] animated:NO];

    self.table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.table.backgroundColor = UIColor.clearColor;
    self.table.dataSource = self;
    self.table.delegate = self;
    self.table.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.table.rowHeight = UITableViewAutomaticDimension;
    self.table.estimatedRowHeight = 52;
    [self.table registerClass:UITableViewCell.class forCellReuseIdentifier:@"Equation"];
    [self.table registerClass:UITableViewHeaderFooterView.class forHeaderFooterViewReuseIdentifier:@"TableSection"];

    UIStackView *stack = ChildStack(@[navigation, self.table], UILayoutConstraintAxisVertical, 0);
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    ChildMountView(stack, self.view, safe.topAnchor, safe, NSDirectionalEdgeInsetsZero);
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    for (NSInteger section = 0; section < (NSInteger)self.lessons.count; section++) {
        UITableViewHeaderFooterView *header = [self.table headerViewForSection:section];
        if (header) [self configureHeader:header section:section];
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [SpeechManager.sharedInstance stop];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.isMultiplication ? self.lessons.count : 9;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return 10;
}

- (NSString *)titleForSection:(NSInteger)section {
    if (self.isMultiplication) return self.lessons[section].title;
    return [NSString stringWithFormat:self.kind == OperationTableKindAddition ? @"%ld 的加法" : @"減 %ld", (long)section + 1];
}

- (void)configureHeader:(UITableViewHeaderFooterView *)header section:(NSInteger)section {
    UIListContentConfiguration *content = UIListContentConfiguration.prominentInsetGroupedHeaderConfiguration;
    content.text = [self titleForSection:section];
    content.textProperties.color = ChildUI.brownText;
    if (self.isMultiplication) {
        NSInteger storedStars = [LessonProgressStore.sharedInstance starsForLessonID:self.lessons[section].lessonID];
        NSInteger stars = MIN(3, MAX(0, storedStars));
        content.secondaryText = @[@"☆☆☆", @"★☆☆", @"★★☆", @"★★★"][stars];
        content.secondaryTextProperties.color = ChildUI.brownText;
        content.prefersSideBySideTextAndSecondaryText = YES;
        header.accessibilityValue = [NSString stringWithFormat:@"練習星星，%ld 顆，共 3 顆", (long)stars];
    }
    header.contentConfiguration = content;
    header.isAccessibilityElement = YES;
    header.accessibilityTraits = UIAccessibilityTraitHeader;
    header.accessibilityLabel = content.text;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    UITableViewHeaderFooterView *header = [tableView dequeueReusableHeaderFooterViewWithIdentifier:@"TableSection"];
    [self configureHeader:header section:section];
    return header;
}

- (OperationTableRow)rowAtIndexPath:(NSIndexPath *)path {
    NSInteger base = self.isMultiplication ? self.lessons[path.section].multiplicationFactor : path.section + 1;
    return TableRow(self.kind, base, path.row + self.isMultiplication);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"Equation" forIndexPath:indexPath];
    UIListContentConfiguration *content = cell.defaultContentConfiguration;
    OperationTableRow row = [self rowAtIndexPath:indexPath];
    if (row.index >= 1 && row.index <= 9) {
        content.text = TableEquation(row, self.kind, NO);
        content.textProperties.font = [ChildUI scaledRoundedMonoFontOfSize:22 weight:UIFontWeightMedium textStyle:UIFontTextStyleBody maximumPointSize:36];
        cell.accessibilityLabel = [TableEquation(row, self.kind, YES) stringByAppendingString:@"，點按朗讀"];
    } else {
        content.text = self.isMultiplication ? @"練習這一段" : @"唸整段";
        cell.accessibilityLabel = self.isMultiplication ? content.text :
            [[self titleForSection:indexPath.section] stringByAppendingString:@"，整段朗讀"];
    }
    content.image = [UIImage systemImageNamed:row.index == 10 ? @"play.fill" : @"speaker.wave.2.fill"];
    content.imageProperties.tintColor = ChildUI.calmGreen;
    content.textProperties.color = ChildUI.brownText;
    content.textProperties.adjustsFontForContentSizeCategory = YES;
    content.textProperties.numberOfLines = 0;
    content.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(12, 16, 12, 16);
    cell.contentConfiguration = content;
    cell.accessibilityTraits = UIAccessibilityTraitButton;
    return cell;
}

static NSString *TableSpokenNumber(NSInteger number) {
    static NSString *const digits[] = {@"零", @"一", @"二", @"三", @"四", @"五", @"六", @"七", @"八", @"九"};
    if (number < 10) return digits[number];
    if (number == 10) return @"一十";
    NSString *tens = number < 20 ? @"" : digits[number / 10];
    NSString *ones = number % 10 ? digits[number % 10] : @"";
    return [NSString stringWithFormat:@"%@十%@", tens, ones];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    OperationTableRow row = [self rowAtIndexPath:indexPath];
    if (row.index == 10) {
        PracticeViewController *practice = [[PracticeViewController alloc] initWithKind:PracticeKindLesson
                                                                                lesson:self.lessons[indexPath.section]
                                                                                 grade:1];
        practice.modalPresentationStyle = UIModalPresentationFullScreen;
        [self presentViewController:practice animated:YES completion:nil];
        return;
    }
    NSString *spoken;
    if (row.index == 0) {
        NSMutableArray<NSString *> *equations = [NSMutableArray arrayWithCapacity:9];
        for (NSInteger n = 1; n <= 9; n++) [equations addObject:TableEquation(TableRow(self.kind, row.base, n), self.kind, YES)];
        spoken = [equations componentsJoinedByString:@"，"];
    } else if (self.isMultiplication) {
        spoken = [NSString stringWithFormat:@"%@ %@ %@%@", TableSpokenNumber(row.first), TableSpokenNumber(row.second),
                  row.answer < 10 ? @"得 " : @"", TableSpokenNumber(row.answer)];
    } else {
        spoken = TableEquation(row, self.kind, YES);
    }
    [SpeechManager.sharedInstance speak:spoken];
}

@end
