#import "WordProblemGenerator.h"
#import "WordProblem.h"
#import "WordProblemTemplate.h"
#import "ProblemGenerator.h"

static NSInteger DrawInteger(NSInteger minimum, NSInteger maximum) {
    NSCAssert(minimum <= maximum, @"Empty word problem range");
    if (minimum == maximum) return minimum;
    return minimum + (NSInteger)arc4random_uniform((uint32_t)(maximum - minimum + 1));
}

static NSInteger ApplyAdditionOrSubtraction(ArithmeticOperation operation, NSInteger a, NSInteger b) {
    if (operation == ArithmeticOperationAdd) return a + b;
    if (operation == ArithmeticOperationSubtract) return a - b;
    NSCAssert(NO, @"Unsupported two-step operation %lu", (unsigned long)operation);
    return NSIntegerMin;
}

static BOOL AcceptsRegrouping(WordProblemNumberPattern pattern, BOOL addition, NSInteger a, NSInteger b) {
    if (pattern == WordProblemNumberPatternAny || pattern == WordProblemNumberPatternRoundTens) return YES;
    BOOL required = pattern == WordProblemNumberPatternWithRegrouping;
    for (; a > 0 || b > 0; a /= 10, b /= 10) {
        NSInteger first = ArithmeticUnitsDigit(a), second = ArithmeticUnitsDigit(b);
        if (addition ? first + second >= 10 : first < second) return required;
    }
    return !required;
}

static WordProblem *BuildWordProblem(WordProblemTemplate *template, NSInteger grade, BOOL preferLargerNumbers) {
    WordProblemTemplateDetails rules = template.details;
    NSString *symbol = template.operatorSymbol;
    ArithmeticOperation operation = symbol ? rules.firstOperation : ArithmeticOperationUnknown;
    BOOL addition = operation == ArithmeticOperationAdd;
    NSInteger factor = rules.numberPattern == WordProblemNumberPatternRoundTens ? 10 : 1;
    NSInteger minA = (rules.minA + factor - 1) / factor;
    NSInteger minB = (rules.minB + factor - 1) / factor;
    NSInteger maxA = rules.maxA / factor;
    NSInteger maxB = rules.maxB / factor;
    for (NSInteger attempt = 0; attempt < 50; attempt++) {
        NSInteger a = DrawInteger(minA, maxA) * factor;
        NSInteger b = DrawInteger(minB, maxB) * factor;
        NSInteger c = 0, answer = 0, intermediate = 0, remainder = 0;
        if (!AcceptsRegrouping(rules.numberPattern, addition, a, b)) continue;

        if (rules.isFraction) {
            if (a <= 0 || a >= b) continue;
        } else if (rules.operator2) {
            c = DrawInteger(rules.minC, rules.maxC);
            intermediate = ApplyAdditionOrSubtraction(operation, a, b);
            if (intermediate <= 0) continue;
            answer = ApplyAdditionOrSubtraction(rules.secondOperation, intermediate, c);
            if (answer <= 0 || answer > 99999) continue;
        } else if (operation < ArithmeticOperationDivide) {
            answer = operation == ArithmeticOperationMultiply ? a * b : addition ? a + b : a - b;
            if (operation == ArithmeticOperationSubtract
                    ? answer == 0 || (rules.requireAGreaterEqualB && answer < 0) : answer > 99999) continue;
        } else if (operation == ArithmeticOperationDivide) {
            if (b == 0) continue;
            BOOL exact = rules.requireDivisible && !rules.requireRemainder;
            if (exact) {
                NSInteger minQuotient = MAX(1, (rules.minA + b - 1) / b);
                NSInteger maxQuotient = rules.maxA / b;
                if (minQuotient > maxQuotient) continue;
                a = DrawInteger(minQuotient, maxQuotient) * b;
            }
            answer = a / b;
            remainder = a % b;
            if (!exact && (answer < 1 || (remainder != 0) != rules.requireRemainder || (!remainder && a == b))) continue;
        } else {
            NSCAssert(NO, @"Unsupported word problem operation %@", symbol);
            return nil;
        }

        if (preferLargerNumbers && !rules.operator2 && !rules.isFraction &&
            a < 10 && b < 10 && arc4random_uniform(100) < 85) return nil;
        WordProblemDetails details = {
            .missingAddend = rules.missingAddend, .missingSubtrahend = rules.missingSubtrahend,
            .missingMinuend = rules.missingMinuend, .remainder = remainder, .number3 = c,
            .operator2 = rules.secondOperation == ArithmeticOperationSubtract ? @"-" : rules.operator2,
            .intermediate = intermediate, .isFractionAnswer = rules.isFraction,
            .answerNumerator = rules.isFraction ? a : 0, .answerDenominator = rules.isFraction ? b : 0,
            .groupingContext = rules.groupingContext, .strategyText = [template strategyWithFirst:a second:b third:c]
        };
        return [[WordProblem alloc] initWithStory:[template storyWithFirst:a second:b third:c]
            templateID:template.templateID grade:grade number1:a number2:b
            operator:operation == ArithmeticOperationSubtract ? @"-" : symbol answer:answer
            unit:template.unit details:details];
    }
    return nil;
}


static NSUInteger DrawTemplateIndex(NSArray<WordProblemTemplate *> *templates, NSString *excluded,
                                    const PracticeQuestionWindow *recent) {
    NSUInteger index;
    do { index = arc4random_uniform((uint32_t)templates.count); }
    while (recent ? PracticeQuestionIsRecent(recent, (uint32_t)index) : [templates[index].templateID isEqualToString:excluded]);
    return index;
}

static WordProblem *DrawWordProblem(NSArray<WordProblemTemplate *> *templates, NSInteger grade,
                                    PracticeQuestionWindow *recent) {
    NSInteger rounds = grade == 1 ? 6 : 1;
    for (NSInteger round = 0; round < rounds; round++) {
        NSUInteger index = DrawTemplateIndex(templates, nil, recent);
        WordProblem *problem = BuildWordProblem(templates[index], grade, round + 1 < rounds);
        if (!problem) continue;
        PracticeRememberQuestion(recent, (uint32_t)index);
        return problem;
    }
    if (!PracticeQuestionIsRecent(recent, (uint32_t)templates.count)) {
        PracticeRememberQuestion(recent, (uint32_t)templates.count);
    }
    return [[WordProblem alloc] initWithStory:@"小明有 1 顆糖果，又拿到 1 顆，共有幾顆糖果？"
        templateID:@"fallback" grade:grade number1:1 number2:1 operator:@"+" answer:2 unit:@"顆"];
}

@implementation WordProblemGenerator

+ (WordProblem *)generateOnceFromTemplates:(NSArray<WordProblemTemplate *> *)templates
                                    grade:(NSInteger)grade excluding:(NSString *)lastTemplateID {
    NSUInteger selected = DrawTemplateIndex(templates, templates.count > 1 ? lastTemplateID : nil, NULL);
    return BuildWordProblem(templates[selected], grade, NO);
}

+ (WordProblem * (^)(id _Nullable))questionProviderForGrade:(NSInteger)grade {
    grade = MAX(1, MIN(3, grade));
    NSArray<WordProblemTemplate *> *templates = [WordProblemCatalog templatesForGrade:grade];
    __block PracticeQuestionWindow recent = {0};
    return ^WordProblem *(__unused id previous) {
        return DrawWordProblem(templates, grade, &recent);
    };
}

@end
