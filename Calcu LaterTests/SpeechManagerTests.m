#import <AVFoundation/AVFoundation.h>
#import <XCTest/XCTest.h>
#import "SpeechManager.h"

@interface SpeechManager (Testing)
- (AVSpeechSynthesisVoice *)bestZhVoice;
- (void)speakCurrentUtterance;
@end

@interface DeferredSpeechManager : SpeechManager
@property (nonatomic, strong) dispatch_semaphore_t releaseLookup;
@property (nonatomic, strong) XCTestExpectation *lookupStarted;
@property (nonatomic, strong) XCTestExpectation *playbackReady;
@property (nonatomic, copy) NSString *spokenText;
@property (atomic) BOOL lookedUpOnMainThread;
@end

@implementation DeferredSpeechManager
- (AVSpeechSynthesisVoice *)bestZhVoice {
    self.lookedUpOnMainThread = NSThread.isMainThread;
    [self.lookupStarted fulfill];
    dispatch_semaphore_wait(self.releaseLookup, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
    return nil;
}
- (void)speakCurrentUtterance {
    AVSpeechUtterance *utterance = [self valueForKey:@"currentUtterance"];
    self.spokenText = utterance.speechString;
    [self.playbackReady fulfill];
}
@end

@interface SpeechManagerTests : XCTestCase
@end

@implementation SpeechManagerTests
- (void)testCancellingAndReplacingSpeechWhileVoiceLoads {
    DeferredSpeechManager *manager = [[DeferredSpeechManager alloc] init];
    manager.releaseLookup = dispatch_semaphore_create(0);
    manager.lookupStarted = [self expectationWithDescription:@"Voice lookup started"];
    manager.playbackReady = [self expectationWithDescription:@"Latest request reached playback"];
    __block NSUInteger finishCount = 0;
    [manager speak:@"第一個請求" willSpeakRange:nil onFinish:^{ finishCount++; }];
    [manager speak:@"第二個請求" willSpeakRange:nil onFinish:^{ finishCount++; }];
    [manager stop];
    [manager stop];
    XCTAssertEqual(finishCount, 2);
    [manager speak:@"第三個請求"];
    dispatch_semaphore_signal(manager.releaseLookup);
    [self waitForExpectations:@[manager.lookupStarted, manager.playbackReady] timeout:8];
    XCTAssertFalse(manager.lookedUpOnMainThread);
    XCTAssertEqualObjects(manager.spokenText, @"第三個請求");
    XCTAssertEqual(finishCount, 2);
}
@end
