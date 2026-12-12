#import "SettingsManager.h"
#import "ProblemGenerator.h"

typedef struct {
    __unsafe_unretained NSString *key;
    NSInteger defaultValue, minimum, maximum;
    BOOL boolean;
} PreferenceDefinition;

static const PreferenceDefinition Preferences[SettingsPreferenceCount] = {
    [SettingsPreferenceAddition] = {@"operationAddition", YES, 0, 1, YES},
    [SettingsPreferenceSubtraction] = {@"operationSubtraction", YES, 0, 1, YES},
    [SettingsPreferenceMultiplication] = {@"operationMultiplication", NO, 0, 1, YES},
    [SettingsPreferenceDivision] = {@"operationDivision", NO, 0, 1, YES},
    [SettingsPreferenceSoundEffects] = {@"soundEffectsEnabled", YES, 0, 1, YES},
    [SettingsPreferenceMascot] = {@"mascotEnabled", YES, 0, 1, YES},
    [SettingsPreferenceUnlimitedPractice] = {@"unlimitedPractice", YES, 0, 1, YES},
    [SettingsPreferenceDrillTier] = {@"drillTier", DrillTierD2, DrillTierD1, DrillTierMixed, NO},
    [SettingsPreferenceAnswerMode] = {@"answerMode", AnswerModeMultipleChoice, AnswerModeMultipleChoice, AnswerModeWriting, NO},
    [SettingsPreferenceHandwritingGuide] = {@"handwritingGuideOptions", HandwritingGuideOptionAll, 0, HandwritingGuideOptionAll, NO},
    [SettingsPreferenceFreeWriting] = {@"freeWriting", NO, 0, 1, YES},
    [SettingsPreferenceExpandedMultiplication] = {@"expandedMultiplication", NO, 0, 1, YES},
    [SettingsPreferencePadMultiplicationZeros] = {@"padMultiplicationZeros", NO, 0, 1, YES},
    [SettingsPreferenceMultiplicationCarry] = {@"multiplicationCarry", MultiplicationStyleSol, MultiplicationStyleSol, MultiplicationStyleMental, NO},
};

static BOOL InRange(NSInteger value, PreferenceDefinition definition) {
    return value >= definition.minimum && value <= definition.maximum;
}

static NSInteger ReadPreference(NSUserDefaults *defaults, PreferenceDefinition definition) {
    id saved = [defaults objectForKey:definition.key];
    if (!saved) return definition.defaultValue;
    if (definition.boolean) return [defaults boolForKey:definition.key];
    NSInteger value;
    if ([saved isKindOfClass:NSNumber.class]) {
        double numeric = [saved doubleValue];
        if (numeric >= definition.minimum && numeric <= definition.maximum && numeric == [saved integerValue]) return (NSInteger)numeric;
    } else if ([saved isKindOfClass:NSString.class]) {
        NSScanner *scanner = [NSScanner scannerWithString:saved];
        if ([scanner scanInteger:&value] && scanner.isAtEnd && InRange(value, definition)) return value;
    }
    [defaults setInteger:definition.defaultValue forKey:definition.key];
    return definition.defaultValue;
}

@interface SettingsManager ()
@property (nonatomic) BOOL expandedMultiplication;
@property (nonatomic) MultiplicationStyle multiplicationCarry;
@end

@implementation SettingsManager {
    NSUserDefaults *_defaults;
}

+ (SettingsManager *)sharedInstance {
    static SettingsManager *instance;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ instance = [[SettingsManager alloc] init]; });
    return instance;
}

- (instancetype)init {
    return [self initWithUserDefaults:NSUserDefaults.standardUserDefaults];
}

- (instancetype)initWithUserDefaults:(NSUserDefaults *)userDefaults {
    if ((self = [super init])) {
        _defaults = userDefaults;
        [self loadSettings];
    }
    return self;
}

- (MultiplicationStyle)multiplicationStyle {
    return self.expandedMultiplication ? MultiplicationStyleExpanded : self.multiplicationCarry;
}

- (BOOL)hasOperationOtherThan:(SettingsPreference)excluded {
    for (SettingsPreference option = SettingsPreferenceAddition; option <= SettingsPreferenceDivision; option++) {
        if (option != excluded && [self valueForPreference:option]) return YES;
    }
    return NO;
}

- (void)loadSettings {
    for (SettingsPreference option = 0; option < SettingsPreferenceCount; option++) {
        PreferenceDefinition definition = Preferences[option];
        [self setValue:@(ReadPreference(_defaults, definition)) forKey:definition.key];
    }
    if (![self hasOperationOtherThan:SettingsPreferenceCount]) {
        self.operationAddition = YES;
        [_defaults setBool:YES forKey:Preferences[SettingsPreferenceAddition].key];
    }
}

- (void)saveSettings {
    if (![self hasOperationOtherThan:SettingsPreferenceCount]) self.operationAddition = YES;
    for (SettingsPreference option = 0; option < SettingsPreferenceCount; option++) {
        PreferenceDefinition definition = Preferences[option];
        NSInteger value = [self valueForPreference:option];
        if (option != SettingsPreferenceHandwritingGuide && !InRange(value, definition)) {
            value = definition.defaultValue;
            [self setValue:@(value) forKey:definition.key];
        }
        if (definition.boolean) [_defaults setBool:value forKey:definition.key];
        else [_defaults setInteger:value forKey:definition.key];
    }
}

- (NSInteger)valueForPreference:(SettingsPreference)preference {
    NSParameterAssert(preference >= 0 && preference < SettingsPreferenceCount);
    return [[self valueForKey:Preferences[preference].key] integerValue];
}

- (BOOL)applyValue:(NSInteger)value forPreference:(SettingsPreference)preference {
    if (preference < 0 || preference >= SettingsPreferenceCount || !InRange(value, Preferences[preference])) return NO;
    if (!value && preference <= SettingsPreferenceDivision && ![self hasOperationOtherThan:preference]) return NO;
    [self setValue:@(value) forKey:Preferences[preference].key];
    [self saveSettings];
    return YES;
}

- (BOOL)isOperationEnabled:(SettingsOperation)operation {
    return operation >= SettingsOperationAddition && operation <= SettingsOperationDivision
        && [self valueForPreference:(SettingsPreference)operation];
}

- (BOOL)setOperation:(SettingsOperation)operation enabled:(BOOL)enabled {
    return operation >= SettingsOperationAddition && operation <= SettingsOperationDivision
        && [self applyValue:enabled forPreference:(SettingsPreference)operation];
}

@end
