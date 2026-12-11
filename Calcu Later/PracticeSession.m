#import "PracticeSession.h"

typedef NS_ENUM(NSUInteger, PracticeState) { PracticeAnswering, PracticeResolved, PracticeFinished };

@implementation PracticeSession {
    NSMutableArray *_reviewItems;
    id (^_questionProvider)(id _Nullable previousQuestion);
    PracticeState _state;
}
- (instancetype)initWithQuestions:(NSArray *)questions {
    if ((self = [super init])) {
        _questions = [questions copy];
        _state = _questions.count ? PracticeAnswering : PracticeFinished;
    }
    return self;
}
- (instancetype)initWithQuestionProvider:(id (^)(id _Nullable))questionProvider {
    if ((self = [self initWithQuestions:@[]])) {
        _questionProvider = [questionProvider copy];
        _state = PracticeAnswering;
        _questions = @[questionProvider(nil)];
    }
    return self;
}
- (id)currentQuestion { return _state == PracticeFinished ? nil : _questions[_questionProvider ? 0 : _currentIndex]; }
- (BOOL)unlimited { return _questionProvider != nil; }
- (BOOL)finished { return _state == PracticeFinished; }
- (BOOL)awaitingNext { return _state == PracticeResolved; }
- (NSUInteger)completedCount { return _independentCount + _retriedCount + _guidedCount; }
- (NSArray *)reviewQuestions { return [_reviewItems copy] ?: @[]; }

- (void)addCurrentToReview {
    id question = self.currentQuestion;
    if (!_reviewItems) _reviewItems = [NSMutableArray array];
    if ([_reviewItems indexOfObjectIdenticalTo:question] != NSNotFound) return;
    [_reviewItems addObject:question];
    if (_questionProvider && _reviewItems.count > 10) [_reviewItems removeObjectAtIndex:0];
}

- (void)resolveByRevealing:(BOOL)reveal {
    if (reveal) _usedHelp = YES;
    _state = PracticeResolved;
    if (_usedHelp) _guidedCount++;
    else if (_attempts == 1) _independentCount++;
    else _retriedCount++;
    if (reveal || (_questionProvider && (_usedHelp || _attempts > 1))) [self addCurrentToReview];
}

- (BOOL)submitCorrect:(BOOL)correct {
    if (_state != PracticeAnswering) return NO;
    _attempts++;
    if (correct || _attempts >= 3) [self resolveByRevealing:!correct];
    else if (!_questionProvider) [self addCurrentToReview];
    return YES;
}
- (void)markHelpUsed {
    if (_state != PracticeAnswering) return;
    _usedHelp = YES;
    if (!_questionProvider) [self addCurrentToReview];
}
- (void)revealAnswer {
    if (_state == PracticeAnswering) [self resolveByRevealing:YES];
}
- (BOOL)advance {
    if (_state != PracticeResolved) return NO;
    _currentIndex++;
    if (_questionProvider) _questions = @[_questionProvider(_questions[0])];
    if (_state != PracticeFinished) {
        _state = !_questionProvider && _currentIndex >= _questions.count ? PracticeFinished : PracticeAnswering;
    }
    _attempts = 0;
    _usedHelp = NO;
    return YES;
}
- (void)finish {
    if (_questionProvider) _state = PracticeFinished;
}
@end
