#import "WordProblem.h"
#import "ArithmeticProblem.h"
#import "GroupingStoryContext.h"

typedef NS_ENUM(NSUInteger, UnknownTerm) { UnknownNone, UnknownAddend, UnknownSubtrahend, UnknownMinuend };

typedef struct {
    NSString *verification, *strategy, *reason, *calculation;
} InverseRule;

static const InverseRule InverseRules[] = {
    {nil, nil, nil, nil},
    {@"%1$@ + %3$ld = %2$ld", @"已知總數和其中一部分，用總數減去已知的部分。", @"總數減去已知的部分", @"−"},
    {@"%2$ld − %1$@ = %3$ld", @"比較原來的數量和剩下的數量，找出拿走了多少。", @"原來的數量減去剩下的", @"−"},
    {@"%1$@ − %2$ld = %3$ld", @"把拿走的和剩下的合起來，找出原來的數量。", @"拿走的和剩下的合起來", @"+"}
};

@implementation WordProblem {
    WordProblemDetails _details;
}

- (instancetype)initWithStory:(NSString *)storyText templateID:(NSString *)templateID grade:(NSInteger)grade
                      number1:(NSInteger)number1 number2:(NSInteger)number2 operator:(NSString *)operatorSymbol
                       answer:(NSInteger)answer unit:(NSString *)unit {
    return [self initWithStory:storyText templateID:templateID grade:grade number1:number1 number2:number2
                      operator:operatorSymbol answer:answer unit:unit details:(WordProblemDetails){0}];
}

- (instancetype)initWithStory:(NSString *)storyText templateID:(NSString *)templateID grade:(NSInteger)grade
                      number1:(NSInteger)number1 number2:(NSInteger)number2 operator:(NSString *)operatorSymbol
                       answer:(NSInteger)answer unit:(NSString *)unit details:(WordProblemDetails)details {
    self = [super init];
    if (self) {
        _storyText = [storyText copy];
        _templateID = [templateID copy];
        _grade = grade;
        _number1 = number1;
        _number2 = number2;
        _operatorSymbol = [operatorSymbol copy];
        _answer = answer;
        _unit = [unit copy] ?: @"";
        _details = details;
        _details.operator2 = [details.operator2 copy];
        _details.groupingContext = [details.groupingContext copy];
        _details.strategyText = [details.strategyText copy];
    }
    return self;
}

- (instancetype)initWithProblem:(WordProblem *)problem {
    return [self initWithStory:problem.storyText templateID:problem.templateID grade:problem.grade
        number1:problem.number1 number2:problem.number2 operator:problem.operatorSymbol answer:problem.answer
        unit:problem.unit details:problem->_details];
}

- (BOOL)missingAddend { return _details.missingAddend; }
- (BOOL)missingSubtrahend { return _details.missingSubtrahend; }
- (BOOL)missingMinuend { return _details.missingMinuend; }
- (NSInteger)remainder { return _details.remainder; }
- (NSInteger)number3 { return _details.number3; }
- (NSString *)operator2 { return _details.operator2; }
- (NSInteger)intermediate { return _details.intermediate; }
- (BOOL)isFractionAnswer { return _details.isFractionAnswer; }
- (NSInteger)answerNumerator { return _details.answerNumerator; }
- (NSInteger)answerDenominator { return _details.answerDenominator; }
- (GroupingStoryContext *)groupingContext { return _details.groupingContext; }
- (NSString *)strategyText { return _details.strategyText; }

- (NSString *)resultWithUnit:(NSString *)result {
    return self.unit.length ? [result stringByAppendingFormat:@" %@", self.unit] : result;
}

- (UnknownTerm)unknownTerm {
    if (self.missingAddend) return UnknownAddend;
    if (self.missingSubtrahend) return UnknownSubtrahend;
    return self.missingMinuend ? UnknownMinuend : UnknownNone;
}

- (NSString *)inverseEquationForRule:(InverseRule)rule value:(NSString *)value {
    return [NSString stringWithFormat:rule.verification, value, (long)self.number1, (long)self.number2];
}

- (NSString *)equationTextRevealingAnswer:(BOOL)reveal {
    if (self.isFractionAnswer) {
        return reveal ? [NSString stringWithFormat:@"答案：%ld/%ld",
                         (long)self.answerNumerator, (long)self.answerDenominator] : @"答案：?";
    }
    NSString *value = reveal ? @(self.answer).stringValue : @"?";
    NSString *answer = reveal ? [self resultWithUnit:value] : value;
    if (self.operator2) {
        return [NSString stringWithFormat:@"%ld %@ %ld %@ %ld = %@",
                (long)self.number1, ArithmeticOperatorGlyph(self.operatorSymbol), (long)self.number2,
                ArithmeticOperatorGlyph(self.operator2), (long)self.number3, answer];
    }

    InverseRule inverse = InverseRules[self.unknownTerm];
    if (inverse.verification) {
        NSString *inverseEquation = [self inverseEquationForRule:inverse value:value];
        return reveal ? [NSString stringWithFormat:@"%@\n答案：%@", inverseEquation, answer] : inverseEquation;
    }
    if (reveal && self.remainder > 0 && [self.operatorSymbol isEqualToString:@"÷"]) {
        return [NSString stringWithFormat:@"%ld ÷ %ld = %ld 餘 %ld",
                (long)self.number1, (long)self.number2, (long)self.answer, (long)self.remainder];
    }
    return ArithmeticEquation(self.number1, self.operatorSymbol, self.number2, answer);
}

