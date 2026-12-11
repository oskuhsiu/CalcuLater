#import "GroupingTeachingSequence.h"
#import "GroupingTeachingAction.h"
#import "WordProblem.h"

static WordProblem *GTCopyStory(WordProblem *problem) {
    return problem ? [[WordProblem alloc] initWithProblem:problem] : nil;
}

static NSInteger GTSum(NSArray<NSNumber *> *counts) {
    NSInteger total = 0;
    for (NSNumber *count in counts) total += count.integerValue;
    return total;
}

typedef struct {
    NSArray<NSNumber *> *groups;
    NSNumber *pool, *unopened, *answer, *remainder;
} GTState;

typedef struct {
    GroupingTeachingStepKind kind;
    NSString *title, *explanation, *spoken, *action, *prompt;
    GroupingTeachingPredictionKind prediction;
    NSNumber *expected;
    NSArray<NSNumber *> *active;
    NSInteger transfer;
} GTStepDetails;

@interface GroupingTeachingStep ()
- (instancetype)initWithGroupsBefore:(NSArray<NSNumber *> *)groups poolBefore:(nullable NSNumber *)pool
                               after:(GTState)after details:(GTStepDetails)details;
@end

@implementation GroupingTeachingStep
- (instancetype)initWithGroupsBefore:(NSArray<NSNumber *> *)groups poolBefore:(NSNumber *)pool
                               after:(GTState)after details:(GTStepDetails)details {
    self = [super init];
    if (self) {
        _kind = details.kind;
        _title = [details.title ?: details.action copy];
        _explanation = [details.explanation copy];
        _spokenExplanation = [details.spoken copy];
        _actionTitle = [details.action copy] ?: @"";
        _prompt = [details.prompt copy] ?: @"";
        _predictionKind = details.prediction;
        _expectedAnswer = details.expected;
        _groupCountsBefore = [groups copy];
        _groupCountsAfter = [after.groups copy];
        _poolCountBefore = pool;
        _poolCountAfter = after.pool;
        _unopenedGroupCount = after.unopened;
        _activeGroupIndices = [details.active copy] ?: @[];
        _transferCount = details.transfer;
        _visibleAnswer = after.answer;
        _visibleRemainder = after.remainder;
    }
    return self;
}
@end

static NSArray<GroupingTeachingStep *> *GTBuildSteps(
    GroupingStoryContext *context, NSInteger count, NSInteger size, NSInteger total, NSInteger answer, BOOL predictions);

@interface GroupingTeachingSequence ()
@property (nonatomic, strong, readonly) ArithmeticProblem *storedProblem;
- (instancetype)initPrivate;
- (void)validateAndBuildIncludingPredictions:(BOOL)includePredictions;
@end

@implementation GroupingTeachingSequence {
    ArithmeticProblem *_storedProblem;
    WordProblem *_storedWordProblem;
}

- (instancetype)initPrivate {
    self = [super init];
    if (self) {
        _status = GroupingTeachingStatusInvalidProblem;
        _steps = @[];
    }
    return self;
}

- (BOOL)isSupported { return self.status == GroupingTeachingStatusSupported; }
- (ArithmeticProblem *)problem { return [_storedProblem copy]; }
- (WordProblem *)wordProblem { return GTCopyStory(_storedWordProblem); }

+ (instancetype)sequenceForWordProblem:(WordProblem *)problem {
    return [self sequenceForWordProblem:problem includePredictions:YES];
}

+ (instancetype)sequenceForWordProblem:(WordProblem *)problem includePredictions:(BOOL)includePredictions {
    GroupingTeachingSequence *sequence = [[self alloc] initPrivate];
    // Copy the full story BEFORE validation; the arithmetic bridge deliberately loses context.
    WordProblem *story = GTCopyStory(problem);
    sequence->_storedWordProblem = story;
    sequence->_storedProblem = [[ArithmeticProblem alloc] initWithNumber1:story.number1
        number2:story.number2 operator:[story.operatorSymbol copy] ?: @"" answer:story.answer];
    sequence->_context = story.groupingContext;
    sequence->_remainder = story.remainder;
    if (!story || story.missingAddend || story.missingSubtrahend || story.missingMinuend ||
        story.operator2 != nil || story.number3 != 0 || story.intermediate != 0 ||
        story.isFractionAnswer || story.answerNumerator != 0 || story.answerDenominator != 0) return sequence;
    [sequence validateAndBuildIncludingPredictions:includePredictions];
    return sequence;
}

