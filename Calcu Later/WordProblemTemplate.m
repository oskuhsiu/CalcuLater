#import "WordProblemTemplate.h"
#import "GroupingStoryContext.h"

static NSString *const Symbols[] = {@"+", @"−", @"×", @"÷"};

static ArithmeticOperation TemplateOperation(NSString *symbol) {
    if ([symbol isEqualToString:@"−"]) return ArithmeticOperationSubtract;
    if ([symbol isEqualToString:@"*"] || [symbol isEqualToString:@"/"]) return ArithmeticOperationUnknown;
    return ArithmeticOperationForSymbol(symbol);
}

static NSString *CompilePattern(NSString *pattern) {
    NSString *format = [pattern stringByReplacingOccurrencesOfString:@"%" withString:@"%%"];
    format = [format stringByReplacingOccurrencesOfString:@"{a}" withString:@"%1$ld"];
    format = [format stringByReplacingOccurrencesOfString:@"{b}" withString:@"%2$ld"];
    return [format stringByReplacingOccurrencesOfString:@"{c}" withString:@"%3$ld"];
}

@implementation WordProblemTemplate {
    NSString *_storyFormat;
    NSString *_strategyFormat;
}

- (instancetype)initWithID:(NSString *)templateID grade:(NSInteger)grade operator:(NSString *)operatorSymbol
                   pattern:(NSString *)storyPattern unit:(NSString *)unit details:(WordProblemTemplateDetails)details {
    self = [super init];
    if (self) {
        _templateID = [templateID copy];
        _grade = grade;
        _operatorSymbol = [operatorSymbol copy];
        _storyPattern = [storyPattern copy];
        _storyFormat = CompilePattern(_storyPattern);
        _unit = [unit copy] ?: @"";
        _details = details;
        _details.firstOperation = TemplateOperation(_operatorSymbol);
        _details.operator2 = [details.operator2 copy];
        _details.secondOperation = TemplateOperation(_details.operator2);
        _details.groupingContext = [details.groupingContext copy];
        _details.strategyPattern = [details.strategyPattern copy];
        _strategyFormat = CompilePattern(_details.strategyPattern);
    }
    return self;
}

- (NSString *)storyWithFirst:(NSInteger)a second:(NSInteger)b third:(NSInteger)c {
    return [NSString stringWithFormat:_storyFormat, (long)a, (long)b, (long)c];
}

- (NSString *)strategyWithFirst:(NSInteger)a second:(NSInteger)b third:(NSInteger)c {
    return _strategyFormat ? [NSString stringWithFormat:_strategyFormat, (long)a, (long)b, (long)c] : nil;
}

@end

typedef struct {
    NSInteger minimum;
    NSInteger maximum;
} CatalogRange;

static void RequireCatalogField(BOOL valid, NSString *field, NSString *identifier) {
    if (!valid) {
        [NSException raise:NSInternalInconsistencyException
                    format:@"Invalid %@ in WordProblemCatalog.plist (%@)", field, identifier];
    }
}

static NSString *CatalogText(NSDictionary *entry, NSString *key, NSString *identifier, BOOL required) {
    id value = entry[key];
    RequireCatalogField((!required && !value) || [value isKindOfClass:NSString.class], key, identifier);
    return value;
}

static BOOL CatalogFlag(NSDictionary *entry, NSString *key, NSString *identifier) {
    id value = entry[key];
    RequireCatalogField(!value || ([value isKindOfClass:NSNumber.class] &&
        CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID()), key, identifier);
    return [value boolValue];
}

static CatalogRange ReadCatalogRange(NSDictionary *entry, NSString *key, NSString *identifier) {
    NSArray<NSNumber *> *values = entry[key];
    RequireCatalogField([values isKindOfClass:NSArray.class] && values.count == 2, key, identifier);
    for (NSNumber *value in values) {
        RequireCatalogField([value isKindOfClass:NSNumber.class] &&
            CFGetTypeID((__bridge CFTypeRef)value) == CFNumberGetTypeID() &&
            !CFNumberIsFloatType((__bridge CFNumberRef)value) && value.integerValue >= 0, key, identifier);
    }
    CatalogRange range = {values[0].integerValue, values[1].integerValue};
    RequireCatalogField(range.minimum <= range.maximum, key, identifier);
    return range;
}

static GroupingStoryContext *ReadCatalogGrouping(NSDictionary *entry, NSString *identifier, NSString *unit) {
    NSDictionary *values = entry[@"grouping"];
    if (!values) return nil;
    RequireCatalogField([values isKindOfClass:NSDictionary.class], @"grouping", identifier);
    NSString *meaning = CatalogText(values, @"meaning", identifier, YES);
    NSUInteger index = [@[@"buildEqualGroups", @"shareEqually", @"makeGroupsOf"] indexOfObject:meaning];
    RequireCatalogField(index != NSNotFound, @"grouping.meaning", identifier);
    GroupingStoryContext *context = [[GroupingStoryContext alloc] initWithMeaning:(GroupingStoryMeaning)index
        itemName:CatalogText(values, @"item", identifier, YES)
        itemUnit:CatalogText(values, @"itemUnit", identifier, YES)
        groupName:CatalogText(values, @"group", identifier, YES) answerUnit:unit];
    RequireCatalogField(context != nil, @"grouping", identifier);
    return context;
}

