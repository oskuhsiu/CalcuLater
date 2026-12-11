#import "SpeechManager.h"
#import <AVFoundation/AVFoundation.h>

@interface SpeechManager () <AVSpeechSynthesizerDelegate>
@property (nonatomic, strong) AVSpeechSynthesizer *synthesizer;
@property (nonatomic, strong) AVSpeechSynthesisVoice *zhVoice;
@property (nonatomic, strong, nullable) AVSpeechUtterance *currentUtterance;
@property (nonatomic) BOOL loadingVoice;
@property (nonatomic, copy, nullable) void (^willSpeakRange)(NSRange);
@property (nonatomic, copy, nullable) void (^onFinish)(void);
@end

@implementation SpeechManager

+ (SpeechManager *)sharedInstance {
    static SpeechManager *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ instance = [[SpeechManager alloc] init]; });
    return instance;
}

- (AVSpeechSynthesisVoice *)bestZhVoice {
    AVSpeechSynthesisVoice *preferred = nil;
    NSInteger bestRank = 4;
    for (AVSpeechSynthesisVoice *voice in AVSpeechSynthesisVoice.speechVoices) {
        BOOL premium = voice.quality == AVSpeechSynthesisVoiceQualityPremium;
        if (!premium && voice.quality != AVSpeechSynthesisVoiceQualityEnhanced) continue;
        BOOL taiwanese = [voice.language hasPrefix:@"zh-TW"];
        if (!taiwanese && ![voice.language hasPrefix:@"zh-CN"]) continue;
        NSInteger rank = (taiwanese ? 0 : 2) + (premium ? 0 : 1);
        if (rank == 0) return voice;
        if (rank < bestRank) {
            preferred = voice;
            bestRank = rank;
        }
    }
    return preferred ?: [AVSpeechSynthesisVoice voiceWithLanguage:@"zh-TW"] ?: [AVSpeechSynthesisVoice voiceWithLanguage:@"zh-CN"];
}

- (void)speak:(NSString *)text {
    [self speak:text willSpeakRange:nil onFinish:nil];
}

- (void)speak:(NSString *)text
    willSpeakRange:(void (^)(NSRange))willSpeakRange
          onFinish:(void (^)(void))onFinish {
    if (text.length == 0) return;
    [self stop];

    AVSpeechUtterance *utterance = [AVSpeechUtterance speechUtteranceWithString:text];
    utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92;
    utterance.pitchMultiplier = 1.05;
    utterance.preUtteranceDelay = 0.05;
    self.currentUtterance = utterance;
    self.willSpeakRange = [willSpeakRange copy];
    self.onFinish = [onFinish copy];
    if (self.synthesizer) {
        [self speakCurrentUtterance];
    } else if (!self.loadingVoice) {
        self.loadingVoice = YES;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            AVSpeechSynthesisVoice *voice = [self bestZhVoice];
            dispatch_async(dispatch_get_main_queue(), ^{
                self.zhVoice = voice;
                self.synthesizer = [[AVSpeechSynthesizer alloc] init];
                self.synthesizer.delegate = self;
                self.loadingVoice = NO;
                [self speakCurrentUtterance];
            });
        });
    }
}

- (void)speakCurrentUtterance {
    AVSpeechUtterance *utterance = self.currentUtterance;
    if (!utterance) return;
    utterance.voice = self.zhVoice;
    [self.synthesizer speakUtterance:utterance];
}

- (void)completeUtteranceStoppingSpeech:(BOOL)stopping {
    void (^finish)(void) = self.currentUtterance ? self.onFinish : nil;
    self.willSpeakRange = nil;
    self.onFinish = nil;
    self.currentUtterance = nil;
    if (stopping) [self.synthesizer stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
    if (finish) finish();
}
- (void)stop { [self completeUtteranceStoppingSpeech:YES]; }

#pragma mark - AVSpeechSynthesizerDelegate

- (void)speechSynthesizer:(AVSpeechSynthesizer *)synthesizer
willSpeakRangeOfSpeechString:(NSRange)characterRange
                utterance:(AVSpeechUtterance *)utterance {
    if (utterance != self.currentUtterance) return;
    if (self.willSpeakRange) self.willSpeakRange(characterRange);
}

- (void)speechSynthesizer:(AVSpeechSynthesizer *)synthesizer
  didFinishSpeechUtterance:(AVSpeechUtterance *)utterance {
    [self finishUtterance:utterance];
}

- (void)speechSynthesizer:(AVSpeechSynthesizer *)synthesizer
  didCancelSpeechUtterance:(AVSpeechUtterance *)utterance {
    [self finishUtterance:utterance];
}

/// didFinish / didCancel 共用：只有當收尾的 utterance 仍是當前世代時才觸發 onFinish。
- (void)finishUtterance:(AVSpeechUtterance *)utterance {
    if (utterance == self.currentUtterance) [self completeUtteranceStoppingSpeech:NO];
}

@end
