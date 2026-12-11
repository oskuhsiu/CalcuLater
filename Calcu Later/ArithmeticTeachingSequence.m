#import "ArithmeticTeachingSequence.h"
#import "WrittenArithmetic.h"

static const NSInteger MaximumTeachingValue = 99999;

typedef struct {
    NSArray<NSNumber *> *first, *second, *working, *carry;
    NSArray *visible;
    NSMutableArray<ArithmeticTeachingStep *> *steps;
} ArithmeticBoardState;

@interface ArithmeticTeachingStep ()
@property (nonatomic, copy, readwrite) NSString *prompt;
@property (nonatomic, copy, readwrite, nullable) NSNumber *expectedAnswer;
@property (nonatomic, readwrite) NSInteger sourceColumn;
@property (nonatomic, readwrite) NSInteger destinationColumn;
@property (nonatomic, copy, readwrite, nullable) NSNumber *columnValue;
- (instancetype)initWithKind:(ArithmeticTeachingStepKind)kind title:(NSString *)title explanation:(NSString *)explanation
                     column:(NSInteger)column board:(const ArithmeticBoardState *)board;
@end

@implementation ArithmeticTeachingStep
- (instancetype)initWithKind:(ArithmeticTeachingStepKind)kind title:(NSString *)title explanation:(NSString *)explanation
                     column:(NSInteger)column board:(const ArithmeticBoardState *)board {
    if ((self = [super init])) {
        _kind = kind;
        _title = [title copy];
        _explanation = [explanation copy];
        _prompt = @"";
        _activeColumn = column;
        _sourceColumn = _destinationColumn = NSNotFound;
        _firstDigits = board->first;
        _secondDigits = board->second;
        _workingDigits = board->working;
        _workingDigitsBefore = board->steps.lastObject.workingDigits ?: _workingDigits;
        _carryDigits = board->carry;
        _visibleAnswerDigits = board->visible;
    }
    return self;
}
@end

static ArithmeticTeachingStep *AppendStep(ArithmeticBoardState *board, ArithmeticTeachingStepKind kind,
                                          NSString *title, NSString *explanation, NSInteger column) {
    ArithmeticTeachingStep *step = [[ArithmeticTeachingStep alloc] initWithKind:kind title:title explanation:explanation
        column:column board:board];
    [board->steps addObject:step];
    return step;
}

static NSArray *ReplacingColumn(NSArray *digits, NSInteger column, NSNumber *value) {
    if ([digits[column] isEqual:value]) return digits;
    NSMutableArray *updated = [digits mutableCopy];
    updated[column] = value;
    return [updated copy];
}

static void ExchangeColumns(ArithmeticBoardState *board, NSInteger source, NSInteger destination,
                            NSInteger sourceValue, NSInteger destinationValue) {
    NSMutableArray<NSNumber *> *working = [board->working mutableCopy];
    working[source] = @(sourceValue);
    working[destination] = @(destinationValue);
    board->working = [working copy];
}

static NSInteger AddColumn(ArithmeticBoardState *board, NSInteger column, NSString *place, NSString *unit) {
    NSInteger first = board->first[column].integerValue;
    NSInteger second = board->second[column].integerValue;
    NSInteger carry = board->carry[column].integerValue;
    WrittenColumn facts = WrittenColumnForValue(first + second, carry);
    long sum = (long)facts.total;
    NSString *expression = carry > 0
        ? [NSString stringWithFormat:@"%ld + %ld + %ld", (long)first, (long)second, (long)carry]
        : [NSString stringWithFormat:@"%ld + %ld", (long)first, (long)second];
    NSString *explanation = carry > 0
        ? [NSString stringWithFormat:@"來看%@。把兩個數和剛才換來的 %ld 個%@合在一起。", place, (long)carry, unit]
        : [NSString stringWithFormat:@"來看%@。把這一欄的兩個數合在一起。", place];
    ArithmeticTeachingStep *prediction = AppendStep(board, ArithmeticTeachingStepKindPrediction, @"先想一想", explanation, column);
    prediction.prompt = [NSString stringWithFormat:@"%@：%@，一共有幾個%@？", place, expression, unit];
    prediction.expectedAnswer = @(sum);

    board->working = ReplacingColumn(board->working, column, @(sum));
    board->carry = ReplacingColumn(board->carry, column, @0);
    ArithmeticTeachingStep *calculation = AppendStep(board, ArithmeticTeachingStepKindColumnCalculation,
        [NSString stringWithFormat:@"合起來看%@", place],
        [NSString stringWithFormat:@"%@ = %ld，這裡共有 %ld 個%@。", expression, sum, sum, unit], column);
    calculation.columnValue = @(sum);

    if (facts.carry) {
        NSInteger destination = column - 1;
        NSInteger nextPlace = (NSInteger)board->first.count - 1 - destination;
        ExchangeColumns(board, column, destination, facts.digit, board->working[destination].integerValue + facts.carry);
        board->carry = ReplacingColumn(board->carry, destination, @(facts.carry));
        ArithmeticTeachingStep *exchange = AppendStep(board, ArithmeticTeachingStepKindRegroup, @"滿十，交換一次",
            [NSString stringWithFormat:@"把 10 個%@換成 1 個%@，移到%@；%@留下 %ld 個%@。數量沒有變。",
                unit, ArithmeticUnitName(nextPlace), ArithmeticPlaceName(nextPlace), place, (long)facts.digit, unit], column);
        exchange.sourceColumn = column;
        exchange.destinationColumn = destination;
    }
    return facts.digit;
}

