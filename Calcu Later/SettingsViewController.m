#import "SettingsViewController.h"
#import "ChildUIKit.h"
#import "DecorativeBackgroundView.h"
#import "ProblemGenerator.h"

typedef struct {
    __unsafe_unretained NSString *identifier, *title, *detail;
    SettingsPreference preference;
    NSInteger choice;
} SettingsRow;

typedef struct {
    __unsafe_unretained NSString *title, *footer;
    SettingsRow rows[4];
} SettingsSection;

static const SettingsSection Sections[] = {
    {@"答題方式", @"下次進入「練一練」與「想一想」時套用。「學一學」使用選擇題。", {
        {@"settings.answerMode.0", @"選擇題", nil, SettingsPreferenceAnswerMode, AnswerModeMultipleChoice},
        {@"settings.answerMode.1", @"手寫草稿", @"可跟著引導書寫。不會辨識手寫，請自行核對。", SettingsPreferenceAnswerMode, AnswerModeWriting},
    }},
    {@"練一練・題目範圍", nil, {
        {@"settings.tier.1", nil, nil, SettingsPreferenceDrillTier, DrillTierD1},
        {@"settings.tier.2", nil, nil, SettingsPreferenceDrillTier, DrillTierD2},
        {@"settings.tier.3", nil, nil, SettingsPreferenceDrillTier, DrillTierD3},
        {@"settings.tier.4", nil, nil, SettingsPreferenceDrillTier, DrillTierMixed},
    }},
    {@"練一練・運算", @"至少保留一種運算。", {
        {@"settings.operation.0", @"加法", nil, SettingsPreferenceAddition, 0},
        {@"settings.operation.1", @"減法", nil, SettingsPreferenceSubtraction, 0},
        {@"settings.operation.2", @"乘法", nil, SettingsPreferenceMultiplication, 0},
        {@"settings.operation.3", @"除法", @"每題都能整除。", SettingsPreferenceDivision, 0},
    }},
    {@"練習小幫手", nil, {
        {@"settings.help", @"看怎麼算", @"練習時可查看當題做法，不需要另外開啟。", SettingsPreferenceCount, 0},
    }},
    {@"陪伴與音效", @"變更會自動儲存，不必按「完成」也不會遺失。", {
        {@"settings.sound", @"音效", nil, SettingsPreferenceSoundEffects, 0},
        {@"settings.mascot", @"梅西老師", @"在首頁與選擇題陪你練習。", SettingsPreferenceMascot, 0},
    }},
    {@"練習長度", @"適用「練一練」與「想一想」。錯題重練和課程的題數固定。", {
        {@"settings.practiceLength.0", @"無限練習", @"按「休息」查看本次完成的題數。", SettingsPreferenceUnlimitedPractice, YES},
        {@"settings.practiceLength.1", @"每輪10題", nil, SettingsPreferenceUnlimitedPractice, NO},
    }},
    {@"手寫方式", nil, {
        {@"settings.freeWriting.0", @"引導書寫", nil, SettingsPreferenceFreeWriting, NO},
        {@"settings.freeWriting.1", @"自由書寫", nil, SettingsPreferenceFreeWriting, YES},
    }},
    {@"乘法寫法", nil, {
        {@"settings.multiplication.standard", @"標準直式", nil, SettingsPreferenceExpandedMultiplication, NO},
        {@"settings.multiplication.expanded", @"分解乘法", nil, SettingsPreferenceExpandedMultiplication, YES},
    }},
    {@"乘法・部分積對齊", nil, {
        {@"settings.multiplication.padZeros.0", @"左移留白", nil, SettingsPreferencePadMultiplicationZeros, NO},
        {@"settings.multiplication.padZeros.1", @"右側補零", nil, SettingsPreferencePadMultiplicationZeros, YES},
    }},
    {@"乘法・進位位置", nil, {
        {@"settings.multiplication.carry.0", @"sol model 法", nil, SettingsPreferenceMultiplicationCarry, MultiplicationStyleSol},
        {@"settings.multiplication.carry.1", @"被乘數上方", nil, SettingsPreferenceMultiplicationCarry, MultiplicationStyleAbove},
        {@"settings.multiplication.carry.2", @"答案下方", nil, SettingsPreferenceMultiplicationCarry, MultiplicationStyleBelow},
        {@"settings.multiplication.carry.3", @"心算進位", nil, SettingsPreferenceMultiplicationCarry, MultiplicationStyleMental},
    }},
};