- (NSString *)strategyHintText {
    if (self.strategyText.length > 0) return self.strategyText;
    if (self.isFractionAnswer) return @"先看整個是否平均分成一樣大的份數，再比較取了幾份。";
    if (self.operator2) return @"先依故事的順序找出第一步，再想下一步要加上或減去什麼。";
    NSString *inverseStrategy = InverseRules[self.unknownTerm].strategy;
    if (inverseStrategy) return inverseStrategy;
    ArithmeticOperation operation = ArithmeticOperationForSymbol(self.operatorSymbol);
    if (operation == ArithmeticOperationMultiply)
        return @"先找出兩個已知數量之間的關係，再用乘法求題目要找的量。";
    if (operation == ArithmeticOperationDivide)
        return @"先想想題目要找的是每份多少，還是能分成幾份，再列出除法算式。";
    return @"先找出已知的數量和題目要問的量，再依故事列出算式。";
}

- (NSString *)workedExplanationText {
    NSString *strategy = self.strategyText;
    NSString *prefix = strategy.length ? [strategy stringByAppendingString:@"\n"] : @"";
    if (self.isFractionAnswer) {
        return [prefix stringByAppendingFormat:@"把整個平均分成 %ld 等份\n取其中 %ld 份，就是 %ld/%ld",
            (long)self.answerDenominator, (long)self.answerNumerator, (long)self.answerNumerator, (long)self.answerDenominator];
    }

    NSString *result = @(self.answer).stringValue;
    NSString *answerText = [self resultWithUnit:result];
    NSString *answerLine = [@"答案：" stringByAppendingString:answerText];
    if (self.operator2) {
        NSString *first = ArithmeticEquation(self.number1, self.operatorSymbol, self.number2, @(self.intermediate).stringValue);
        NSString *second = ArithmeticEquation(self.intermediate, self.operator2, self.number3, result);
        return [prefix stringByAppendingFormat:@"第一步：%@\n第二步：%@\n%@", first, second, answerLine];
    }
    InverseRule inverse = InverseRules[self.unknownTerm];
    if (inverse.verification) {
        NSString *calculation = ArithmeticEquation(self.number1, inverse.calculation, self.number2, result);
        return [prefix stringByAppendingFormat:@"%@：%@\n驗算：%@\n%@", inverse.reason, calculation,
            [self inverseEquationForRule:inverse value:result], answerLine];
    }
    NSString *equation = ArithmeticEquation(self.number1, self.operatorSymbol, self.number2, result);
    if ([self.operatorSymbol isEqualToString:@"÷"]) {
        long remainder = (long)self.remainder;
        NSString *check;
        if (remainder > 0) {
            GroupingStoryContext *grouping = self.groupingContext;
            NSString *where = grouping.meaning == GroupingStoryMeaningShareEqually
                ? @"，留在一起，還沒有分給任何人或組" : @"，還不夠成為完整的一組";
            NSString *leftover = grouping ? [NSString stringWithFormat:@"剩下的%@有 %ld %@%@。\n",
                grouping.itemName, remainder, grouping.leftoverUnit, where] : @"";
            equation = [equation stringByAppendingFormat:@" 餘 %ld", remainder];
            check = [NSString stringWithFormat:@"%ld × %ld + %ld = %ld",
                (long)self.answer, (long)self.number2, remainder, (long)self.number1];
            answerLine = [NSString stringWithFormat:@"%@這題只答商：%@", leftover, answerText];
        } else {
            check = ArithmeticEquation(self.answer, @"×", self.number2, @(self.number1).stringValue);
        }
        return [prefix stringByAppendingFormat:@"%@\n驗算：%@\n%@", equation, check, answerLine];
    }
    // For catalog text-only stories, keep the equation but do not replace their roles
    // with generic repeated addition (e.g. age and conversion factors are reversed).
    if ([self.operatorSymbol isEqualToString:@"×"] && self.number2 >= 1 && self.number2 <= 6 &&
        (strategy.length == 0 ||
         (self.groupingContext && self.groupingContext.meaning == GroupingStoryMeaningBuildEqualGroups))) {
        NSMutableArray<NSString *> *parts = [NSMutableArray array];
        NSString *addend = @(self.number1).stringValue;
        for (NSInteger i = 0; i < self.number2; i++) [parts addObject:addend];
        return [prefix stringByAppendingFormat:@"%ld × %ld\n= %@\n%@",
                (long)self.number1, (long)self.number2,
                [parts componentsJoinedByString:@" + "], answerLine];
    }
    return [prefix stringByAppendingFormat:@"%@\n%@", equation, answerLine];
}

- (ArithmeticProblem *)toArithmeticProblem {
    ArithmeticProblem *problem = [[ArithmeticProblem alloc] initWithNumber1:self.number1 number2:self.number2
                                                                   operator:self.operatorSymbol answer:self.answer];
    NSInteger wrongAnswer = self.remainder;
    UnknownTerm term = self.unknownTerm;
    if (self.operator2 && self.intermediate > 0 && self.intermediate != self.answer) {
        wrongAnswer = self.intermediate;
        problem.isMultiStep = YES;
    } else if (term != UnknownNone) {
        wrongAnswer = term == UnknownMinuend ? labs(self.number1 - self.number2) : self.number1 + self.number2;
    }
    if (wrongAnswer > 0 && wrongAnswer != self.answer) problem.auxiliaryDistractor = wrongAnswer;
    return problem;
}

@end
