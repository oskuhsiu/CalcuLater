#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Use sizeThatFits: at the sheet's actual width to accommodate larger text.
@interface MathConceptView : UIView

/// +/− use one dot per object and are supported only within 20.
/// Returns NO and clears stale content for unsupported or inconsistent input.
- (BOOL)configureWithNumber1:(NSInteger)number1
                    number2:(NSInteger)number2
                   operator:(NSString *)operatorSymbol
                     answer:(NSInteger)answer
                  remainder:(NSInteger)remainder;

/// Uses integer numerator/denominator, not a rounded decimal answer.
- (BOOL)configureWithNumerator:(NSInteger)numerator denominator:(NSInteger)denominator;

@end

NS_ASSUME_NONNULL_END