+ (instancetype)sequenceForArithmeticProblem:(ArithmeticProblem *)problem meaning:(GroupingStoryMeaning)meaning {
    return [self sequenceForArithmeticProblem:problem meaning:meaning includePredictions:YES];
}

+ (instancetype)sequenceForArithmeticProblem:(ArithmeticProblem *)problem
                                   meaning:(GroupingStoryMeaning)meaning
                        includePredictions:(BOOL)includePredictions {
    GroupingTeachingSequence *sequence = [[self alloc] initPrivate];
    ArithmeticProblem *snapshot = [problem copy]
        ?: [[ArithmeticProblem alloc] initWithNumber1:0 number2:0 operator:@"" answer:0];
    sequence->_storedProblem = snapshot;
    if (!snapshot.operatorSymbol) snapshot.operatorSymbol = @"";
    if ([snapshot.operatorSymbol isEqualToString:@"*"]) snapshot.operatorSymbol = @"×";
    if ([snapshot.operatorSymbol isEqualToString:@"/"]) snapshot.operatorSymbol = @"÷";
    if (!problem || snapshot.isMultiStep) return sequence;
    sequence->_context = [[GroupingStoryContext alloc] initWithMeaning:meaning itemName:@"物件"
        itemUnit:@"個" groupName:@"組" answerUnit:meaning == GroupingStoryMeaningMakeGroupsOf ? @"組" : @"個"];
    // Only bare arithmetic lacks a remainder field. Do not use auxiliaryDistractor as one.
    if ([snapshot.operatorSymbol isEqualToString:@"÷"] && snapshot.number1 >= 0 && snapshot.number2 > 0) {
        sequence->_remainder = snapshot.number1 % snapshot.number2;
    }
    [sequence validateAndBuildIncludingPredictions:includePredictions];
    return sequence;
}

- (void)validateAndBuildIncludingPredictions:(BOOL)includePredictions {
    ArithmeticProblem *problem = _storedProblem;
    NSInteger a = problem.number1, b = problem.number2, answer = problem.answer, r = self.remainder;
    if (a < 0 || b < 0 || answer < 0 || r < 0) return;
    BOOL multiply = [problem.operatorSymbol isEqualToString:@"×"];
    BOOL divide = [problem.operatorSymbol isEqualToString:@"÷"];
    if (!multiply && !divide) {
        _status = GroupingTeachingStatusMissingOrUnsupportedMeaning;
        return;
    }
    // Validate arithmetic without overflow and BEFORE allocating groups or taking any numeric loop.
    if (multiply) {
        if (r != 0 || (a != 0 && b > NSIntegerMax / a)) return;
        if (answer != a * b) return;
    } else {
        if (b == 0 || r >= b || a / b != answer || a % b != r) return;
    }
    GroupingStoryContext *context = self.context;
    if (!context) {
        _status = GroupingTeachingStatusMissingOrUnsupportedMeaning;
        return;
    }
    BOOL build = context.meaning == GroupingStoryMeaningBuildEqualGroups;
    BOOL share = context.meaning == GroupingStoryMeaningShareEqually;
    if (build != multiply) return;
    NSString *expectedUnit = share || build ? context.itemUnit : context.groupName;
    if (![context.answerUnit isEqualToString:expectedUnit] ||
        (_storedWordProblem && ![_storedWordProblem.unit isEqualToString:context.answerUnit])) return;

    NSInteger g = build || share ? b : answer;
    NSInteger s = build ? a : (share ? answer : b);
    NSInteger total = build ? answer : a;
    // Including the leftover tray, never more than nine rows. In particular, never
    // construct quotient-sized empty packing boxes and then discover an oversized board.
    if (g > 9 || s > 10 || total > 90 || (r > 0 && g >= 9)) {
        _status = GroupingTeachingStatusOutsideConcreteBounds;
        return;
    }
    _steps = [GTBuildSteps(context, g, s, total, answer, includePredictions) copy];
    _status = GroupingTeachingStatusSupported;
}

