#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OperationTableKind) {
    OperationTableKindAddition,
    OperationTableKindSubtraction,
    OperationTableKindMultiplication,
};

FOUNDATION_EXPORT NSString *OperationTableTitle(OperationTableKind kind);

@interface OperationTableViewController : UIViewController
- (instancetype)initWithKind:(OperationTableKind)kind;
@end

NS_ASSUME_NONNULL_END
