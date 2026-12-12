#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, MultiplicationStyle) {
    MultiplicationStyleSol = 0,
    MultiplicationStyleAbove,
    MultiplicationStyleBelow,
    MultiplicationStyleMental,
    MultiplicationStyleExpanded,
};

typedef NS_OPTIONS(NSUInteger, HandwritingGuideOptions) {
    HandwritingGuideOptionSetup = 1 << 0,
    HandwritingGuideOptionOperator = 1 << 1,
    HandwritingGuideOptionCalculation = 1 << 2,
    HandwritingGuideOptionCarry = 1 << 3,
    HandwritingGuideOptionBorrow = 1 << 4,
    HandwritingGuideOptionReview = 1 << 5,
    HandwritingGuideOptionAll = (1 << 6) - 1,
};