static NSInteger SubtractColumn(ArithmeticBoardState *board, NSInteger column, NSString *place, NSString *unit) {
    NSInteger second = board->second[column].integerValue;
    NSInteger width = board->first.count;
    WrittenBorrowAcross(column, width, WrittenColumnOrderUnitsLast, second,
        ^NSInteger(NSInteger index) { return board->working[index].integerValue; }, ^(WrittenBorrow move) {
            NSInteger source = move.source, destination = move.destination;
            NSInteger sourcePlace = width - 1 - source, destinationPlace = width - 1 - destination;
            NSString *sourceUnit = ArithmeticUnitName(sourcePlace), *destinationUnit = ArithmeticUnitName(destinationPlace);
            NSString *sourceName = ArithmeticPlaceName(sourcePlace), *destinationName = ArithmeticPlaceName(destinationPlace);
            ArithmeticTeachingStep *prediction = AppendStep(board, ArithmeticTeachingStepKindPrediction, @"不夠減，先交換",
                [NSString stringWithFormat:@"%@的數量不夠減，先從%@換到%@。", place, sourceName, destinationName], destination);
            prediction.prompt = [NSString stringWithFormat:@"1 個%@可以換成幾個%@？", sourceUnit, destinationUnit];
            prediction.expectedAnswer = @10;

            ExchangeColumns(board, source, destination, move.sourceValue, move.destinationValue);
            ArithmeticTeachingStep *exchange = AppendStep(board, ArithmeticTeachingStepKindRegroup, @"拆開一組，數量不變",
                [NSString stringWithFormat:@"1 個%@換成 10 個%@。%@剩 %ld 個%@，%@現在有 %ld 個%@。",
                    sourceUnit, destinationUnit, sourceName, (long)move.sourceValue, sourceUnit,
                    destinationName, (long)move.destinationValue, destinationUnit], destination);
            exchange.sourceColumn = source;
            exchange.destinationColumn = destination;
        });
    long first = board->working[column].longValue;
    long difference = first - (long)second;
    ArithmeticTeachingStep *prediction = AppendStep(board, ArithmeticTeachingStepKindPrediction, @"現在試著減一減",
        [NSString stringWithFormat:@"%@現在有 %ld 個%@，拿走 %ld 個%@。", place, first, unit, (long)second, unit], column);
    prediction.prompt = [NSString stringWithFormat:@"%ld − %ld，還剩幾個%@？", first, (long)second, unit];
    prediction.expectedAnswer = @(difference);
    ArithmeticTeachingStep *calculation = AppendStep(board, ArithmeticTeachingStepKindColumnCalculation,
        [NSString stringWithFormat:@"算出%@", place],
        [NSString stringWithFormat:@"%ld − %ld = %ld，還剩 %ld 個%@。", first, (long)second, difference, difference, unit], column);
    calculation.columnValue = @(difference);
    return difference;
}

