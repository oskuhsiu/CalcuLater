#import "HandwritingGuide.h"
#import "WordProblem.h"
#import <UIKit/UIKit.h>

@interface HandwritingGuideStep ()
@property (nonatomic, copy, readwrite) NSString *identifier;
@property (nonatomic, copy, readwrite) NSString *prompt;
@property (nonatomic, readwrite) HandwritingGuideOptions option;
@property (nonatomic, readwrite) CGRect targetRect;
@property (nonatomic, readwrite) BOOL advancesOnTouch;
@end
@implementation HandwritingGuideStep
@end

@interface HandwritingGuide ()
@property (nonatomic, readwrite) CGSize paperSize;
@property (nonatomic, copy, readwrite) NSArray<HandwritingGuideStep *> *steps;
@property (nonatomic, copy, readwrite) NSArray<NSValue *> *boxes;
@property (nonatomic, copy, readwrite) NSArray<NSValue *> *rules;
@property (nonatomic, copy, readwrite) NSArray<NSString *> *texts;
@property (nonatomic, copy, readwrite) NSArray<NSValue *> *textRects;
@property (nonatomic, strong) NSMutableArray<HandwritingGuideStep *> *buildingSteps;
@property (nonatomic, strong) NSMutableArray<NSValue *> *buildingBoxes;
@property (nonatomic, strong) NSMutableArray<NSValue *> *buildingRules;
@property (nonatomic, strong) NSMutableArray<NSString *> *buildingTexts;
@property (nonatomic, strong) NSMutableArray<NSValue *> *buildingTextRects;
@property (nonatomic) CGFloat maximumX;
@property (nonatomic) CGFloat maximumY;
@end

static NSArray<NSNumber *> *CLGuideDigits(NSInteger number) {
    NSMutableArray<NSNumber *> *digits = [NSMutableArray array];
    do {
        [digits addObject:@(number % 10)];
        number /= 10;
    } while (number);
    return digits;
}

static NSString *CLGuidePlace(NSUInteger place) {
    NSArray<NSString *> *names = @[@"個位", @"十位", @"百位", @"千位", @"萬位", @"十萬位", @"百萬位", @"千萬位", @"億位", @"十億位", @"百億位", @"千億位"];
    return place < names.count ? names[place] : @"左邊這一位";
}

