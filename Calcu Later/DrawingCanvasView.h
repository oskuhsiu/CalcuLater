#import <UIKit/UIKit.h>
#import "HandwritingGuideOptions.h"

@class ArithmeticProblem;
@class WordProblem;
@class DrawingCanvasView;

NS_ASSUME_NONNULL_BEGIN

@protocol DrawingCanvasViewDelegate <NSObject>
- (void)drawingCanvas:(DrawingCanvasView *)canvas didAdvanceGuideFromRect:(CGRect)previousTarget;
- (void)drawingCanvasDidFinishStroke:(DrawingCanvasView *)canvas;
- (void)drawingCanvasDidCancelGuideAdvance:(DrawingCanvasView *)canvas;
@end

/// A free-form scratchpad, not handwriting recognition or answer submission.
@interface DrawingCanvasView : UIView
@property (nonatomic, weak, nullable) id<DrawingCanvasViewDelegate> delegate;
@property (nonatomic, readonly) BOOL hasActiveStroke;
@property (nonatomic, readonly) BOOL guideCompleted;
@property (nonatomic, readonly) BOOL guideAdvancesOnTouch;
@property (nonatomic, readonly) BOOL guideTargetTriggered;
@property (nonatomic, readonly) NSUInteger strokeCount;
@property (nonatomic, readonly) BOOL canUndo;
@property (nonatomic) HandwritingGuideOptions guideOptions;
@property (nonatomic, readonly) CGSize paperSize;
@property (nonatomic, readonly) CGRect guideFocusRect;
@property (nonatomic, copy, readonly) NSString *guideStepID;
@property (nonatomic, readonly) HandwritingGuideOptions currentGuideOption;
@property (nonatomic, readonly) NSUInteger guideStepIndex;
@property (nonatomic, readonly) NSUInteger guideStepCount;
@property (nonatomic, copy, readonly) NSString *guidePrompt;
@property (nonatomic, copy, readonly) NSArray<NSString *> *guidePromptsForLayout;

- (void)configureGuideForProblem:(ArithmeticProblem *)problem wordProblem:(nullable WordProblem *)wordProblem minimumSize:(CGSize)minimumSize;
- (void)configureGuideWithNumber1:(NSInteger)number1 number2:(NSInteger)number2 operator:(NSString *)operatorSymbol minimumSize:(CGSize)minimumSize;
- (void)cancelActiveStroke;
- (BOOL)advanceGuide;
- (BOOL)previousGuide;

/// Clear the drawing as one undoable action.
- (void)clearCanvas;

/// Undo the most recent stroke or restore the last cleared drawing.
- (void)undoLastStroke;

/// Start a new question with a blank canvas and no previous-question undo history.
- (void)resetCanvas;

@end

NS_ASSUME_NONNULL_END