@end

static NSArray<NSNumber *> *GTNumbers(NSInteger count, NSInteger first, NSInteger stride) {
    NSMutableArray<NSNumber *> *values = [NSMutableArray arrayWithCapacity:count];
    for (NSInteger index = 0; index < count; index++) [values addObject:@(first + index * stride)];
    return [values copy];
}

static NSString *GTStateSummary(GroupingStoryContext *context, NSInteger size, GTState state) {
    NSString *unit = context.itemUnit, *group = context.groupName, *item = context.itemName;
    long count = (long)state.groups.count, pool = state.pool.longValue;
    if (context.meaning == GroupingStoryMeaningBuildEqualGroups) {
        return [NSString stringWithFormat:@"現在有 %ld %@，每%@的%@有 %ld %@；還有 %ld %@尚未建立。",
            count, group, group, item, (long)size, unit, state.unopened.longValue, group];
    }
    if (context.meaning == GroupingStoryMeaningShareEqually) {
        return [NSString stringWithFormat:@"%ld %@，每%@的%@現在有 %ld %@；共同待分的%@還有 %ld %@。",
            count, group, group, item, state.groups.firstObject.longValue, unit, item, pool, unit];
    }
    return [NSString stringWithFormat:@"已完成 %ld %@，每%@的%@有 %ld %@；待分組的%@還有 %ld %@。",
        count, group, group, item, (long)size, unit, item, pool, unit];
}

static void GTAppend(NSMutableArray<GroupingTeachingStep *> *steps, GroupingStoryContext *context,
                     NSInteger size, GTState after, GTStepDetails details) {
    details.spoken = [NSString stringWithFormat:@"%@ %@%@", details.explanation, GTStateSummary(context, size, after),
        details.prompt.length ? [@" " stringByAppendingString:details.prompt] : @""];
    GroupingTeachingStep *previous = steps.lastObject;
    [steps addObject:[[GroupingTeachingStep alloc] initWithGroupsBefore:previous ? previous.groupCountsAfter : after.groups
        poolBefore:previous ? previous.poolCountAfter : after.pool after:after details:details]];
}

static GTStepDetails GTPrediction(NSString *prompt, GroupingTeachingPredictionKind kind, NSNumber *expected) {
    return (GTStepDetails){.kind = GroupingTeachingStepKindPredict, .title = @"先想一想",
        .explanation = @"可以先猜一猜，也可以直接看這一步；不計分。", .prompt = prompt, .prediction = kind, .expected = expected};
}