@implementation HandwritingGuide
- (instancetype)init {
    self = [super init];
    if (self) {
        _buildingSteps = [NSMutableArray array];
        _buildingBoxes = [NSMutableArray array];
        _buildingRules = [NSMutableArray array];
        _buildingTexts = [NSMutableArray array];
        _buildingTextRects = [NSMutableArray array];
    }
    return self;
}
- (void)includeRect:(CGRect)rect {
    self.maximumX = MAX(self.maximumX, CGRectGetMaxX(rect));
    self.maximumY = MAX(self.maximumY, CGRectGetMaxY(rect));
}
- (void)addText:(NSString *)text rect:(CGRect)rect {
    [self.buildingTexts addObject:text];
    [self.buildingTextRects addObject:[NSValue valueWithCGRect:rect]];
    [self includeRect:rect];
}
- (void)addBox:(CGRect)rect text:(NSString *)text {
    [self.buildingBoxes addObject:[NSValue valueWithCGRect:rect]];
    [self includeRect:rect];
    if (text.length) [self addText:text rect:rect];
}
- (void)addRule:(CGRect)rect {
    [self.buildingRules addObject:[NSValue valueWithCGRect:rect]];
    [self includeRect:rect];
}
- (void)addStep:(NSString *)identifier option:(HandwritingGuideOptions)option prompt:(NSString *)prompt rect:(CGRect)rect {
    HandwritingGuideStep *step = [[HandwritingGuideStep alloc] init];
    step.identifier = identifier;
    step.option = option;
    step.prompt = prompt;
    step.targetRect = rect;
    step.advancesOnTouch = option != HandwritingGuideOptionReview;
    [self.buildingSteps addObject:step];
    [self includeRect:rect];
}
- (void)addNumber:(NSInteger)number right:(CGFloat)right y:(CGFloat)y cell:(CGFloat)cell {
    NSArray<NSNumber *> *digits = CLGuideDigits(number);
    for (NSUInteger place = 0; place < digits.count; place++) {
        [self addText:digits[place].stringValue rect:CGRectMake(right - (place + 1) * cell, y, cell, cell)];
    }
}
- (void)finishWithMinimumSize:(CGSize)minimumSize {
    NSParameterAssert(isfinite(minimumSize.width) && isfinite(minimumSize.height));
    NSParameterAssert(minimumSize.width >= 0 && minimumSize.height >= 0);
    self.paperSize = CGSizeMake(MAX(MAX(320, minimumSize.width), self.maximumX + 24),
                                MAX(MAX(360, minimumSize.height), self.maximumY + 120));
    self.steps = self.buildingSteps;
    self.boxes = self.buildingBoxes;
    self.rules = self.buildingRules;
    self.texts = self.buildingTexts;
    self.textRects = self.buildingTextRects;
    self.buildingSteps = nil;
    self.buildingBoxes = nil;
    self.buildingRules = nil;
    self.buildingTexts = nil;
    self.buildingTextRects = nil;
}
- (void)addSumOfRows:(NSArray<NSNumber *> *)numbers prefix:(NSString *)prefix right:(CGFloat)right
            resultY:(CGFloat)resultY carryY:(CGFloat)carryY columns:(NSUInteger)columns cell:(CGFloat)cell {
    NSInteger carry = 0;
    NSInteger divisor = 1;
    NSUInteger valueDigits = 1;
    for (NSNumber *number in numbers) valueDigits = MAX(valueDigits, CLGuideDigits(number.integerValue).count);
    for (NSUInteger place = 0; place < columns; place++) {
        CGRect result = CGRectMake(right - (place + 1) * cell, resultY, cell, cell);
        if (place >= valueDigits && carry == 0) break;
        BOOL incomingCarry = carry > 0;
        NSInteger total = carry;
        for (NSNumber *number in numbers) total += (number.integerValue / divisor) % 10;
        NSString *prompt;
        if (place >= valueDigits) prompt = @"把最後的進位寫到這個答案格。";
        else if (place == 0 && [prefix isEqualToString:@"multiplication.sum"]) prompt = @"把各排的位數對齊，從個位開始相加，把這一位的結果寫在下面。";
        else if (incomingCarry) prompt = [NSString stringWithFormat:@"算%@時，把上方的進位一起算進去，再寫下這一位的結果。", CLGuidePlace(place)];
        else prompt = [NSString stringWithFormat:@"算%@，把算得的個位數寫在下面。", CLGuidePlace(place)];
        [self addStep:[NSString stringWithFormat:@"%@.column.%lu.result", prefix, (unsigned long)place]
            option:HandwritingGuideOptionCalculation prompt:prompt rect:result];
        carry = total / 10;
        if (carry > 0 && place + 1 < columns) {
            CGRect outgoing = CGRectMake(right - (place + 2) * cell, carryY, cell, 40);
            [self addStep:[NSString stringWithFormat:@"%@.column.%lu.carry", prefix, (unsigned long)place]
                option:HandwritingGuideOptionCarry
                prompt:[NSString stringWithFormat:@"把進位記號寫在%@上方。", CLGuidePlace(place + 1)] rect:outgoing];
        }
        divisor *= 10;
    }
}
- (void)addSubtractionOf:(NSInteger)first minus:(NSInteger)second columns:(NSUInteger)columns
                   right:(CGFloat)right resultY:(CGFloat)resultY annotationY:(CGFloat)annotationY
                  prefix:(NSString *)prefix cell:(CGFloat)cell perColumn:(BOOL)perColumn {
    NSArray<NSNumber *> *firstDigits = CLGuideDigits(first);
    NSArray<NSNumber *> *secondDigits = CLGuideDigits(second);
    NSMutableArray<NSNumber *> *working = [NSMutableArray arrayWithCapacity:columns];
    NSMutableArray<NSNumber *> *annotationCounts = [NSMutableArray arrayWithCapacity:columns];
    for (NSUInteger place = 0; place < columns; place++) {
        [working addObject:place < firstDigits.count ? firstDigits[place] : @0];
        [annotationCounts addObject:@0];
    }
    for (NSUInteger place = 0; place < columns; place++) {
        NSInteger subtract = place < secondDigits.count ? secondDigits[place].integerValue : 0;
        if (working[place].integerValue < subtract) {
            NSUInteger lender = place + 1;
            while (working[lender].integerValue == 0) lender++;
            for (NSUInteger source = lender; source > place; source--) {
                CGFloat sourceX = right - (source + 1) * cell;
                CGFloat destinationX = right - source * cell;
                NSUInteger donorTier = annotationCounts[source].unsignedIntegerValue;
                NSUInteger receiverTier = annotationCounts[source - 1].unsignedIntegerValue;
                CGRect donor = CGRectMake(sourceX, annotationY + donorTier * 48, cell, 40);
                CGRect receiver = CGRectMake(destinationX, annotationY + receiverTier * 48, cell, 40);
                annotationCounts[source] = @(donorTier + 1);
                annotationCounts[source - 1] = @(receiverTier + 1);
                [self addStep:[NSString stringWithFormat:@"%@.borrow.%lu.%lu.lend", prefix, (unsigned long)place, (unsigned long)source]
                    option:HandwritingGuideOptionBorrow
                    prompt:[NSString stringWithFormat:@"在%@上方記下借出後的數；原來的數由你自己劃記。", CLGuidePlace(source)] rect:donor];
                working[source] = @(working[source].integerValue - 1);
                [self addStep:[NSString stringWithFormat:@"%@.borrow.%lu.%lu.receive", prefix, (unsigned long)place, (unsigned long)(source - 1)]
                    option:HandwritingGuideOptionBorrow
                    prompt:[NSString stringWithFormat:@"在%@上方記下借入後的數。", CLGuidePlace(source - 1)] rect:receiver];
                working[source - 1] = @(working[source - 1].integerValue + 10);
            }
        }
        if (perColumn) {
            CGRect result = CGRectMake(right - (place + 1) * cell, resultY, cell, cell);
            [self addStep:[NSString stringWithFormat:@"%@.column.%lu.result", prefix, (unsigned long)place]
                option:HandwritingGuideOptionCalculation
                prompt:[NSString stringWithFormat:@"算%@的差，把結果寫在下面。", CLGuidePlace(place)] rect:result];
        }
    }
}
+ (instancetype)guideWithNumber1:(NSInteger)a number2:(NSInteger)b operator:(NSString *)operatorSymbol minimumSize:(CGSize)minimumSize {
    NSParameterAssert(a >= 0 && b >= 0);
    NSString *op = [operatorSymbol isEqualToString:@"−"] ? @"-" : operatorSymbol;
    NSParameterAssert(([@[@"+", @"-", @"×", @"÷"] containsObject:op]));
    NSParameterAssert(![op isEqualToString:@"-"] || a >= b);
    NSParameterAssert(![op isEqualToString:@"÷"] || b > 0);
    HandwritingGuide *guide = [[self alloc] init];
    CGFloat cell = 56;
    NSArray<NSNumber *> *digitsA = CLGuideDigits(a);
    NSArray<NSNumber *> *digitsB = CLGuideDigits(b);
    if ([op isEqualToString:@"+"] || [op isEqualToString:@"-"]) {
        BOOL addition = [op isEqualToString:@"+"];
        NSUInteger digits = MAX(digitsA.count, digitsB.count);
        NSUInteger columns = addition ? digits + 1 : digits;
        CGFloat right = MAX(24 + (columns + 1) * cell, minimumSize.width - 24);
        CGFloat firstY = addition ? 88 : 136;
        CGFloat secondY = firstY + 64;
        CGFloat resultY = secondY + 80;
        CGFloat gridLeft = right - columns * cell;
        for (NSUInteger place = 0; place < columns; place++) {
            CGFloat x = right - (place + 1) * cell;
            [guide addBox:CGRectMake(x, 24, cell, 40) text:@""];
            if (!addition) [guide addBox:CGRectMake(x, 72, cell, 40) text:@""];
            [guide addBox:CGRectMake(x, resultY, cell, cell) text:@""];
        }
        [guide addNumber:a right:right y:firstY cell:cell];
        [guide addNumber:b right:right y:secondY cell:cell];
        CGRect symbol = CGRectMake(gridLeft - cell, secondY, cell, cell);
        [guide addBox:symbol text:@""];
        [guide addRule:CGRectMake(gridLeft - cell, secondY + 68, (columns + 1) * cell, 0)];
        [guide addStep:@"operator" option:HandwritingGuideOptionOperator prompt:@"在亮框寫下題目的運算符號。" rect:symbol];
        if (addition) {
            [guide addSumOfRows:@[@(a), @(b)] prefix:@"addition" right:right resultY:resultY carryY:24 columns:columns cell:cell];
        } else {
            [guide addSubtractionOf:a minus:b columns:digits right:right resultY:resultY annotationY:24
                prefix:@"subtraction" cell:cell perColumn:YES];
        }
        [guide addStep:@"review" option:HandwritingGuideOptionReview prompt:@"回看題目，檢查自己的數字、符號和記號。"
            rect:CGRectMake(gridLeft, resultY, columns * cell, cell)];
    } else if ([op isEqualToString:@"×"]) {
        NSUInteger columns = digitsA.count + digitsB.count;
        CGFloat right = MAX(24 + (columns + 1) * cell, minimumSize.width - 24);
        CGFloat left = right - columns * cell;
        [guide addNumber:a right:right y:32 cell:cell];
        [guide addNumber:b right:right y:96 cell:cell];
        CGRect symbol = CGRectMake(left - cell, 96, cell, cell);
        [guide addBox:symbol text:@""];
        [guide addRule:CGRectMake(left - cell, 164, (columns + 1) * cell, 0)];
        [guide addStep:@"operator" option:HandwritingGuideOptionOperator prompt:@"在亮框寫下乘法符號。" rect:symbol];
        NSMutableArray<NSNumber *> *partialValues = [NSMutableArray array];
        NSInteger shift = 1;
        for (NSUInteger row = 0; row < digitsB.count; row++) {
            CGFloat carryY = 188 + row * 128;
            CGFloat resultY = carryY + 48;
            for (NSUInteger place = row; place < row + digitsA.count + 1; place++) {
                CGFloat x = right - (place + 1) * cell;
                [guide addBox:CGRectMake(x, carryY, cell, 40) text:@""];
                [guide addBox:CGRectMake(x, resultY, cell, cell) text:@""];
            }
            NSInteger carry = 0;
            for (NSUInteger place = 0; place < digitsA.count; place++) {
                CGFloat x = right - (row + place + 1) * cell;
                BOOL incomingCarry = carry > 0;
                NSInteger total = digitsA[place].integerValue * digitsB[row].integerValue + carry;
                NSString *prompt;
                if (place == 0) prompt = [NSString stringWithFormat:@"用乘數的%@，這一排從%@開始寫，把先乘得的這一位寫在亮框。", CLGuidePlace(row), CLGuidePlace(row)];
                else if (incomingCarry) prompt = @"用乘數的這一位往左乘，把上方的進位一起算進去，再寫下這一位的結果。";
                else prompt = @"用乘數的這一位往左乘，把這一位的結果寫在亮框。";
                [guide addStep:[NSString stringWithFormat:@"multiplication.row.%lu.column.%lu.result", (unsigned long)row, (unsigned long)place]
                    option:HandwritingGuideOptionCalculation prompt:prompt rect:CGRectMake(x, resultY, cell, cell)];
                carry = total / 10;
                if (carry > 0) {
                    [guide addStep:[NSString stringWithFormat:@"multiplication.row.%lu.column.%lu.carry", (unsigned long)row, (unsigned long)place]
                        option:HandwritingGuideOptionCarry prompt:@"把進位記號寫在這一排左邊下一位的上方。"
                        rect:CGRectMake(x - cell, carryY, cell, 40)];
                }
            }
            if (carry > 0) {
                [guide addStep:[NSString stringWithFormat:@"multiplication.row.%lu.leading", (unsigned long)row]
                    option:HandwritingGuideOptionCalculation prompt:@"把這一排最後的進位寫在這裡。"
                    rect:CGRectMake(right - (row + digitsA.count + 1) * cell, resultY, cell, cell)];
            }
            [partialValues addObject:@(a * digitsB[row].integerValue * shift)];
            shift *= 10;
        }
        CGFloat lastResultY = 236 + (digitsB.count - 1) * 128;
        if (digitsB.count > 1) {
            CGFloat carryY = lastResultY + 100;
            CGFloat finalY = carryY + 48;
            [guide addRule:CGRectMake(left, lastResultY + 80, columns * cell, 0)];
            for (NSUInteger place = 0; place < columns; place++) {
                CGFloat x = right - (place + 1) * cell;
                [guide addBox:CGRectMake(x, carryY, cell, 40) text:@""];
                [guide addBox:CGRectMake(x, finalY, cell, cell) text:@""];
            }
            [guide addSumOfRows:partialValues prefix:@"multiplication.sum" right:right resultY:finalY carryY:carryY columns:columns cell:cell];
            lastResultY = finalY;
        }
        [guide addStep:@"review" option:HandwritingGuideOptionReview prompt:@"檢查每排起點和進位記號，再看看最後的結果。"
            rect:CGRectMake(left, lastResultY, columns * cell, cell)];
    } else {
        NSString *dividend = [@(a) stringValue];
        NSUInteger count = dividend.length;
        CGFloat divisorWidth = digitsB.count * cell;
        CGFloat startX = 24 + divisorWidth + 16;
        CGFloat right = startX + count * cell;
        CGFloat quotientY = 32;
        CGFloat dividendY = 208;
        [guide addNumber:b right:24 + divisorWidth y:dividendY cell:cell];
        [guide addNumber:a right:right y:dividendY cell:cell];
        [guide addRule:CGRectMake(startX - 8, dividendY - 8, count * cell + 8, 0)];
        [guide addRule:CGRectMake(startX - 8, dividendY - 8, 0, cell + 16)];
        for (NSUInteger index = 0; index < count; index++) [guide addBox:CGRectMake(startX + index * cell, quotientY, cell, cell) text:@""];
        CGRect symbol = CGRectMake(24, 32, cell, cell);
        [guide addBox:symbol text:@""];
        [guide addStep:@"operator" option:HandwritingGuideOptionOperator prompt:@"在小框寫下題目的除法符號。" rect:symbol];
        NSUInteger prefixLength = 1;
        NSInteger current = [[dividend substringToIndex:1] integerValue];
        while (current < b && prefixLength < count) {
            prefixLength++;
            current = [[dividend substringToIndex:prefixLength] integerValue];
        }
        NSUInteger stage = 0;
        for (NSUInteger index = prefixLength - 1; index < count; index++, stage++) {
            CGFloat inputY = dividendY + stage * 264;
            CGFloat productY = inputY + 80;
            CGFloat differenceY = inputY + 264;
            for (NSUInteger column = 0; column <= index; column++) {
                [guide addBox:CGRectMake(startX + column * cell, inputY - 104, cell, 40) text:@""];
                [guide addBox:CGRectMake(startX + column * cell, inputY - 56, cell, 40) text:@""];
                [guide addBox:CGRectMake(startX + column * cell, productY, cell, cell) text:@""];
                [guide addBox:CGRectMake(startX + column * cell, differenceY, cell, cell) text:@""];
            }
            [guide addRule:CGRectMake(startX, productY + 68, (index + 1) * cell, 0)];
            CGRect quotient = CGRectMake(startX + index * cell, quotientY, cell, cell);
            [guide addStep:[NSString stringWithFormat:@"division.stage.%lu.quotient", (unsigned long)stage]
                option:HandwritingGuideOptionCalculation
                prompt:stage > 0 && current < b ? @"這一位也要在商裡佔位，不要漏掉。" : @"看看目前這段數，寫下這一位的商。" rect:quotient];
            [guide addStep:[NSString stringWithFormat:@"division.stage.%lu.product", (unsigned long)stage]
                option:HandwritingGuideOptionCalculation prompt:@"用剛寫的商乘除數，把乘得的數對齊寫在下面。"
                rect:CGRectMake(startX, productY, (index + 1) * cell, cell)];
            [guide addSubtractionOf:current minus:(current / b) * b columns:index + 1
                right:startX + (index + 1) * cell resultY:differenceY annotationY:inputY - 104
                prefix:[NSString stringWithFormat:@"division.stage.%lu", (unsigned long)stage] cell:cell perColumn:NO];
            [guide addStep:[NSString stringWithFormat:@"division.stage.%lu.difference", (unsigned long)stage]
                option:HandwritingGuideOptionCalculation prompt:@"用目前這段數減去剛才乘得的數，把剩下的數寫在下面。"
                rect:CGRectMake(startX, differenceY, (index + 1) * cell, cell)];
            NSInteger remainder = current % b;
            if (index + 1 < count) {
                CGRect destination = CGRectMake(startX + (index + 1) * cell, differenceY, cell, cell);
                [guide addBox:destination text:@""];
                [guide addStep:[NSString stringWithFormat:@"division.stage.%lu.bring-down", (unsigned long)stage]
                    option:HandwritingGuideOptionCalculation prompt:@"把被除數的下一位寫到這裡，和剩下的數接起來。" rect:destination];
                NSInteger nextDigit = [[dividend substringWithRange:NSMakeRange(index + 1, 1)] integerValue];
                current = remainder * 10 + nextDigit;
            }
        }
        [guide addStep:@"review" option:HandwritingGuideOptionReview prompt:@"檢查商有沒有漏位、餘數是否比除數小，再回看題目。"
            rect:CGRectMake(startX, quotientY, count * cell, cell)];
    }
    [guide finishWithMinimumSize:minimumSize];
    return guide;
}
+ (instancetype)guideForWordProblem:(WordProblem *)word minimumSize:(CGSize)minimumSize {
    HandwritingGuide *guide = [[self alloc] init];
    CGFloat width = MAX(484, minimumSize.width);
    CGFloat firstX = 24, firstWidth = 96, symbolX = 132, secondX = 200, equalsX = 308, resultX = 352;
    if (word.isFractionAnswer) {
        CGRect picture = CGRectMake(24, 32, 224, 280);
        CGRect numerator = CGRectMake(280, 56, 112, 64);
        CGRect denominator = CGRectMake(280, 160, 112, 64);
        [guide addBox:numerator text:@""];
        [guide addBox:denominator text:@""];
        [guide addRule:CGRectMake(272, 140, 128, 0)];
        [guide addStep:@"fraction.picture" option:HandwritingGuideOptionSetup prompt:@"先畫出一個整體，平均分好，再在圖上標出題目取了幾份。" rect:picture];
        [guide addStep:@"fraction.denominator" option:HandwritingGuideOptionCalculation prompt:@"把平均分成的份數寫在下面。" rect:denominator];
        [guide addStep:@"fraction.numerator" option:HandwritingGuideOptionCalculation prompt:@"把取到的份數寫在上面。" rect:numerator];
        [guide addStep:@"review" option:HandwritingGuideOptionReview prompt:@"回看圖和分數，是否說明同一件事？" rect:numerator];
    } else if (word.operator2) {
        for (NSUInteger row = 0; row < 2; row++) {
            CGFloat y = 64 + row * 336;
            CGRect first = CGRectMake(firstX, y, firstWidth, 56);
            CGRect symbol = CGRectMake(symbolX, y, 56, 56);
            CGRect second = CGRectMake(secondX, y, 96, 56);
            CGRect result = CGRectMake(resultX, y, 108, 56);
            [guide addText:row == 0 ? @"第一步" : @"第二步" rect:CGRectMake(firstX, y - 40, 112, 32)];
            for (NSValue *value in @[[NSValue valueWithCGRect:first], [NSValue valueWithCGRect:symbol], [NSValue valueWithCGRect:second], [NSValue valueWithCGRect:result]]) [guide addBox:value.CGRectValue text:@""];
            [guide addText:@"=" rect:CGRectMake(equalsX, y, 32, 56)];
            [guide addStep:[NSString stringWithFormat:@"story.row.%lu.first", (unsigned long)row] option:HandwritingGuideOptionSetup
                prompt:row == 0 ? @"把第一步要用的數量寫在這裡。" : @"把自己算出的結果帶到第二步。" rect:first];
            [guide addStep:[NSString stringWithFormat:@"story.row.%lu.second", (unsigned long)row] option:HandwritingGuideOptionSetup
                prompt:@"把這一步還需要的數量寫在這裡。" rect:second];
            [guide addStep:[NSString stringWithFormat:@"story.row.%lu.operator", (unsigned long)row] option:HandwritingGuideOptionOperator
                prompt:@"想想這一步的數量關係，寫下運算符號。" rect:symbol];
            [guide addStep:[NSString stringWithFormat:@"story.row.%lu.work", (unsigned long)row] option:HandwritingGuideOptionCalculation
                prompt:@"在這裡計算或畫圖，也可以另開計算紙。" rect:CGRectMake(firstX, y + 80, width - 48, 176)];
            [guide addStep:[NSString stringWithFormat:@"story.row.%lu.result", (unsigned long)row] option:HandwritingGuideOptionCalculation
                prompt:@"把自己算出的結果寫進這一步的答案框。" rect:result];
        }
        [guide addStep:@"review" option:HandwritingGuideOptionReview prompt:@"回看兩個步驟，最後的結果有回答題目的問題嗎？"
            rect:CGRectMake(resultX, 400, 108, 56)];
    } else {
        CGRect first = CGRectMake(firstX, 64, firstWidth, 56);
        CGRect symbol = CGRectMake(symbolX, 64, 56, 56);
        CGRect second = CGRectMake(secondX, 64, 96, 56);
        CGRect result = CGRectMake(resultX, 64, 108, 56);
        NSString *firstText = @"", *secondText = @"", *resultText = @"";
        CGRect unknown = result;
        BOOL missing = word.missingAddend || word.missingSubtrahend || word.missingMinuend;
        if (word.missingAddend) {
            firstText = @"?"; secondText = [@(word.number2) stringValue]; resultText = [@(word.number1) stringValue]; unknown = first;
        } else if (word.missingSubtrahend) {
            firstText = [@(word.number1) stringValue]; secondText = @"?"; resultText = [@(word.number2) stringValue]; unknown = second;
        } else if (word.missingMinuend) {
            firstText = @"?"; secondText = [@(word.number1) stringValue]; resultText = [@(word.number2) stringValue]; unknown = first;
        }
        [guide addBox:first text:firstText]; [guide addBox:symbol text:@""]; [guide addBox:second text:secondText]; [guide addBox:result text:resultText];
        [guide addText:@"=" rect:CGRectMake(equalsX, 64, 32, 56)];
        if (!missing) {
            [guide addStep:@"story.first" option:HandwritingGuideOptionSetup prompt:@"把題目給的數量寫在這個大框裡。" rect:first];
            [guide addStep:@"story.second" option:HandwritingGuideOptionSetup prompt:@"想想還需要哪個數量或換算關係，寫在這裡。" rect:second];
        }
        [guide addStep:@"story.operator" option:HandwritingGuideOptionOperator prompt:@"想想數量的關係，在小框寫下運算符號。" rect:symbol];
        [guide addStep:@"story.work" option:HandwritingGuideOptionCalculation prompt:@"在空白處計算或畫圖，也可以另開計算紙。" rect:CGRectMake(firstX, 160, width - 48, 200)];
        [guide addStep:@"story.result" option:HandwritingGuideOptionCalculation prompt:missing ? @"把題目問的數量寫在問號的位置。" : @"把題目問的數量寫在答案框裡。" rect:unknown];
        [guide addStep:@"review" option:HandwritingGuideOptionReview prompt:@"回看題目和單位，是否回答了題目的問題？" rect:unknown];
    }
    [guide finishWithMinimumSize:minimumSize];
    return guide;
}
@end
