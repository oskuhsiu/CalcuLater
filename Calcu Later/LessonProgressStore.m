#import "LessonProgressStore.h"

static NSString *LessonKey(NSString *lessonID, NSString *suffix) {
    return [NSString stringWithFormat:@"lesson.%@.%@", lessonID, suffix];
}

@implementation LessonProgressStore

+ (LessonProgressStore *)sharedInstance {
    static LessonProgressStore *store;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ store = [[LessonProgressStore alloc] init]; });
    return store;
}

- (NSInteger)starsForLessonID:(NSString *)lessonID {
    return [NSUserDefaults.standardUserDefaults integerForKey:LessonKey(lessonID, @"stars")];
}

- (void)recordLessonID:(NSString *)lessonID correct:(NSInteger)correct outOf:(NSInteger)total {
    if (total <= 0) return;
    double rate = (double)correct / (double)total;
    NSInteger stars = (rate >= 0.50) + (rate >= 0.75) + (rate >= 0.95);
    NSString *starsKey = LessonKey(lessonID, @"stars");
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if (stars > [defaults integerForKey:starsKey]) [defaults setInteger:stars forKey:starsKey];
    [defaults setBool:YES forKey:LessonKey(lessonID, @"completed")];
    [defaults synchronize];
}

@end