static NSString *const OperationRequired = @"至少需要一種運算。先開啟其他運算，再關閉這一種。";

static void ConfigureSettingsText(UIListContentTextProperties *text, CGFloat size, UIFontWeight weight, UIFontTextStyle style) {
    text.font = [ChildUI scaledRoundedFontOfSize:size weight:weight textStyle:style maximumPointSize:CGFLOAT_MAX];
    text.color = ChildUI.brownText;
    text.adjustsFontForContentSizeCategory = YES;
    text.numberOfLines = 0;
    text.lineBreakMode = NSLineBreakByWordWrapping;
}

static void MarkSettingsChoice(UITableViewCell *cell, BOOL chosen) {
    cell.accessoryType = chosen ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    cell.accessibilityTraits = UIAccessibilityTraitButton | (chosen ? UIAccessibilityTraitSelected : 0);
    cell.accessibilityValue = chosen ? @"目前使用" : nil;
}

static void ConfigureSettingsContent(UITableViewCell *cell, NSString *title, NSString *detail) {
    UIListContentConfiguration *content = [(UIListContentConfiguration *)cell.contentConfiguration copy];
    if (title) content.text = title;
    content.secondaryText = detail;
    CGFloat padding = detail.length ? 14 : MAX(14, (64 - ceil(content.textProperties.font.lineHeight)) / 2);
    content.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(padding, 20, padding, 20);
    cell.contentConfiguration = content;
    cell.accessoryView.accessibilityHint = detail;
}

static BOOL UsesSettingsSwitch(SettingsRow row) { return row.preference <= SettingsPreferenceMascot; }

@interface SettingsViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) SettingsManager *settingsManager;
@property (nonatomic) SettingsPreference rejectedPreference;
@end

@implementation SettingsViewController

- (instancetype)initWithSettingsManager:(SettingsManager *)settingsManager {
    if ((self = [super initWithNibName:nil bundle:nil])) _settingsManager = settingsManager;
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"設定";
    self.rejectedPreference = SettingsPreferenceCount;
    self.settingsManager = self.settingsManager ?: SettingsManager.sharedInstance;
    DecorativeBackgroundView *background = [DecorativeBackgroundView installInViewController:self theme:BackgroundThemeSettings];
    UIBarButtonItem *done = [[UIBarButtonItem alloc] initWithTitle:@"完成"
        style:UIBarButtonItemStyleDone target:self action:@selector(doneButtonTapped)];
    done.accessibilityIdentifier = @"settings.done";
    done.accessibilityHint = @"返回主畫面，變更已自動儲存";
    done.tintColor = ChildUI.brownText;
    self.navigationItem.rightBarButtonItem = done;

    UINavigationBarAppearance *appearance = [[UINavigationBarAppearance alloc] init];
    [appearance configureWithOpaqueBackground];
    appearance.backgroundColor = background.backgroundColor;
    appearance.titleTextAttributes = @{NSForegroundColorAttributeName: ChildUI.brownText};
    self.navigationItem.standardAppearance = self.navigationItem.scrollEdgeAppearance = appearance;
    self.navigationItem.compactAppearance = self.navigationItem.compactScrollEdgeAppearance = appearance;

    UITableView *table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView = table;
    table.dataSource = self;
    table.delegate = self;
    table.backgroundColor = UIColor.clearColor;
    table.rowHeight = table.sectionHeaderHeight = table.sectionFooterHeight = UITableViewAutomaticDimension;
    table.selfSizingInvalidation = UITableViewSelfSizingInvalidationEnabled;
    table.estimatedRowHeight = 84;
    table.estimatedSectionHeaderHeight = table.estimatedSectionFooterHeight = 40;
    table.accessibilityIdentifier = @"settings.list";
    [table registerClass:UITableViewHeaderFooterView.class forHeaderFooterViewReuseIdentifier:@"Section"];
    [self.view addSubview:table];
}

