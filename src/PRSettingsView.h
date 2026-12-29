#import <UIKit/UIKit.h>
#import "PRModels.h"

NS_ASSUME_NONNULL_BEGIN

@protocol PRSettingsViewDelegate <NSObject>
- (void)settingsDidChangeConfig:(PRConfig *)config;
- (void)settingsDidRequestClose;
- (void)settingsDidRequestTogglePlay;
- (void)settingsDidRequestSkipPhase;
- (void)settingsDidRequestResetTimer;
- (void)settingsDidRequestResetPosition;
- (void)settingsDidRequestHideCircle;
- (void)settingsDidRequestResetDefaults;
- (BOOL)settingsIsTimerRunning;
@end

@interface PRSettingsView : UIView

@property (nonatomic, weak, nullable) id<PRSettingsViewDelegate> delegate;
@property (nonatomic, strong) PRConfig *config;

- (instancetype)initWithConfig:(PRConfig *)config;
- (void)reloadUI;

@end

NS_ASSUME_NONNULL_END
