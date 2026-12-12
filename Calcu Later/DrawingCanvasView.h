#import <UIKit/UIKit.h>
#import "HandwritingGuideOptions.h"

@class HandwritingGuide;
@class DrawingCanvasView;

NS_ASSUME_NONNULL_BEGIN

@protocol DrawingCanvasViewDelegate <NSObject>
- (void)drawingCanvas:(DrawingCanvasView *)canvas didAdvanceGuideFromRect:(CGRect)previousTarget;
- (void)drawingCanvasDidFinishStroke:(DrawingCanvasView *)canvas;
@end

@interface DrawingCanvasView : UIView
@property (nonatomic, weak, nullable) id<DrawingCanvasViewDelegate> delegate;
@property (nonatomic, readonly) BOOL hasActiveStroke;
@property (nonatomic, readonly) BOOL guideCompleted;
@property (nonatomic, readonly) BOOL guideAdvancesOnTouch;
@property (nonatomic, readonly) BOOL guideTargetTriggered;
@property (nonatomic, readonly) NSUInteger strokeCount;
@property (nonatomic, readonly) BOOL canUndo;
@property (nonatomic) HandwritingGuideOptions guideOptions;
@property (nonatomic) BOOL freeWriting;
@property (nonatomic, readonly) CGSize paperSize;
@property (nonatomic, readonly) CGRect guideFocusRect;
@property (nonatomic, copy, readonly) NSString *guideStepID;
@property (nonatomic, readonly) NSUInteger guideStepIndex;
@property (nonatomic, readonly) NSUInteger guideStepCount;
@property (nonatomic, copy, readonly) NSString *guidePrompt;
@property (nonatomic, copy, readonly) NSArray<NSString *> *guidePromptsForLayout;

- (void)applyGuide:(HandwritingGuide *)guide;
- (BOOL)advanceGuide;
- (BOOL)previousGuide;

- (void)clearCanvas;

- (void)undoLastStroke;

@end

NS_ASSUME_NONNULL_END
