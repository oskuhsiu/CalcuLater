#import "ArithmeticProblem.h"

typedef struct {
    NSInteger total, digit, carry;
} WrittenColumn;

static inline WrittenColumn WrittenColumnForValue(NSInteger value, NSInteger incomingCarry) {
    NSInteger total = value + incomingCarry;
    return (WrittenColumn){total, ArithmeticUnitsDigit(total), total / 10};
}

typedef struct {
    NSUInteger factor, product;
    WrittenColumn units;
} WrittenProductRow;

static inline WrittenProductRow WrittenProductRowMake(NSUInteger first, NSUInteger multiplier, NSUInteger placeWeight) {
    NSUInteger factor = multiplier * placeWeight;
    return (WrittenProductRow){factor, first * factor, WrittenColumnForValue((first % 10) * multiplier, 0)};
}

typedef NS_ENUM(NSInteger, WrittenColumnOrder) {
    WrittenColumnOrderUnitsFirst = 1,
    WrittenColumnOrderUnitsLast = -1
};

typedef struct {
    NSInteger source, destination, sourceValue, destinationValue;
} WrittenBorrow;

static inline void WrittenBorrowAcross(NSInteger column, NSInteger count, WrittenColumnOrder order, NSInteger subtracting,
                                       NSInteger (NS_NOESCAPE ^valueAt)(NSInteger),
                                       void (NS_NOESCAPE ^exchange)(WrittenBorrow)) {
    if (valueAt(column) >= subtracting) return;
    NSInteger source = column + order;
    while (source >= 0 && source < count && valueAt(source) == 0) source += order;
    if (source < 0 || source >= count) {
        @throw [NSException exceptionWithName:NSInternalInconsistencyException reason:@"Missing place-value donor" userInfo:nil];
    }
    for (; source != column; source -= order) {
        NSInteger destination = source - order;
        exchange((WrittenBorrow){source, destination, valueAt(source) - 1, valueAt(destination) + 10});
    }
}
