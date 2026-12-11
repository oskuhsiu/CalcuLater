#import "LessonsHomeViewController.h"
#import "Lesson.h"
#import "PracticeViewController.h"
#import "LessonProgressStore.h"
#import "OperationTableViewController.h"
#import "ConceptLearningPath.h"
#import "ConceptLearningPathViewController.h"
#import "ChildUIKit.h"
#import "DecorativeBackgroundView.h"
#import <math.h>

static const CGFloat CatalogColumnWidth = 620;
static const struct { __unsafe_unretained NSString *title, *detail, *identifier; } CatalogSections[] = {
    {@"數學課程", @"先看示範，再練習拿星星。", @"lessons.section.practice"},
    {@"動畫探索", @"換題、換數字，不計分。", @"lessons.section.concepts"},
    {@"運算表", @"從 1 到 9 按段查找。", @"lessons.section.tables"}
};

static UICollectionViewLayout *CatalogLayout(void) {
    return [[UICollectionViewCompositionalLayout alloc] initWithSectionProvider:^NSCollectionLayoutSection *(NSInteger index, id<NSCollectionLayoutEnvironment> environment) {
        CGFloat width = environment.container.effectiveContentSize.width;
        CGFloat column = MAX(1, MIN(CatalogColumnWidth, width - 32));
        CGFloat inset = MAX(0, (width - column) / 2);
        NSCollectionLayoutSize *row = [NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:1]
            heightDimension:[NSCollectionLayoutDimension estimatedDimension:88]];
        NSCollectionLayoutSection *section = [NSCollectionLayoutSection sectionWithGroup:[NSCollectionLayoutGroup
            verticalGroupWithLayoutSize:row subitems:@[[NSCollectionLayoutItem itemWithLayoutSize:row]]]];
        section.contentInsets = NSDirectionalEdgeInsetsMake(6, inset, 20, inset);
        section.interGroupSpacing = 12;
        NSCollectionLayoutSize *header = [NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension absoluteDimension:column]
            heightDimension:[NSCollectionLayoutDimension estimatedDimension:index == 0 ? 222 : 78]];
        section.boundarySupplementaryItems = @[[NSCollectionLayoutBoundarySupplementaryItem boundarySupplementaryItemWithLayoutSize:header
            elementKind:UICollectionElementKindSectionHeader alignment:NSRectAlignmentTop]];
        return section;
    }];
}

static UICollectionViewLayoutAttributes *FitCatalogView(UIView *view, NSArray<UILabel *> *labels,
                                                        UICollectionViewLayoutAttributes *attributes, CGFloat horizontalMargin, CGFloat minimum) {
    CGSize size = attributes.size;
    for (UILabel *label in labels) label.preferredMaxLayoutWidth = MAX(1, size.width - horizontalMargin);
    size.height = MAX(minimum, ceil([view systemLayoutSizeFittingSize:CGSizeMake(size.width, 0)
        withHorizontalFittingPriority:UILayoutPriorityRequired
        verticalFittingPriority:UILayoutPriorityFittingSizeLevel].height));
    UICollectionViewLayoutAttributes *fitted = [attributes copy];
    fitted.size = size;
    return fitted;
}

static UILabel *DiscoveryLabel(CGFloat size, BOOL bold) {
    UIFont *font = [ChildUI scaledRoundedFontOfSize:size weight:bold ? UIFontWeightBold : UIFontWeightRegular
        textStyle:UIFontTextStyleBody maximumPointSize:size * 1.6];
    UILabel *label = [ChildWrappingLabel labelWithFont:font text:nil];
    [label setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisVertical];
    return label;
}

static ChildButton *CatalogHeaderButton(NSString *title, UIColor *color, NSString *identifier) {
    ChildButton *button = [ChildButton buttonWithTitle:title backgroundColor:color];
    button.titleLabel.font = [ChildUI scaledRoundedFontOfSize:19 weight:UIFontWeightBold textStyle:UIFontTextStyleBody maximumPointSize:28];
    button.titleLabel.adjustsFontForContentSizeCategory = YES;
    button.titleLabel.adjustsFontSizeToFitWidth = NO;
    button.titleLabel.numberOfLines = 1;
    button.titleLabel.textAlignment = NSTextAlignmentCenter;
    button.accessibilityIdentifier = identifier;
    button.layer.shadowOpacity = 0;
    ChildConstraintWithPriority([button.heightAnchor constraintGreaterThanOrEqualToConstant:64], 999).active = YES;
    return button;
}

