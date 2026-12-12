#import "HandwritingGuide.h"
#import "WordProblem.h"
#import "WrittenArithmetic.h"
#import "ArithmeticProblem.h"
#import "ChildUIKit.h"
#import <UIKit/UIGeometry.h>

static const CGFloat CellSize = 56;

static CGRect Cell(CGFloat right, NSUInteger place, CGFloat y, CGFloat height) {
    return CGRectMake(right - (place + 1) * CellSize, y, CellSize, height);
}

typedef struct {
    CGRect first;
    CGRect symbol;
    CGRect second;
    CGRect result;
} StoryRow;

@implementation HandwritingGuideStep
- (instancetype)initWithIdentifier:(NSString *)identifier option:(HandwritingGuideOptions)option
                             prompt:(NSString *)prompt target:(CGRect)target {
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _prompt = [prompt copy];
        _option = option;
        _targetRect = target;
    }
    return self;
}
- (BOOL)advancesOnTouch { return self.option != HandwritingGuideOptionReview; }
@end

@interface HandwritingGuideLabel ()
- (instancetype)initWithText:(NSString *)text rect:(CGRect)rect;
@end

@implementation HandwritingGuideLabel {
    CGRect _cell;
    CGPoint _origin;
    NSDictionary<NSAttributedStringKey, id> *_attributes;
}
- (instancetype)initWithText:(NSString *)text rect:(CGRect)rect {
    if (!(self = [super init])) return nil;
    _text = [text copy];
    _cell = rect;
    UIColor *ink = [ChildUI.brownText colorWithAlphaComponent:[text isEqualToString:@"?"] ? 0.24 : 0.85];
    CGSize measured;
    for (CGFloat size = MIN(44, rect.size.height * 0.72); ; size--) {
        UIFont *font = [ChildUI roundedMonoFontOfSize:size weight:UIFontWeightSemibold];
        _attributes = @{NSFontAttributeName:font, NSForegroundColorAttributeName:ink};
        measured = [_text sizeWithAttributes:_attributes];
        if (measured.width <= rect.size.width * 0.90 || size <= 10) break;
    }
    _origin = CGPointMake(CGRectGetMidX(rect) - measured.width * 0.5, CGRectGetMidY(rect) - measured.height * 0.5);
    return self;
}
- (void)drawWithinRect:(CGRect)rect {
    if (CGRectIntersectsRect(_cell, rect)) [_text drawAtPoint:_origin withAttributes:_attributes];
}
@end

typedef struct {
    NSUInteger first, count;
    CGFloat right, resultY, carryY;
} ColumnBand;

typedef struct {
    CGFloat y, height;
} BoxRow;

static void IncludeRect(CGSize *extent, CGRect rect) {
    extent->width = MAX(extent->width, CGRectGetMaxX(rect));
    extent->height = MAX(extent->height, CGRectGetMaxY(rect));
}

static void AppendRect(NSArray<NSValue *> *array, CGSize *extent, CGRect rect) {
    [(NSMutableArray *)array addObject:[NSValue valueWithCGRect:rect]];
    IncludeRect(extent, rect);
}

static NSString *CLGuidePlace(NSUInteger place) {
    return ArithmeticPlaceName(place) ?: @"左邊這一位";
}

@implementation HandwritingGuide {
    CGSize _extent;
}
- (instancetype)init {
    if (!(self = [super init])) return nil;
    _steps = [NSMutableArray array];
    _boxes = [NSMutableArray array];
    _rules = [NSMutableArray array];
    _labels = [NSMutableArray array];
    return self;
}
- (void)addText:(NSString *)text rect:(CGRect)rect {
    [(NSMutableArray *)_labels addObject:[[HandwritingGuideLabel alloc] initWithText:text rect:rect]];
    IncludeRect(&_extent, rect);
}
- (void)addBox:(CGRect)rect { AppendRect(_boxes, &_extent, rect); }
- (void)addRule:(CGRect)rect { AppendRect(_rules, &_extent, rect); }

