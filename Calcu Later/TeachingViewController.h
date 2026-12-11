#import "ChildUIKit.h"

@class SpeechManager;

NS_ASSUME_NONNULL_BEGIN

@interface TeachingViewController : UIViewController
@property (nonatomic, copy, nullable) void (^returnToQuestion)(void);
@property (nonatomic) NSUInteger stepIndex;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong, readonly) UIStackView *content;
@property (nonatomic, strong, readonly) UILabel *progressLabel;
@property (nonatomic, strong, readonly) UILabel *heading;
@property (nonatomic, strong, readonly) UILabel *narration;
@property (nonatomic, strong, readonly) UIStackView *predictionStack;
@property (nonatomic, strong, readonly) UILabel *prompt;
@property (nonatomic, strong, readonly) UIStackView *choices;
@property (nonatomic, strong, readonly) UILabel *choiceFeedback;
@property (nonatomic, strong, readonly) ChildButton *previousButton;
@property (nonatomic, strong, readonly) ChildButton *replayButton;
@property (nonatomic, strong, readonly) ChildButton *nextButton;
@property (nonatomic, strong, readonly) NSLayoutConstraint *boardHeight;
@property (nonatomic, strong, readonly) NSMutableIndexSet *answeredSteps;
@property (nonatomic, strong, readonly) NSMutableDictionary<NSNumber *, NSMutableSet<NSNumber *> *> *attemptedValues;
@property (nonatomic, strong, readonly) NSMutableDictionary<NSNumber *, NSNumber *> *lastPredictedValues;

- (instancetype)initWithPrefix:(NSString *)prefix narrationIdentifier:(NSString *)narrationIdentifier correctPredictionText:(NSString *)correctText;
- (void)buildTeachingScreenWithScroll:(UIScrollView *)scroll;
- (void)addLeadingToolbarView:(UIView *)view fillsAvailableWidth:(BOOL)fillsAvailableWidth;
- (void)insertBoard:(UIView *)board;
- (void)insertAboveBoard:(UIView *)view;
- (void)appendStory:(nullable NSString *)story;
- (void)updateBoardHeight;
- (void)settleBoardLayout;
- (void)updateChoiceLayout;
- (void)scrollToY:(CGFloat)y;
- (void)scrollToRect:(CGRect)rect centered:(BOOL)centered;
- (BOOL)presentStepTitle:(nullable NSString *)title narration:(nullable NSString *)narration unavailable:(NSString *)unavailable;
- (void)updateControlsForPrediction:(BOOL)prediction completion:(BOOL)completion replayEnabled:(BOOL)replayEnabled;
- (void)showPredictionPrompt:(NSString *)prompt values:(NSArray<NSNumber *> *)values;
- (BOOL)acceptPrediction:(UIButton *)button beforeFeedback:(nullable void (^)(void))beforeFeedback;
- (void)moveBy:(NSInteger)direction;
- (void)restart;
- (void)close;
- (void)pausePlayback;
- (SpeechManager *)speechManager;
- (NSString *)choiceTitle:(NSInteger)value;
@end

@interface TeachingViewController (Subclass)
- (UIView *)boardForLayout;
- (NSUInteger)stepCount;
- (nullable NSNumber *)predictionAnswer;
- (nullable NSString *)stepSpeech;
- (NSString *)feedbackForSelection:(nullable NSNumber *)selection answered:(BOOL)answered;
- (void)showCurrentStepAnimated:(BOOL)animated;
- (void)configurePrediction;
- (void)cancelTeachingPlayback;
- (void)replay;
- (void)choosePrediction:(UIButton *)button;
@end

UILabel *TeachingLabel(CGFloat size, UIFontWeight weight, NSString * _Nullable identifier);
ChildButton *TeachingButton(NSString *title, UIColor *color, id target, SEL action, NSString *identifier);
UIStackView *TeachingContentStack(NSArray<UIView *> *views);
NSArray<NSNumber *> *TeachingPredictionValues(NSInteger answer, NSUInteger stepIndex, NSArray<NSNumber *> * _Nullable candidates);
void TeachingConfigureSheet(UIViewController *controller);

NS_ASSUME_NONNULL_END
