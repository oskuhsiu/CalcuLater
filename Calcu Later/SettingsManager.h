#import <Foundation/Foundation.h>
#import "HandwritingGuideOptions.h"

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, AnswerMode) {
    AnswerModeMultipleChoice,
    AnswerModeWriting,
};

typedef NS_ENUM(NSInteger, SettingsOperation) {
    SettingsOperationAddition,
    SettingsOperationSubtraction,
    SettingsOperationMultiplication,
    SettingsOperationDivision,
};

typedef NS_ENUM(NSInteger, SettingsPreference) {
    SettingsPreferenceAddition = SettingsOperationAddition,
    SettingsPreferenceSubtraction = SettingsOperationSubtraction,
    SettingsPreferenceMultiplication = SettingsOperationMultiplication,
    SettingsPreferenceDivision = SettingsOperationDivision,
    SettingsPreferenceSoundEffects,
    SettingsPreferenceMascot,
    SettingsPreferenceUnlimitedPractice,
    SettingsPreferenceDrillTier,
    SettingsPreferenceAnswerMode,
    SettingsPreferenceHandwritingGuide,
    SettingsPreferenceFreeWriting,
    SettingsPreferenceExpandedMultiplication,
    SettingsPreferencePadMultiplicationZeros,
    SettingsPreferenceMultiplicationCarry,
    SettingsPreferenceCount,
};

@interface SettingsManager : NSObject
@property (class, nonatomic, readonly) SettingsManager *sharedInstance;
@property (nonatomic) NSInteger drillTier;
@property (nonatomic) BOOL operationAddition;
@property (nonatomic) BOOL operationSubtraction;
@property (nonatomic) BOOL operationMultiplication;
@property (nonatomic) BOOL operationDivision;
@property (nonatomic) AnswerMode answerMode;
@property (nonatomic) BOOL unlimitedPractice;
@property (nonatomic) HandwritingGuideOptions handwritingGuideOptions;
@property (nonatomic) BOOL freeWriting;
@property (nonatomic) BOOL padMultiplicationZeros;
@property (nonatomic, readonly) MultiplicationStyle multiplicationStyle;
@property (nonatomic) BOOL soundEffectsEnabled;
@property (nonatomic) BOOL mascotEnabled;

- (instancetype)initWithUserDefaults:(NSUserDefaults *)userDefaults;
- (NSInteger)valueForPreference:(SettingsPreference)preference;
- (BOOL)applyValue:(NSInteger)value forPreference:(SettingsPreference)preference;
- (BOOL)setOperation:(SettingsOperation)operation enabled:(BOOL)enabled;
- (BOOL)isOperationEnabled:(SettingsOperation)operation;
- (void)saveSettings;
- (void)loadSettings;
@end

NS_ASSUME_NONNULL_END
