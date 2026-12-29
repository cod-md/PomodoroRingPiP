#import "PRModels.h"

NSString * const kPRPrefsPath = @"pomodororing.json";
NSString * const kPRReloadNotification = @"com.codmd.pomodororingpip/reload";
NSString * const kPROpenEditorNotification = @"com.codmd.pomodororingpip/open-editor";
NSString * const kPRResetPositionNotification = @"com.codmd.pomodororingpip/reset-position";

static NSString *PRSandboxPrefsFilePath(void) {
    NSArray<NSString *> *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *docs = paths.firstObject ?: NSTemporaryDirectory();
    return [docs stringByAppendingPathComponent:kPRPrefsPath];
}

static double PRClampDouble(double v, double lo, double hi) {
    if (!isfinite(v)) return lo;
    return fmin(hi, fmax(lo, v));
}

void PRPostDarwinNotification(NSString *name) {
    (void)name;
}

NSArray<NSString *> *PRPaletteHexColors(void) {
    return @[
        @"#FF6B6B", // Coral Red
        @"#4ECDC4", // Teal
        @"#FFE66D", // Warm Yellow
        @"#7C5CFC", // Violet
        @"#34C759", // Mint Green
        @"#FF9F0A", // Amber Orange
        @"#0A84FF", // Sky Blue
        @"#FF375F", // Rose Pink
        @"#64D2FF", // Ice Cyan
        @"#BF5AF2", // Soft Purple
    ];
}

UIColor *PRColorFromHex(NSString *hexString, CGFloat alpha) {
    NSString *clean = [[hexString ?: @"" stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
                       stringByReplacingOccurrencesOfString:@"#" withString:@""];
    if (clean.length == 3) {
        unichar r = [clean characterAtIndex:0];
        unichar g = [clean characterAtIndex:1];
        unichar b = [clean characterAtIndex:2];
        clean = [NSString stringWithFormat:@"%C%C%C%C%C%C", r, r, g, g, b, b];
    }
    if (clean.length != 6) {
        return [UIColor colorWithRed:0.30 green:0.80 blue:0.77 alpha:alpha];
    }
    unsigned int rgb = 0;
    NSScanner *scanner = [NSScanner scannerWithString:clean];
    if (![scanner scanHexInt:&rgb]) {
        return [UIColor colorWithRed:0.30 green:0.80 blue:0.77 alpha:alpha];
    }
    CGFloat red = ((rgb >> 16) & 0xFF) / 255.0;
    CGFloat green = ((rgb >> 8) & 0xFF) / 255.0;
    CGFloat blue = (rgb & 0xFF) / 255.0;
    return [UIColor colorWithRed:red green:green blue:blue alpha:alpha];
}

NSString *PRHexFromColor(UIColor *color) {
    CGFloat r = 0, g = 0, b = 0, a = 1;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) {
        return @"#4ECDC4";
    }
    int ri = (int)llround(PRClampDouble(r, 0.0, 1.0) * 255.0);
    int gi = (int)llround(PRClampDouble(g, 0.0, 1.0) * 255.0);
    int bi = (int)llround(PRClampDouble(b, 0.0, 1.0) * 255.0);
    return [NSString stringWithFormat:@"#%02X%02X%02X", ri, gi, bi];
}

NSString *PRFormatDuration(NSTimeInterval seconds) {
    NSInteger total = MAX(0, (NSInteger)ceil(seconds));
    NSInteger hrs = total / 3600;
    NSInteger mins = (total % 3600) / 60;
    NSInteger secs = total % 60;
    if (hrs > 0) {
        return [NSString stringWithFormat:@"%ld:%02ld:%02ld", (long)hrs, (long)mins, (long)secs];
    }
    return [NSString stringWithFormat:@"%02ld:%02ld", (long)mins, (long)secs];
}

@implementation PRSegment

