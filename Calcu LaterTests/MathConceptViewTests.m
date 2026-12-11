#import <XCTest/XCTest.h>
#import <UIKit/UIKit.h>
#import "ExplanationViewController.h"
#import "MathConceptView.h"
#import "WordProblem.h"

@interface MathConceptView (MathConceptInspection)
- (NSUInteger)markCount;
- (CGRect)markRectAtIndex:(NSUInteger)index;
- (NSInteger)dotRoleAtIndex:(NSInteger)index;
@end

@interface MathConceptViewTests : XCTestCase
@end

@implementation MathConceptViewTests

- (MathConceptView *)viewWithWidth:(CGFloat)width {
    return [[MathConceptView alloc] initWithFrame:CGRectMake(0, 0, width, 340)];
}

- (void)layoutConcept:(MathConceptView *)view {
    [view setNeedsLayout];
    [view layoutIfNeeded];
}

- (void)assertMarksInsideDiagram:(MathConceptView *)view {
    CGRect frame = [[view valueForKey:@"diagramFrame"] CGRectValue];
    XCTAssertTrue(CGRectContainsRect(view.bounds, frame));
    CGRect tolerantBounds = CGRectInset((CGRect){CGPointZero, frame.size}, -0.5, -0.5);
    for (NSUInteger index = 0; index < view.markCount; index++) {
        CGRect rect = [view markRectAtIndex:index];
        XCTAssertTrue(CGRectContainsRect(tolerantBounds, rect));
        XCTAssertGreaterThan(rect.size.width, 0);
        XCTAssertGreaterThan(rect.size.height, 0);
    }
}

- (void)testExactDivisionNumberCardsHaveNoLeftovers {
    MathConceptView *view = [self viewWithWidth:300];
    XCTAssertTrue([view configureWithNumber1:156 number2:3 operator:@"/" answer:52 remainder:0]);
    [self layoutConcept:view];
    XCTAssertEqual(view.markCount, 0u);
    XCTAssertEqualObjects([view valueForKey:@"cardValues"], (@[@"3", @"52", @"0"]));
    XCTAssertTrue([view.accessibilityLabel containsString:@"剛好分完"]);
}

- (void)testLargeMultiplicationUsesCorrectPlaceValueNotThousandsOfDots {
    MathConceptView *view = [self viewWithWidth:300];
    XCTAssertTrue([view configureWithNumber1:125 number2:4 operator:@"×" answer:500 remainder:0]);
    [self layoutConcept:view];
    XCTAssertEqual(view.markCount, 0u);
    NSArray *lines = [view valueForKey:@"placeValueLines"];
    XCTAssertEqualObjects(lines, (@[@"100 × 4 = 400", @"20 × 4 = 80", @"5 × 4 = 20"]));
    XCTAssertTrue([view.accessibilityLabel containsString:@"400 + 80 + 20 = 500"]);
}

- (void)testLargeDivisionUsesBoundedLabeledNumbers {
    MathConceptView *view = [self viewWithWidth:300];
    XCTAssertTrue([view configureWithNumber1:10001 number2:3 operator:@"÷" answer:3333 remainder:2]);
    [self layoutConcept:view];
    XCTAssertEqual(view.markCount, 0u);
    XCTAssertEqualObjects([view valueForKey:@"cardTitles"], (@[@"每組", @"完整組", @"剩下"]));
    XCTAssertEqualObjects([view valueForKey:@"cardValues"], (@[@"3", @"3333", @"2"]));
    XCTAssertTrue([view.accessibilityLabel containsString:@"10001 = 3 × 3333 + 2"]);
}

- (void)testSmallAdditionAndSubtractionKeepExactObjectCounts {
    for (NSNumber *width in @[@300, @340, @720]) {
        MathConceptView *view = [self viewWithWidth:width.doubleValue];
        XCTAssertTrue([view configureWithNumber1:8 number2:5 operator:@"+" answer:13 remainder:0]);
        [self layoutConcept:view];
        XCTAssertEqual(view.markCount, 13u);
        [self assertMarksInsideDiagram:view];
        XCTAssertTrue([view configureWithNumber1:12 number2:5 operator:@"−" answer:7 remainder:0]);
        [self layoutConcept:view];
        XCTAssertEqual(view.markCount, 12u);
        [self assertMarksInsideDiagram:view];
        NSUInteger crossed = 0;
        for (NSUInteger index = 0; index < view.markCount; index++) crossed += [view dotRoleAtIndex:index] == 2;
        XCTAssertEqual(crossed, 5u);
        XCTAssertFalse([view configureWithNumber1:20 number2:1 operator:@"+" answer:21 remainder:0]);
        XCTAssertFalse([view configureWithNumber1:21 number2:1 operator:@"−" answer:20 remainder:0]);
    }
}

