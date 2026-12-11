#import "DistractorGenerator.h"
#import "ArithmeticProblem.h"
#import "WrittenArithmetic.h"

typedef struct {
    NSInteger numerator;
    NSInteger denominator;
} FractionChoice;

static void AddDistinctFraction(FractionChoice *choices, NSUInteger *count, FractionChoice candidate) {
    if (candidate.numerator <= 0 || candidate.numerator >= candidate.denominator) return;
    for (NSUInteger index = 0; index < *count; index++) {
        if ((__int128)candidate.numerator * choices[index].denominator ==
            (__int128)choices[index].numerator * candidate.denominator) return;
    }
    choices[(*count)++] = candidate;
}

typedef struct {
    NSInteger answer;
    NSInteger values[16];
    NSUInteger count;
} IntegerChoices;

static void AddCandidate(IntegerChoices *pool, NSInteger value) {
    if (value < 0 || value == pool->answer) return;
    for (NSUInteger index = 0; index < pool->count; index++) {
        if (pool->values[index] == value) return;
    }
    NSCAssert(pool->count < sizeof(pool->values) / sizeof(*pool->values), @"Distractor pool overflow");
    pool->values[pool->count++] = value;
}

static NSInteger CalculateDigitwise(NSInteger a, NSInteger b, BOOL addition) {
    NSInteger result = 0;
    for (NSInteger place = 1; a > 0 || b > 0; a /= 10, b /= 10, place *= 10) {
        NSInteger left = ArithmeticUnitsDigit(a), right = ArithmeticUnitsDigit(b);
        NSInteger digit = addition ? ArithmeticUnitsDigit(left + right) : labs(left - right);
        result += digit * place;
    }
    return result;
}

@implementation DistractorGenerator

+ (NSInteger)writtenMultiplicationErrorForProblem:(ArithmeticProblem *)problem {
    NSInteger first = problem.number1, second = problem.number2;
    if (first < 10 || first > 99 || second < 2 || second > 99 || problem.isMultiStep ||
        ArithmeticOperationForSymbol(problem.operatorSymbol) != ArithmeticOperationMultiply ||
        problem.answer != first * second) return 0;

    WrittenProductRow units = WrittenProductRowMake(first, ArithmeticUnitsDigit(second), 1);
    if (second >= 10) return units.product + WrittenProductRowMake(first, second / 10, 1).product;
    if (units.units.carry) return problem.answer - 10 * units.units.carry;
    return (first / 10 + ArithmeticUnitsDigit(first)) * second;
}