+ (instancetype)segmentWithName:(NSString *)name
                       colorHex:(NSString *)hex
                   studyMinutes:(double)studyMinutes
                   breakMinutes:(double)breakMinutes
                   customWeight:(double)customWeight {
    PRSegment *seg = [[PRSegment alloc] init];
    seg.segmentId = [NSUUID UUID].UUIDString;
    seg.name = name.length > 0 ? name : @"Part";
    seg.colorHex = hex.length > 0 ? hex.uppercaseString : @"#4ECDC4";
    seg.studyMinutes = PRClampDouble(studyMinutes, 0.5, 240.0);
    seg.breakMinutes = PRClampDouble(breakMinutes, 0.0, 120.0);
    seg.customWeight = PRClampDouble(customWeight, 0.0, 1000.0);
    return seg;
}

- (double)totalMinutes {
    return MAX(0.5, self.studyMinutes + self.breakMinutes);
}

- (double)effectiveWeight {
    return self.customWeight > 0.01 ? self.customWeight : [self totalMinutes];
}

- (UIColor *)uiColor {
    return PRColorFromHex(self.colorHex, 1.0);
}

- (id)copyWithZone:(NSZone *)zone {
    PRSegment *copy = [[PRSegment allocWithZone:zone] init];
    copy.segmentId = [self.segmentId copy];
    copy.name = [self.name copy];
    copy.colorHex = [self.colorHex copy];
    copy.studyMinutes = self.studyMinutes;
    copy.breakMinutes = self.breakMinutes;
    copy.customWeight = self.customWeight;
    return copy;
}

- (NSDictionary *)toDictionary {
    return @{
        @"segmentId": self.segmentId ?: [NSUUID UUID].UUIDString,
        @"name": self.name ?: @"Part",
        @"colorHex": self.colorHex ?: @"#4ECDC4",
        @"studyMinutes": @(self.studyMinutes),
        @"breakMinutes": @(self.breakMinutes),
        @"customWeight": @(self.customWeight),
    };
}

+ (instancetype)fromDictionary:(NSDictionary *)dict {
    NSString *name = [dict[@"name"] isKindOfClass:[NSString class]] ? dict[@"name"] : @"Part";
    NSString *hex = [dict[@"colorHex"] isKindOfClass:[NSString class]] ? dict[@"colorHex"] : @"#4ECDC4";
    double study = [dict[@"studyMinutes"] respondsToSelector:@selector(doubleValue)] ? [dict[@"studyMinutes"] doubleValue] : 25.0;
    double brk = [dict[@"breakMinutes"] respondsToSelector:@selector(doubleValue)] ? [dict[@"breakMinutes"] doubleValue] : 5.0;
    double weight = [dict[@"customWeight"] respondsToSelector:@selector(doubleValue)] ? [dict[@"customWeight"] doubleValue] : 0.0;
    PRSegment *seg = [PRSegment segmentWithName:name colorHex:hex studyMinutes:study breakMinutes:brk customWeight:weight];
    if ([dict[@"segmentId"] isKindOfClass:[NSString class]] && [dict[@"segmentId"] length] > 0) {
        seg.segmentId = dict[@"segmentId"];
    }
    return seg;
}

@end

@implementation PRConfig

+ (instancetype)defaultConfig {
    PRConfig *cfg = [[PRConfig alloc] init];
    cfg.enabled = YES;
    cfg.touchThrough = NO;
    cfg.loopCycle = YES;
    cfg.showStudyBreakSplit = YES;
    cfg.soundEnabled = YES;
    cfg.hapticEnabled = YES;
    cfg.centerTextMode = PRCenterTextModeTimeAndPhase;

    cfg.overallOpacity = 0.58;
    cfg.fillOpacity = 0.14;
    cfg.diameter = 152.0;
    cfg.ringThickness = 18.0;
    cfg.startAngleDeg = 0.0; // 0 = 12 o'clock
    cfg.gapDegrees = 3.0;

    cfg.centerXRatio = 0.86;
    cfg.centerYRatio = 0.24;

    cfg.segments = [NSMutableArray arrayWithObjects:
                    [PRSegment segmentWithName:@"Focus 1" colorHex:@"#FF6B6B" studyMinutes:25 breakMinutes:5 customWeight:0],
                    [PRSegment segmentWithName:@"Focus 2" colorHex:@"#4ECDC4" studyMinutes:25 breakMinutes:5 customWeight:0],
                    [PRSegment segmentWithName:@"Focus 3" colorHex:@"#FFE66D" studyMinutes:25 breakMinutes:5 customWeight:0],
                    [PRSegment segmentWithName:@"Deep" colorHex:@"#7C5CFC" studyMinutes:45 breakMinutes:15 customWeight:0],
                    nil];
    return cfg;
}