- (void)testFractionsHaveEqualAreasAndExactSelectedCount {
    for (NSNumber *width in @[@300, @720]) {
        for (NSInteger denominator = 2; denominator <= 12; denominator++) {
            MathConceptView *view = [self viewWithWidth:width.doubleValue];
            XCTAssertTrue([view configureWithNumerator:denominator - 1 denominator:denominator]);
            [self layoutConcept:view];
            XCTAssertEqual(view.markCount, denominator);
            XCTAssertEqual([[view valueForKey:@"numerator"] integerValue], denominator - 1);
            CGRect first = [view markRectAtIndex:0];
            CGFloat lastEdge = first.origin.x;
            for (NSUInteger index = 0; index < view.markCount; index++) {
                CGRect segment = [view markRectAtIndex:index];
                XCTAssertEqualWithAccuracy(segment.size.width, first.size.width, 0.01);
                XCTAssertEqualWithAccuracy(segment.size.height, first.size.height, 0.01);
                XCTAssertEqualWithAccuracy(segment.origin.x, lastEdge, 0.01);
                lastEdge = CGRectGetMaxX(segment);
            }
            [self assertMarksInsideDiagram:view];
        }
    }
}

- (void)testFractionIdentificationUsesIntegerParametersIncludingOneThird {
    MathConceptView *view = [self viewWithWidth:300];
    XCTAssertTrue([view configureWithNumerator:1 denominator:3]);
    XCTAssertEqualObjects([[view valueForKey:@"equationLabel"] text], @"1/3");
    XCTAssertTrue([view.accessibilityLabel containsString:@"3 分之 1"]);
    XCTAssertTrue([view configureWithNumerator:0 denominator:3]);
    XCTAssertTrue([view configureWithNumerator:3 denominator:3]);
    XCTAssertFalse([view configureWithNumerator:1 denominator:1000]);
    [self layoutConcept:view];
    XCTAssertEqual(view.markCount, 0u);
    XCTAssertEqualObjects([[view valueForKey:@"equationLabel"] text], @"");
}

- (void)testInvalidInputClearsPreviousDiagramAndDoesNotInventAnEquation {
    MathConceptView *view = [self viewWithWidth:300];
    XCTAssertTrue([view configureWithNumerator:1 denominator:3]);
    XCTAssertFalse([view configureWithNumber1:23 number2:4 operator:@"÷" answer:5 remainder:2]);
    [self layoutConcept:view];
    XCTAssertEqual(view.markCount, 0u);
    XCTAssertEqualObjects([[view valueForKey:@"equationLabel"] text], @"");
    XCTAssertFalse([view configureWithNumber1:5 number2:0 operator:@"÷" answer:0 remainder:0]);
    XCTAssertFalse([view configureWithNumber1:NSIntegerMax number2:2 operator:@"×" answer:0 remainder:0]);
    XCTAssertFalse([view configureWithNumber1:-1 number2:2 operator:@"×" answer:0 remainder:0]);
    XCTAssertFalse([view configureWithNumber1:2 number2:2 operator:@"?" answer:4 remainder:0]);
    XCTAssertFalse([view configureWithNumerator:1 denominator:0]);
    XCTAssertFalse([view configureWithNumerator:4 denominator:3]);
    XCTAssertFalse([view configureWithNumerator:-1 denominator:3]);
}

- (void)testDiagramIsOneMeaningfulAccessibilityElementNotDecorativeDots {
    MathConceptView *view = [self viewWithWidth:300];
    XCTAssertTrue([view configureWithNumber1:8 number2:5 operator:@"+" answer:13 remainder:0]);
    UIStackView *sheet = [[UIStackView alloc] initWithArrangedSubviews:@[view]];
    XCTAssertEqual(view.superview, sheet);
    XCTAssertTrue(view.isAccessibilityElement);
    XCTAssertGreaterThan(view.accessibilityLabel.length, 10u);
    [self layoutConcept:view];
    for (UIView *child in view.subviews) XCTAssertFalse(child.isAccessibilityElement);
}