static void ShowLessonStars(UILabel *label, Lesson *lesson) {
    NSInteger stars = MIN(3, MAX(0, [LessonProgressStore.sharedInstance starsForLessonID:lesson.lessonID]));
    label.text = @[@"☆☆☆", @"★☆☆", @"★★☆", @"★★★"][stars];
    label.accessibilityLabel = [NSString stringWithFormat:@"練習星星，%ld 顆，共 3 顆", (long)stars];
}
@interface LessonsDiscoveryCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *detailLabel;
@property (nonatomic, strong) UILabel *starsLabel;
@end
@implementation LessonsDiscoveryCell
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.shouldGroupAccessibilityChildren = YES;
        _titleLabel = DiscoveryLabel(22, YES); _detailLabel = DiscoveryLabel(15, NO); _starsLabel = DiscoveryLabel(18, YES);
        _starsLabel.textColor = ChildUI.calmGreen;
        _icon = ChildMountNavigationCard(self.contentView, _titleLabel, _detailLabel, _starsLabel);
    }
    return self;
}
- (UICollectionViewLayoutAttributes *)preferredLayoutAttributesFittingAttributes:(UICollectionViewLayoutAttributes *)attributes {
    return FitCatalogView(self.contentView, @[self.titleLabel, self.detailLabel, self.starsLabel], attributes, 88, 88);
}
@end

@interface LessonsDiscoveryHeader : UICollectionReusableView
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *detailLabel;
@property (nonatomic, strong) ChildButton *multiplicationButton;
@property (nonatomic, strong) ChildButton *exploreButton;
@end
@implementation LessonsDiscoveryHeader
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _titleLabel = DiscoveryLabel(25, YES); _titleLabel.accessibilityTraits |= UIAccessibilityTraitHeader; _detailLabel = DiscoveryLabel(15, NO);
        _detailLabel.textColor = [ChildUI.brownText colorWithAlphaComponent:0.78];
        _multiplicationButton = CatalogHeaderButton(@"二年級乘法", ChildUI.pumpkinOrange, @"lessons.grade2.multiplication");
        UIImageSymbolConfiguration *chevron = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightBold];
        [_multiplicationButton setImage:[UIImage systemImageNamed:@"chevron.down" withConfiguration:chevron] forState:UIControlStateNormal];
        _multiplicationButton.imageEdgeInsets = UIEdgeInsetsMake(0, 0, 0, 8);
        _multiplicationButton.tintColor = ChildUI.brownText;
        _multiplicationButton.accessibilityLabel = _multiplicationButton.currentTitle;
        _multiplicationButton.accessibilityHint = @"選擇九九乘法表或直式乘法練習。";
        _multiplicationButton.showsMenuAsPrimaryAction = YES;
        _multiplicationButton.preferredMenuElementOrder = UIContextMenuConfigurationElementOrderFixed;
        _exploreButton = CatalogHeaderButton(@"看動畫，不計分", ChildUI.mintGreen, @"lessons.explore");
        _exploreButton.accessibilityLabel = @"先看動畫，不計分";
        _exploreButton.accessibilityHint = @"跳到進位、借位、乘法和兩種除法的探索入口。";
        UIStackView *stack = ChildStack(@[_titleLabel, _detailLabel, _multiplicationButton, _exploreButton], UILayoutConstraintAxisVertical, 12);
        ChildMountView(stack, self, self.topAnchor, nil, NSDirectionalEdgeInsetsMake(16, 0, 8, 0));
    }
    return self;
}
- (UICollectionViewLayoutAttributes *)preferredLayoutAttributesFittingAttributes:(UICollectionViewLayoutAttributes *)attributes {
    return FitCatalogView(self, @[self.titleLabel, self.detailLabel], attributes, 0, 0);
}
@end

