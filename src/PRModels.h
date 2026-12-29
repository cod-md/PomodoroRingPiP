#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString * const kPRPrefsPath;
FOUNDATION_EXPORT NSString * const kPRReloadNotification;
FOUNDATION_EXPORT NSString * const kPROpenEditorNotification;
FOUNDATION_EXPORT NSString * const kPRResetPositionNotification;

typedef NS_ENUM(NSInteger, PRCenterTextMode) {
    PRCenterTextModeTimeAndPhase = 0,
    PRCenterTextModeTimeOnly = 1,
    PRCenterTextModeNone = 2,
};

typedef NS_ENUM(NSInteger, PRPhase) {
    PRPhaseStudy = 0,
    PRPhaseBreak = 1,
};

@interface PRSegment : NSObject <NSCopying>
@property (nonatomic, copy) NSString *segmentId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *colorHex;
@property (nonatomic, assign) double studyMinutes;
@property (nonatomic, assign) double breakMinutes;
/// 0 = auto-proportional to (studyMinutes + breakMinutes); >0 = custom relative weight on circle.
@property (nonatomic, assign) double customWeight;

- (double)totalMinutes;
- (double)effectiveWeight;
- (UIColor *)uiColor;
- (NSDictionary *)toDictionary;
+ (instancetype)fromDictionary:(NSDictionary *)dict;
+ (instancetype)segmentWithName:(NSString *)name
                       colorHex:(NSString *)hex
                   studyMinutes:(double)studyMinutes
                   breakMinutes:(double)breakMinutes
                   customWeight:(double)customWeight;
@end

@interface PRConfig : NSObject <NSCopying>
@property (nonatomic, assign) BOOL enabled;
@property (nonatomic, assign) BOOL touchThrough;
@property (nonatomic, assign) BOOL loopCycle;
@property (nonatomic, assign) BOOL showStudyBreakSplit;
@property (nonatomic, assign) BOOL soundEnabled;
@property (nonatomic, assign) BOOL hapticEnabled;
@property (nonatomic, assign) PRCenterTextMode centerTextMode;

@property (nonatomic, assign) CGFloat overallOpacity;   // 0.05 .. 1.0
@property (nonatomic, assign) CGFloat fillOpacity;      // 0.00 .. 0.70
@property (nonatomic, assign) CGFloat diameter;         // 72 .. 340 pt
@property (nonatomic, assign) CGFloat ringThickness;    // 4 .. 44 pt
@property (nonatomic, assign) CGFloat startAngleDeg;    // 0 .. 360 (0 = 12 o'clock)
@property (nonatomic, assign) CGFloat gapDegrees;       // 0 .. 12

/// Normalized center position (0..1 of screen width/height) so rotation keeps it on screen.
@property (nonatomic, assign) CGFloat centerXRatio;
@property (nonatomic, assign) CGFloat centerYRatio;

@property (nonatomic, strong) NSMutableArray<PRSegment *> *segments;

+ (instancetype)defaultConfig;
+ (instancetype)loadFromDisk;
- (BOOL)saveToDisk;
- (NSDictionary *)toDictionary;
+ (instancetype)fromDictionary:(NSDictionary *)dict;
- (void)normalize;
- (NSArray<NSNumber *> *)segmentFractions; // sums to 1.0, matches self.segments order
- (double)totalStudyMinutes;
- (double)totalBreakMinutes;
@end

UIColor *PRColorFromHex(NSString *hexString, CGFloat alpha);
NSString *PRHexFromColor(UIColor *color);
NSString *PRFormatDuration(NSTimeInterval seconds);
NSArray<NSString *> *PRPaletteHexColors(void);
void PRPostDarwinNotification(NSString *name);

NS_ASSUME_NONNULL_END
