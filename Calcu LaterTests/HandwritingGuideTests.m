#import <XCTest/XCTest.h>
#import <UIKit/UIKit.h>
#import "HandwritingGuide.h"
#import "WordProblem.h"

@interface HandwritingGuideTests : XCTestCase
@end

@implementation HandwritingGuideTests
- (HandwritingGuide *)guide:(NSInteger)first operation:(NSString *)operation second:(NSInteger)second {
    return [HandwritingGuide guideWithNumber1:first number2:second operator:operation minimumSize:CGSizeMake(378, 420)];
}
- (HandwritingGuideStep *)step:(NSString *)identifier in:(HandwritingGuide *)guide {
    NSUInteger index = [guide.steps indexOfObjectPassingTest:^BOOL(HandwritingGuideStep *step, NSUInteger idx, BOOL *stop) {
        return [step.identifier isEqualToString:identifier];
    }];
    XCTAssertNotEqual(index, NSNotFound);
    return index == NSNotFound ? nil : guide.steps[index];
}
- (NSArray<HandwritingGuideStep *> *)stepsEnding:(NSString *)suffix in:(HandwritingGuide *)guide {
    return [guide.steps filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(HandwritingGuideStep *step, NSDictionary *bindings) {
        return [step.identifier hasSuffix:suffix];
    }]];
}
- (void)testAdditionPlacesCarryBetweenTheResultAndTheNextColumn {
    HandwritingGuide *guide = [self guide:345 operation:@"+" second:87];
    NSArray *identifiers = [guide.steps valueForKey:@"identifier"];
    NSArray *expected = @[@"operator", @"addition.column.0.result", @"addition.column.0.carry",
        @"addition.column.1.result", @"addition.column.1.carry", @"addition.column.2.result", @"review"];
    XCTAssertEqualObjects(identifiers, expected);
    HandwritingGuideStep *units = [self step:@"addition.column.0.result" in:guide];
    HandwritingGuideStep *tensMark = [self step:@"addition.column.0.carry" in:guide];
    HandwritingGuideStep *tens = [self step:@"addition.column.1.result" in:guide];
    XCTAssertLessThan(CGRectGetMidY(tensMark.targetRect), CGRectGetMinY(units.targetRect));
    XCTAssertEqual(CGRectGetMidX(tensMark.targetRect), CGRectGetMidX(tens.targetRect));
    XCTAssertEqual(tensMark.option, HandwritingGuideOptionCarry);
    XCTAssertEqualObjects([guide.labels valueForKey:@"text"], (@[@"5", @"4", @"3", @"7", @"8"]));
    HandwritingGuide *highest = [self guide:99 operation:@"+" second:1];
    XCTAssertNotNil([self step:@"addition.column.2.result" in:highest]);
    XCTAssertNotNil([self step:@"addition.column.1.carry" in:highest]);
}
- (void)testBorrowAcrossZerosHasSeparateReceivingAndAmendingSpaces {
    HandwritingGuide *guide = [self guide:500 operation:@"-" second:128];
    NSArray<HandwritingGuideStep *> *borrow = [guide.steps filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(HandwritingGuideStep *step, NSDictionary *bindings) {
        return step.option == HandwritingGuideOptionBorrow;
    }]];
    XCTAssertEqual(borrow.count, 4u);
    XCTAssertTrue([borrow[0].identifier hasSuffix:@"2.lend"]);
    XCTAssertTrue([borrow[1].identifier hasSuffix:@"1.receive"]);
    XCTAssertTrue([borrow[2].identifier hasSuffix:@"1.lend"]);
    XCTAssertTrue([borrow[3].identifier hasSuffix:@"0.receive"]);
    XCTAssertEqual(borrow[1].targetRect.origin.x, borrow[2].targetRect.origin.x);
    XCTAssertGreaterThan(borrow[2].targetRect.origin.y, borrow[1].targetRect.origin.y);
    XCTAssertGreaterThanOrEqual(borrow[1].targetRect.size.height, 40);
    XCTAssertEqualObjects([guide.labels valueForKey:@"text"], (@[@"0", @"0", @"5", @"8", @"2", @"1"]));
    XCTAssertFalse([[guide.labels valueForKey:@"text"] containsObject:@"9"]);
    XCTAssertFalse([[guide.labels valueForKey:@"text"] containsObject:@"10"]);
    HandwritingGuide *lendThenReceive = [self guide:123 operation:@"-" second:58];
    HandwritingGuideStep *lent = [self step:@"subtraction.borrow.0.1.lend" in:lendThenReceive];
    HandwritingGuideStep *received = [self step:@"subtraction.borrow.1.1.receive" in:lendThenReceive];
    XCTAssertEqual(lent.targetRect.origin.x, received.targetRect.origin.x);
    XCTAssertEqual(received.targetRect.origin.y - lent.targetRect.origin.y, 48);
}
- (void)testMultiplicationKeepsShiftedRowsAndTheirCarryBandsSeparate {
    HandwritingGuide *guide = [self guide:34 operation:@"×" second:12];
    HandwritingGuideStep *first = [self step:@"multiplication.row.0.column.0.result" in:guide];
    HandwritingGuideStep *second = [self step:@"multiplication.row.1.column.0.result" in:guide];
    XCTAssertEqual(first.targetRect.origin.x - second.targetRect.origin.x, 56);
    XCTAssertGreaterThan(second.targetRect.origin.y, CGRectGetMaxY(first.targetRect));
    HandwritingGuideStep *sumCarry = [self step:@"multiplication.sum.column.1.carry" in:guide];
    XCTAssertGreaterThan(sumCarry.targetRect.origin.y, CGRectGetMaxY(second.targetRect));
    XCTAssertEqualObjects([guide.labels valueForKey:@"text"], (@[@"4", @"3", @"2", @"1"]));
    HandwritingGuide *largeCarry = [self guide:98 operation:@"×" second:7];
    XCTAssertNotNil([self step:@"multiplication.row.0.column.0.carry" in:largeCarry]);
    XCTAssertNotNil([self step:@"multiplication.row.0.column.1.carry" in:largeCarry]);
    XCTAssertFalse([[largeCarry.labels valueForKey:@"text"] containsObject:@"5"]);
    XCTAssertFalse([[largeCarry.labels valueForKey:@"text"] containsObject:@"6"]);
    HandwritingGuide *zeroRows = [self guide:9 operation:@"×" second:1000];
    for (NSUInteger row = 0; row < 4; row++) {
        HandwritingGuideStep *step = [self step:[NSString stringWithFormat:@"multiplication.row.%lu.column.0.result", (unsigned long)row] in:zeroRows];
        XCTAssertEqual(step.targetRect.origin.x, [self step:@"multiplication.row.0.column.0.result" in:zeroRows].targetRect.origin.x - row * 56);
    }
}
- (void)testShiftedProductCarriesFollowTheSelectedReferenceRow {
    for (MultiplicationStyle style = MultiplicationStyleSol; style <= MultiplicationStyleMental; style++) {
        HandwritingGuide *guide = [HandwritingGuide guideWithNumber1:107 number2:99 operator:@"×"
            minimumSize:CGSizeZero style:style padZeros:YES];
        CGRect units = [self step:@"multiplication.row.0.column.0.result" in:guide].targetRect;
        CGRect shifted = [self step:@"multiplication.row.1.column.0.result" in:guide].targetRect;
        CGRect zero = [self step:@"multiplication.row.1.zero.0" in:guide].targetRect;
        XCTAssertEqual(zero.origin.x, units.origin.x);
        XCTAssertEqual(zero.origin.y, shifted.origin.y);
        XCTAssertEqual(CGRectGetMaxX(shifted), zero.origin.x);
        if (style == MultiplicationStyleMental) {
            XCTAssertEqual([self stepsEnding:@".carry" in:guide].count, 0u);
            continue;
        }
        CGRect mark = [self step:@"multiplication.row.1.column.0.carry" in:guide].targetRect;
        if (style == MultiplicationStyleAbove) {
            XCTAssertEqual(CGRectGetMaxX(mark), units.origin.x);
            XCTAssertLessThan(CGRectGetMaxY(mark), guide.steps.firstObject.targetRect.origin.y);
        } else {
            XCTAssertEqual(CGRectGetMaxX(mark), shifted.origin.x);
            if (style == MultiplicationStyleBelow) XCTAssertGreaterThan(mark.origin.y, CGRectGetMaxY(shifted));
            else XCTAssertLessThan(CGRectGetMaxY(mark), shifted.origin.y);
        }
    }
}
- (void)testExpandedMultiplicationKeepsZeroTermsAndSumsAllPlaceProducts {
    HandwritingGuide *guide = [HandwritingGuide guideWithNumber1:107 number2:29 operator:@"×"
        minimumSize:CGSizeZero style:MultiplicationStyleExpanded padZeros:NO];
    NSArray<HandwritingGuideStep *> *products = [self stepsEnding:@".product" in:guide];
    XCTAssertEqual(products.count, 6u);
    XCTAssertEqual(products[1].targetRect.origin.x, products[3].targetRect.origin.x);
    XCTAssertEqual(products[5].targetRect.origin.x, products[0].targetRect.origin.x - 3 * 56);
    XCTAssertNotNil([self step:@"multiplication.row.0.leading" in:guide]);
    XCTAssertNotNil([self step:@"multiplication.sum.column.1.carry" in:guide]);
    XCTAssertNotNil([self step:@"multiplication.sum.column.2.carry" in:guide]);
    XCTAssertNotNil([self step:@"multiplication.sum.column.3.result" in:guide]);
    XCTAssertEqualObjects([guide.labels valueForKey:@"text"], (@[@"7", @"0", @"1", @"9", @"2"]));
}
- (void)testLongDivisionKeepsZeroPlacesAndCompactWorkingStages {
    HandwritingGuide *ordinary = [self guide:156 operation:@"÷" second:3];
    XCTAssertEqual([self stepsEnding:@".quotient" in:ordinary].count, 2u);
    HandwritingGuide *zero = [self guide:1005 operation:@"÷" second:5];
    NSArray<HandwritingGuideStep *> *quotients = [self stepsEnding:@".quotient" in:zero];
    XCTAssertEqual(quotients.count, 3u);
    XCTAssertTrue([quotients[1].prompt containsString:@"佔位"]);
    XCTAssertEqual(quotients[1].targetRect.origin.x - quotients[0].targetRect.origin.x, 56);
    XCTAssertEqual(quotients[2].targetRect.origin.x - quotients[1].targetRect.origin.x, 56);
    NSArray *ids = [zero.steps valueForKey:@"identifier"];
    XCTAssertLessThan([ids indexOfObject:@"division.stage.0.quotient"], [ids indexOfObject:@"division.stage.0.product"]);
    XCTAssertLessThan([ids indexOfObject:@"division.stage.0.product"], [ids indexOfObject:@"division.stage.0.difference"]);
    XCTAssertLessThan([ids indexOfObject:@"division.stage.0.difference"], [ids indexOfObject:@"division.stage.0.bring-down"]);
    XCTAssertEqualObjects([zero.labels valueForKey:@"text"], (@[@"5", @"5", @"0", @"0", @"1"]));
    XCTAssertEqual([self stepsEnding:@".quotient" in:[self guide:23 operation:@"÷" second:4]].count, 1u);
    XCTAssertEqual([self stepsEnding:@".quotient" in:[self guide:540 operation:@"÷" second:60]].count, 1u);
    XCTAssertEqual([self stepsEnding:@".quotient" in:[self guide:0 operation:@"÷" second:3]].count, 1u);
    XCTAssertEqual([self stepsEnding:@".quotient" in:[self guide:2 operation:@"÷" second:3]].count, 1u);
    HandwritingGuide *borrow = [self guide:100 operation:@"÷" second:6];
    NSArray *borrowIDs = [borrow.steps valueForKey:@"identifier"];
    NSUInteger product = [borrowIDs indexOfObject:@"division.stage.0.product"];
    NSUInteger lend = [borrowIDs indexOfObject:@"division.stage.0.borrow.0.1.lend"];
    NSUInteger difference = [borrowIDs indexOfObject:@"division.stage.0.difference"];
    XCTAssertLessThan(product, lend);
    XCTAssertLessThan(lend, difference);
}
- (void)testStoryRootNeverSelectsItsHiddenCalculation {
    WordProblem *first = [[WordProblem alloc] initWithStory:@"題目中的數量由學習者自行列式。" templateID:@"guide.root"
        grade:3 number1:27 number2:15 operator:@"+" answer:42 unit:@"個"];
    WordProblem *other = [[WordProblem alloc] initWithStory:first.storyText templateID:first.templateID
        grade:3 number1:27 number2:15 operator:@"÷" answer:9999 unit:@"個"];
    HandwritingGuide *a = [HandwritingGuide guideForWordProblem:first minimumSize:CGSizeMake(378, 420)];
    HandwritingGuide *b = [HandwritingGuide guideForWordProblem:other minimumSize:CGSizeMake(378, 420)];
    XCTAssertEqualObjects(a.boxes, b.boxes);
    XCTAssertEqualObjects([a.labels valueForKey:@"text"], (@[@"="]));
    XCTAssertEqualObjects([a.labels valueForKey:@"text"], [b.labels valueForKey:@"text"]);
    XCTAssertEqualObjects([a.steps valueForKey:@"prompt"], [b.steps valueForKey:@"prompt"]);
    XCTAssertEqualObjects([a.steps valueForKey:@"targetRect"], [b.steps valueForKey:@"targetRect"]);
}
- (void)testLargeWorksheetsKeepWritableCellsAndAllTargetsInsideTheirPaper {
    NSArray<HandwritingGuide *> *guides = @[[self guide:99999 operation:@"+" second:99999],
        [self guide:10000 operation:@"-" second:9999], [self guide:99999 operation:@"×" second:9999],
        [self guide:99999 operation:@"÷" second:97]];
    for (HandwritingGuide *guide in guides) {
        CGRect paper = (CGRect){CGPointZero, guide.paperSize};
        NSMutableSet<NSValue *> *writingTargets = [NSMutableSet set];
        for (NSValue *value in guide.boxes) {
            CGRect box = value.CGRectValue;
            XCTAssertTrue(CGRectContainsRect(paper, box));
            XCTAssertGreaterThanOrEqual(box.size.width, 48);
            XCTAssertGreaterThanOrEqual(box.size.height, 40);
            for (NSValue *ruleValue in guide.rules) {
                CGRect rule = ruleValue.CGRectValue;
                CGRect ink = CGRectInset(rule, -0.5, -0.5);
                XCTAssertFalse(CGRectIntersectsRect(box, ink));
            }
        }
        for (HandwritingGuideStep *step in guide.steps) {
            XCTAssertTrue(isfinite(step.targetRect.origin.x) && isfinite(step.targetRect.origin.y));
            XCTAssertTrue(CGRectContainsRect(paper, step.targetRect));
            XCTAssertGreaterThan(step.targetRect.size.width, 0);
            XCTAssertGreaterThan(step.targetRect.size.height, 0);
            XCTAssertLessThanOrEqual(step.targetRect.size.height, 56);
            if (step.advancesOnTouch) {
                NSValue *target = [NSValue valueWithCGRect:step.targetRect];
                XCTAssertFalse([writingTargets containsObject:target]);
                [writingTargets addObject:target];
            }
        }
    }
}
- (void)testCanonicalStepsOnlyAdvanceForRealWritingActions {
    NSArray<HandwritingGuide *> *guides = @[[self guide:1 operation:@"+" second:1],
        [self guide:500 operation:@"-" second:128], [self guide:34 operation:@"×" second:12],
        [self guide:1005 operation:@"÷" second:5]];
    for (HandwritingGuide *guide in guides) {
        XCTAssertEqualObjects(guide.steps.firstObject.identifier, @"operator");
        for (HandwritingGuideStep *step in guide.steps) {
            XCTAssertEqual(step.advancesOnTouch, step.option != HandwritingGuideOptionReview);
            XCTAssertFalse([step.identifier hasSuffix:@".incoming"]);
            XCTAssertFalse([step.identifier hasSuffix:@".setup"]);
            XCTAssertNotEqualObjects(step.identifier, @"addition.leading");
            XCTAssertNotEqualObjects(step.identifier, @"division.remainder");
        }
    }
    HandwritingGuide *withoutCarry = [self guide:34 operation:@"×" second:12];
    XCTAssertEqual([self stepsEnding:@".leading" in:withoutCarry].count, 0u);
    HandwritingGuide *withCarry = [self guide:98 operation:@"×" second:7];
    XCTAssertEqual([self stepsEnding:@".leading" in:withCarry].count, 1u);
    WordProblem *missing = [[WordProblem alloc] initWithStory:@"原本有一些，送出 5 個後還有 8 個。"
        templateID:@"guide.missing" grade:1 number1:5 number2:8 operator:@"+" answer:13 unit:@"個"
        details:(WordProblemDetails){.missingMinuend = YES}];
    HandwritingGuide *root = [HandwritingGuide guideForWordProblem:missing minimumSize:CGSizeMake(378, 420)];
    XCTAssertEqualObjects(root.steps.firstObject.identifier, @"story.operator");
    XCTAssertTrue(root.steps.firstObject.advancesOnTouch);
}