- (void)addStep:(NSString *)identifier option:(HandwritingGuideOptions)option prompt:(NSString *)prompt rect:(CGRect)rect {
    HandwritingGuideStep *step = [[HandwritingGuideStep alloc] initWithIdentifier:identifier option:option
        prompt:prompt target:rect];
    [(NSMutableArray *)_steps addObject:step];
    IncludeRect(&_extent, rect);
}
- (void)addNumber:(NSUInteger)number right:(CGFloat)right y:(CGFloat)y {
    static NSString *const digits[] = {@"0", @"1", @"2", @"3", @"4", @"5", @"6", @"7", @"8", @"9"};
    NSUInteger place = 0;
    do {
        [self addText:digits[number % 10] rect:Cell(right, place++, y, CellSize)];
        number /= 10;
    } while (number);
}
- (void)addBoxRows:(const BoxRow *)rows count:(NSUInteger)count columns:(NSRange)columns
            anchor:(CGFloat)anchor rightAligned:(BOOL)rightAligned {
    for (NSUInteger place = columns.location; place < NSMaxRange(columns); place++) {
        CGFloat x = rightAligned ? anchor - (place + 1) * CellSize : anchor + place * CellSize;
        for (NSUInteger row = 0; row < count; row++) {
            [self addBox:CGRectMake(x, rows[row].y, CellSize, rows[row].height)];
        }
    }
}
- (void)addBand:(ColumnBand)band annotationLevels:(NSUInteger)levels {
    BoxRow rows[] = {{band.carryY, 40}, {band.carryY + 48, 40}, {band.resultY, CellSize}};
    rows[levels] = rows[2];
    [self addBoxRows:rows count:levels + 1 columns:NSMakeRange(band.first, band.count) anchor:band.right rightAligned:YES];
}
- (void)addOperatorAtX:(CGFloat)x y:(CGFloat)y ruleWidth:(CGFloat)width prompt:(NSString *)prompt {
    CGRect symbol = CGRectMake(x, y, CellSize, CellSize);
    [self addBox:symbol];
    if (width > 0) [self addRule:CGRectMake(x, y + 68, width, 0)];
    [self addStep:@"operator" option:HandwritingGuideOptionOperator prompt:prompt rect:symbol];
}
- (void)addReview:(NSString *)prompt rect:(CGRect)rect {
    [self addStep:@"review" option:HandwritingGuideOptionReview prompt:prompt rect:rect];
}
- (StoryRow)addStoryRowAtY:(CGFloat)y first:(NSString *)first second:(NSString *)second result:(NSString *)result {
    StoryRow row = {CGRectMake(24, y, 96, 56), CGRectMake(132, y, 56, 56),
                    CGRectMake(200, y, 96, 56), CGRectMake(352, y, 108, 56)};
    CGRect fields[] = {row.first, row.symbol, row.second, row.result};
    for (NSUInteger index = 0; index < 4; index++) [self addBox:fields[index]];
    if (first.length) [self addText:first rect:row.first];
    if (second.length) [self addText:second rect:row.second];
    if (result.length) [self addText:result rect:row.result];
    [self addText:@"=" rect:CGRectMake(308, y, 32, 56)];
    return row;
}
- (void)finishWithMinimumSize:(CGSize)minimumSize {
    NSParameterAssert(isfinite(minimumSize.width) && isfinite(minimumSize.height));
    NSParameterAssert(minimumSize.width >= 0 && minimumSize.height >= 0);
    _paperSize = CGSizeMake(MAX(minimumSize.width, _extent.width + 24),
                            MAX(minimumSize.height, _extent.height + 24));
    _steps = [_steps copy];
    _boxes = [_boxes copy];
    _rules = [_rules copy];
    _labels = [_labels copy];
}
- (void)addCarryStepsInBand:(ColumnBand)band prefix:(NSString *)prefix amounts:(NSUInteger *)amounts count:(NSUInteger)count
                multiplier:(NSInteger)multiplier scale:(NSInteger)scale style:(MultiplicationStyle)style {
    BOOL partialProduct = multiplier != NSNotFound;
    BOOL sumOfProducts = [prefix isEqualToString:@"multiplication.sum"];
    NSInteger carry = 0;
    for (NSUInteger place = 0; place < band.count; place++) {
        BOOL leading = place > 0;
        NSInteger value = 0;
        for (NSUInteger row = 0; row < count; row++) {
            leading &= amounts[row] == 0;
            value += amounts[row] % 10;
            amounts[row] /= 10;
        }
        if (leading && carry == 0) break;
        NSUInteger column = band.first + place;
        NSString *identifier = [NSString stringWithFormat:@"%@.column.%lu", prefix, (unsigned long)place];
        NSString *result = [identifier stringByAppendingString:@".result"];
        NSString *prompt;
        if (partialProduct && leading) {
            result = [prefix stringByAppendingString:@".leading"];
            prompt = @"把這一排最後的進位寫在這裡。";
        } else if (partialProduct && place == 0) {
            NSString *name = CLGuidePlace(multiplier);
            prompt = [NSString stringWithFormat:@"用乘數的%@，這一排從%@開始寫，把先乘得的這一位寫在亮框。", name, name];
        } else if (partialProduct) {
            prompt = carry ? @"用乘數的這一位往左乘，把進位一起算進去，再寫下這一位的結果。"
                : @"用乘數的這一位往左乘，把這一位的結果寫在亮框。";
        } else if (leading) {
            prompt = @"把最後的進位寫到這個答案格。";
        } else if (sumOfProducts && place == 0) {
            prompt = @"把各排的位數對齊，從個位開始相加，把這一位的結果寫在下面。";
        } else {
            NSString *withCarry = sumOfProducts ? @"算%@時，把進位一起算進去，再寫下這一位的結果。"
                : @"算%@時，把上方的進位一起算進去，再寫下這一位的結果。";
            prompt = [NSString stringWithFormat:carry ? withCarry : @"算%@，把算得的個位數寫在下面。", CLGuidePlace(place)];
        }
        [self addStep:result option:HandwritingGuideOptionCalculation prompt:prompt rect:Cell(band.right, column, band.resultY, CellSize)];
        carry = WrittenColumnForValue(value * scale, carry).carry;
        if (carry && place + 1 < band.count && style != MultiplicationStyleMental) {
            NSString *mark = partialProduct ? @"把進位記號寫在這一排左邊下一位的上方。"
                : [NSString stringWithFormat:@"把進位記號寫在%@上方。", CLGuidePlace(place + 1)];
            NSUInteger carryPlace = column + 1;
            if (style == MultiplicationStyleAbove && partialProduct) {
                carryPlace = place + 1;
                mark = @"把進位記號寫在被乘數左邊下一位的上方。";
            } else if (style == MultiplicationStyleBelow) {
                mark = @"把進位記號寫在這一排左邊下一位的下方。";
            }
            [self addStep:[identifier stringByAppendingString:@".carry"] option:HandwritingGuideOptionCarry prompt:mark
                rect:Cell(band.right, carryPlace, band.carryY, 40)];
        }
    }
}