- (void)doneButtonTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    NSInteger count = sizeof(Sections) / sizeof(Sections[0]);
    for (NSInteger index = 0; index < count; index++) {
        SettingsPreference preference = Sections[index].rows[0].preference;
        if (preference == SettingsPreferenceFreeWriting && self.settingsManager.answerMode != AnswerModeWriting) return index;
        if (preference == SettingsPreferencePadMultiplicationZeros && self.settingsManager.freeWriting) return index;
        if (preference == SettingsPreferenceMultiplicationCarry && self.settingsManager.multiplicationStyle == MultiplicationStyleExpanded) return index;
    }
    return count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    const SettingsRow *rows = Sections[section].rows;
    NSUInteger count = 0;
    while (count < sizeof(Sections[section].rows) / sizeof(rows[0]) && rows[count].identifier) count++;
    return (NSInteger)count;
}

- (UIView *)sectionViewWithText:(NSString *)text header:(BOOL)header {
    if (!text) return nil;
    UITableViewHeaderFooterView *view = [self.tableView dequeueReusableHeaderFooterViewWithIdentifier:@"Section"];
    UIListContentConfiguration *content = header ? UIListContentConfiguration.headerConfiguration : UIListContentConfiguration.footerConfiguration;
    content.text = text;
    content.axesPreservingSuperviewLayoutMargins = 0;
    content.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(8, 16, 8, 16);
    ConfigureSettingsText(content.textProperties, header ? 19 : 16, header ? UIFontWeightBold : UIFontWeightRegular,
                          header ? UIFontTextStyleHeadline : UIFontTextStyleFootnote);
    view.contentConfiguration = content;
    view.isAccessibilityElement = YES;
    view.accessibilityLabel = text;
    view.accessibilityTraits = header ? UIAccessibilityTraitHeader : UIAccessibilityTraitStaticText;
    return view;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    return [self sectionViewWithText:Sections[section].title header:YES];
}
- (UIView *)tableView:(UITableView *)tableView viewForFooterInSection:(NSInteger)section {
    return [self sectionViewWithText:Sections[section].footer header:NO];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"Choice"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"Choice"];
        cell.backgroundColor = UIColor.whiteColor;
        cell.tintColor = ChildUI.calmGreen;
        cell.automaticallyUpdatesContentConfiguration = NO;
        UIListContentConfiguration *content = UIListContentConfiguration.subtitleCellConfiguration;
        content.axesPreservingSuperviewLayoutMargins = 0;
        content.textToSecondaryTextVerticalPadding = 6;
        ConfigureSettingsText(content.textProperties, 20, UIFontWeightSemibold, UIFontTextStyleBody);
        ConfigureSettingsText(content.secondaryTextProperties, 17, UIFontWeightRegular, UIFontTextStyleSubheadline);
        content.secondaryTextProperties.color = [ChildUI.brownText colorWithAlphaComponent:0.82];
        cell.contentConfiguration = content;
    }
    SettingsRow row = Sections[indexPath.section].rows[indexPath.row];
    BOOL usesSwitch = UsesSettingsSwitch(row);
    BOOL tier = row.preference == SettingsPreferenceDrillTier;
    BOOL information = row.preference == SettingsPreferenceCount;
    NSString *title = tier ? [ProblemGenerator titleForTier:(DrillTier)row.choice] : row.title;
    NSString *detail = tier ? [ProblemGenerator detailForTier:(DrillTier)row.choice] : row.detail;
    if (!information && row.preference == self.rejectedPreference) detail = OperationRequired;

    cell.accessoryView = nil;
    ConfigureSettingsContent(cell, title, detail);
    MarkSettingsChoice(cell, !usesSwitch && !information && [self.settingsManager valueForPreference:row.preference] == row.choice);
    cell.isAccessibilityElement = !usesSwitch;
    cell.contentView.accessibilityElementsHidden = usesSwitch;
    cell.accessibilityIdentifier = usesSwitch ? nil : row.identifier;
    cell.accessibilityLabel = usesSwitch ? nil : (detail ? [NSString stringWithFormat:@"%@。%@", title, detail] : title);
    cell.selectionStyle = information ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleDefault;
    if (information) cell.accessibilityTraits = UIAccessibilityTraitStaticText;

    if (usesSwitch) {
        UISwitch *toggle = [[UISwitch alloc] init];
        toggle.onTintColor = ChildUI.calmGreen;
        toggle.tag = row.preference;
        toggle.on = [self.settingsManager valueForPreference:row.preference] != 0;
        toggle.accessibilityIdentifier = row.identifier;
        toggle.accessibilityLabel = row.preference <= SettingsPreferenceDivision ? [@"練一練，" stringByAppendingString:title] : title;
        toggle.accessibilityHint = detail;
        [toggle addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:ChildUI.motionEnabled];
    SettingsRow row = Sections[indexPath.section].rows[indexPath.row];
    if (UsesSettingsSwitch(row)) {
        UISwitch *toggle = (UISwitch *)[tableView cellForRowAtIndexPath:indexPath].accessoryView;
        [toggle setOn:!toggle.isOn animated:ChildUI.motionEnabled];
        [toggle sendActionsForControlEvents:UIControlEventValueChanged];
        return;
    }
    NSInteger previousCount = tableView.numberOfSections;
    if (![self.settingsManager applyValue:row.choice forPreference:row.preference]) return;
    for (UITableViewCell *cell in tableView.visibleCells) {
        NSIndexPath *path = [tableView indexPathForCell:cell];
        if (path.section == indexPath.section) MarkSettingsChoice(cell, path.row == indexPath.row);
    }
    NSInteger count = [self numberOfSectionsInTableView:tableView];
    [UIView performWithoutAnimation:^{
        if (count > previousCount) {
            [tableView insertSections:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(previousCount, count - previousCount)]
                     withRowAnimation:UITableViewRowAnimationNone];
        } else if (count < previousCount) {
            [tableView deleteSections:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(count, previousCount - count)]
                     withRowAnimation:UITableViewRowAnimationNone];
        } else {
            [tableView performBatchUpdates:nil completion:nil];
        }
    }];
}

