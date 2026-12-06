#import <UIKit/UIKit.h>
#import "UI/Common/SILSilverChromeView.h"

@class SILTrack;

@protocol SILMiniPlayerBarDelegate <NSObject>
- (void)miniPlayerDidTapExpand:(id)sender;
- (void)miniPlayerDidTapPlayPause:(id)sender;
- (void)miniPlayerDidTapPrevious:(id)sender;
- (void)miniPlayerDidTapNext:(id)sender;
- (void)miniPlayerDidTapEqualizer:(id)sender;
- (void)miniPlayerDidTapQueue:(id)sender;
@end

@interface SILMiniPlayerBar : SILSilverChromeView
@property (weak, nonatomic) id<SILMiniPlayerBarDelegate> delegate;

- (void)configureWithTrack:(SILTrack *)track
                 isPlaying:(BOOL)isPlaying
                  progress:(CGFloat)progress
                   artwork:(UIImage *)artwork;
- (void)updateProgressRatio:(CGFloat)progress;
@end