@interface LessonsHomeViewController () <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) NSArray<Lesson *> *lessons;
@property (nonatomic, strong) NSArray<ConceptLearningPath *> *conceptPaths;
@property (nonatomic, strong) UIMenu *gradeTwoMultiplicationMenu;
@end
@implementation LessonsHomeViewController
- (void)viewDidLoad {
    [super viewDidLoad]; [DecorativeBackgroundView installInViewController:self theme:BackgroundThemeLessons];
    self.lessons = [[LessonCatalog addSubLessons] arrayByAddingObjectsFromArray:[LessonCatalog gradeTwoMultiplicationLessons]];
    self.conceptPaths = [ConceptLearningPath allPaths];
    self.gradeTwoMultiplicationMenu = [self makeGradeTwoMultiplicationMenu];
    self.title = @"學一學";
    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:CatalogLayout()];
    self.collectionView.backgroundColor = UIColor.clearColor; self.collectionView.dataSource = self; self.collectionView.delegate = self;
    self.collectionView.accessibilityIdentifier = @"lessons.catalog";
    [self.collectionView registerClass:LessonsDiscoveryCell.class forCellWithReuseIdentifier:@"cell"];
    [self.collectionView registerClass:LessonsDiscoveryHeader.class forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"header"];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    ChildMountView(self.collectionView, self.view, safe.topAnchor, safe, NSDirectionalEdgeInsetsZero);
    [self registerForTraitChanges:@[UITraitPreferredContentSizeCategory.class] withAction:@selector(contentSizeChanged)];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    for (NSIndexPath *path in self.collectionView.indexPathsForVisibleItems) {
        if (path.section != 0) continue;
        LessonsDiscoveryCell *cell = (LessonsDiscoveryCell *)[self.collectionView cellForItemAtIndexPath:path];
        ShowLessonStars(cell.starsLabel, self.lessons[path.item]);
    }
}
- (void)contentSizeChanged {
    [self.collectionView.collectionViewLayout invalidateLayout];
}
- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView { return sizeof(CatalogSections) / sizeof(CatalogSections[0]); }
- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return section == 0 ? self.lessons.count : section == 1 ? self.conceptPaths.count : 3;
}
- (void)configureCell:(LessonsDiscoveryCell *)cell atIndexPath:(NSIndexPath *)indexPath {
    NSString *title, *detail, *icon, *identifier, *hint;
    UIColor *accent = [ChildUI candyColorAtIndex:indexPath.item];
    cell.starsLabel.hidden = indexPath.section != 0;
    if (indexPath.section == 0) {
        Lesson *lesson = self.lessons[indexPath.item];
        title = lesson.title;
        detail = [NSString stringWithFormat:@"%@%ld 題練習",
            lesson.usesWrittenMultiplication ? @"二年級 · " : @"", (long)lesson.questionCount];
        icon = lesson.iconName;
        identifier = [@"lessons.lesson." stringByAppendingString:lesson.lessonID];
        hint = @"打開示範和練習。";
        accent = lesson.usesWrittenMultiplication ? ChildUI.pumpkinOrange : ChildUI.mintGreen;
        ShowLessonStars(cell.starsLabel, lesson);
    } else if (indexPath.section == 1) {
        ConceptLearningPath *path = self.conceptPaths[indexPath.item];
        title = path.title;
        detail = path.summaryText;
        icon = path.iconName;
        identifier = [@"lessons.concept." stringByAppendingString:path.pathID];
        hint = @"打開探索題目。";
    } else {
        title = OperationTableTitle((OperationTableKind)indexPath.item);
        detail = indexPath.item == OperationTableKindMultiplication ? @"聽口訣、練習各段" : @"逐題或整段朗讀";
        icon = @[@"plus.square.fill", @"minus.square.fill", @"square.grid.3x3.fill"][indexPath.item];
        identifier = @[@"lessons.table.addition", @"lessons.table.subtraction", @"lessons.table.multiplication"][indexPath.item];
        hint = nil;
    }
    cell.titleLabel.text = title;
    cell.detailLabel.text = detail;
    cell.titleLabel.accessibilityHint = hint;
    cell.titleLabel.accessibilityIdentifier = [identifier stringByAppendingString:@".title"];
    cell.accessibilityIdentifier = identifier;
    ChildSetNavigationCardSymbol(cell.icon, icon, accent);
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    LessonsDiscoveryCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"cell" forIndexPath:indexPath]; [self configureCell:cell atIndexPath:indexPath]; return cell;
}
- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView viewForSupplementaryElementOfKind:(NSString *)kind atIndexPath:(NSIndexPath *)indexPath {
    LessonsDiscoveryHeader *header = [collectionView dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:@"header" forIndexPath:indexPath];
    NSInteger section = indexPath.section;
    header.titleLabel.text = CatalogSections[section].title;
    header.detailLabel.text = CatalogSections[section].detail;
    header.titleLabel.accessibilityIdentifier = CatalogSections[section].identifier;
    header.multiplicationButton.hidden = section != 0;
    header.multiplicationButton.menu = section == 0 ? self.gradeTwoMultiplicationMenu : nil;
    header.exploreButton.hidden = section != 0;
    if (![header.exploreButton.allTargets containsObject:self]) {
        [header.exploreButton addTarget:self action:@selector(showConceptPaths) forControlEvents:UIControlEventTouchUpInside];
    }
    return header;
}

