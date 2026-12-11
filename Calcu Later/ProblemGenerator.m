#import "ProblemGenerator.h"
#import "ArithmeticProblem.h"

typedef struct {
    NSInteger minimum, maximum;
    NSString *title, *detail;
} DrillRules;

static const DrillRules Rules[] = {
    {1, 20, @"D1（20 以內）", @"20 以內加減、一位數乘法與整除；題目中的數和答案都不超過 20。"},
    {1, 100, @"D2（100 以內）", @"100 以內加減、九九乘法與整除；題目中的數和答案都不超過 100。"},
    {100, 999, @"D3（三位數）", @"三位數加減、三位數乘一位數、三位數除以一位數（整除）；題目中的數和答案都不超過 999。"},
    {0, 0, @"D4（混合）", @"混合 D1～D3 的題目，依照勾選的運算練習；不出負數，除法都能整除。"}
};

static DrillTier NormalizedTier(DrillTier tier) {
    return tier >= DrillTierD1 && tier <= DrillTierMixed ? tier : DrillTierD2;
}

static unsigned AllowedOperations(BOOL addition, BOOL subtraction, BOOL multiplication, BOOL division) {
    unsigned operations = ((unsigned)(addition != NO) << ArithmeticOperationAdd)
        | ((unsigned)(subtraction != NO) << ArithmeticOperationSubtract)
        | ((unsigned)(multiplication != NO) << ArithmeticOperationMultiply)
        | ((unsigned)(division != NO) << ArithmeticOperationDivide);
    return operations ?: 1u << ArithmeticOperationAdd;
}

@implementation ProblemGenerator

+ (NSString *)titleForTier:(DrillTier)tier { return Rules[NormalizedTier(tier) - DrillTierD1].title; }
+ (NSString *)detailForTier:(DrillTier)tier { return Rules[NormalizedTier(tier) - DrillTierD1].detail; }

+ (uint32_t)randomBelow:(uint32_t)upperBound { return arc4random_uniform(upperBound); }

+ (NSInteger)randomBetween:(NSInteger)low and:(NSInteger)high {
    NSAssert(low <= high, @"ProblemGenerator requires a nonempty number range");
    return low + [self randomBelow:(uint32_t)(high - low + 1)];
}

+ (ArithmeticProblem *)drawForTier:(DrillTier)tier operations:(unsigned)allowed
                              recent:(PracticeQuestionWindow *)recent {
    const NSInteger width = Rules[DrillTierD3 - DrillTierD1].maximum + 1;
    for (;;) {
        DrillTier selectedTier = tier == DrillTierMixed ? DrillTierD1 + [self randomBelow:3] : tier;
        unsigned operations = allowed;
        for (uint32_t rank = [self randomBelow:(uint32_t)__builtin_popcount(operations)]; rank > 0; rank--) operations &= operations - 1;
        ArithmeticOperation op = (ArithmeticOperation)__builtin_ctz(operations);
        DrillRules rule = Rules[selectedTier - DrillTierD1];
        NSInteger a, b;
        if (op == ArithmeticOperationAdd || op == ArithmeticOperationSubtract) {
            BOOL addition = op == ArithmeticOperationAdd;
            a = [self randomBetween:rule.minimum and:rule.maximum - (addition ? rule.minimum : 0)];
            b = [self randomBetween:rule.minimum and:addition ? rule.maximum - a : a];
        } else if (op == ArithmeticOperationDivide || selectedTier == DrillTierD3) {
            b = [self randomBetween:2 and:9];
            a = op == ArithmeticOperationDivide
                ? b * [self randomBetween:(rule.minimum + b - 1) / b and:rule.maximum / b]
                : [self randomBetween:rule.minimum and:rule.maximum / b];
        } else {
            a = [self randomBetween:2 and:9];
            b = [self randomBetween:2 and:MIN(9, rule.maximum / a)];
        }
        if (recent) {
            uint32_t key = (uint32_t)((a * width + b) * ArithmeticOperationUnknown + op);
            if (PracticeQuestionIsRecent(recent, key)) continue;
            PracticeRememberQuestion(recent, key);
        }
        return [[ArithmeticProblem alloc] initWithNumber1:a number2:b operation:op];
    }
}

+ (ArithmeticProblem *)generateForTier:(DrillTier)tier allowAddition:(BOOL)allowAdd allowSubtraction:(BOOL)allowSub
                  allowMultiplication:(BOOL)allowMul allowDivision:(BOOL)allowDiv {
    return [self drawForTier:NormalizedTier(tier) operations:AllowedOperations(allowAdd, allowSub, allowMul, allowDiv) recent:NULL];
}

+ (ArithmeticProblem * (^)(id _Nullable))questionProviderForTier:(DrillTier)tier
    allowAddition:(BOOL)allowAdd allowSubtraction:(BOOL)allowSub
    allowMultiplication:(BOOL)allowMul allowDivision:(BOOL)allowDiv {
    tier = NormalizedTier(tier);
    unsigned operations = AllowedOperations(allowAdd, allowSub, allowMul, allowDiv);
    __block PracticeQuestionWindow recent = {0};
    return ^ArithmeticProblem *(__unused id previous) {
        return [self drawForTier:tier operations:operations recent:&recent];
    };
}

@end
