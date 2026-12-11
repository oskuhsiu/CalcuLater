#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_OPTIONS(NSUInteger, TeachingHierarchyOptions) {
    TeachingCheckVisibility = 1 << 0,
    TeachingAllowBoundaryAlpha = 1 << 1,
    TeachingLimitViewportToView = 1 << 2,
};

BOOL TeachingInspectHierarchy(UIView *view, UIWindow * _Nullable window, CGRect requiredRect,
                             CGFloat tolerance, TeachingHierarchyOptions options, CGRect * _Nullable viewport);
BOOL TeachingViewCanAnimate(UIView *view);

CADisplayLink *TeachingStartDisplayLink(id owner, void (^tick)(id owner, CADisplayLink *link));

void TeachingObservePlayback(UIView *view, SEL inactive, SEL reduceMotion, SEL _Nullable textSize, BOOL alsoBackground);

NS_ASSUME_NONNULL_END
