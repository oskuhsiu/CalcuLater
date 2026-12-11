#import "Lesson.h"
#import "ArithmeticProblem.h"

typedef struct {
    NSInteger first, second;
    unsigned remaining;
} LessonGroup;

typedef struct {
    NSInteger first, second;
    BOOL present;
} LessonOperands;

static BOOL SameOperands(ArithmeticProblem *problem, LessonOperands previous) {
    return previous.present && problem.number1 == previous.first && problem.number2 == previous.second;
}

static LessonGroup Group(NSInteger first, NSInteger second, NSUInteger count) {
    return (LessonGroup){first, second, (1u << count) - 1};
}

@implementation Lesson {
    LessonOperands _previousProblem;
}

- (instancetype)initWithID:(NSString *)lessonID
                     title:(NSString *)title
                  iconName:(NSString *)iconName
                      kind:(LessonKind)kind
             questionCount:(NSInteger)count
      multiplicationFactor:(NSInteger)factor {
    self = [super init];
    if (self) {
        _lessonID = [lessonID copy];
        _title = [title copy];
        _iconName = [iconName copy];
        _kind = kind;
        _questionCount = count;
        _multiplicationFactor = factor;
    }
    return self;
}

- (uint32_t)randomBelow:(uint32_t)upperBound {
    return arc4random_uniform(upperBound);
}

- (void)shuffle:(NSMutableArray *)items {
    for (NSUInteger i = items.count; i > 1; i--) {
        [items exchangeObjectAtIndex:i - 1 withObjectAtIndex:[self randomBelow:(uint32_t)i]];
    }
}

- (BOOL)usesWrittenMultiplication {
    return self.kind == LessonKindTwoDigitByOneDigit || self.kind == LessonKindTwoDigitByTwoDigit;
}

- (NSMutableArray<ArithmeticProblem *> *)gradeTwoBatchWithCount:(NSUInteger)count {
    BOOL twoDigitMultiplier = self.kind == LessonKindTwoDigitByTwoDigit;
    NSUInteger lowestMultiplier = twoDigitMultiplier ? 10 : 2;
    NSUInteger multiplierCount = twoDigitMultiplier ? 90 : 8;
    NSUInteger domainSize = 90 * multiplierCount;
    NSUInteger target = MIN(count, domainSize);
    NSMutableArray<ArithmeticProblem *> *problems = [NSMutableArray arrayWithCapacity:target];
    NSUInteger anchors[3], anchorCount = target >= 3 ? 3 : 0;
    if (anchorCount) {
        NSInteger withoutCarry = 11 + 10 * [self randomBelow:2] + [self randomBelow:2];
        NSInteger withCarry = 13 + 10 * [self randomBelow:9] + [self randomBelow:7];
        NSInteger withZero = twoDigitMultiplier ? 10 + [self randomBelow:90] : 10 + 10 * [self randomBelow:9];
        NSInteger first[] = {withoutCarry, withCarry, withZero};
        NSInteger second[] = {
            twoDigitMultiplier ? 11 + 10 * [self randomBelow:2] + [self randomBelow:2] : 2 + [self randomBelow:3],
            (twoDigitMultiplier ? 16 + 10 * [self randomBelow:9] : 6) + [self randomBelow:4],
            twoDigitMultiplier ? 10 + 10 * [self randomBelow:9] : 2 + [self randomBelow:8]
        };
        for (NSUInteger i = 0; i < anchorCount; i++) anchors[i] = (first[i] - 10) * multiplierCount + second[i] - lowestMultiplier;
    }

    uint16_t used[MAX(1, target)];
    for (NSUInteger drawn = 0; drawn < target; drawn++) {
        BOOL anchor = drawn < anchorCount;
        NSUInteger rank = anchor ? anchors[drawn] : [self randomBelow:(uint32_t)(domainSize - drawn)];
        NSUInteger start = 0;
        while (start < drawn && used[start] <= rank + (anchor ? 0 : start)) start++;
        NSUInteger index = rank + (anchor ? 0 : start);
        memmove(used + start + 1, used + start, (drawn - start) * sizeof(*used));
        used[start] = (uint16_t)index;
        NSInteger first = 10 + index / multiplierCount;
        NSInteger second = lowestMultiplier + index % multiplierCount;
        [problems addObject:[[ArithmeticProblem alloc] initWithNumber1:first number2:second operation:ArithmeticOperationMultiply]];
    }
    [self shuffle:problems];
    return problems;
}