static NSArray<ArithmeticTeachingStep *> *BuildSteps(ArithmeticProblem *problem, NSInteger width, NSInteger answerStart, BOOL addition) {
    NSMutableArray *hidden = [NSMutableArray arrayWithCapacity:width];
    for (NSInteger index = 0; index < width; index++) [hidden addObject:NSNull.null];
    ArithmeticBoardState board = {
        .first = ArithmeticDigits(problem.number1, width, NO),
        .second = ArithmeticDigits(problem.number2, width, NO),
        .carry = ArithmeticDigits(0, width, NO),
        .visible = [hidden copy],
        .steps = [NSMutableArray array]
    };
    board.working = board.first;
    AppendStep(&board, ArithmeticTeachingStepKindAlignment, @"先把位值對齊",
        @"個位對個位、十位對十位，從最右邊的個位開始。空白的位置當作 0。", NSNotFound);
    for (NSInteger column = width - 1; column >= 0; column--) {
        NSInteger placeIndex = width - 1 - column;
        NSString *place = ArithmeticPlaceName(placeIndex), *unit = ArithmeticUnitName(placeIndex);
        NSInteger value = addition ? AddColumn(&board, column, place, unit) : SubtractColumn(&board, column, place, unit);
        BOOL leadingZero = column < answerStart;
        if (!leadingZero) board.visible = ReplacingColumn(board.visible, column, @(value));
        NSString *explanation = leadingZero
            ? @"這一欄是 0。答案最左邊多出來的 0 不用寫，其他數字的位置不變。"
            : [NSString stringWithFormat:@"在答案的%@寫 %ld；其他還沒算的位，先留空。", place, (long)value];
        AppendStep(&board, ArithmeticTeachingStepKindWriteAnswer, @"把這一位寫下來", explanation, column).columnValue = @(value);
    }
    NSString *equation = ArithmeticEquation(problem.number1, problem.operatorSymbol, problem.number2, @(problem.answer).stringValue);
    AppendStep(&board, ArithmeticTeachingStepKindCompletion, @"把每一位連起來",
        [equation stringByAppendingString:@"。從個位開始，逐位算完，再把每一位連起來。可以回到題目，也可以重看。"], NSNotFound);
    return [board.steps copy];
}

@implementation ArithmeticTeachingSequence {
    ArithmeticProblem *_storedProblem;
}

- (instancetype)initPrivate {
    if ((self = [super init])) {
        _steps = @[];
        _firstOperandStartColumn = _secondOperandStartColumn = _answerStartColumn = NSNotFound;
    }
    return self;
}

- (ArithmeticProblem *)problem { return [_storedProblem copy]; }

+ (instancetype)sequenceForProblem:(ArithmeticProblem *)problem {
    ArithmeticTeachingSequence *sequence = [[self alloc] initPrivate];
    ArithmeticProblem *snapshot = [problem copy] ?: [[ArithmeticProblem alloc] initWithNumber1:0 number2:0 operator:@"" answer:0];
    sequence->_storedProblem = snapshot;
    if ([snapshot.operatorSymbol isEqualToString:@"−"]) snapshot.operatorSymbol = @"-";
    NSInteger first = snapshot.number1, second = snapshot.number2, answer = snapshot.answer;
    if (!problem || snapshot.isMultiStep || first < 0 || first > MaximumTeachingValue ||
        second < 0 || second > MaximumTeachingValue || answer < 0 || answer > MaximumTeachingValue) return sequence;

    ArithmeticOperation operation = ArithmeticOperationForSymbol(snapshot.operatorSymbol);
    if (operation != ArithmeticOperationAdd && operation != ArithmeticOperationSubtract) return sequence;
    BOOL addition = operation == ArithmeticOperationAdd;
    if ((addition ? first + second : first - second) != answer) return sequence;

    NSInteger firstWidth = ArithmeticDigitCount(first), secondWidth = ArithmeticDigitCount(second);
    NSInteger answerWidth = ArithmeticDigitCount(answer);
    NSInteger width = MAX(firstWidth, MAX(secondWidth, answerWidth));
    sequence->_columnCount = width;
    sequence->_firstOperandStartColumn = width - firstWidth;
    sequence->_secondOperandStartColumn = width - secondWidth;
    sequence->_answerStartColumn = width - answerWidth;
    sequence->_steps = BuildSteps(snapshot, width, sequence->_answerStartColumn, addition);
    sequence->_valid = YES;
    return sequence;
}
@end
