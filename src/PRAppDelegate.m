#import "PRAppDelegate.h"
#import "PRMainViewController.h"

@implementation PRAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [UIColor colorWithRed:0.06 green:0.07 blue:0.09 alpha:1.0];
    self.window.rootViewController = [[PRMainViewController alloc] init];
    [self.window makeKeyAndVisible];
    return YES;
}

@end