- (NSMutableArray<ArithmeticProblem *> *)balancedBatchWithCount:(NSUInteger)count after:(LessonOperands)previous {
    LessonGroup groups[9];
    NSUInteger groupCount = 0;
    NSInteger boundaryCount = 0;
    BOOL subtraction = self.kind == LessonKindSubSimple, fromTotal = self.kind == LessonKindAddSimple;
    ArithmeticOperation operation = ArithmeticOperationAdd;
    switch (self.kind) {
        case LessonKindAddSimple:
        case LessonKindSubSimple:
            if (subtraction) operation = ArithmeticOperationSubtract;
            boundaryCount = fromTotal && [self.lessonID isEqualToString:@"L1"] ? 5 : 10;
            for (NSInteger size = 1; size < boundaryCount; size++) {
                groups[groupCount++] = fromTotal ? Group(1, size, size) : Group(size + 1, 1, size);
            }
            break;
        case LessonKindMakeTen:
            for (NSInteger first = 2; first <= 9; first++) groups[groupCount++] = Group(first, 11 - first, first - 1);
            break;
        case LessonKindBreakTen:
            operation = ArithmeticOperationSubtract;
            for (NSInteger first = 11; first <= 18; first++) groups[groupCount++] = Group(first, first - 9, 19 - first);
            break;
        case LessonKindMultiplication:
            operation = ArithmeticOperationMultiply;
            for (NSInteger second = 1; second <= 9; second++) groups[groupCount++] = Group(self.multiplicationFactor, second, 1);
            break;
        default:
            return [NSMutableArray array];
    }

    LessonGroup firstGroup = groups[0], nextGroup = groups[1];
    NSInteger pickedZero = 0, pickedAll = 0;
    NSMutableArray<ArithmeticProblem *> *batch = [NSMutableArray array];
    if (count >= 5 && boundaryCount) {
        pickedZero = 1 + [self randomBelow:(uint32_t)boundaryCount];
        [batch addObject:[[ArithmeticProblem alloc] initWithNumber1:pickedZero number2:0 operation:operation]];
        if (subtraction) {
            pickedAll = 1 + [self randomBelow:(uint32_t)boundaryCount];
            [batch addObject:[[ArithmeticProblem alloc] initWithNumber1:pickedAll number2:pickedAll operation:operation]];
        }
    }
    for (NSUInteger remaining = groupCount; remaining > 1; remaining--) {
        NSUInteger chosen = [self randomBelow:(uint32_t)remaining];
        LessonGroup last = groups[remaining - 1];
        groups[remaining - 1] = groups[chosen];
        groups[chosen] = last;
    }
    if (subtraction) {
        NSUInteger index = 0;
        while (groups[index].first != 10) index++;
        LessonGroup fromTen = groups[index];
        memmove(groups + 1, groups, index * sizeof(*groups));
        groups[0] = fromTen;
    }
    do {
        NSUInteger priorCount = batch.count;
        for (NSUInteger i = 0; i < groupCount && batch.count < count; i++) {
            LessonGroup *group = &groups[i];
            unsigned choices = group->remaining;
            if (!choices) continue;
            NSUInteger rank = [self randomBelow:(uint32_t)__builtin_popcount(choices)];
            while (rank--) choices &= choices - 1;
            NSInteger offset = __builtin_ctz(choices);
            group->remaining &= ~(1u << offset);
            [batch addObject:[[ArithmeticProblem alloc] initWithNumber1:group->first + (fromTotal ? offset : 0)
                number2:group->second + (fromTotal ? -offset : offset) operation:operation]];
        }
        if (batch.count == priorCount) break;
    } while (batch.count < count);

    if (batch.count < count && boundaryCount) {
        NSMutableArray<ArithmeticProblem *> *remaining = [NSMutableArray array];
        for (NSInteger first = 1; first <= boundaryCount; first++) {
            if (first != pickedZero) [remaining addObject:[[ArithmeticProblem alloc] initWithNumber1:first number2:0 operation:operation]];
            if (subtraction && first != pickedAll) {
                [remaining addObject:[[ArithmeticProblem alloc] initWithNumber1:first number2:first operation:operation]];
            }
        }
        [self shuffle:remaining];
        NSUInteger needed = MIN(count - batch.count, remaining.count);
        [batch addObjectsFromArray:[remaining subarrayWithRange:NSMakeRange(0, needed)]];
    }
    [self shuffle:batch];
    if (batch.count == 1 && SameOperands(batch.firstObject, previous)) {
        if (boundaryCount) firstGroup = Group(1, 0, 2);
        if (firstGroup.first == previous.first && firstGroup.second == previous.second) {
            if (firstGroup.remaining > 1) firstGroup.second++;
            else firstGroup = nextGroup;
        }
        batch[0] = [[ArithmeticProblem alloc] initWithNumber1:firstGroup.first number2:firstGroup.second operation:operation];
    }
    return batch;
}

