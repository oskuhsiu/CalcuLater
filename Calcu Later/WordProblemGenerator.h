#import <Foundation/Foundation.h>

@class WordProblem;
@class WordProblemTemplate;

NS_ASSUME_NONNULL_BEGIN

@interface WordProblemGenerator : NSObject

+ (WordProblem * (^)(id _Nullable previous))questionProviderForGrade:(NSInteger)grade;

@end

NS_ASSUME_NONNULL_END
