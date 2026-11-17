#import <UIKit/UIKit.h>
@class Lesson;

NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM(NSInteger, PracticeKind) {
    PracticeKindDrill,
    PracticeKindLesson,
    PracticeKindStory,
};

@interface PracticeViewController : UIViewController
- (instancetype)initWithKind:(PracticeKind)kind lesson:(nullable Lesson *)lesson grade:(NSInteger)grade;
@end
NS_ASSUME_NONNULL_END