- (void)addSubtractionOf:(NSInteger)first minus:(NSInteger)second band:(ColumnBand)band
                  prefix:(NSString *)prefix perColumn:(BOOL)perColumn {
    NSUInteger columns = perColumn ? band.count : ArithmeticDigitCount(first);
    NSInteger digits[columns], *working = digits;
    NSUInteger marks[columns], *annotationCounts = marks;
    for (NSUInteger place = 0; place < columns; place++, first /= 10) {
        working[place] = ArithmeticUnitsDigit(first);
        annotationCounts[place] = 0;
    }
    for (NSUInteger place = 0; place < columns; place++, second /= 10) {
        WrittenBorrowAcross(place, columns, WrittenColumnOrderUnitsFirst, ArithmeticUnitsDigit(second),
            ^NSInteger(NSInteger column) { return working[column]; }, ^(WrittenBorrow move) {
                CGRect donor = Cell(band.right, move.source, band.carryY + annotationCounts[move.source]++ * 48, 40);
                CGRect receiver = Cell(band.right, move.destination, band.carryY + annotationCounts[move.destination]++ * 48, 40);
                [self addStep:[NSString stringWithFormat:@"%@.borrow.%lu.%lu.lend", prefix, (unsigned long)place, (unsigned long)move.source]
                    option:HandwritingGuideOptionBorrow
                    prompt:[NSString stringWithFormat:@"在%@上方記下借出後的數；原來的數由你自己劃記。", CLGuidePlace(move.source)] rect:donor];
                working[move.source] = move.sourceValue;
                [self addStep:[NSString stringWithFormat:@"%@.borrow.%lu.%lu.receive", prefix, (unsigned long)place, (unsigned long)move.destination]
                    option:HandwritingGuideOptionBorrow
                    prompt:[NSString stringWithFormat:@"在%@上方記下借入後的數。", CLGuidePlace(move.destination)] rect:receiver];
                working[move.destination] = move.destinationValue;
            });
        if (perColumn) {
            CGRect result = Cell(band.right, place, band.resultY, CellSize);
            [self addStep:[NSString stringWithFormat:@"%@.column.%lu.result", prefix, (unsigned long)place]
                option:HandwritingGuideOptionCalculation
                prompt:[NSString stringWithFormat:@"算%@的差，把結果寫在下面。", CLGuidePlace(place)] rect:result];
        }
    }
}
+ (instancetype)guideWithNumber1:(NSInteger)a number2:(NSInteger)b operator:(NSString *)operatorSymbol minimumSize:(CGSize)minimumSize {
    return [self guideWithNumber1:a number2:b operator:operatorSymbol minimumSize:minimumSize style:MultiplicationStyleSol padZeros:NO];
}
+ (instancetype)guideWithNumber1:(NSInteger)a number2:(NSInteger)b operator:(NSString *)operatorSymbol
                     minimumSize:(CGSize)minimumSize style:(MultiplicationStyle)style padZeros:(BOOL)padZeros {
    ArithmeticOperation operation = ArithmeticOperationForSymbol(operatorSymbol);
    NSParameterAssert(a >= 0 && b >= 0 && operation != ArithmeticOperationUnknown);
    NSParameterAssert(operation != ArithmeticOperationSubtract || a >= b);
    NSParameterAssert(operation != ArithmeticOperationDivide || b > 0);
    HandwritingGuide *guide = [[self alloc] init];
    NSUInteger firstDigits = ArithmeticDigitCount(a), secondDigits = ArithmeticDigitCount(b);
    if (operation != ArithmeticOperationDivide) {
        BOOL addition = operation == ArithmeticOperationAdd, multiplication = operation == ArithmeticOperationMultiply;
        NSUInteger digits = MAX(firstDigits, secondDigits);
        NSUInteger columns = multiplication ? firstDigits + secondDigits : digits + addition;
        CGFloat right = MAX(24 + (columns + 1) * CellSize, minimumSize.width - 24);
        CGFloat firstY = multiplication ? 32 : addition ? 88 : 136;
        if (multiplication && style == MultiplicationStyleAbove) firstY += secondDigits * 48;
        CGFloat secondY = firstY + 64;
        CGFloat left = right - columns * CellSize;
        ColumnBand result = {0, columns, right, secondY + 80, 24};
        if (!multiplication) [guide addBand:result annotationLevels:addition ? 1 : 2];
        [guide addNumber:a right:right y:firstY];
        [guide addNumber:b right:right y:secondY];
        [guide addOperatorAtX:left - CellSize y:secondY ruleWidth:(columns + 1) * CellSize
            prompt:multiplication ? @"在亮框寫下乘法符號。" : @"在亮框寫下題目的運算符號。"];
        if (addition) {
            NSUInteger amounts[] = {a, b};
            [guide addCarryStepsInBand:result prefix:@"addition" amounts:amounts count:2 multiplier:NSNotFound scale:1 style:MultiplicationStyleSol];
        } else if (multiplication) {
            BOOL expanded = style == MultiplicationStyleExpanded;
            BOOL below = style == MultiplicationStyleBelow;
            NSUInteger rowsPerDigit = expanded ? firstDigits : 1;
            NSUInteger rowCount = secondDigits * rowsPerDigit;
            NSUInteger products[rowCount], multiplierDigits = b, multiplierWeight = 1;
            CGFloat nextY = secondY + 92;
            for (NSUInteger row = 0; row < secondDigits; row++, multiplierWeight *= 10, multiplierDigits /= 10) {
                NSUInteger multiplier = multiplierDigits % 10, digitsLeft = a, weight = multiplierWeight;
                for (NSUInteger place = 0; place < rowsPerDigit; place++, digitsLeft /= 10, weight *= 10) {
                    NSUInteger index = row * rowsPerDigit + place;
                    NSString *prefix = [NSString stringWithFormat:@"multiplication.row.%lu", (unsigned long)index];
                    NSUInteger operand = expanded ? digitsLeft % 10 : a;
                    products[index] = WrittenProductRowMake(operand, multiplier, weight).product;
                    ColumnBand product = {row + place, expanded ? 2 : firstDigits + 1, right, nextY, nextY};
                    if (style == MultiplicationStyleSol) product.resultY += 48;
                    if (below) product.carryY += 64;
                    if (style == MultiplicationStyleAbove) {
                        product.carryY = firstY - (row + 1) * 48;
                        BoxRow marks = {product.carryY, 40};
                        [guide addBoxRows:&marks count:1 columns:NSMakeRange(1, firstDigits) anchor:right rightAligned:YES];
                    }
                    [guide addBand:product annotationLevels:style == MultiplicationStyleSol || below];
                    if (padZeros) {
                        for (NSUInteger zero = 0; zero < product.first; zero++) {
                            CGRect cell = Cell(right, zero, product.resultY, CellSize);
                            [guide addBox:cell];
                            [guide addStep:[NSString stringWithFormat:@"%@.zero.%lu", prefix, (unsigned long)zero]
                                option:HandwritingGuideOptionCalculation prompt:@"先在這一位補 0，對齊這一排的位值。" rect:cell];
                        }
                    }
                    if (expanded) {
                        NSString *prompt = [NSString stringWithFormat:@"被乘數的%@乘以乘數的%@，先把積的個位數寫在%@。",
                            CLGuidePlace(place), CLGuidePlace(row), CLGuidePlace(product.first)];
                        [guide addStep:[prefix stringByAppendingString:@".product"] option:HandwritingGuideOptionCalculation
                            prompt:prompt rect:Cell(right, product.first, product.resultY, CellSize)];
                        if (operand * multiplier >= 10) {
                            [guide addStep:[prefix stringByAppendingString:@".leading"] option:HandwritingGuideOptionCalculation
                                prompt:@"把剛才乘得的十位數寫在左邊。" rect:Cell(right, product.first + 1, product.resultY, CellSize)];
                        }
                    } else {
                        [guide addCarryStepsInBand:product prefix:prefix amounts:&operand count:1 multiplier:row scale:multiplier style:style];
                    }
                    result.resultY = product.resultY;
                    nextY = below ? product.carryY + 64 : product.resultY + 80;
                }
            }
            if (rowCount > 1) {
                [guide addRule:CGRectMake(left, nextY, columns * CellSize, 0)];
                result.carryY = nextY + 20;
                result.resultY = result.carryY;
                if (below) result.carryY += 64;
                else if (style != MultiplicationStyleMental) result.resultY += 48;
                [guide addBand:result annotationLevels:style != MultiplicationStyleMental];
                [guide addCarryStepsInBand:result prefix:@"multiplication.sum" amounts:products
                    count:rowCount multiplier:NSNotFound scale:1 style:style];
            }
        } else {
            [guide addSubtractionOf:a minus:b band:result prefix:@"subtraction" perColumn:YES];
        }
        NSString *review = multiplication ? @"檢查每排起點和進位記號，再看看最後的結果。" : @"回看題目，檢查自己的數字、符號和記號。";
        if (multiplication && style == MultiplicationStyleMental) review = @"回想進位，檢查各位數的結果。";
        if (multiplication && style == MultiplicationStyleExpanded) review = @"檢查每排的位值和最後的結果。";
        [guide addReview:review rect:CGRectMake(left, result.resultY, columns * CellSize, CellSize)];
    } else {
        NSUInteger count = firstDigits;
        NSInteger scale = 1;
        for (NSUInteger place = 1; place < count; place++) scale *= 10;
        CGFloat divisorWidth = secondDigits * CellSize;
        CGFloat startX = 24 + divisorWidth + 16;
        CGFloat right = startX + count * CellSize;
        CGFloat quotientY = 32;
        CGFloat dividendY = 208;
        [guide addNumber:b right:24 + divisorWidth y:dividendY];
        [guide addNumber:a right:right y:dividendY];
        [guide addRule:CGRectMake(startX - 8, dividendY - 8, count * CellSize + 8, 0)];
        [guide addRule:CGRectMake(startX - 8, dividendY - 8, 0, CellSize + 16)];
        BoxRow quotients = {quotientY, CellSize};
        [guide addBoxRows:&quotients count:1 columns:NSMakeRange(0, count) anchor:startX rightAligned:NO];
        [guide addOperatorAtX:24 y:quotientY ruleWidth:0 prompt:@"在小框寫下題目的除法符號。"];
        NSUInteger index = 0;
        NSInteger current = a / scale;
        while (current < b && index + 1 < count) {
            index++;
            scale /= 10;
            current = current * 10 + ArithmeticUnitsDigit(a / scale);
        }
        for (NSUInteger stage = 0; index < count; index++, stage++) {
            NSString *prefix = [NSString stringWithFormat:@"division.stage.%lu", (unsigned long)stage];
            CGFloat inputY = dividendY + stage * 264;
            CGFloat productY = inputY + 80, differenceY = inputY + 264;
            CGFloat workingWidth = (index + 1) * CellSize;
            BoxRow working[] = {{inputY - 104, 40}, {inputY - 56, 40}, {productY, CellSize}, {differenceY, CellSize}};
            [guide addBoxRows:working count:4 columns:NSMakeRange(0, index + 1) anchor:startX rightAligned:NO];
            [guide addRule:CGRectMake(startX, productY + 68, workingWidth, 0)];
            CGRect quotient = CGRectMake(startX + index * CellSize, quotientY, CellSize, CellSize);
            [guide addStep:[prefix stringByAppendingString:@".quotient"]
                option:HandwritingGuideOptionCalculation
                prompt:stage > 0 && current < b ? @"這一位也要在商裡佔位，不要漏掉。" : @"看看目前這段數，寫下這一位的商。" rect:quotient];
            [guide addStep:[prefix stringByAppendingString:@".product"]
                option:HandwritingGuideOptionCalculation prompt:@"用剛寫的商乘除數，把乘得的數對齊寫在下面。"
                rect:CGRectMake(startX, productY, workingWidth, CellSize)];
            [guide addSubtractionOf:current minus:(current / b) * b
                band:(ColumnBand){0, index + 1, startX + workingWidth, differenceY, inputY - 104}
                prefix:prefix perColumn:NO];
            [guide addStep:[prefix stringByAppendingString:@".difference"]
                option:HandwritingGuideOptionCalculation prompt:@"用目前這段數減去剛才乘得的數，把剩下的數寫在下面。"
                rect:CGRectMake(startX, differenceY, workingWidth, CellSize)];
            if (index + 1 < count) {
                CGRect destination = CGRectMake(startX + workingWidth, differenceY, CellSize, CellSize);
                [guide addBox:destination];
                [guide addStep:[prefix stringByAppendingString:@".bring-down"]
                    option:HandwritingGuideOptionCalculation prompt:@"把被除數的下一位寫到這裡，和剩下的數接起來。" rect:destination];
                scale /= 10;
                current = (current % b) * 10 + ArithmeticUnitsDigit(a / scale);
            }
        }
        [guide addReview:@"檢查商有沒有漏位、餘數是否比除數小，再回看題目。"
            rect:CGRectMake(startX, quotientY, count * CellSize, CellSize)];
    }
    guide->_operatorLabel = [[HandwritingGuideLabel alloc] initWithText:ArithmeticOperatorGlyph(operatorSymbol)
        rect:guide.steps.firstObject.targetRect];
    [guide finishWithMinimumSize:minimumSize];
    return guide;
}
+ (instancetype)guideForWordProblem:(WordProblem *)word minimumSize:(CGSize)minimumSize {
    HandwritingGuide *guide = [[self alloc] init];
    CGFloat width = MAX(484, minimumSize.width);
    if (word.isFractionAnswer) {
        CGRect picture = CGRectMake(24, 32, 224, 280);
        CGRect numerator = CGRectMake(280, 56, 112, 64);
        CGRect denominator = CGRectMake(280, 160, 112, 64);
        [guide addBox:numerator];
        [guide addBox:denominator];
        [guide addRule:CGRectMake(272, 140, 128, 0)];
        [guide addStep:@"fraction.picture" option:HandwritingGuideOptionSetup prompt:@"先畫出一個整體，平均分好，再在圖上標出題目取了幾份。" rect:picture];
        [guide addStep:@"fraction.denominator" option:HandwritingGuideOptionCalculation prompt:@"把平均分成的份數寫在下面。" rect:denominator];
        [guide addStep:@"fraction.numerator" option:HandwritingGuideOptionCalculation prompt:@"把取到的份數寫在上面。" rect:numerator];
        [guide addReview:@"回看圖和分數，是否說明同一件事？" rect:numerator];
    } else {
        BOOL twoSteps = word.operator2 != nil;
        BOOL missingFirst = !twoSteps && (word.missingAddend || word.missingMinuend);
        BOOL missing = missingFirst || (!twoSteps && word.missingSubtrahend);
        CGRect unknown = CGRectZero;
        for (NSUInteger index = 0; index < (twoSteps ? 2 : 1); index++) {
            CGFloat y = 64 + index * 336;
            NSString *prefix = twoSteps ? [NSString stringWithFormat:@"story.row.%lu", (unsigned long)index] : @"story";
            if (twoSteps) [guide addText:index == 0 ? @"第一步" : @"第二步" rect:CGRectMake(24, y - 40, 112, 32)];
            StoryRow row = [guide addStoryRowAtY:y
                first:missingFirst ? @"?" : missing ? @(word.number1).stringValue : nil
                second:missingFirst ? @(word.missingAddend ? word.number2 : word.number1).stringValue : missing ? @"?" : nil
                result:missing ? @(word.missingAddend ? word.number1 : word.number2).stringValue : nil];
            unknown = missingFirst ? row.first : missing ? row.second : row.result;
            if (!missing) {
                NSString *firstPrompt = twoSteps
                    ? (index == 0 ? @"把第一步要用的數量寫在這裡。" : @"把自己算出的結果帶到第二步。")
                    : @"把題目給的數量寫在這個大框裡。";
                [guide addStep:[prefix stringByAppendingString:@".first"] option:HandwritingGuideOptionSetup
                    prompt:firstPrompt rect:row.first];
                [guide addStep:[prefix stringByAppendingString:@".second"] option:HandwritingGuideOptionSetup
                    prompt:twoSteps ? @"把這一步還需要的數量寫在這裡。" : @"想想還需要哪個數量或換算關係，寫在這裡。" rect:row.second];
            }
            [guide addStep:[prefix stringByAppendingString:@".operator"] option:HandwritingGuideOptionOperator
                prompt:twoSteps ? @"想想這一步的數量關係，寫下運算符號。" : @"想想數量的關係，在小框寫下運算符號。" rect:row.symbol];
            [guide addStep:[prefix stringByAppendingString:@".work"] option:HandwritingGuideOptionCalculation
                prompt:twoSteps ? @"在這裡計算或畫圖，也可以另開計算紙。" : @"在空白處計算或畫圖，也可以另開計算紙。"
                rect:CGRectMake(24, twoSteps ? y + 80 : 160, width - 48, twoSteps ? 176 : 200)];
            NSString *result = twoSteps ? @"把自己算出的結果寫進這一步的答案框。"
                : missing ? @"把題目問的數量寫在問號的位置。" : @"把題目問的數量寫在答案框裡。";
            [guide addStep:[prefix stringByAppendingString:@".result"] option:HandwritingGuideOptionCalculation prompt:result rect:unknown];
        }
        [guide addReview:twoSteps ? @"回看兩個步驟，最後的結果有回答題目的問題嗎？" : @"回看題目和單位，是否回答了題目的問題？" rect:unknown];
    }
    [guide finishWithMinimumSize:minimumSize];
    return guide;
}
@end
