#import <XCTest/XCTest.h>

@interface HandwritingPracticeUITests : XCTestCase
@property (nonatomic, strong) XCUIApplication *app;
@end

@implementation HandwritingPracticeUITests
- (void)setUp {
    self.continueAfterFailure = NO;
    [XCUIDevice sharedDevice].orientation = UIDeviceOrientationPortrait;
    self.app = [[XCUIApplication alloc] init];
    self.app.launchArguments = @[@"-AppleLanguages", @"(zh-Hant)", @"-AppleLocale", @"zh_TW",
        @"-answerMode", @"1", @"-soundEffectsEnabled", @"NO", @"-unlimitedPractice", @"YES", @"-handwritingGuideOptions", @"63"];
}
- (void)capture:(NSString *)name {
    XCTAttachment *screen = [XCTAttachment attachmentWithScreenshot:XCUIScreen.mainScreen.screenshot];
    screen.name = name;
    screen.lifetime = XCTAttachmentLifetimeKeepAlways;
    [self addAttachment:screen];
    XCTAttachment *tree = [XCTAttachment attachmentWithString:self.app.debugDescription];
    tree.name = [name stringByAppendingString:@"-hierarchy"];
    tree.lifetime = XCTAttachmentLifetimeKeepAlways;
    [self addAttachment:tree];
}
- (void)tearDown {
    if (self.testRun.failureCount > 0) [self capture:@"handwriting-failure"];
    [XCUIDevice sharedDevice].orientation = UIDeviceOrientationPortrait;
    [self.app terminate];
    [super tearDown];
}
- (void)openDrill {
    [self.app launch];
    XCTAssertTrue([self.app.buttons[@"home.practice"] waitForExistenceWithTimeout:10]);
    [self.app.buttons[@"home.practice"] tap];
    XCTAssertTrue([self.app.otherElements[@"scratchpad.canvas"] waitForExistenceWithTimeout:5]);
}
- (void)drawOnCanvas {
    XCUIElement *viewport = self.app.scrollViews[@"writing.paper.viewport"];
    XCUICoordinate *start = [viewport coordinateWithNormalizedOffset:CGVectorMake(0.35, 0.72)];
    [start pressForDuration:0.05 thenDragToCoordinate:[viewport coordinateWithNormalizedOffset:CGVectorMake(0.65, 0.82)]];
}
- (void)tapMenuItem:(NSString *)title {
    XCUIElement *item = [[self.app descendantsMatchingType:XCUIElementTypeAny]
        matchingPredicate:[NSPredicate predicateWithFormat:@"label == %@", title]].firstMatch;
    (void)[item waitForExistenceWithTimeout:2];
    for (NSUInteger attempt = 0; attempt < 8 && !item.hittable; attempt++) {
        XCUIElement *menu = self.app.collectionViews.firstMatch;
        XCTAssertTrue(menu.exists);
        CGRect visible = CGRectIntersection(menu.frame, self.app.frame);
        CGFloat height = MIN(visible.size.height, 360);
        XCUICoordinate *origin = [self.app coordinateWithNormalizedOffset:CGVectorMake(0, 0)];
        CGFloat top = CGRectGetMinY(visible) + height * 0.2;
        CGFloat bottom = CGRectGetMinY(visible) + height * 0.8;
        XCUICoordinate *start = [origin coordinateWithOffset:CGVectorMake(CGRectGetMidX(visible), attempt < 4 ? top : bottom)];
        XCUICoordinate *end = [origin coordinateWithOffset:CGVectorMake(CGRectGetMidX(visible), attempt < 4 ? bottom : top)];
        [start pressForDuration:0.05 thenDragToCoordinate:end];
    }
    XCTAssertTrue(item.hittable);
    [item tap];
}
- (void)chooseGuideSetting:(NSString *)title {
    [self.app.buttons[@"writing.guide.toggle"] tap];
    [self tapMenuItem:title];
    [[self.app coordinateWithNormalizedOffset:CGVectorMake(0.995, 0.18)] tap];
}
- (void)waitForGuideAdvanceFromValue:(NSString *)value expected:(BOOL)expected {
    NSPredicate *advanced = [NSPredicate predicateWithFormat:@"value != %@", value];
    XCTNSPredicateExpectation *advance = [[XCTNSPredicateExpectation alloc] initWithPredicate:advanced
        object:self.app.staticTexts[@"writing.guide.prompt"]];
    advance.inverted = !expected;
    XCTAssertEqual([XCTWaiter waitForExpectations:@[advance] timeout:expected ? 5 : 1.2], XCTWaiterResultCompleted);
}
- (void)touchCurrentGuideTarget {
    if ([self.app.buttons[@"writing.guide.next"].label isEqualToString:@"顯示目前書寫格"])
        [self.app.buttons[@"writing.guide.next"] tap];
    XCUIElement *target = self.app.otherElements[@"writing.guide.target"];
    XCTAssertTrue([target waitForExistenceWithTimeout:5]);
    BOOL advances = [target.label isEqualToString:@"目前書寫區"];
    NSString *value = self.app.staticTexts[@"writing.guide.prompt"].value;
    [[target coordinateWithNormalizedOffset:CGVectorMake(0.5, 0.5)] tap];
    [self waitForGuideAdvanceFromValue:value expected:advances];
}
- (void)openStory:(NSString *)scenario {
    self.app.launchArguments = [self.app.launchArguments arrayByAddingObjectsFromArray:@[@"-CalcuLaterScenario", scenario]];
    [self.app launch];
    XCTAssertTrue([self.app.buttons[@"home.stories"] waitForExistenceWithTimeout:10]);
    [self.app.buttons[@"home.stories"] tap];
    [self.app.buttons[@"stories.grade.3"] tap];
    XCTAssertTrue([self.app.otherElements[@"scratchpad.canvas"] waitForExistenceWithTimeout:5]);
}
- (void)addPaper:(NSString *)method first:(NSString *)first second:(NSString *)second {
    [self.app.buttons[@"writing.paper"] tap];
    [self tapMenuItem:@"新增計算紙"];
    [self tapMenuItem:method];
    XCUIElement *one = self.app.textFields[@"writing.paper.number1"];
    XCTAssertTrue([one waitForExistenceWithTimeout:5]);
    XCTAssertEqualObjects(one.value, @"第一個數");
    [one tap]; [one typeText:first];
    XCUIElement *two = self.app.textFields[@"writing.paper.number2"];
    [two tap]; [two typeText:second];
    XCTAssertTrue(self.app.alerts.buttons[@"開始試算"].enabled);
    [self.app.alerts.buttons[@"開始試算"] tap];
}
- (void)testHandwritingWorkspaceAndManualGuide {
    self.app.launchArguments = [self.app.launchArguments arrayByAddingObjectsFromArray:@[@"-CalcuLaterScenario", @"carry"]];
    [self openDrill];
    XCUIElement *canvas = self.app.otherElements[@"scratchpad.canvas"];
    XCUIElement *viewport = self.app.scrollViews[@"writing.paper.viewport"];
    XCTAssertTrue([canvas waitForExistenceWithTimeout:5]);
    [self capture:@"handwriting-workspace-portrait"];
    XCTAssertGreaterThan(viewport.frame.size.height, self.app.frame.size.height * 0.65);
    XCTAssertTrue(self.app.buttons[@"writing.guide.toggle"].hittable);
    NSString *initial = self.app.staticTexts[@"writing.guide.prompt"].label;
    [self.app.buttons[@"writing.guide.next"] tap];
    NSString *second = self.app.staticTexts[@"writing.guide.prompt"].label;
    XCTAssertNotEqualObjects(initial, second);
    XCTAssertTrue([second containsString:@"個位"]);
    XCTAssertEqualObjects(canvas.value, @"空白");
    XCTAssertFalse(self.app.buttons[@"session.next"].exists);
    [self drawOnCanvas];
    XCTAssertEqualObjects(canvas.value, @"已畫 1 筆");
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, second);
    [self chooseGuideSetting:@"全部關閉"];
    XCTAssertFalse(self.app.staticTexts[@"writing.guide.prompt"].exists);
    XCTAssertEqualObjects(canvas.value, @"已畫 1 筆");
    [self chooseGuideSetting:@"全部開啟"];
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, second);
    [self.app.buttons[@"writing.clear"] tap];
    XCTAssertTrue([(NSString *)canvas.value containsString:@"空白"]);
    [self.app.buttons[@"writing.undo"] tap];
    XCTAssertEqualObjects(canvas.value, @"已畫 1 筆");
    [XCUIDevice sharedDevice].orientation = UIDeviceOrientationLandscapeLeft;
    XCTAssertTrue(self.app.buttons[@"writing.compare"].hittable);
    NSPredicate *wideCanvas = [NSPredicate predicateWithBlock:^BOOL(id object, NSDictionary *bindings) {
        return ((XCUIElement *)object).frame.size.width > self.app.frame.size.width * 0.80;
    }];
    XCTNSPredicateExpectation *landscape = [[XCTNSPredicateExpectation alloc] initWithPredicate:wideCanvas object:viewport];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[landscape] timeout:5], XCTWaiterResultCompleted);
    XCTAssertEqualObjects(canvas.value, @"已畫 1 筆");
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, second);
    [self capture:@"handwriting-workspace-landscape"];
    [XCUIDevice sharedDevice].orientation = UIDeviceOrientationPortrait;
    [self.app.buttons[@"writing.guide.previous"] tap];
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, initial);
    [self.app.buttons[@"writing.compare"] tap];
    XCTAssertTrue([self.app.staticTexts[@"practice.problem"].label containsString:@"42"]);
    XCTAssertEqualObjects(canvas.value, @"已畫 1 筆");
    XCTAssertTrue(self.app.buttons[@"session.next"].hittable);
    [self capture:@"handwriting-self-comparison"];
    [self.app.buttons[@"session.next"] tap];
    XCTAssertTrue([self.app.scrollViews[@"session.summary"] waitForExistenceWithTimeout:5]);
    XCTAssertTrue([self.app.staticTexts[@"session.results"].label containsString:@"對照做法 1 題"]);
}
- (void)testCompactHeaderAndScaledPaperKeepInkAlignedWithItsBox {
    self.app.launchArguments = [self.app.launchArguments arrayByAddingObjectsFromArray:@[@"-CalcuLaterScenario", @"carry"]];
    [self openDrill];
    XCUIElement *viewport = self.app.scrollViews[@"writing.paper.viewport"];
    XCUIElement *question = self.app.scrollViews[@"practice.content"];
    XCUIElement *prompt = self.app.scrollViews[@"writing.guide.content"];
    NSArray<NSString *> *tools = @[@"writing.guide.toggle", @"writing.clear", @"writing.undo", @"writing.compare"];
    XCTAssertLessThanOrEqual(CGRectGetMaxY(self.app.buttons[@"practice.close"].frame), CGRectGetMinY(question.frame));
    for (NSString *identifier in tools) {
        XCUIElement *button = self.app.buttons[identifier];
        XCTAssertTrue(button.hittable);
        XCTAssertGreaterThanOrEqual(button.frame.size.width, 44);
        XCTAssertGreaterThanOrEqual(button.frame.size.height, 44);
        XCTAssertGreaterThanOrEqual(CGRectGetMinY(button.frame), CGRectGetMinY(question.frame));
        XCTAssertLessThanOrEqual(CGRectGetMaxY(button.frame), CGRectGetMinY(prompt.frame));
        if (self.app.frame.size.width < 700) {
            for (XCUIElement *text in button.staticTexts.allElementsBoundByIndex) XCTAssertLessThan(text.frame.size.width, 1);
        }
    }
    XCTAssertLessThanOrEqual(CGRectGetMaxY(prompt.frame), CGRectGetMinY(viewport.frame));
    XCUIElement *target = self.app.otherElements[@"writing.guide.target"];
    CGFloat portraitWidth = target.frame.size.width;
    NSString *initial = self.app.staticTexts[@"writing.guide.prompt"].label;
    NSString *value = self.app.staticTexts[@"writing.guide.prompt"].value;
    [[target coordinateWithNormalizedOffset:CGVectorMake(0.3, 0.3)] pressForDuration:0.05
        thenDragToCoordinate:[target coordinateWithNormalizedOffset:CGVectorMake(0.7, 0.7)]];
    [self waitForGuideAdvanceFromValue:value expected:YES];
    XCTAssertNotEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, initial);
    [self.app.buttons[@"writing.guide.previous"] tap];
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, initial);
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 1 筆");
    [self capture:@"responsive-paper-aligned-portrait"];
    [XCUIDevice sharedDevice].orientation = UIDeviceOrientationLandscapeLeft;
    NSPredicate *resized = [NSPredicate predicateWithBlock:^BOOL(XCUIElement *element, NSDictionary *bindings) {
        return fabs(element.frame.size.width - portraitWidth) > 4;
    }];
    XCTNSPredicateExpectation *scaled = [[XCTNSPredicateExpectation alloc] initWithPredicate:resized object:target];
    XCTAssertEqual([XCTWaiter waitForExpectations:@[scaled] timeout:5], XCTWaiterResultCompleted);
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 1 筆");
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, initial);
    [self capture:@"responsive-paper-aligned-landscape"];
    [self touchCurrentGuideTarget];
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, initial);
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 2 筆");
    [self.app.buttons[@"writing.guide.next"] tap];
    [self touchCurrentGuideTarget];
    XCTAssertTrue([self.app.staticTexts[@"writing.guide.prompt"].label containsString:@"進位記號"]);
    XCTAssertTrue(self.app.buttons[@"practice.close"].hittable);
    [self capture:@"responsive-paper-used-landscape"];
    [XCUIDevice sharedDevice].orientation = UIDeviceOrientationPortrait;
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 3 筆");
    [self capture:@"responsive-paper-returned-portrait"];
}
- (void)testUnlimitedWritingContinuesBeyondTenAndRestCountsOnlyComparedQuestions {
    [self openDrill];
    NSMutableOrderedSet<NSString *> *recentEquations = [NSMutableOrderedSet orderedSet];
    for (NSUInteger index = 1; index <= 11; index++) {
        NSString *expected = [NSString stringWithFormat:@"第 %lu 題 · ∞", (unsigned long)index];
        XCTAssertEqualObjects(self.app.staticTexts[@"session.progress"].label, expected);
        NSString *equation = self.app.staticTexts[@"practice.problem"].label;
        XCTAssertGreaterThan(equation.length, 0u);
        XCTAssertFalse([recentEquations containsObject:equation]);
        [recentEquations addObject:equation];
        if (recentEquations.count > 9) [recentEquations removeObjectAtIndex:0];
        [self.app.buttons[@"writing.compare"] tap];
        [self.app.buttons[@"session.next"] tap];
    }
    XCTAssertEqualObjects(self.app.staticTexts[@"session.progress"].label, @"第 12 題 · ∞");
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"空白");
    [self drawOnCanvas];
    [self capture:@"handwriting-unlimited-question-12"];
    [self.app.buttons[@"practice.close"] tap];
    XCTAssertTrue([self.app.scrollViews[@"session.summary"] waitForExistenceWithTimeout:5]);
    XCTAssertTrue([self.app.staticTexts[@"session.results"].label containsString:@"對照做法 11 題"]);
    [self capture:@"handwriting-unlimited-summary"];
    [self.app.buttons[@"session.again"] tap];
    XCTAssertEqualObjects(self.app.staticTexts[@"session.progress"].label, @"第 1 題 · ∞");
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"空白");
}
- (void)testLargeTextStoryKeepsCanvasAndControlsReachable {
    self.app.launchArguments = [self.app.launchArguments arrayByAddingObjectsFromArray:@[@"-CalcuLaterScenario", @"remainder"]];
    [self.app launch];
    XCTAssertTrue([self.app.buttons[@"home.stories"] waitForExistenceWithTimeout:10]);
    [self.app.buttons[@"home.stories"] tap];
    [self.app.buttons[@"stories.grade.3"] tap];
    XCUIElement *canvas = self.app.otherElements[@"scratchpad.canvas"];
    XCUIElement *viewport = self.app.scrollViews[@"writing.paper.viewport"];
    XCTAssertTrue([canvas waitForExistenceWithTimeout:5]);
    XCTAssertGreaterThan(viewport.frame.size.height, 100);
    XCTAssertGreaterThanOrEqual(CGRectGetMinY(viewport.frame), 0);
    XCTAssertLessThanOrEqual(CGRectGetMaxY(viewport.frame), self.app.frame.size.height);
    XCTAssertTrue(self.app.buttons[@"writing.compare"].hittable);
    XCTAssertTrue(self.app.buttons[@"writing.guide.toggle"].hittable);
    [self drawOnCanvas];
    XCTAssertEqualObjects(canvas.value, @"已畫 1 筆");
    [self.app.scrollViews[@"practice.content"] swipeUp];
    XCTAssertEqualObjects(canvas.value, @"已畫 1 筆");
    [self capture:@"handwriting-readable-story"];
    [self.app.buttons[@"writing.compare"] tap];
    XCTAssertTrue(self.app.staticTexts[@"story.equation"].exists);
    XCTAssertTrue(self.app.buttons[@"session.next"].hittable);
    [self.app.buttons[@"session.next"] tap];
    XCTAssertTrue([self.app.scrollViews[@"session.summary"] waitForExistenceWithTimeout:5]);
    XCTAssertFalse(self.app.buttons[@"writing.paper"].exists);
    XCTAssertFalse(self.app.buttons[@"story.speak"].exists);
}
- (void)testStoryGuidesKeepOperationsAndAnswersForTheLearner {
    NSArray<NSString *> *baseArguments = self.app.launchArguments;
    for (NSString *scenario in @[@"writing-relations", @"fraction", @"packing", @"groups"]) {
        self.app.launchArguments = [baseArguments arrayByAddingObjectsFromArray:@[@"-CalcuLaterScenario", scenario]];
        [self.app launch];
        XCTAssertTrue([self.app.buttons[@"home.stories"] waitForExistenceWithTimeout:10]);
        [self.app.buttons[@"home.stories"] tap];
        [self.app.buttons[@"stories.grade.3"] tap];
        NSUInteger count = [scenario isEqualToString:@"writing-relations"] ? 5 : 1;
        for (NSUInteger question = 0; question < count; question++) {
            XCTAssertTrue([self.app.staticTexts[@"story.text"] waitForExistenceWithTimeout:5]);
            XCTAssertFalse(self.app.staticTexts[@"story.equation"].exists);
            XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"空白");
            [self capture:[NSString stringWithFormat:@"handwriting-%@-%lu", scenario, (unsigned long)question]];
            for (NSUInteger step = 0; step < 10 && self.app.buttons[@"writing.guide.next"].enabled; step++) {
                [self.app.buttons[@"writing.guide.next"] tap];
                XCTAssertFalse(self.app.staticTexts[@"story.equation"].exists);
                XCTAssertFalse(self.app.buttons[@"session.next"].exists);
            }
            XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"空白");
            [self.app.buttons[@"writing.compare"] tap];
            XCTAssertTrue(self.app.staticTexts[@"story.equation"].exists);
            [self.app.buttons[@"session.next"] tap];
        }
        XCTAssertTrue([self.app.scrollViews[@"session.summary"] waitForExistenceWithTimeout:5]);
        [self.app terminate];
    }
}
- (void)testAllFourOperationsGuideWritingWithoutGradingOrChangingQuestions {
    self.app.launchArguments = [self.app.launchArguments arrayByAddingObjectsFromArray:@[@"-CalcuLaterScenario", @"writing-four-operations"]];
    [self openDrill];
    for (NSUInteger question = 0; question < 8; question++) {
        NSString *progress = self.app.staticTexts[@"session.progress"].label;
        BOOL sawCarry = NO, sawBorrow = NO;
        NSUInteger steps = 0;
        while (YES) {
            NSString *prompt = self.app.staticTexts[@"writing.guide.prompt"].label;
            if (!sawCarry && [prompt containsString:@"把進位記號"]) {
                sawCarry = YES;
                [self capture:[NSString stringWithFormat:@"four-operations-%lu-carry", (unsigned long)question]];
            }
            if (!sawBorrow && [prompt containsString:@"借出後"]) {
                sawBorrow = YES;
                [self capture:[NSString stringWithFormat:@"four-operations-%lu-borrow", (unsigned long)question]];
            }
            XCTAssertTrue(self.app.buttons[@"writing.compare"].hittable);
            XCTAssertFalse(self.app.buttons[@"session.next"].exists);
            XCUIElement *target = self.app.otherElements[@"writing.guide.target"];
            if (!target.exists || [target.label isEqualToString:@"檢查範圍"]) break;
            XCTAssertLessThan(steps++, 180u);
            [self touchCurrentGuideTarget];
        }
        if (question == 0 || question == 2) XCTAssertTrue(sawCarry);
        if (question == 1) XCTAssertTrue(sawBorrow);
        XCTAssertGreaterThan(steps, 2u);
        XCTAssertEqualObjects(self.app.staticTexts[@"session.progress"].label, progress);
        NSString *ink = [NSString stringWithFormat:@"已畫 %lu 筆", (unsigned long)steps];
        XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, ink);
        [self capture:[NSString stringWithFormat:@"four-operations-%lu-end", (unsigned long)question]];
        [self drawOnCanvas];
        ink = [NSString stringWithFormat:@"已畫 %lu 筆", (unsigned long)steps + 1];
        XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, ink);
        [self.app.buttons[@"writing.compare"] tap];
        [self.app.buttons[@"session.next"] tap];
    }
    XCTAssertTrue([self.app.scrollViews[@"session.summary"] waitForExistenceWithTimeout:5]);
    XCTAssertTrue([self.app.staticTexts[@"session.results"].label containsString:@"對照做法 8 題"]);
}
- (void)testStrokeCrossesBoxAfterOutsideStartAndAdvancesOnlyOncePerBox {
    self.app.launchArguments = [self.app.launchArguments arrayByAddingObjectsFromArray:@[@"-CalcuLaterScenario", @"writing-four-operations"]];
    [self openDrill];
    NSString *initial = self.app.staticTexts[@"writing.guide.prompt"].label;
    XCTAssertTrue([initial containsString:@"運算符號"]);
    XCUIElement *viewport = self.app.scrollViews[@"writing.paper.viewport"];
    NSString *outsideValue = self.app.staticTexts[@"writing.guide.prompt"].value;
    [[viewport coordinateWithNormalizedOffset:CGVectorMake(0.08, 0.92)] tap];
    [self waitForGuideAdvanceFromValue:outsideValue expected:NO];
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, initial);
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 1 筆");
    CGRect original = self.app.otherElements[@"writing.guide.target"].frame;
    CGPoint startPoint = CGPointMake(CGRectGetMinX(original) - 8, CGRectGetMidY(original));
    CGPoint endPoint = CGPointMake(CGRectGetMaxX(original) + 8, CGRectGetMidY(original));
    XCTAssertTrue(CGRectContainsPoint(viewport.frame, startPoint));
    XCTAssertTrue(CGRectContainsPoint(viewport.frame, endPoint));
    XCTAssertFalse(CGRectContainsPoint(original, startPoint));
    XCTAssertFalse(CGRectContainsPoint(original, endPoint));
    XCUICoordinate *origin = [self.app coordinateWithNormalizedOffset:CGVectorMake(0, 0)];
    XCUICoordinate *start = [origin coordinateWithOffset:CGVectorMake(startPoint.x, startPoint.y)];
    XCUICoordinate *end = [origin coordinateWithOffset:CGVectorMake(endPoint.x, endPoint.y)];
    NSString *value = self.app.staticTexts[@"writing.guide.prompt"].value;
    [start pressForDuration:0.05 thenDragToCoordinate:end];
    [self waitForGuideAdvanceFromValue:value expected:YES];
    XCTAssertTrue([self.app.staticTexts[@"writing.guide.prompt"].label containsString:@"個位"]);
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 2 筆");
    NSString *units = self.app.staticTexts[@"writing.guide.prompt"].label;
    XCUICoordinate *oldBox = [[self.app coordinateWithNormalizedOffset:CGVectorMake(0, 0)]
        coordinateWithOffset:CGVectorMake(CGRectGetMidX(original), CGRectGetMidY(original))];
    [oldBox tap]; [oldBox tap];
    [self waitForGuideAdvanceFromValue:self.app.staticTexts[@"writing.guide.prompt"].value expected:NO];
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, units);
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 4 筆");
    [self touchCurrentGuideTarget];
    NSString *carry = self.app.staticTexts[@"writing.guide.prompt"].label;
    XCTAssertTrue([carry containsString:@"進位記號"]);
    XCTAssertTrue([carry containsString:@"十位"]);
    [self capture:@"automatic-delayed-carry"];
    [self touchCurrentGuideTarget];
    XCTAssertNotEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, carry);
    XCTAssertFalse(self.app.buttons[@"session.next"].exists);
    XCTAssertTrue(self.app.buttons[@"writing.compare"].hittable);
}
- (void)testDelayedGuideAdvanceCompletesWithoutRevealingTheAnswer {
    self.app.launchArguments = [self.app.launchArguments arrayByAddingObjectsFromArray:@[@"-CalcuLaterScenario", @"writing-four-operations"]];
    [self openDrill];
    [self chooseGuideSetting:@"檢查"];
    NSUInteger marks = 0;
    while (self.app.otherElements[@"writing.guide.target"].exists) {
        XCTAssertLessThan(marks++, 30u);
        [self touchCurrentGuideTarget];
    }
    XCTAssertGreaterThan(marks, 3u);
    XCTAssertTrue([self.app.staticTexts[@"writing.guide.prompt"].label containsString:@"引導完成"]);
    XCTAssertTrue([self.app.staticTexts[@"practice.problem"].label containsString:@"?"]);
    XCTAssertFalse(self.app.buttons[@"session.next"].exists);
    [self.app.buttons[@"writing.undo"] tap];
    XCTAssertFalse(self.app.otherElements[@"writing.guide.target"].exists);
    [self.app.buttons[@"writing.guide.previous"] tap];
    XCTAssertTrue(self.app.otherElements[@"writing.guide.target"].exists);
    NSString *reopened = self.app.staticTexts[@"writing.guide.prompt"].label;
    [self touchCurrentGuideTarget];
    XCTAssertTrue(self.app.otherElements[@"writing.guide.target"].exists);
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, reopened);
    [self.app.buttons[@"writing.guide.next"] tap];
    XCTAssertFalse(self.app.otherElements[@"writing.guide.target"].exists);
    [self.app.buttons[@"writing.compare"] tap];
    XCTAssertTrue([self.app.staticTexts[@"practice.problem"].label containsString:@"432"]);
}
- (void)testGuideChoicesPersistAndKeepInkWhenCurrentCategoryIsDisabled {
    self.app.launchArguments = [self.app.launchArguments arrayByAddingObjectsFromArray:@[@"-CalcuLaterScenario", @"writing-four-operations"]];
    [self openDrill];
    [self drawOnCanvas];
    for (NSUInteger step = 0; step < 10 && ![self.app.staticTexts[@"writing.guide.prompt"].label containsString:@"把進位記號"]; step++) {
        [self.app.buttons[@"writing.guide.next"] tap];
    }
    XCTAssertTrue([self.app.staticTexts[@"writing.guide.prompt"].label containsString:@"把進位記號"]);
    [self.app.buttons[@"writing.guide.toggle"] tap];
    [self capture:@"guide-quick-options-menu"];
    [self tapMenuItem:@"進位記號"];
    [[self.app coordinateWithNormalizedOffset:CGVectorMake(0.995, 0.18)] tap];
    NSString *remaining = self.app.staticTexts[@"writing.guide.prompt"].label;
    XCTAssertFalse([remaining containsString:@"把進位記號"]);
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 1 筆");
    [self capture:@"guide-fading-carry-disabled"];
    [self chooseGuideSetting:@"全部關閉"];
    XCTAssertFalse(self.app.staticTexts[@"writing.guide.prompt"].exists);
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 1 筆");
    [self chooseGuideSetting:@"計算步驟"];
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, remaining);
    [self.app terminate];
    NSMutableArray<NSString *> *arguments = [self.app.launchArguments mutableCopy];
    NSUInteger index = [arguments indexOfObject:@"-handwritingGuideOptions"];
    [arguments removeObjectsInRange:NSMakeRange(index, 2)];
    self.app.launchArguments = arguments;
    [self openDrill];
    XCTAssertTrue([self.app.staticTexts[@"writing.guide.prompt"].label containsString:@"個位"]);
    [self capture:@"guide-fading-relaunch"];
    [self chooseGuideSetting:@"全部開啟"];
}
- (void)testLongDivisionWorkingRowsRemainReachable {
    self.app.launchArguments = [self.app.launchArguments arrayByAddingObjectsFromArray:@[@"-CalcuLaterScenario", @"writing-four-operations"]];
    [self openDrill];
    for (NSUInteger question = 0; question < 5; question++) {
        [self.app.buttons[@"writing.compare"] tap];
        [self.app.buttons[@"session.next"] tap];
    }
    for (NSUInteger question = 5; question < 8; question++) {
        BOOL capturedProduct = NO;
        NSUInteger steps = 0;
        while (YES) {
            NSString *prompt = self.app.staticTexts[@"writing.guide.prompt"].label;
            if (!capturedProduct && [prompt containsString:@"乘得的數"]) {
                capturedProduct = YES;
                [self capture:[NSString stringWithFormat:@"long-division-%lu-product", (unsigned long)question]];
            }
            XCTAssertTrue(self.app.buttons[@"writing.compare"].hittable);
            if (!self.app.buttons[@"writing.guide.next"].enabled) break;
            XCTAssertLessThan(steps++, 100u);
            [self.app.buttons[@"writing.guide.next"] tap];
        }
        XCTAssertTrue(capturedProduct);
        XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"空白");
        [self capture:[NSString stringWithFormat:@"long-division-%lu-review", (unsigned long)question]];
        [self.app.buttons[@"writing.compare"] tap];
        [self.app.buttons[@"session.next"] tap];
    }
    XCTAssertTrue([self.app.scrollViews[@"session.summary"] waitForExistenceWithTimeout:5]);
}
- (void)testLongWritingPaperIgnoresPinchAndKeepsSingleFingerDrawing {
    [self openStory:@"writing-relations"];
    [self addPaper:@"除法" first:@"99999" second:@"1"];
    [self chooseGuideSetting:@"全部關閉"];
    XCUIElement *canvas = self.app.otherElements[@"scratchpad.canvas"];
    XCUIElement *viewport = self.app.scrollViews[@"writing.paper.viewport"];
    CGRect original = canvas.frame;
    XCTAssertGreaterThan(original.size.height, viewport.frame.size.height);
    for (NSNumber *scale in @[@0.75, @1.25]) {
        [viewport pinchWithScale:scale.doubleValue velocity:scale.doubleValue < 1 ? -1 : 1];
        XCTAssertTrue(CGRectEqualToRect(canvas.frame, original));
    }
    NSString *ink = canvas.value;
    [self drawOnCanvas];
    XCTAssertNotEqualObjects(canvas.value, ink);
    XCTAssertTrue(CGRectEqualToRect(canvas.frame, original));
    [self.app.buttons[@"writing.undo"] tap];
    XCTAssertEqualObjects(canvas.value, ink);
    [self chooseGuideSetting:@"全部開啟"];
    CGFloat offset = CGRectGetMinY(viewport.frame) - CGRectGetMinY(canvas.frame);
    for (NSUInteger step = 0; step < 30 && CGRectGetMinY(viewport.frame) - CGRectGetMinY(canvas.frame) <= offset + 1; step++) {
        [self.app.buttons[@"writing.guide.next"] tap];
    }
    XCTAssertGreaterThan(CGRectGetMinY(viewport.frame) - CGRectGetMinY(canvas.frame), offset + 1);
    CGRect visible = CGRectIntersection(self.app.otherElements[@"writing.guide.target"].frame, viewport.frame);
    XCTAssertFalse(CGRectIsNull(visible));
    XCTAssertGreaterThan(visible.size.height, 0);
    [self capture:@"long-paper-fixed-gestures-and-guide-reveal"];
}
- (void)testStoryCalculationPapersKeepIndependentInkStepsAndUndo {
    [self openStory:@"writing-relations"];
    [self drawOnCanvas];
    [self.app.buttons[@"writing.guide.next"] tap];
    NSString *storyPrompt = self.app.staticTexts[@"writing.guide.prompt"].label;
    [self addPaper:@"乘法" first:@"34" second:@"12"];
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"空白");
    XCTAssertFalse(self.app.staticTexts[@"story.equation"].exists);
    [self.app.buttons[@"writing.guide.next"] tap];
    [self.app.buttons[@"writing.guide.next"] tap];
    [self drawOnCanvas];
    NSString *multiplicationPrompt = self.app.staticTexts[@"writing.guide.prompt"].label;
    [self addPaper:@"除法" first:@"1005" second:@"5"];
    for (NSUInteger step = 0; step < 10; step++) [self.app.buttons[@"writing.guide.next"] tap];
    [self drawOnCanvas];
    NSString *divisionPrompt = self.app.staticTexts[@"writing.guide.prompt"].label;
    CGRect divisionFrame = self.app.otherElements[@"scratchpad.canvas"].frame;
    [self capture:@"story-division-calculation-paper"];
    [self.app.buttons[@"writing.paper"] tap];
    [self tapMenuItem:@"乘法紙 1：34 × 12"];
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 1 筆");
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, multiplicationPrompt);
    [self.app.buttons[@"writing.paper"] tap];
    [self tapMenuItem:@"題目草稿"];
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 1 筆");
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, storyPrompt);
    [self.app.buttons[@"writing.paper"] tap];
    [self tapMenuItem:@"除法紙 2：1005 ÷ 5"];
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 1 筆");
    XCTAssertEqualObjects(self.app.staticTexts[@"writing.guide.prompt"].label, divisionPrompt);
    XCTAssertEqualWithAccuracy(self.app.otherElements[@"scratchpad.canvas"].frame.origin.y, divisionFrame.origin.y, 1);
    [self.app.buttons[@"writing.clear"] tap];
    [self.app.buttons[@"writing.undo"] tap];
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"已畫 1 筆");
    [self capture:@"story-calculation-paper-restored"];
    [self.app.buttons[@"writing.compare"] tap];
    XCTAssertTrue([self.app.staticTexts[@"story.equation"].label containsString:@"42"]);
    [self.app.buttons[@"session.next"] tap];
    XCTAssertEqualObjects(self.app.otherElements[@"scratchpad.canvas"].value, @"空白");
    [self.app.buttons[@"writing.paper"] tap];
    XCUIElement *oldPaper = [[self.app descendantsMatchingType:XCUIElementTypeAny]
        matchingPredicate:[NSPredicate predicateWithFormat:@"label == %@", @"除法紙 2：1005 ÷ 5"]].firstMatch;
    XCTAssertFalse(oldPaper.exists);
    [[self.app coordinateWithNormalizedOffset:CGVectorMake(0.995, 0.18)] tap];
}
- (void)testPracticeLengthCanSwitchBetweenTenAndUnlimited {
    self.app.launchArguments = @[@"-AppleLanguages", @"(zh-Hant)", @"-AppleLocale", @"zh_TW",
        @"-answerMode", @"0", @"-soundEffectsEnabled", @"NO", @"-unlimitedPractice", @"YES"];
    [self.app launch];
    for (NSNumber *selection in @[@1, @0]) {
        NSUInteger choice = selection.unsignedIntegerValue;
        XCTAssertTrue([self.app.buttons[@"home.settings"] waitForExistenceWithTimeout:10]);
        [self.app.buttons[@"home.settings"] tap];
        XCUIElement *option = self.app.cells[[NSString stringWithFormat:@"settings.practiceLength.%lu", (unsigned long)choice]];
        for (NSUInteger scroll = 0; scroll < 8 && !option.hittable; scroll++) [self.app.tables[@"settings.list"] swipeUp];
        XCTAssertTrue(option.hittable);
        [option tap];
        XCTAssertEqualObjects(option.value, @"目前使用");
        [self.app.buttons[@"settings.done"] tap];
        [self.app.buttons[@"home.practice"] tap];
        NSString *progress = self.app.staticTexts[@"session.progress"].label;
        XCTAssertTrue([progress containsString:choice == 1 ? @"共 10 題" : @"∞"]);
        XCTAssertTrue(self.app.buttons[@"answer.0"].hittable);
        [self capture:choice == 1 ? @"practice-finite-ten" : @"practice-mcq-unlimited"];
        [self.app.buttons[@"practice.close"] tap];
    }
}
@end