- (void)normalize {
    self.overallOpacity = PRClampDouble(self.overallOpacity, 0.05, 1.0);
    self.fillOpacity = PRClampDouble(self.fillOpacity, 0.0, 0.70);
    self.diameter = PRClampDouble(self.diameter, 72.0, 340.0);
    self.ringThickness = PRClampDouble(self.ringThickness, 4.0, MIN(44.0, self.diameter * 0.42));
    self.startAngleDeg = fmod(self.startAngleDeg, 360.0);
    if (self.startAngleDeg < 0) self.startAngleDeg += 360.0;
    self.gapDegrees = PRClampDouble(self.gapDegrees, 0.0, 12.0);
    self.centerXRatio = PRClampDouble(self.centerXRatio, 0.05, 0.95);
    self.centerYRatio = PRClampDouble(self.centerYRatio, 0.05, 0.95);
    if (self.centerTextMode < 0 || self.centerTextMode > 2) {
        self.centerTextMode = PRCenterTextModeTimeAndPhase;
    }
    if (!self.segments || self.segments.count == 0) {
        self.segments = [NSMutableArray arrayWithObject:
                         [PRSegment segmentWithName:@"Focus 1" colorHex:@"#4ECDC4" studyMinutes:25 breakMinutes:5 customWeight:0]];
    }
    for (PRSegment *seg in self.segments) {
        seg.studyMinutes = PRClampDouble(seg.studyMinutes, 0.5, 240.0);
        seg.breakMinutes = PRClampDouble(seg.breakMinutes, 0.0, 120.0);
        seg.customWeight = PRClampDouble(seg.customWeight, 0.0, 1000.0);
    }
}

- (NSArray<NSNumber *> *)segmentFractions {
    [self normalize];
    double totalWeight = 0.0;
    for (PRSegment *seg in self.segments) {
        totalWeight += [seg effectiveWeight];
    }
    if (totalWeight <= 0.0) totalWeight = (double)self.segments.count;
    NSMutableArray<NSNumber *> *fracs = [NSMutableArray arrayWithCapacity:self.segments.count];
    for (PRSegment *seg in self.segments) {
        [fracs addObject:@([seg effectiveWeight] / totalWeight)];
    }
    return fracs;
}

- (double)totalStudyMinutes {
    double sum = 0.0;
    for (PRSegment *seg in self.segments) sum += seg.studyMinutes;
    return sum;
}

- (double)totalBreakMinutes {
    double sum = 0.0;
    for (PRSegment *seg in self.segments) sum += seg.breakMinutes;
    return sum;
}

- (id)copyWithZone:(NSZone *)zone {
    PRConfig *copy = [[PRConfig allocWithZone:zone] init];
    copy.enabled = self.enabled;
    copy.touchThrough = self.touchThrough;
    copy.loopCycle = self.loopCycle;
    copy.showStudyBreakSplit = self.showStudyBreakSplit;
    copy.soundEnabled = self.soundEnabled;
    copy.hapticEnabled = self.hapticEnabled;
    copy.centerTextMode = self.centerTextMode;
    copy.overallOpacity = self.overallOpacity;
    copy.fillOpacity = self.fillOpacity;
    copy.diameter = self.diameter;
    copy.ringThickness = self.ringThickness;
    copy.startAngleDeg = self.startAngleDeg;
    copy.gapDegrees = self.gapDegrees;
    copy.centerXRatio = self.centerXRatio;
    copy.centerYRatio = self.centerYRatio;
    copy.segments = [[NSMutableArray alloc] initWithArray:self.segments copyItems:YES];
    return copy;
}

