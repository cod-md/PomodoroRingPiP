#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <AVKit/AVKit.h>
#import "PRModels.h"

NS_ASSUME_NONNULL_BEGIN

@protocol PRPiPControllerDelegate <NSObject>
- (void)pipDidRequestSetPlaying:(BOOL)playing;
- (void)pipDidChangeActiveState:(BOOL)active;
- (BOOL)pipIsTimerRunning;
@end

@interface PRPiPController : NSObject

@property (nonatomic, weak, nullable) id<PRPiPControllerDelegate> delegate;
@property (nonatomic, readonly) AVSampleBufferDisplayLayer *displayLayer;
@property (nonatomic, readonly) BOOL isActive;
@property (nonatomic, readonly) BOOL isSupported;

- (void)prepare;
- (void)togglePiP;
- (void)startPiP;
- (void)stopPiP;
- (void)renderConfig:(PRConfig *)config
        segmentIndex:(NSInteger)segIdx
               phase:(PRPhase)phase
       phaseProgress:(double)phaseProgress
    remainingSeconds:(NSTimeInterval)remainingSeconds
           isRunning:(BOOL)isRunning;
- (void)invalidatePlaybackState;

@end

NS_ASSUME_NONNULL_END
