#import <UIKit/UIKit.h>
#import "PRModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface PRRingView : UIView

@property (nonatomic, strong) PRConfig *config;
@property (nonatomic, assign) NSInteger activeSegmentIndex;
@property (nonatomic, assign) PRPhase activePhase;
/// Elapsed fraction inside the current phase (0.0 .. 1.0).
@property (nonatomic, assign) double phaseProgress;
@property (nonatomic, assign) NSTimeInterval remainingSeconds;
@property (nonatomic, assign) BOOL isRunning;

- (void)refreshDisplay;

@end

NS_ASSUME_NONNULL_END