- (NSDictionary *)toDictionary {
    NSMutableArray *segs = [NSMutableArray arrayWithCapacity:self.segments.count];
    for (PRSegment *s in self.segments) {
        [segs addObject:[s toDictionary]];
    }
    return @{
        @"enabled": @(self.enabled),
        @"touchThrough": @(self.touchThrough),
        @"loopCycle": @(self.loopCycle),
        @"showStudyBreakSplit": @(self.showStudyBreakSplit),
        @"soundEnabled": @(self.soundEnabled),
        @"hapticEnabled": @(self.hapticEnabled),
        @"centerTextMode": @(self.centerTextMode),
        @"overallOpacity": @(self.overallOpacity),
        @"fillOpacity": @(self.fillOpacity),
        @"diameter": @(self.diameter),
        @"ringThickness": @(self.ringThickness),
        @"startAngleDeg": @(self.startAngleDeg),
        @"gapDegrees": @(self.gapDegrees),
        @"centerXRatio": @(self.centerXRatio),
        @"centerYRatio": @(self.centerYRatio),
        @"segments": segs,
    };
}

+ (instancetype)fromDictionary:(NSDictionary *)dict {
    PRConfig *cfg = [PRConfig defaultConfig];
    if (![dict isKindOfClass:[NSDictionary class]]) return cfg;

    if (dict[@"enabled"]) cfg.enabled = [dict[@"enabled"] boolValue];
    if (dict[@"touchThrough"]) cfg.touchThrough = [dict[@"touchThrough"] boolValue];
    if (dict[@"loopCycle"]) cfg.loopCycle = [dict[@"loopCycle"] boolValue];
    if (dict[@"showStudyBreakSplit"]) cfg.showStudyBreakSplit = [dict[@"showStudyBreakSplit"] boolValue];
    if (dict[@"soundEnabled"]) cfg.soundEnabled = [dict[@"soundEnabled"] boolValue];
    if (dict[@"hapticEnabled"]) cfg.hapticEnabled = [dict[@"hapticEnabled"] boolValue];
    if (dict[@"centerTextMode"]) cfg.centerTextMode = (PRCenterTextMode)[dict[@"centerTextMode"] integerValue];

    if (dict[@"overallOpacity"]) cfg.overallOpacity = [dict[@"overallOpacity"] doubleValue];
    if (dict[@"fillOpacity"]) cfg.fillOpacity = [dict[@"fillOpacity"] doubleValue];
    if (dict[@"diameter"]) cfg.diameter = [dict[@"diameter"] doubleValue];
    if (dict[@"ringThickness"]) cfg.ringThickness = [dict[@"ringThickness"] doubleValue];
    if (dict[@"startAngleDeg"]) cfg.startAngleDeg = [dict[@"startAngleDeg"] doubleValue];
    if (dict[@"gapDegrees"]) cfg.gapDegrees = [dict[@"gapDegrees"] doubleValue];
    if (dict[@"centerXRatio"]) cfg.centerXRatio = [dict[@"centerXRatio"] doubleValue];
    if (dict[@"centerYRatio"]) cfg.centerYRatio = [dict[@"centerYRatio"] doubleValue];

    if ([dict[@"segments"] isKindOfClass:[NSArray class]]) {
        NSMutableArray<PRSegment *> *parsed = [NSMutableArray array];
        for (id item in dict[@"segments"]) {
            if ([item isKindOfClass:[NSDictionary class]]) {
                [parsed addObject:[PRSegment fromDictionary:(NSDictionary *)item]];
            }
        }
        if (parsed.count > 0) {
            cfg.segments = parsed;
        }
    }
    [cfg normalize];
    return cfg;
}

+ (instancetype)loadFromDisk {
    NSData *data = [NSData dataWithContentsOfFile:PRSandboxPrefsFilePath()];
    if (!data) {
        return [PRConfig defaultConfig];
    }
    NSError *err = nil;
    id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:&err];
    if (err || ![json isKindOfClass:[NSDictionary class]]) {
        return [PRConfig defaultConfig];
    }
    return [PRConfig fromDictionary:(NSDictionary *)json];
}

- (BOOL)saveToDisk {
    [self normalize];
    NSString *path = PRSandboxPrefsFilePath();
    NSString *dir = [path stringByDeletingLastPathComponent];
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:dir]) {
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    }
    NSError *err = nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:[self toDictionary]
                                                   options:NSJSONWritingPrettyPrinted
                                                     error:&err];
    if (err || !data) return NO;
    return [data writeToFile:path atomically:YES];
}

@end