static NSArray<GroupingTeachingStep *> *GTBuildSteps(
    GroupingStoryContext *context, NSInteger count, NSInteger size, NSInteger total, NSInteger answer, BOOL predictions) {
    NSMutableArray<GroupingTeachingStep *> *steps = [NSMutableArray array];
    BOOL build = context.meaning == GroupingStoryMeaningBuildEqualGroups;
    BOOL share = context.meaning == GroupingStoryMeaningShareEqually;
    NSString *item = context.itemName, *unit = context.itemUnit, *group = context.groupName;
    GTState state = {.groups = share ? GTNumbers(count, 0, 0) : @[], .pool = build ? nil : @(total),
        .unopened = build ? @(count) : nil};
    NSString *observe, *countPrompt, *action, *explanation;
    GroupingTeachingStepKind actionKind;
    if (build) {
        observe = [NSString stringWithFormat:@"每%@的%@有 %ld %@，要建立 %ld %@。一次建立一%@，看看合起來有多少。",
            group, item, (long)size, unit, (long)count, group, group];
        countPrompt = [NSString stringWithFormat:@"再建立一%@後，現在的%@合起來有幾%@？", group, item, unit];
        action = [NSString stringWithFormat:@"建立一%@", group];
        explanation = [NSString stringWithFormat:@"新建一%@，放入%@ %ld %@；每%@的數量一樣。", group, item, (long)size, unit, group];
        actionKind = GroupingTeachingStepKindBuildGroup;
    } else if (share) {
        observe = [NSString stringWithFormat:@"把%@ %ld %@平均分給 %ld %@。每一輪都讓每%@拿 1 %@。",
            item, (long)total, unit, (long)count, group, group, unit];
        countPrompt = [NSString stringWithFormat:@"每%@再拿 1 %@後，每%@會有幾%@？", group, unit, group, unit];
        action = [NSString stringWithFormat:@"每%@再分 1 %@", group, unit];
        explanation = [NSString stringWithFormat:@"每%@的%@都增加 1 %@，這一輪共分出 %ld %@，每%@的數量仍然一樣。",
            group, item, unit, (long)count, unit, group];
        actionKind = GroupingTeachingStepKindShareRound;
    } else {
        observe = [NSString stringWithFormat:@"%@共有 %ld %@，每%@要有 %ld %@。一次分出完整的一%@，看看能分成幾%@。",
            item, (long)total, unit, group, (long)size, unit, group, group];
        countPrompt = [NSString stringWithFormat:@"再分出一%@後，完成的數量會是幾%@？", group, group];
        action = [NSString stringWithFormat:@"分出一%@", group];
        explanation = [NSString stringWithFormat:@"從待分組區拿出%@ %ld %@，分成完整的一%@。", item, (long)size, unit, group];
        actionKind = GroupingTeachingStepKindPackGroup;
    }
    GTAppend(steps, context, size, state, (GTStepDetails){.kind = GroupingTeachingStepKindObserve,
        .title = @"先看題目的規則", .explanation = observe});

    NSArray<NSNumber *> *recipients = share ? GTNumbers(count, 0, 1) : @[];
    NSInteger actions = share ? size : count, transfer = share ? count : size;
    for (NSInteger index = 1; index <= actions; index++) {
        if (predictions) GTAppend(steps, context, size, state,
            GTPrediction(countPrompt, GroupingTeachingPredictionKindCount, @(build ? index * size : index)));
        state.groups = GTNumbers(share ? count : index, share ? index : size, 0);
        state.pool = build ? nil : @(total - index * transfer);
        state.unopened = build ? @(count - index) : nil;
        GTAppend(steps, context, size, state, (GTStepDetails){.kind = actionKind,
            .explanation = explanation, .action = action, .active = share ? recipients : @[@(index - 1)], .transfer = transfer});
    }

    NSInteger remainder = state.pool.integerValue;
    if (!build) {
        if (predictions && remainder > 0) {
            NSString *prompt = share
                ? [NSString stringWithFormat:@"待分區剩下 %ld %@，還能讓每%@再拿 1 %@嗎？", (long)remainder, unit, group, unit]
                : [NSString stringWithFormat:@"待分組區剩下 %ld %@，還夠再分成完整的一%@嗎？一%@需要 %ld %@。",
                    (long)remainder, unit, group, group, (long)transfer, unit];
            GTAppend(steps, context, size, state, GTPrediction(prompt, GroupingTeachingPredictionKindCanContinue, @NO));
        }
        state.remainder = @(remainder);
        NSString *why;
        if (remainder == 0) why = [NSString stringWithFormat:@"%@已經全部%@，共同的區域剩下 0 %@，沒有餘數。",
            item, share ? @"平均分完" : @"分組完成", unit];
        else if (share) why = [NSString stringWithFormat:@"剩下的%@有 %ld %@。再讓每%@拿 1 %@需要 %ld %@，現在不夠。這些共同留下的%@不是每%@各剩一份。",
            item, (long)remainder, unit, group, unit, (long)transfer, unit, item, group];
        else why = [NSString stringWithFormat:@"剩下的%@有 %ld %@，不到一%@需要的 %ld %@，不能再分成完整的一%@。留下的是%@，不是完整的%@。",
            item, (long)remainder, unit, group, (long)transfer, unit, group, item, group];
        GTAppend(steps, context, size, state, (GTStepDetails){.kind = GroupingTeachingStepKindInspectRemainder,
            .title = @"看看為什麼停下來", .explanation = why});
    }

    state.answer = @(answer);
    NSString *write = build
        ? [NSString stringWithFormat:@"把建立好的%@合起來，%@一共有 %ld %@。", group, item, (long)answer, context.answerUnit]
        : (share ? [NSString stringWithFormat:@"每%@分到的%@最多有 %ld %@。", group, item, (long)answer, context.answerUnit]
                 : [NSString stringWithFormat:@"可以分成 %ld %@。", (long)answer, context.answerUnit]);
    if (remainder > 0) write = [write stringByAppendingFormat:@"另外共同剩下的%@有 %ld %@。", item, (long)remainder, unit];
    GTAppend(steps, context, size, state, (GTStepDetails){.kind = GroupingTeachingStepKindWriteAnswer,
        .title = @"把找到的數量寫下來", .explanation = write});

    long grouped = (long)(total - remainder);
    NSString *verify = share
        ? [NSString stringWithFormat:@"%ld %@，每%@的%@有 %ld %@，共分了 %ld %@。",
            (long)count, group, group, item, (long)size, unit, grouped, unit]
        : [NSString stringWithFormat:@"每%@的%@有 %ld %@，%ld %@合起來有 %ld %@。",
            group, item, (long)size, unit, (long)count, group, grouped, unit];
    if (!build) verify = [verify stringByAppendingFormat:@"加上共同剩下的 %ld %@，正好是原來的%@ %ld %@。",
        (long)remainder, unit, item, (long)total, unit];
    GTAppend(steps, context, size, state, (GTStepDetails){.kind = GroupingTeachingStepKindVerify,
        .title = @"放回原來的題目檢查", .explanation = verify});
    GTAppend(steps, context, size, state, (GTStepDetails){.kind = GroupingTeachingStepKindCompletion,
        .title = @"回頭想一想", .explanation = @"可以回到題目，想想每一步為什麼這樣做；也可以重看剛才的步驟。"});
    return steps;
}