- (NSArray<ArithmeticProblem *> *)generateSessionProblems {
    NSMutableArray<ArithmeticProblem *> *session = [NSMutableArray array];
    NSUInteger target = (NSUInteger)MAX(0, self.questionCount);
    LessonOperands previous = _previousProblem;
    BOOL written = self.usesWrittenMultiplication;
    while (session.count < target) {
        NSUInteger remaining = target - session.count;
        NSMutableArray<ArithmeticProblem *> *batch = written ? [self gradeTwoBatchWithCount:remaining]
            : [self balancedBatchWithCount:remaining after:previous];
        if (batch.count == 0) break;
        if (SameOperands(batch.firstObject, previous)) {
            if (batch.count > 1) [batch exchangeObjectAtIndex:0 withObjectAtIndex:1];
            else {
                NSInteger first = previous.first == 99 ? 10 : previous.first + 1;
                batch[0] = [[ArithmeticProblem alloc] initWithNumber1:first number2:previous.second operation:ArithmeticOperationMultiply];
            }
        }
        [session addObjectsFromArray:batch];
        previous = (LessonOperands){batch.lastObject.number1, batch.lastObject.number2, YES};
    }
    _previousProblem = previous;
    return [session copy];
}

@end


@implementation LessonCatalog

+ (NSArray<Lesson *> *)addSubLessons {
    return @[
        [[Lesson alloc] initWithID:@"L1" title:@"5 以內加法" iconName:@"1.circle.fill"
                              kind:LessonKindAddSimple questionCount:10 multiplicationFactor:0],
        [[Lesson alloc] initWithID:@"L2" title:@"10 以內加法" iconName:@"2.circle.fill"
                              kind:LessonKindAddSimple questionCount:10 multiplicationFactor:0],
        [[Lesson alloc] initWithID:@"L3" title:@"10 以內減法" iconName:@"3.circle.fill"
                              kind:LessonKindSubSimple questionCount:10 multiplicationFactor:0],
        [[Lesson alloc] initWithID:@"L4" title:@"合十法（進位加）" iconName:@"4.circle.fill"
                              kind:LessonKindMakeTen questionCount:10 multiplicationFactor:0],
        [[Lesson alloc] initWithID:@"L5" title:@"破十法（退位減）" iconName:@"5.circle.fill"
                              kind:LessonKindBreakTen questionCount:10 multiplicationFactor:0],
    ];
}

+ (NSArray<Lesson *> *)multiplicationLessons {
    NSMutableArray *result = [NSMutableArray array];
    for (NSInteger i = 1; i <= 9; i++) {
        NSString *lessonID = [NSString stringWithFormat:@"M%ld", (long)i];
        NSString *title = [NSString stringWithFormat:@"%ld 的乘法", (long)i];
        NSString *icon = [NSString stringWithFormat:@"%ld.square.fill", (long)i];
        [result addObject:[[Lesson alloc] initWithID:lessonID title:title iconName:icon
                                                 kind:LessonKindMultiplication
                                        questionCount:9
                                  multiplicationFactor:i]];
    }
    return [result copy];
}

+ (NSArray<Lesson *> *)gradeTwoMultiplicationLessons {
    return @[
        [[Lesson alloc] initWithID:@"M21" title:@"兩位數 × 一位數" iconName:@"multiply.circle.fill"
            kind:LessonKindTwoDigitByOneDigit questionCount:10 multiplicationFactor:0],
        [[Lesson alloc] initWithID:@"M22" title:@"兩位數 × 兩位數" iconName:@"square.grid.2x2.fill"
            kind:LessonKindTwoDigitByTwoDigit questionCount:10 multiplicationFactor:0]
    ];
}

@end
