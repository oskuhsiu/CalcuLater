#import "ArithmeticProblem.h"

@class GroupingStoryContext;

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSUInteger, WordProblemNumberPattern) {
    WordProblemNumberPatternAny,
    WordProblemNumberPatternWithRegrouping,
    WordProblemNumberPatternWithoutRegrouping,
    WordProblemNumberPatternRoundTens
};

typedef struct {
    NSInteger minA, maxA, minB, maxB, minC, maxC;
    WordProblemNumberPattern numberPattern;
    ArithmeticOperation firstOperation, secondOperation;
    BOOL requireAGreaterEqualB;
    BOOL requireDivisible;
    BOOL missingAddend;
    BOOL missingSubtrahend;
    BOOL missingMinuend;
    BOOL requireRemainder;
    BOOL isFraction;
    NSString * _Nullable operator2;
    GroupingStoryContext * _Nullable groupingContext;
    NSString * _Nullable strategyPattern;
} WordProblemTemplateDetails;

/// 一個應用題的「題型模板」。
///
/// 模板用 `{a}` `{b}` 佔位符代入題目文字。儲存的 minA/maxA、minB/maxB、約束條件
/// 由 `WordProblemGenerator` 在生成時遵守，確保產出有效題目（不出現負數、整除等）。
@interface WordProblemTemplate : NSObject

@property (nonatomic, copy, readonly) NSString *templateID;
@property (nonatomic, assign, readonly) NSInteger grade;          // 1 / 2 / 3
@property (nonatomic, copy, readonly) NSString *operatorSymbol;   // + − × ÷
@property (nonatomic, copy, readonly) NSString *storyPattern;     // 含 {a} {b} 的題目文字
@property (nonatomic, copy, readonly) NSString *unit;             // 答案單位

@property (nonatomic, readonly) WordProblemTemplateDetails details;

- (instancetype)initWithID:(NSString *)templateID grade:(NSInteger)grade operator:(NSString *)operatorSymbol
                   pattern:(NSString *)storyPattern unit:(NSString *)unit details:(WordProblemTemplateDetails)details;

- (NSString *)storyWithFirst:(NSInteger)a second:(NSInteger)b third:(NSInteger)c;
- (nullable NSString *)strategyWithFirst:(NSInteger)a second:(NSInteger)b third:(NSInteger)c;

@end


@interface WordProblemCatalog : NSObject

/// 對應年級的所有題型模板（grade 1/2/3）。傳入 < 1 或 > 3 自動 clamp。
+ (NSArray<WordProblemTemplate *> *)templatesForGrade:(NSInteger)grade;

/// 全部模板（debug / 統計用）。
+ (NSArray<WordProblemTemplate *> *)allTemplates;

@end

NS_ASSUME_NONNULL_END