#pragma mark - Immutable views of a selected division action
static NSArray<NSArray<NSNumber *> *> *GTGroupIdentities(NSArray<NSNumber *> *counts, NSInteger total, BOOL share) {
    NSMutableArray *groups = [NSMutableArray arrayWithCapacity:counts.count];
    NSInteger next = total - 1;
    NSInteger stride = share ? -(NSInteger)counts.count : -1;
    for (NSNumber *count in counts) {
        NSInteger first = share ? total - 1 - (NSInteger)groups.count : next;
        [groups addObject:GTNumbers(count.integerValue, first, stride)];
        if (!share) next -= count.integerValue;
    }
    return [groups copy];
}

static GroupingTeachingStep *GTDivisionStep(GroupingTeachingSequence *sequence, NSInteger index) {
    if (!sequence.isSupported || index < 0 || index >= (NSInteger)sequence.steps.count) return nil;
    GroupingTeachingStep *step = sequence.steps[index];
    return step.kind == GroupingTeachingStepKindShareRound || step.kind == GroupingTeachingStepKindPackGroup ? step : nil;
}

static NSString *GTActionProgress(GroupingTeachingStep *step, GroupingStoryContext *context, NSInteger actionIndex) {
    if (step.kind == GroupingTeachingStepKindShareRound) {
        NSNumber *round = step.groupCountsAfter.firstObject;
        return actionIndex == NSNotFound
            ? [NSString stringWithFormat:@"第 %@ 輪 · 每位再拿 1 %@", round, context.itemUnit]
            : [NSString stringWithFormat:@"第 %@ 輪 · 第 %ld / %ld 位", round, (long)actionIndex + 1, (long)step.activeGroupIndices.count];
    }
    return [NSString stringWithFormat:@"第 %ld %@ · 每%@ %ld %@", step.activeGroupIndices.firstObject.longValue + 1,
        context.groupName, context.groupName, (long)step.transferCount, context.itemUnit];
}

