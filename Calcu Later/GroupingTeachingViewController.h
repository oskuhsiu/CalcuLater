#import "TeachingViewController.h"
@class ArithmeticProblem;
@class WordProblem;

NS_ASSUME_NONNULL_BEGIN
/// Learner-controlled quantities: build equal groups, share equally or make groups of.
/// Story meaning is never inferred from its arithmetic bridge. Predictions are ungraded.
@interface GroupingTeachingViewController : TeachingViewController
+ (nullable instancetype)controllerForProblem:(ArithmeticProblem *)problem wordProblem:(nullable WordProblem *)wordProblem;
@end
NS_ASSUME_NONNULL_END
