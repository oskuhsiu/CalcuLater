#import <XCTest/XCTest.h>
#import "PracticeSession.h"
#import "PracticeProgressStore.h"

@interface PracticeSessionTests : XCTestCase
@end
@implementation PracticeSessionTests
- (void)testAResolvedQuestionWaitsForOneDeliberateAdvance {
    PracticeSession *s = [[PracticeSession alloc] initWithQuestions:@[@1, @2]];
    XCTAssertFalse([s advance]);
    XCTAssertTrue([s submitCorrect:YES]);
    XCTAssertTrue(s.awaitingNext);
    XCTAssertEqual(s.currentIndex, 0u);
    XCTAssertFalse([s submitCorrect:YES]);
    XCTAssertEqual(s.independentCount, 1u);
    XCTAssertTrue([s advance]);
    XCTAssertFalse([s advance]);
    XCTAssertEqual(s.currentIndex, 1u);
}
- (void)testHelpAndRetryAreHonestSeparateOutcomes {
    PracticeSession *s = [[PracticeSession alloc] initWithQuestions:@[@1, @2, @3]];
    [s submitCorrect:YES]; [s advance];
    [s submitCorrect:NO]; [s submitCorrect:YES]; [s advance];
    [s markHelpUsed]; [s markHelpUsed]; [s submitCorrect:YES]; [s advance];
    XCTAssertTrue(s.finished);
    XCTAssertEqual(s.independentCount, 1u);
    XCTAssertEqual(s.retriedCount, 1u);
    XCTAssertEqual(s.guidedCount, 1u);
    XCTAssertEqualObjects(s.reviewQuestions, (@[@2, @3]));
}
- (void)testThreeMissesKeepTheExplanationOnTheSameQuestion {
    PracticeSession *s = [[PracticeSession alloc] initWithQuestions:@[@1, @2]];
    [s submitCorrect:NO]; [s submitCorrect:NO]; [s submitCorrect:NO];
    XCTAssertTrue(s.awaitingNext);
    XCTAssertEqual(s.currentIndex, 0u);
    XCTAssertEqual(s.guidedCount, 1u);
    XCTAssertEqual(s.reviewQuestions.count, 1u);
    [s revealAnswer];
    XCTAssertFalse([s submitCorrect:YES]);
    XCTAssertEqual(s.guidedCount, 1u);
}
- (void)testReplayingHelpAfterSuccessDoesNotRewriteTheOutcome {
    PracticeSession *s = [[PracticeSession alloc] initWithQuestions:@[@1]];
    [s submitCorrect:YES]; [s markHelpUsed]; [s revealAnswer];
    XCTAssertEqual(s.independentCount, 1u);
    XCTAssertEqual(s.guidedCount, 0u);
    XCTAssertEqual(s.reviewQuestions.count, 0u);
}
- (void)testOnlyFinishedRunsAreRecordedAndOnlyOnce {
    NSString *suite = [@"PracticeSessionTests." stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
    PracticeProgressStore *store = [[PracticeProgressStore alloc] initWithDefaults:defaults];
    PracticeSession *s = [[PracticeSession alloc] initWithQuestions:@[@1]];
    [store recordFinishedSession:s];
    XCTAssertEqual(store.completedSessions, 0);
    [s submitCorrect:YES]; [s advance];
    [store recordFinishedSession:s]; [store recordFinishedSession:s];
    XCTAssertEqual(store.completedSessions, 1);
    XCTAssertEqual(store.completedQuestions, 1);
    XCTAssertEqual(store.independentAnswers, 1);
    [defaults removePersistentDomainForName:suite];
}
- (void)testUnlimitedQuestionsAreGeneratedOnlyOnAdvanceAndHistoryIsBounded {
    __block NSUInteger generated = 0;
    __block id previous = nil;
    PracticeSession *s = [[PracticeSession alloc] initWithQuestionProvider:^id(id question) {
        previous = question;
        return @(++generated);
    }];
    XCTAssertTrue(s.unlimited);
    XCTAssertNil(previous);
    XCTAssertEqual(generated, 1u);
    XCTAssertFalse([s advance]);
    XCTAssertEqual(generated, 1u);
    for (NSUInteger index = 0; index < 25; index++) {
        [s revealAnswer];
        XCTAssertEqual(s.completedCount, index + 1);
        XCTAssertEqual(s.reviewQuestions.count, MIN(index + 1, 10u));
        XCTAssertTrue([s advance]);
        XCTAssertEqualObjects(previous, @(index + 1));
        XCTAssertEqual(s.questions.count, 1u);
        XCTAssertFalse(s.finished);
    }
    XCTAssertEqual(s.currentIndex, 25u);
    XCTAssertEqualObjects(s.reviewQuestions, (@[@16, @17, @18, @19, @20, @21, @22, @23, @24, @25]));
    [s markHelpUsed];
    [s submitCorrect:NO];
    [s finish];
    [s finish];
    XCTAssertTrue(s.finished);
    XCTAssertNil(s.currentQuestion);
    XCTAssertEqual(s.completedCount, 25u);
    XCTAssertEqual(generated, 26u);
    XCTAssertFalse([s advance]);
    XCTAssertFalse([s submitCorrect:YES]);
    XCTAssertEqualObjects(s.reviewQuestions.lastObject, @25);
}
- (void)testUnlimitedFinishRecordsResolvedCurrentButNotUnfinishedQuestion {
    NSString *suite = [@"PracticeSessionTests." stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
    PracticeProgressStore *store = [[PracticeProgressStore alloc] initWithDefaults:defaults];
    PracticeSession *unfinished = [[PracticeSession alloc] initWithQuestionProvider:^id(id previous) { return @1; }];
    [unfinished markHelpUsed];
    [unfinished submitCorrect:NO];
    [unfinished finish];
    [store recordFinishedSession:unfinished];
    XCTAssertEqual(unfinished.completedCount, 0u);
    XCTAssertEqual(unfinished.reviewQuestions.count, 0u);
    XCTAssertEqual(store.completedSessions, 0);
    __block NSUInteger generated = 0;
    PracticeSession *resolved = [[PracticeSession alloc] initWithQuestionProvider:^id(id previous) { return @(++generated); }];
    [resolved submitCorrect:YES];
    [store recordFinishedSession:resolved];
    XCTAssertEqual(store.completedSessions, 0);
    [resolved finish];
    [resolved finish];
    [store recordFinishedSession:resolved];
    [store recordFinishedSession:resolved];
    XCTAssertEqual(generated, 1u);
    XCTAssertEqual(resolved.completedCount, 1u);
    XCTAssertFalse(resolved.awaitingNext);
    XCTAssertEqual(store.completedSessions, 1);
    XCTAssertEqual(store.completedQuestions, 1);
    XCTAssertEqual(store.independentAnswers, 1);
    [defaults removePersistentDomainForName:suite];
}
@end
