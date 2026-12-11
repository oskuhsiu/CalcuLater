// Smoke tests：確保關鍵 view controller / view 至少能初始化、loadView 不 crash。
// 不驗 layout 精準，只是抓住「啟動就 crash」這類最常見的回歸。
#import <XCTest/XCTest.h>
#import <UIKit/UIKit.h>
#import "Lesson.h"
#import "PracticeViewController.h"
#import "LessonsHomeViewController.h"
#import "OperationTableViewController.h"
#import "MainMenuViewController.h"

@interface SmokeTests : XCTestCase
@end

@implementation SmokeTests

#pragma mark - View controller smoke

- (void)forceLoad:(UIViewController *)vc {
    vc.view.frame = CGRectMake(0, 0, 390, 844);  // iPhone 15 sized
    [vc viewWillAppear:NO];
    [vc.view layoutIfNeeded];
}

- (void)testMainMenuLoads {
    MainMenuViewController *vc = [[MainMenuViewController alloc] init];
    XCTAssertNoThrow([self forceLoad:vc]);
    XCTAssertGreaterThan(vc.view.subviews.count, 0);
}

- (void)testLessonsHomeLoads {
    LessonsHomeViewController *vc = [[LessonsHomeViewController alloc] init];
    XCTAssertNoThrow([self forceLoad:vc]);
}

- (void)testMultiplicationTableLoads {
    OperationTableViewController *vc = [[OperationTableViewController alloc] initWithKind:OperationTableKindMultiplication];
    XCTAssertNoThrow([self forceLoad:vc]);
}

- (void)testLessonViewControllerLoadsAddSimple {
    NSArray<Lesson *> *all = [LessonCatalog addSubLessons];
    XCTAssertGreaterThan(all.count, 0);
    PracticeViewController *vc = [[PracticeViewController alloc] initWithKind:PracticeKindLesson lesson:all.firstObject grade:1];
    XCTAssertNoThrow([self forceLoad:vc]);
}

- (void)testLessonViewControllerLoadsMultiplication {
    NSArray<Lesson *> *all = [LessonCatalog multiplicationLessons];
    XCTAssertGreaterThan(all.count, 0);
    PracticeViewController *vc = [[PracticeViewController alloc] initWithKind:PracticeKindLesson lesson:all.firstObject grade:1];
    XCTAssertNoThrow([self forceLoad:vc]);
}

@end
