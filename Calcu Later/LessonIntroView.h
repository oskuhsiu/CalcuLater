#import <UIKit/UIKit.h>

@class Lesson, ArithmeticProblem, LessonIntroView;

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, LessonIntroPlaybackState) {
    LessonIntroPlaybackStateIdle,
    LessonIntroPlaybackStateRunning,
    LessonIntroPlaybackStateCompleted,
    LessonIntroPlaybackStateCancelled,
    LessonIntroPlaybackStateReducedMotion,
    LessonIntroPlaybackStateVisibilityPaused,
};

@protocol LessonIntroViewDelegate <NSObject>
- (void)lessonIntroDidFinish:(LessonIntroView *)introView;
@end

@interface LessonIntroView : UIView

@property (nonatomic, weak, nullable) id<LessonIntroViewDelegate> delegate;
@property (nonatomic, readonly) NSInteger currentStepIndex;
@property (nonatomic, readonly) NSInteger numberOfSteps;
@property (nonatomic, copy, readonly) NSString *currentNarration;

@property (nonatomic, readonly) LessonIntroPlaybackState playbackState;
@property (nonatomic, readonly) NSUInteger playbackGeneration;
@property (nonatomic, readonly) NSInteger playbackStepIndex;

- (nullable instancetype)initWithLesson:(Lesson *)lesson;

- (nullable instancetype)initWithProblem:(ArithmeticProblem *)problem lesson:(Lesson *)lesson;
+ (BOOL)supportsProblem:(ArithmeticProblem *)problem lesson:(Lesson *)lesson;

- (void)play;
- (void)goToPreviousStep;
- (void)goToNextStep;
- (void)replayCurrentStep;
- (void)reframeSelectedSceneAfterTransition:(id<UIViewControllerTransitionCoordinator>)coordinator;

- (void)stopPlayback;

@end

NS_ASSUME_NONNULL_END