@implementation GroupingTeachingAction
- (instancetype)initWithSequence:(GroupingTeachingSequence *)sequence stepIndex:(NSInteger)stepIndex
                      actionIndex:(NSInteger)actionIndex snapshot:(GroupingTeachingStep *)snapshot
                         progress:(NSString *)progress identitiesBefore:(NSArray<NSArray<NSNumber *> *> *)before {
    self = [super init];
    if (self) {
        _sequence = sequence;
        _stepIndex = stepIndex;
        _actionIndex = actionIndex;
        _actionCount = sequence.steps[stepIndex].activeGroupIndices.count;
        _snapshot = snapshot;
        _progressText = [progress copy];
        NSInteger total = sequence.storedProblem.number1;
        BOOL share = snapshot.kind == GroupingTeachingStepKindShareRound;
        _groupIdentitiesBefore = before ?: GTGroupIdentities(snapshot.groupCountsBefore, total, share);
        _groupIdentitiesAfter = GTGroupIdentities(snapshot.groupCountsAfter, total, share);
    }
    return self;
}

- (BOOL)isFullAction { return _actionIndex == NSNotFound; }
- (BOOL)isRoundComplete { return _actionIndex == NSNotFound || _actionIndex + 1 == _actionCount; }

+ (NSArray<GroupingTeachingAction *> *)focusedActionsForSequence:(GroupingTeachingSequence *)sequence stepIndex:(NSInteger)index {
    GroupingTeachingStep *step = GTDivisionStep(sequence, index);
    if (!step) return @[];
    BOOL share = step.kind == GroupingTeachingStepKindShareRound;
    GroupingStoryContext *context = sequence.context;
    NSInteger transfer = share ? 1 : step.transferCount;
    NSInteger count = (NSInteger)step.activeGroupIndices.count;
    NSMutableArray<GroupingTeachingAction *> *actions = [NSMutableArray arrayWithCapacity:count];
    NSMutableArray<NSNumber *> *counts = [step.groupCountsBefore mutableCopy];
    NSArray<NSNumber *> *beforeGroups = step.groupCountsBefore;
    NSInteger pool = step.poolCountBefore.integerValue;
    for (NSNumber *active in step.activeGroupIndices) {
        NSInteger actionIndex = (NSInteger)actions.count, groupIndex = active.integerValue;
        NSInteger previousPool = pool;
        pool -= transfer;
        NSNumber *target = step.groupCountsAfter[groupIndex];
        if (share) counts[groupIndex] = target;
        else [counts addObject:target];
        NSString *progress = GTActionProgress(step, context, actionIndex);
        NSString *action = step.actionTitle, *explanation = step.explanation;
        if (share) {
            long recipient = (long)groupIndex + 1;
            NSString *group = context.groupName, *unit = context.itemUnit;
            BOOL complete = actionIndex + 1 == count;
            action = [NSString stringWithFormat:@"第 %ld %@再拿 1 %@", recipient, group, unit];
            explanation = [NSString stringWithFormat:@"這輪每%@只再拿 1 %@。現在給第 %ld %@；共同待分的%@從 %ld %@變成 %ld %@。%@",
                group, unit, recipient, group, context.itemName, (long)previousPool, unit, (long)pool, unit,
                complete ? @"這輪分完了，大家的數量又一樣多。" : @"這輪還沒分完，其他人要等下一小步。"];
            if (complete) explanation = [explanation stringByAppendingString:step.explanation];
        }
        GTState after = {.groups = counts, .pool = @(pool), .answer = step.visibleAnswer, .remainder = step.visibleRemainder};
        GTStepDetails details = {.kind = step.kind, .title = step.title, .action = action, .explanation = explanation,
            .spoken = [NSString stringWithFormat:@"%@。%@", progress, explanation], .active = @[active], .transfer = transfer};
        GroupingTeachingStep *snapshot = [[GroupingTeachingStep alloc] initWithGroupsBefore:beforeGroups
            poolBefore:@(previousPool) after:after details:details];
        [actions addObject:[[self alloc] initWithSequence:sequence stepIndex:index actionIndex:actionIndex
            snapshot:snapshot progress:progress identitiesBefore:actions.lastObject.groupIdentitiesAfter]];
        beforeGroups = snapshot.groupCountsAfter;
    }
    return [actions copy];
}

