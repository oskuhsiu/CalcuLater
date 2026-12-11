#import "SoundManager.h"
#import "SettingsManager.h"
#import <AudioToolbox/AudioToolbox.h>
#import <UIKit/UIKit.h>

@interface SoundManager ()
@property (nonatomic, strong) UINotificationFeedbackGenerator *notificationFB;
@property (nonatomic, strong) UIImpactFeedbackGenerator *softFB;
@property (nonatomic, strong) UIImpactFeedbackGenerator *lightFB;
@end

@implementation SoundManager

+ (SoundManager *)sharedInstance {
    static SoundManager *shared = nil;
    static dispatch_once_t t;
    dispatch_once(&t, ^{ shared = [[SoundManager alloc] init]; });
    return shared;
}

- (instancetype)init {
    if ((self = [super init])) {
        _notificationFB = [[UINotificationFeedbackGenerator alloc] init];
        _softFB = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleSoft];
        _lightFB = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    }
    return self;
}

- (void)prepare {
    [self.notificationFB prepare];
    [self.softFB prepare];
    [self.lightFB prepare];
}

- (void)play:(SoundEffect)effect {
    static const SystemSoundID sounds[] = {
        [SoundEffectCorrect] = 1057, [SoundEffectReveal] = 1104, [SoundEffectCheer] = 1025
    };
    switch (effect) {
        case SoundEffectCorrect:
        case SoundEffectCheer:
            [self.notificationFB notificationOccurred:UINotificationFeedbackTypeSuccess];
            break;
        case SoundEffectWrong:
            [self.notificationFB notificationOccurred:UINotificationFeedbackTypeWarning];
            break;
        case SoundEffectTap:
            [self.lightFB impactOccurred];
            break;
        case SoundEffectReveal:
            [self.softFB impactOccurred];
            break;
        default:
            return;
    }
    if (sounds[effect] && SettingsManager.sharedInstance.soundEffectsEnabled) AudioServicesPlaySystemSound(sounds[effect]);
}

@end