+ (NSArray<NSNumber *> *)distractorsForProblem:(ArithmeticProblem *)problem {
    NSInteger correct = problem.answer;
    IntegerChoices pool = {.answer = correct};
    for (NSUInteger i = 0; i < 4; i++) {
        static const NSInteger offsets[] = {-1, 1, -10, 10};
        AddCandidate(&pool, correct + offsets[i]);
    }
    if (!problem.isMultiStep) {
        NSInteger a = problem.number1, b = problem.number2;
        ArithmeticOperation operation = ArithmeticOperationForSymbol(problem.operatorSymbol);
        if (operation == ArithmeticOperationAdd) {
            AddCandidate(&pool, a - b);
            AddCandidate(&pool, b - a);
        } else if (operation == ArithmeticOperationSubtract) {
            AddCandidate(&pool, a + b);
        } else if (operation == ArithmeticOperationMultiply) {
            NSInteger alternatives[] = {
                a + b, correct + a, correct - a, correct + b, correct - b,
                b > 1 ? a * (b - 1) : -1, a * (b + 1),
                a > 1 ? (a - 1) * b : -1, (a + 1) * b, a > 1 && a != b ? (a - 1) * (b + 1) : -1
            };
            for (NSUInteger i = 0; i < sizeof(alternatives) / sizeof(*alternatives); i++) AddCandidate(&pool, alternatives[i]);
        } else if (operation == ArithmeticOperationDivide && b != 0) {
            AddCandidate(&pool, a - b);
            AddCandidate(&pool, a / (b + 1));
            if (b > 1) AddCandidate(&pool, a / (b - 1));
        }
        if (operation == ArithmeticOperationAdd || operation == ArithmeticOperationSubtract) {
            AddCandidate(&pool, CalculateDigitwise(a, b, operation == ArithmeticOperationAdd));
        }
    }

    if (correct >= 10 && correct < 100) AddCandidate(&pool, ArithmeticUnitsDigit(correct) * 10 + correct / 10);
    static const NSInteger offsets[] = {-2, 2, -3, 3, -5, 5};
    for (NSUInteger i = 0; i < sizeof(offsets) / sizeof(*offsets) && pool.count < 6; i++) {
        AddCandidate(&pool, correct + offsets[i]);
    }
    for (NSInteger guess = MAX(0, correct); pool.count < 3; guess++) AddCandidate(&pool, guess);

    for (NSUInteger remaining = pool.count; remaining > 1; remaining--) {
        NSUInteger index = arc4random_uniform((uint32_t)remaining);
        NSInteger last = pool.values[remaining - 1];
        pool.values[remaining - 1] = pool.values[index];
        pool.values[index] = last;
    }
    NSInteger auxiliary = problem.auxiliaryDistractor;
    if (auxiliary > 0 && auxiliary != correct) {
        NSUInteger first = pool.values[0] == auxiliary ? 1 : 0;
        NSUInteger second = pool.values[first + 1] == auxiliary ? first + 2 : first + 1;
        return @[@(auxiliary), @(pool.values[first]), @(pool.values[second])];
    }
    return @[@(pool.values[0]), @(pool.values[1]), @(pool.values[2])];
}

+ (NSArray<NSNumber *> *)choicesForProblem:(ArithmeticProblem *)problem {
    NSMutableArray<NSNumber *> *choices = [[self distractorsForProblem:problem] mutableCopy];
    [choices addObject:@(problem.answer)];
    [self shuffle:choices];
    return [choices copy];
}

+ (NSArray<NSString *> *)fractionChoicesForNumerator:(NSInteger)num
                                         denominator:(NSInteger)denom
                                     outCorrectIndex:(NSInteger *)outCorrectIndex {
    NSParameterAssert(num > 0 && num < denom);
    const FractionChoice candidates[] = {
        {num + 1, denom}, {num - 1, denom}, {num, denom + 1}, {num, denom - 1},
        {num + 1, denom + 1}, {num - 1, denom - 1}, {num * 2, denom}, {num, denom * 2}, {num + 2, denom}
    };
    FractionChoice pool[1 + sizeof(candidates) / sizeof(candidates[0])];
    pool[0] = (FractionChoice){num, denom};
    NSUInteger count = 1;
    for (NSUInteger index = 0; index < sizeof(candidates) / sizeof(candidates[0]); index++) {
        AddDistinctFraction(pool, &count, candidates[index]);
    }
    for (NSInteger divisor = denom + 1; count < 4; divisor++) {
        AddDistinctFraction(pool, &count, (FractionChoice){1, divisor});
    }

    NSString *correct = [NSString stringWithFormat:@"%ld/%ld", (long)num, (long)denom];
    NSMutableArray<NSString *> *titles = [NSMutableArray arrayWithObject:correct];
    for (NSUInteger index = 1; index < 4; index++) {
        NSUInteger selected = index + arc4random_uniform((uint32_t)(count - index));
        FractionChoice value = pool[selected];
        pool[selected] = pool[index];
        [titles addObject:[NSString stringWithFormat:@"%ld/%ld", (long)value.numerator, (long)value.denominator]];
    }

    [self shuffle:titles];
    if (outCorrectIndex) *outCorrectIndex = (NSInteger)[titles indexOfObject:correct];
    return [titles copy];
}

+ (void)shuffle:(NSMutableArray *)items {
    for (NSUInteger remaining = items.count; remaining > 1; remaining--) {
        [items exchangeObjectAtIndex:remaining - 1 withObjectAtIndex:arc4random_uniform((uint32_t)remaining)];
    }
}

@end
