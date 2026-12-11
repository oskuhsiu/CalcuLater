#import "PracticeProgressStore.h"
#import "PracticeSession.h"

static NSString *const SessionsKey = @"practice.v1.sessions";
static NSString *const QuestionsKey = @"practice.v1.questions";
static NSString *const IndependentKey = @"practice.v1.independent";

@implementation PracticeProgressStore {
    NSUserDefaults *_defaults;
    NSHashTable<PracticeSession *> *_recordedSessions;
}
+ (PracticeProgressStore *)sharedInstance {
    static PracticeProgressStore *store;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ store = [[self alloc] initWithDefaults:NSUserDefaults.standardUserDefaults]; });
    return store;
}
- (instancetype)init { return [self initWithDefaults:NSUserDefaults.standardUserDefaults]; }
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults {
    if ((self = [super init])) _defaults = defaults;
    return self;
}
- (NSInteger)completedSessions { return MAX(0, [_defaults integerForKey:SessionsKey]); }
- (NSInteger)completedQuestions { return MAX(0, [_defaults integerForKey:QuestionsKey]); }
- (NSInteger)independentAnswers { return MAX(0, [_defaults integerForKey:IndependentKey]); }
- (void)recordFinishedSession:(PracticeSession *)session {
    if (!session.finished) return;
    NSUInteger completed = session.completedCount;
    if (!completed || [_recordedSessions containsObject:session]) return;
    if (!_recordedSessions) _recordedSessions = [NSHashTable weakObjectsHashTable];
    [_recordedSessions addObject:session];
    [_defaults setInteger:self.completedSessions + 1 forKey:SessionsKey];
    [_defaults setInteger:self.completedQuestions + completed forKey:QuestionsKey];
    [_defaults setInteger:self.independentAnswers + session.independentCount forKey:IndependentKey];
}
@end
