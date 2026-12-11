#include <math.h>
#import "MascotView.h"
#import "ChildUIKit.h"
#import "TeachingMotion.h"

static NSString *const MascotAssets[2][2] = {
    {@"teacher_1", @"teacher_2"}, {@"teacher_desk_1", @"teacher_desk_2"}
};

@interface MascotView ()
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) UIImage *idleImage;
@property (nonatomic, assign) BOOL idleRequested;
@property (nonatomic, assign) BOOL applicationActive;
@end

@implementation MascotView {
    MascotVariant _variant;
    UIImage *_happyImage;
}

- (instancetype)initWithVariant:(MascotVariant)variant {
    return [self initWithFrame:CGRectZero variant:variant];
}

- (instancetype)initWithFrame:(CGRect)frame {
    return [self initWithFrame:frame variant:MascotVariantPortrait];
}

- (instancetype)initWithFrame:(CGRect)frame variant:(MascotVariant)variant {
    if (!(self = [super initWithFrame:frame])) return nil;
    _variant = variant;
    self.backgroundColor = UIColor.clearColor;
    [ChildUI applySoftShadowOnLayer:self.layer];
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = @"梅西老師";
    self.accessibilityLanguage = @"zh-TW";
    self.accessibilityTraits = UIAccessibilityTraitImage;

    _imageView = [[UIImageView alloc] initWithFrame:self.bounds];
    _imageView.contentMode = UIViewContentModeScaleAspectFit;
    _imageView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _imageView.layer.cornerRadius = 18.0;
    _imageView.layer.masksToBounds = YES;
    _imageView.isAccessibilityElement = NO;
    [self addSubview:_imageView];
    _applicationActive = UIApplication.sharedApplication.applicationState == UIApplicationStateActive;
    _idleRequested = YES;
    _idleImage = [UIImage imageNamed:MascotAssets[_variant == MascotVariantDesk][0]];
    [self setEmotion:MascotEmotionIdle];
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:self selector:@selector(motionPreferenceChanged:)
                   name:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil];
    [center addObserver:self selector:@selector(applicationActivityChanged:)
                   name:UIApplicationWillResignActiveNotification object:nil];
    [center addObserver:self selector:@selector(applicationActivityChanged:)
                   name:UIApplicationDidBecomeActiveNotification object:nil];
    return self;
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat side = MIN(CGRectGetWidth(self.bounds), CGRectGetHeight(self.bounds));
    self.imageView.layer.cornerRadius = MIN(28.0, side * 0.18);
}

- (BOOL)canAnimate {
    UIWindow *window = self.window;
    return window && self.applicationActive && ChildUI.motionEnabled
        && TeachingInspectHierarchy(self, window, CGRectNull, 0, TeachingCheckVisibility, NULL);
}

#pragma mark - Emotion

- (void)setEmotion:(MascotEmotion)emotion {
    [self.imageView.layer removeAllAnimations];
    self.imageView.transform = CGAffineTransformIdentity;
    BOOL happy = emotion == MascotEmotionHappy;
    if (happy && !_happyImage) _happyImage = [UIImage imageNamed:MascotAssets[_variant == MascotVariantDesk][1]] ?: self.idleImage;
    self.imageView.image = happy ? _happyImage : self.idleImage;
    if (emotion == MascotEmotionIdle) {
        self.accessibilityValue = @"陪你一起練習";
        return;
    }
    self.accessibilityValue = happy ? @"開心地鼓勵你" : @"陪你一起想一想";
    if (![self canAnimate]) return;
    CAKeyframeAnimation *animation = [CAKeyframeAnimation animationWithKeyPath:happy ? @"transform.scale" : @"transform.rotation.z"];
    animation.values = happy ? @[@1.0, @1.12, @0.98, @1.0] : @[@0, @-0.08, @-0.08, @0];
    animation.duration = 0.6;
    [self.imageView.layer addAnimation:animation forKey:@"emotion"];
}

#pragma mark - Visibility and motion

- (void)startIdleAnimation {
    self.idleRequested = YES;
    [self refreshVisibleAnimations];
}

- (void)stopAllAnimations {
    self.idleRequested = NO;
    [self removeMotionAnimations];
}

- (void)removeMotionAnimations {
    [self.layer removeAllAnimations];
    [self.imageView.layer removeAllAnimations];
    self.transform = CGAffineTransformIdentity;
    self.imageView.transform = CGAffineTransformIdentity;
}

- (void)refreshVisibleAnimations {
    if (![self canAnimate]) {
        [self removeMotionAnimations];
        return;
    }
    if (self.idleRequested && ![self.layer animationForKey:@"idleBob"]) {
        CABasicAnimation *bob = [CABasicAnimation animationWithKeyPath:@"transform.translation.y"];
        bob.fromValue = @0;
        bob.toValue = @-4;
        bob.duration = 1.4;
        bob.autoreverses = YES;
        bob.repeatCount = HUGE_VALF;
        [self.layer addAnimation:bob forKey:@"idleBob"];
    }
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self refreshVisibleAnimations];
}

- (void)setHidden:(BOOL)hidden {
    [super setHidden:hidden];
    [self refreshVisibleAnimations];
}

- (void)setAlpha:(CGFloat)alpha {
    [super setAlpha:alpha];
    [self refreshVisibleAnimations];
}

- (void)motionPreferenceChanged:(NSNotification *)notification {
    [self refreshVisibleAnimations];
}

- (void)applicationActivityChanged:(NSNotification *)notification {
    self.applicationActive = [notification.name isEqualToString:UIApplicationDidBecomeActiveNotification];
    [self refreshVisibleAnimations];
}

@end
