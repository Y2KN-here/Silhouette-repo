#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@class SILTrack;
@class SILAudioEngine;

@protocol SILAudioEngineDelegate <NSObject>
- (void)audioEngineDidUpdatePlaybackTime:(NSTimeInterval)currentTime;
- (void)audioEngineDidFinishCurrentTrack;
- (void)audioEngineDidTransitionGaplesslyToTrack:(SILTrack *)track;
- (void)audioEngineDidChangePlayingState:(BOOL)isPlaying;
- (void)audioEngineDidRequestNextTrack;
- (void)audioEngineDidRequestPreviousTrack;
@end

@interface SILAudioEngine : NSObject

+ (instancetype)sharedEngine;

@property (weak, nonatomic) id<SILAudioEngineDelegate> delegate;
@property (readonly, assign, nonatomic) BOOL isPlaying;
@property (readonly, assign, nonatomic) double outputSampleRate;
@property (readonly, assign, nonatomic) NSTimeInterval currentTime;
@property (readonly, strong, nonatomic) SILTrack *currentTrack;

- (BOOL)playTrack:(SILTrack *)track artwork:(UIImage *)artwork error:(NSError **)outError;
- (void)setNextGaplessTrack:(SILTrack *)track artwork:(UIImage *)artwork;
- (void)pause;
- (void)resume;
- (void)stop;
- (void)seekToTime:(NSTimeInterval)seconds;

- (void)setEqualizerEnabled:(BOOL)enabled bandGains:(NSArray<NSNumber *> *)gains;

@end