- (void)switchChanged:(UISwitch *)sender {
    SettingsPreference preference = (SettingsPreference)sender.tag;
    BOOL accepted = [self.settingsManager applyValue:sender.isOn forPreference:preference];
    if (preference > SettingsPreferenceDivision) return;
    SettingsPreference previous = self.rejectedPreference;
    self.rejectedPreference = accepted ? SettingsPreferenceCount : preference;
    if (!accepted) {
        [sender setOn:YES animated:ChildUI.motionEnabled];
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, OperationRequired);
    }
    if (previous == self.rejectedPreference) return;
    UITableView *table = self.tableView;
    UIView *owner = sender.superview;
    while (owner && ![owner isKindOfClass:UITableViewCell.class]) owner = owner.superview;
    NSIndexPath *refusedRow = !accepted && owner ? [table indexPathForCell:(UITableViewCell *)owner] : nil;
    [UIView performWithoutAnimation:^{
        for (UITableViewCell *cell in table.visibleCells) {
            NSIndexPath *path = [table indexPathForCell:cell];
            SettingsRow row = Sections[path.section].rows[path.row];
            if (row.preference > SettingsPreferenceDivision
                || (row.preference != previous && row.preference != self.rejectedPreference)) continue;
            NSString *detail = row.preference == self.rejectedPreference ? OperationRequired : row.detail;
            ConfigureSettingsContent(cell, nil, detail);
            [cell.contentView invalidateIntrinsicContentSize];
        }
    }];
    if (!refusedRow) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!table.window) return;
        [table layoutIfNeeded];
        UITableViewCell *cell = [table cellForRowAtIndexPath:refusedRow];
        CGRect row = [table rectForRowAtIndexPath:refusedRow];
        CGRect visible = UIEdgeInsetsInsetRect(table.bounds, table.adjustedContentInset);
        if (cell && CGRectContainsRect(CGRectInset(visible, -0.5, -0.5), row)) return;
        [table scrollToRowAtIndexPath:refusedRow atScrollPosition:!cell || row.size.height > visible.size.height
            ? UITableViewScrollPositionTop : UITableViewScrollPositionNone animated:NO];
    });
}

@end