- (UIAction *)routeActionWithTitle:(NSString *)title item:(NSInteger)item section:(NSInteger)section {
    __weak typeof(self) weakSelf = self;
    return [UIAction actionWithTitle:title image:nil identifier:nil handler:^(UIAction *action) {
        [weakSelf openCatalogItem:[NSIndexPath indexPathForItem:item inSection:section]];
    }];
}

- (UIMenu *)makeGradeTwoMultiplicationMenu {
    UIAction *table = [self routeActionWithTitle:OperationTableTitle(OperationTableKindMultiplication)
        item:OperationTableKindMultiplication section:2];
    NSMutableArray<UIMenuElement *> *choices = [NSMutableArray arrayWithObject:table];
    [self.lessons enumerateObjectsUsingBlock:^(Lesson *lesson, NSUInteger index, BOOL *stop) {
        if (lesson.usesWrittenMultiplication) {
            [choices addObject:[self routeActionWithTitle:lesson.title item:index section:0]];
        }
    }];
    UIMenu *menu = [UIMenu menuWithChildren:choices];
    menu.preferredElementSize = UIMenuElementSizeLarge;
    return menu;
}

- (void)showConceptPaths {
    NSIndexPath *first = [NSIndexPath indexPathForItem:0 inSection:1];
    [self.collectionView scrollToItemAtIndexPath:first atScrollPosition:UICollectionViewScrollPositionTop animated:NO];
    [self.collectionView layoutIfNeeded];
    UICollectionViewLayoutAttributes *attributes = [self.collectionView.collectionViewLayout layoutAttributesForSupplementaryViewOfKind:UICollectionElementKindSectionHeader atIndexPath:first];
    if (!attributes) return;
    CGFloat top = -self.collectionView.adjustedContentInset.top;
    CGFloat maximum = MAX(top, self.collectionView.contentSize.height - self.collectionView.bounds.size.height + self.collectionView.adjustedContentInset.bottom);
    CGFloat y = MAX(top, MIN(maximum, attributes.frame.origin.y - self.collectionView.adjustedContentInset.top));
    [self.collectionView setContentOffset:CGPointMake(0, y) animated:NO]; [self.collectionView layoutIfNeeded];
    LessonsDiscoveryHeader *header = (LessonsDiscoveryHeader *)[self.collectionView supplementaryViewForElementKind:UICollectionElementKindSectionHeader atIndexPath:first];
    UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, header.titleLabel);
}
- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    [collectionView deselectItemAtIndexPath:indexPath animated:ChildUI.motionEnabled];
    [self openCatalogItem:indexPath];
}

- (void)openCatalogItem:(NSIndexPath *)indexPath {
    if (self.presentedViewController) return;
    UIViewController *controller;
    if (indexPath.section == 0) {
        Lesson *lesson = self.lessons[indexPath.item];
        controller = [[PracticeViewController alloc] initWithKind:PracticeKindLesson lesson:lesson
                                                            grade:lesson.usesWrittenMultiplication ? 2 : 1];
    } else if (indexPath.section == 1) controller = [[ConceptLearningPathViewController alloc] initWithPath:self.conceptPaths[indexPath.item]];
    else controller = [[OperationTableViewController alloc] initWithKind:(OperationTableKind)indexPath.item];
    controller.modalPresentationStyle = UIModalPresentationFullScreen; [self presentViewController:controller animated:YES completion:nil];
}
@end
