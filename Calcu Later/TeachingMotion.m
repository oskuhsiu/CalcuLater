#import "TeachingMotion.h"
#import "ChildUIKit.h"

BOOL TeachingInspectHierarchy(UIView *view, UIWindow *window, CGRect requiredRect,
                             CGFloat tolerance, TeachingHierarchyOptions options, CGRect *viewport) {
    BOOL measuringAction = !CGRectIsNull(requiredRect);
    CGRect visible = CGRectNull;
    if (viewport) {
        if (!window) return NO;
        visible = [view convertRect:window.bounds fromView:window];
        if (options & TeachingLimitViewportToView) visible = CGRectIntersection(view.bounds, visible);
    }
    for (UIView *ancestor = view; ancestor; ancestor = ancestor.superview) {
        if (options & TeachingCheckVisibility) {
            CGFloat alpha = ancestor.alpha;
            BOOL faint = options & TeachingAllowBoundaryAlpha ? alpha < 0.01 : alpha <= 0.01;
            if (ancestor.hidden || faint) return NO;
        }
        if ((!viewport && !measuringAction) || (ancestor != window && !ancestor.clipsToBounds)) continue;
        if (measuringAction && !CGRectContainsRect(CGRectInset(ancestor.bounds, -tolerance, -tolerance),
            [view convertRect:requiredRect toView:ancestor])) return NO;
        if (viewport && ancestor != window) visible = CGRectIntersection(visible, [view convertRect:ancestor.bounds fromView:ancestor]);
    }
    if (viewport) *viewport = visible;
    return YES;
}

BOOL TeachingViewCanAnimate(UIView *view) {
    UIWindow *window = view.window;
    return window && ChildUI.motionEnabled && UIApplication.sharedApplication.applicationState == UIApplicationStateActive
        && TeachingInspectHierarchy(view, window, CGRectNull, 0, TeachingCheckVisibility, NULL);
}

@interface TeachingDisplayLinkTarget : NSObject
@property (nonatomic, weak) id owner;
@property (nonatomic, copy) void (^tick)(id, CADisplayLink *);
@end

@implementation TeachingDisplayLinkTarget
- (void)fire:(CADisplayLink *)link {
    id owner = _owner;
    if (owner) _tick(owner, link);
    else [link invalidate];
}
@end

CADisplayLink *TeachingStartDisplayLink(id owner, void (^tick)(id, CADisplayLink *)) {
    TeachingDisplayLinkTarget *target = [[TeachingDisplayLinkTarget alloc] init];
    target.owner = owner;
    target.tick = tick;
    CADisplayLink *link = [CADisplayLink displayLinkWithTarget:target selector:@selector(fire:)];
    [link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    return link;
}

void TeachingObservePlayback(UIView *view, SEL inactive, SEL reduceMotion, SEL textSize, BOOL alsoBackground) {
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:view selector:inactive name:UIApplicationWillResignActiveNotification object:nil];
    if (alsoBackground) [center addObserver:view selector:inactive name:UIApplicationDidEnterBackgroundNotification object:nil];
    [center addObserver:view selector:reduceMotion name:UIAccessibilityReduceMotionStatusDidChangeNotification object:nil];
    if (textSize) {
        [center addObserver:view selector:textSize name:UIContentSizeCategoryDidChangeNotification object:nil];
        [view registerForTraitChanges:@[UITraitPreferredContentSizeCategory.class] withAction:textSize];
    }
}
