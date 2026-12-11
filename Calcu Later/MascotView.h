#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, MascotEmotion) {
    MascotEmotionIdle = 0,
    MascotEmotionHappy,
    MascotEmotionThinking,
};

typedef NS_ENUM(NSInteger, MascotVariant) {
    MascotVariantPortrait = 0,
    MascotVariantDesk = 1,
};

/// 兒童陪讀吉祥物 view（老師角色）。
/// 包裝 UIImageView，提供情緒切換動畫 + 自動 idle bobbing。
@interface MascotView : UIView

- (instancetype)initWithVariant:(MascotVariant)variant;

/// 切換情緒。保留可讀的情緒描述；隱藏、離開畫面或「減少動態效果」時不播放動畫。
- (void)setEmotion:(MascotEmotion)emotion;

- (void)startIdleAnimation;
- (void)stopAllAnimations;

@end

NS_ASSUME_NONNULL_END