- (void)testValidHugeInputsFitWithoutNegativeDiagramOrLabelFrames {
    MathConceptView *view = [self viewWithWidth:300];
    NSArray<NSArray<NSNumber *> *> *examples = @[
        @[@(NSIntegerMax), @1, @(NSIntegerMax), @0],
        @[@(NSIntegerMax), @(NSIntegerMax / 2), @2, @1],
    ];
    for (NSArray<NSNumber *> *values in examples) {
        XCTAssertTrue([view configureWithNumber1:values[0].integerValue number2:values[1].integerValue
                                       operator:@"÷" answer:values[2].integerValue remainder:values[3].integerValue]);
        CGSize fitted = [view sizeThatFits:CGSizeMake(300, CGFLOAT_MAX)];
        XCTAssertGreaterThanOrEqual(fitted.height, 340);
        view.frame = CGRectMake(0, 0, fitted.width, fitted.height);
        [self layoutConcept:view];
        CGRect diagramFrame = [[view valueForKey:@"diagramFrame"] CGRectValue];
        XCTAssertGreaterThanOrEqual(diagramFrame.size.height, 176);
        XCTAssertTrue(CGRectContainsRect(view.bounds, diagramFrame));
        for (UIView *child in view.subviews) XCTAssertTrue(CGRectContainsRect(view.bounds, child.frame));
        XCTAssertEqual(view.markCount, 0u);
        XCTAssertEqual([[view valueForKey:@"cardValues"] count], 3u);
    }
}

- (void)testFittingGrowsForLargeTextWithoutShrinkingCountableDots {
    MathConceptView *view = [self viewWithWidth:300];
    XCTAssertTrue([view configureWithNumber1:10 number2:10 operator:@"+" answer:20 remainder:0]);
    for (NSString *key in @[@"headlineLabel", @"equationLabel", @"explanationLabel"]) {
        UILabel *label = [view valueForKey:key];
        label.font = [label.font fontWithSize:label.font.pointSize * 2];
    }
    CGSize fitted = [view sizeThatFits:CGSizeMake(300, CGFLOAT_MAX)];
    XCTAssertGreaterThan(fitted.height, 340);
    view.frame = CGRectMake(0, 0, fitted.width, fitted.height);
    [self layoutConcept:view];
    XCTAssertEqual(view.markCount, 20u);
    for (NSUInteger index = 0; index < view.markCount; index++) XCTAssertGreaterThanOrEqual([view markRectAtIndex:index].size.width, 12);
}

- (void)testExplanationSizesTheFractionDiagramAtMaximumTextAcrossWidths {
    WordProblem *fraction = [[WordProblem alloc] initWithStory:@"把紙平均分成四份，塗滿其中三份。"
        templateID:@"diagram.fraction" grade:3 number1:3 number2:4 operator:@"+" answer:0 unit:@""
        details:(WordProblemDetails){.isFractionAnswer = YES, .answerNumerator = 3, .answerDenominator = 4}];
    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 760, 800)];
    UIViewController *host = [[UIViewController alloc] init];
    host.traitOverrides.preferredContentSizeCategory = UIContentSizeCategoryAccessibilityExtraExtraExtraLarge;
    window.rootViewController = host;
    window.hidden = NO;
    ExplanationViewController *controller = [[ExplanationViewController alloc] initWithArithmeticProblem:fraction.toArithmeticProblem
        wordProblem:fraction lesson:nil];
    [host addChildViewController:controller];
    [host.traitCollection performAsCurrentTraitCollection:^{ [host.view addSubview:controller.view]; }];
    [controller didMoveToParentViewController:host];
    for (NSNumber *width in @[@304, @620]) {
        controller.view.frame = CGRectMake(0, 0, width.doubleValue, 800);
        for (NSUInteger pass = 0; pass < 3; pass++) {
            [controller.view setNeedsLayout];
            [controller.view layoutIfNeeded];
        }
        MathConceptView *diagram = [controller valueForKey:@"concept"];
        UILabel *headline = [diagram valueForKey:@"headlineLabel"];
        XCTAssertGreaterThan(headline.font.pointSize, 21);
        XCTAssertGreaterThan(diagram.bounds.size.width, 0);
        CGFloat measured = [diagram sizeThatFits:CGSizeMake(diagram.bounds.size.width, CGFLOAT_MAX)].height;
        XCTAssertEqualWithAccuracy(diagram.bounds.size.height, measured, 1);
        XCTAssertEqual(diagram.markCount, 4u);
        [self assertMarksInsideDiagram:diagram];
    }
    window.hidden = YES;
}

- (void)testOverconstrainedEmbeddingUsesAnHonestTextFallbackInsteadOfTinyDots {
    MathConceptView *view = [self viewWithWidth:300];
    XCTAssertTrue([view configureWithNumber1:10 number2:10 operator:@"+" answer:20 remainder:0]);
    [self layoutConcept:view];
    XCTAssertEqual(view.markCount, 20u);
    view.frame = CGRectMake(0, 0, 210, 340);
    [self layoutConcept:view];
    XCTAssertEqual(view.markCount, 0u);
    XCTAssertTrue([[view valueForKey:@"compactSummary"] containsString:@"10 + 10"]);
}

@end