+ (instancetype)fullActionForSequence:(GroupingTeachingSequence *)sequence stepIndex:(NSInteger)index {
    GroupingTeachingStep *step = GTDivisionStep(sequence, index);
    if (!step) return nil;
    return [[self alloc] initWithSequence:sequence stepIndex:index actionIndex:NSNotFound
        snapshot:step progress:GTActionProgress(step, sequence.context, NSNotFound) identitiesBefore:nil];
}
@end

@implementation GroupingPredictionFeedback
+ (NSString *)feedbackForSequence:(GroupingTeachingSequence *)sequence stepIndex:(NSInteger)index chosenValue:(NSInteger)value {
    if (!sequence.isSupported || index < 0 || index >= (NSInteger)sequence.steps.count) return @"";
    GroupingTeachingStep *step = sequence.steps[index];
    if (step.kind != GroupingTeachingStepKindPredict) return @"";
    GroupingStoryContext *context = sequence.context;
    BOOL share = context.meaning == GroupingStoryMeaningShareEqually;
    BOOL build = context.meaning == GroupingStoryMeaningBuildEqualGroups;
    NSString *unit = context.itemUnit, *group = context.groupName;
    BOOL correct = value == step.expectedAnswer.integerValue;
    if (step.predictionKind == GroupingTeachingPredictionKindCanContinue) {
        NSInteger available = step.poolCountAfter.integerValue;
        NSInteger needed = share ? step.groupCountsAfter.count : sequence.problem.number2;
        NSString *rule = share ? [NSString stringWithFormat:@"%ld %@各再拿 1 %@，要 %ld %@", (long)needed, group, unit, (long)needed, unit]
            : [NSString stringWithFormat:@"完整的一%@要 %ld %@", group, (long)needed, unit];
        return [NSString stringWithFormat:@"你選「%@」。共同待分只有 %ld %@；%@，還差 %ld %@。%@", value ? @"還可以" : @"不夠了", (long)available, unit, rule, (long)MAX(0, needed - available), unit, correct ? @"對，所以先停下來。這裡不計分。" : (share ? [NSString stringWithFormat:@"只給其中幾位，就沒有讓每位都再拿 1 %@。看圖數一數，再選也可以。", unit] : @"不完整的一組還不能算一組。看圖數一數，再選也可以。")];
    }
    if (share) {
        NSInteger before = step.groupCountsAfter.firstObject.integerValue;
        return [NSString stringWithFormat:@"你選 %ld %@。每%@現在有 %ld %@，下一輪每位只再拿 1 %@，是 %ld 加 1。共同待分還有 %ld %@。%@", (long)value, unit, group, (long)before, unit, unit, (long)before, (long)step.poolCountAfter.integerValue, unit, correct ? @"這樣想對了；準備好再看動作。" : @"先數原來的，再加這 1 個圓點；不用把整個待分區都算給一個人。"];
    }
    if (build) {
        NSInteger existing = GTSum(step.groupCountsAfter), size = sequence.problem.number1;
        return [NSString stringWithFormat:@"你選 %ld %@。已建立的%@共有 %ld %@，下一%@再放 %ld %@，是 %ld 加 %ld。%@", (long)value, unit, group, (long)existing, unit, group, (long)size, unit, (long)existing, (long)size, correct ? @"想清楚了，就看下一小步。" : @"把原來的和新的一組分開數，再合起來；這裡不計分。"];
    }
    NSInteger before = step.groupCountsAfter.count, size = sequence.problem.number2;
    return [NSString stringWithFormat:@"你選 %ld %@。現在有 %ld %@完整的，待分區有 %ld %@；再拿 %ld %@，只會多 1 %@，是 %ld 加 1。%@", (long)value, group, (long)before, group, (long)step.poolCountAfter.integerValue, unit, (long)size, unit, group, (long)before, correct ? @"對，數的是完整的組，不是物件。" : @"先數完整的組，再想一想；這裡不計分。"];
}
@end
