#import "PracticeSession.h"

@interface PracticeSession ()
@property (nonatomic, copy, readwrite) NSArray *questions;
@property (nonatomic, readwrite) NSUInteger currentIndex;
@property (nonatomic, readwrite) NSUInteger attempts;
@property (nonatomic, readwrite) BOOL usedHelp;
@property (nonatomic, readwrite) BOOL awaitingNext;
@property (nonatomic, readwrite) NSUInteger independentCount;
@property (nonatomic, readwrite) NSUInteger retriedCount;
@property (nonatomic, readwrite) NSUInteger guidedCount;
@property (nonatomic, strong) NSMutableArray *reviewItems;
@property (nonatomic, copy) id (^questionProvider)(id _Nullable previousQuestion);
@property (nonatomic) BOOL ended;
@end

@implementation PracticeSession
- (instancetype)initWithQuestions:(NSArray *)questions {
    self = [super init];
    if (self) {
        _questions = [questions copy];
        _reviewItems = [NSMutableArray array];
    }
    return self;
}
- (instancetype)initWithQuestionProvider:(id (^)(id _Nullable))questionProvider {
    self = [self initWithQuestions:@[]];
    if (self) {
        _questionProvider = [questionProvider copy];
        _questions = @[questionProvider(nil)];
    }
    return self;
}
- (id)currentQuestion { return self.finished ? nil : self.questions[self.unlimited ? 0 : self.currentIndex]; }
- (BOOL)unlimited { return self.questionProvider != nil; }
- (BOOL)finished { return self.unlimited ? self.ended : self.currentIndex >= self.questions.count; }
- (NSUInteger)completedCount { return self.independentCount + self.retriedCount + self.guidedCount; }
- (NSArray *)reviewQuestions { return [self.reviewItems copy]; }
- (void)addCurrentToReview {
    if (self.unlimited && !self.awaitingNext) return;
    id question = self.currentQuestion;
    if (question && [self.reviewItems indexOfObjectIdenticalTo:question] == NSNotFound) {
        [self.reviewItems addObject:question];
        if (self.unlimited && self.reviewItems.count > 10) [self.reviewItems removeObjectAtIndex:0];
    }
}
- (BOOL)submitCorrect:(BOOL)correct {
    if (self.finished || self.awaitingNext) return NO;
    self.attempts++;
    if (!correct) {
        [self addCurrentToReview];
        if (self.attempts >= 3) [self revealAnswer];
        return YES;
    }
    self.awaitingNext = YES;
    if (self.usedHelp) self.guidedCount++;
    else if (self.attempts == 1) self.independentCount++;
    else self.retriedCount++;
    if (self.unlimited && (self.usedHelp || self.attempts > 1)) [self addCurrentToReview];
    return YES;
}
- (void)markHelpUsed {
    if (self.finished || self.awaitingNext) return;
    self.usedHelp = YES;
    [self addCurrentToReview];
}
- (void)revealAnswer {
    if (self.finished || self.awaitingNext) return;
    [self markHelpUsed];
    self.guidedCount++;
    self.awaitingNext = YES;
    if (self.unlimited) [self addCurrentToReview];
}
- (BOOL)advance {
    if (self.finished || !self.awaitingNext) return NO;
    id previousQuestion = self.currentQuestion;
    self.currentIndex++;
    if (self.unlimited) self.questions = @[self.questionProvider(previousQuestion)];
    self.attempts = 0;
    self.usedHelp = NO;
    self.awaitingNext = NO;
    return YES;
}
- (void)finish {
    if (!self.unlimited || self.finished) return;
    self.ended = YES;
    self.awaitingNext = NO;
}
@end
