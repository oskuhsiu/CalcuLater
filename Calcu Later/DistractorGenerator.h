#import <Foundation/Foundation.h>

@class ArithmeticProblem;

NS_ASSUME_NONNULL_BEGIN

@interface DistractorGenerator : NSObject

+ (NSArray<NSNumber *> *)distractorsForProblem:(ArithmeticProblem *)problem;

+ (NSArray<NSNumber *> *)choicesForProblem:(ArithmeticProblem *)problem;

+ (NSInteger)writtenMultiplicationErrorForProblem:(ArithmeticProblem *)problem;

+ (NSArray<NSString *> *)fractionChoicesForNumerator:(NSInteger)num
                                         denominator:(NSInteger)denom
                                     outCorrectIndex:(NSInteger *)outCorrectIndex;

@end

NS_ASSUME_NONNULL_END