static WordProblemTemplate *ReadCatalogTemplate(NSDictionary *entry, NSInteger grade) {
    RequireCatalogField([entry isKindOfClass:NSDictionary.class], @"entry", [@(grade) stringValue]);
    NSString *identifier = CatalogText(entry, @"id", @"entry", YES);
    NSString *story = CatalogText(entry, @"story", identifier, YES);
    NSString *operation = CatalogText(entry, @"operation", identifier, YES);
    NSString *unit = CatalogText(entry, @"unit", identifier, YES);
    NSString *secondOperation = CatalogText(entry, @"secondOperation", identifier, NO);
    ArithmeticOperation firstKind = TemplateOperation(operation), secondKind = TemplateOperation(secondOperation);
    RequireCatalogField(identifier.length && story.length && firstKind != ArithmeticOperationUnknown &&
        [operation isEqualToString:Symbols[firstKind]], @"id, story, or operation", identifier);
    RequireCatalogField((secondOperation != nil) == (entry[@"third"] != nil) &&
        (!secondOperation || (secondKind <= ArithmeticOperationSubtract && [secondOperation isEqualToString:Symbols[secondKind]])),
        @"secondOperation and third", identifier);
    CatalogRange first = ReadCatalogRange(entry, @"first", identifier);
    CatalogRange second = ReadCatalogRange(entry, @"second", identifier);
    CatalogRange third = secondOperation ? ReadCatalogRange(entry, @"third", identifier) : (CatalogRange){0};
    NSString *unknown = CatalogText(entry, @"unknown", identifier, NO);
    RequireCatalogField(!unknown || [@[@"addend", @"subtrahend", @"minuend"] containsObject:unknown], @"unknown", identifier);
    NSString *pattern = CatalogText(entry, @"numberPattern", identifier, NO);
    NSUInteger patternIndex = [@[@"", @"withRegrouping", @"withoutRegrouping", @"roundTens"] indexOfObject:pattern ?: @""];
    RequireCatalogField(patternIndex != NSNotFound, @"numberPattern", identifier);
    WordProblemTemplateDetails details = {
        .minA = first.minimum, .maxA = first.maximum, .minB = second.minimum, .maxB = second.maximum,
        .minC = third.minimum, .maxC = third.maximum, .numberPattern = (WordProblemNumberPattern)patternIndex,
        .requireAGreaterEqualB = CatalogFlag(entry, @"positiveDifference", identifier),
        .requireDivisible = CatalogFlag(entry, @"exactDivision", identifier),
        .missingAddend = [unknown isEqualToString:@"addend"], .missingSubtrahend = [unknown isEqualToString:@"subtrahend"],
        .missingMinuend = [unknown isEqualToString:@"minuend"], .requireRemainder = CatalogFlag(entry, @"remainder", identifier),
        .isFraction = CatalogFlag(entry, @"fraction", identifier), .operator2 = secondOperation ? Symbols[secondKind] : nil,
        .groupingContext = ReadCatalogGrouping(entry, identifier, unit),
        .strategyPattern = CatalogText(entry, @"strategy", identifier, NO)
    };
    return [[WordProblemTemplate alloc] initWithID:identifier grade:grade
        operator:Symbols[firstKind] pattern:story unit:unit details:details];
}

@implementation WordProblemCatalog

+ (NSArray<WordProblemTemplate *> *)templatesForGrade:(NSInteger)grade {
    static NSDictionary<NSString *, NSArray *> *rowsByGrade;
    static NSArray<WordProblemTemplate *> *templates[3];
    static dispatch_once_t loaded, initialized[3];
    NSInteger index = MIN(MAX(grade, 1), 3) - 1;
    dispatch_once(&initialized[index], ^{
        dispatch_once(&loaded, ^{
            NSString *path = [NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"WordProblemCatalog.plist"];
            rowsByGrade = [NSDictionary dictionaryWithContentsOfFile:path];
            RequireCatalogField(rowsByGrade != nil, @"resource", path);
        });
        NSString *key = [@(index + 1) stringValue];
        NSArray *rows = rowsByGrade[key];
        RequireCatalogField([rows isKindOfClass:NSArray.class] && rows.count > 0, @"grade", key);
        NSMutableArray<WordProblemTemplate *> *gradeTemplates = [NSMutableArray arrayWithCapacity:rows.count];
        NSMutableSet<NSString *> *identifiers = [NSMutableSet setWithCapacity:rows.count];
        for (NSDictionary *row in rows) {
            WordProblemTemplate *template = ReadCatalogTemplate(row, index + 1);
            RequireCatalogField(![identifiers containsObject:template.templateID], @"duplicate id", template.templateID);
            [identifiers addObject:template.templateID];
            [gradeTemplates addObject:template];
        }
        templates[index] = [gradeTemplates copy];
    });
    return templates[index];
}

+ (NSArray<WordProblemTemplate *> *)allTemplates {
    static NSArray<WordProblemTemplate *> *all;
    static dispatch_once_t initialized;
    dispatch_once(&initialized, ^{
        all = [[[self templatesForGrade:1] arrayByAddingObjectsFromArray:[self templatesForGrade:2]]
            arrayByAddingObjectsFromArray:[self templatesForGrade:3]];
    });
    return all;
}

@end
