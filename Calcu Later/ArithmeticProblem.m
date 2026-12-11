#import "ArithmeticProblem.h"

ArithmeticOperation ArithmeticOperationForSymbol(NSString *symbol) {
    if (symbol.length != 1) return ArithmeticOperationUnknown;
    switch ([symbol characterAtIndex:0]) {
        case '+': return ArithmeticOperationAdd;
        case '-': case u'−': return ArithmeticOperationSubtract;
        case '*': case u'×': return ArithmeticOperationMultiply;
        case '/': case u'÷': return ArithmeticOperationDivide;
        default: return ArithmeticOperationUnknown;
    }
}

@implementation ArithmeticProblem

- (instancetype)initWithNumber1:(NSInteger)first number2:(NSInteger)second operation:(ArithmeticOperation)operation {
    switch (operation) {
        case ArithmeticOperationAdd: return [self initWithNumber1:first number2:second operator:@"+" answer:first + second];
        case ArithmeticOperationSubtract: return [self initWithNumber1:first number2:second operator:@"-" answer:first - second];
        case ArithmeticOperationMultiply: return [self initWithNumber1:first number2:second operator:@"×" answer:first * second];
        case ArithmeticOperationDivide: return [self initWithNumber1:first number2:second operator:@"÷" answer:first / second];
        case ArithmeticOperationUnknown:
        default: @throw [NSException exceptionWithName:NSInvalidArgumentException reason:@"Unknown arithmetic operation" userInfo:nil];
    }
}

- (instancetype)initWithNumber1:(NSInteger)number1 
                        number2:(NSInteger)number2 
                       operator:(NSString *)operatorSymbol 
                         answer:(NSInteger)answer {
    self = [super init];
    if (self) {
        _number1 = number1;
        _number2 = number2;
        _operatorSymbol = operatorSymbol;
        _answer = answer;
    }
    return self;
}

- (id)copyWithZone:(NSZone *)zone {
    ArithmeticProblem *copy = [[ArithmeticProblem allocWithZone:zone] initWithNumber1:self.number1 number2:self.number2
                                                                           operator:[self.operatorSymbol copy] answer:self.answer];
    copy.auxiliaryDistractor = self.auxiliaryDistractor;
    copy.isMultiStep = self.isMultiStep;
    return copy;
}

@end

NSUInteger ArithmeticDigitCount(NSUInteger value) {
    NSUInteger count = 1;
    while (value >= 10) {
        value /= 10;
        count++;
    }
    return count;
}

NSArray<NSNumber *> *ArithmeticDigits(NSUInteger value, NSUInteger width, BOOL unitsFirst) {
    NSMutableArray<NSNumber *> *digits = [NSMutableArray arrayWithCapacity:width];
    for (NSUInteger place = 0; place < width; place++, value /= 10) {
        [digits addObject:@(value % 10)];
    }
    return unitsFirst ? digits : digits.reverseObjectEnumerator.allObjects;
}

NSString *ArithmeticPlaceName(NSInteger place) {
    static NSString *const names[] = {@"個位", @"十位", @"百位", @"千位", @"萬位", @"十萬位",
        @"百萬位", @"千萬位", @"億位", @"十億位", @"百億位", @"千億位"};
    return place >= 0 && (NSUInteger)place < sizeof(names) / sizeof(*names) ? names[place] : nil;
}

NSString *ArithmeticUnitName(NSInteger place) {
    static NSString *const names[] = {@"一", @"十", @"百", @"千", @"萬"};
    return place >= 0 && (NSUInteger)place < sizeof(names) / sizeof(*names) ? names[place] : nil;
}

NSString *ArithmeticOperatorGlyph(NSString *operation) {
    return [operation isEqualToString:@"-"] ? @"−" : operation;
}

NSString *ArithmeticEquation(NSInteger first, NSString *operation, NSInteger second, NSString *result) {
    return [NSString stringWithFormat:@"%ld %@ %ld = %@", (long)first, ArithmeticOperatorGlyph(operation), (long)second, result];
}