- (void)testStoryWritingTargetsAreUniqueAndFractionDrawingIsOneAction {
    NSMutableArray<WordProblem *> *words = [NSMutableArray array];
    [words addObject:[[WordProblem alloc] initWithStory:@"有 27 個，又來 15 個。" templateID:@"guide.ordinary"
        grade:1 number1:27 number2:15 operator:@"+" answer:42 unit:@"個"]];
    for (NSUInteger missing = 1; missing <= 3; missing++) {
        [words addObject:[[WordProblem alloc] initWithStory:@"題目給出兩個數量，求原來的數量。"
            templateID:@"guide.unknown" grade:1 number1:missing == 3 ? 5 : 13 number2:missing == 3 ? 8 : 5
            operator:missing == 3 ? @"+" : @"-" answer:missing == 3 ? 13 : 8 unit:@"個"
            details:(WordProblemDetails){
                .missingAddend = missing == 1, .missingSubtrahend = missing == 2, .missingMinuend = missing == 3
            }]];
    }
    [words addObject:[[WordProblem alloc] initWithStory:@"100 個先拿走 30 個，再拿走 20 個。"
        templateID:@"guide.two-step" grade:2 number1:100 number2:30 operator:@"-" answer:50 unit:@"個"
        details:(WordProblemDetails){.number3 = 20, .operator2 = @"-", .intermediate = 70}]];
    WordProblem *fraction = [[WordProblem alloc] initWithStory:@"平均分成 4 份，取 1 份。"
        templateID:@"guide.fraction" grade:3 number1:1 number2:4 operator:@"/" answer:1 unit:@""
        details:(WordProblemDetails){.isFractionAnswer = YES, .answerNumerator = 1, .answerDenominator = 4}];
    [words addObject:fraction];
    for (WordProblem *word in words) {
        HandwritingGuide *guide = [HandwritingGuide guideForWordProblem:word minimumSize:CGSizeMake(378, 420)];
        NSMutableSet<NSValue *> *targets = [NSMutableSet set];
        for (HandwritingGuideStep *step in guide.steps) {
            if (!step.advancesOnTouch) continue;
            NSValue *target = [NSValue valueWithCGRect:step.targetRect];
            XCTAssertFalse([targets containsObject:target]);
            [targets addObject:target];
        }
    }
    HandwritingGuide *guide = [HandwritingGuide guideForWordProblem:fraction minimumSize:CGSizeMake(378, 420)];
    XCTAssertEqualObjects([guide.steps valueForKey:@"identifier"], (@[@"fraction.picture", @"fraction.denominator", @"fraction.numerator", @"review"]));
    XCTAssertTrue([guide.steps.firstObject.prompt containsString:@"平均分"]);
    XCTAssertTrue([guide.steps.firstObject.prompt containsString:@"標出"]);
}

@end
