#import "TeachingViewController.h"
@class ArithmeticProblem;
@class ArithmeticTeachingSequence;
@class WordProblem;

NS_ASSUME_NONNULL_BEGIN
/// A learner-controlled walkthrough. Prediction is optional and never scored;
/// every transformation can be inspected, replayed or stepped back.
@interface VerticalTeachingViewController : TeachingViewController
+ (nullable ArithmeticTeachingSequence *)sequenceForSupportedProblem:(ArithmeticProblem *)problem wordProblem:(nullable WordProblem *)wordProblem;
- (instancetype)initWithSequence:(ArithmeticTeachingSequence *)sequence wordProblem:(nullable WordProblem *)wordProblem;
- (nullable instancetype)initWithProblem:(ArithmeticProblem *)problem wordProblem:(nullable WordProblem *)wordProblem;
@end
NS_ASSUME_NONNULL_END
