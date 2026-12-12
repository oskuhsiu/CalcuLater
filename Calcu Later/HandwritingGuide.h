#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import "HandwritingGuideOptions.h"

@class WordProblem;

NS_ASSUME_NONNULL_BEGIN

@interface HandwritingGuideStep : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly) NSString *prompt;
@property (nonatomic, readonly) HandwritingGuideOptions option;
@property (nonatomic, readonly) CGRect targetRect;
@property (nonatomic, readonly) BOOL advancesOnTouch;
@end

@interface HandwritingGuideLabel : NSObject
@property (nonatomic, copy, readonly) NSString *text;
- (void)drawWithinRect:(CGRect)rect;
@end

@interface HandwritingGuide : NSObject
@property (nonatomic, readonly) CGSize paperSize;
@property (nonatomic, strong, readonly, nullable) HandwritingGuideLabel *operatorLabel;
@property (nonatomic, copy, readonly) NSArray<HandwritingGuideStep *> *steps;
@property (nonatomic, copy, readonly) NSArray<NSValue *> *boxes;
@property (nonatomic, copy, readonly) NSArray<NSValue *> *rules;
@property (nonatomic, copy, readonly) NSArray<HandwritingGuideLabel *> *labels;
+ (instancetype)guideWithNumber1:(NSInteger)number1 number2:(NSInteger)number2 operator:(NSString *)operatorSymbol minimumSize:(CGSize)minimumSize;
+ (instancetype)guideWithNumber1:(NSInteger)number1 number2:(NSInteger)number2 operator:(NSString *)operatorSymbol
                     minimumSize:(CGSize)minimumSize style:(MultiplicationStyle)style padZeros:(BOOL)padZeros;
+ (instancetype)guideForWordProblem:(WordProblem *)wordProblem minimumSize:(CGSize)minimumSize;
@end

NS_ASSUME_NONNULL_END
