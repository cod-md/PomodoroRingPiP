#import "PRRingView.h"
#import <math.h>

static inline CGFloat PRDegToRad(CGFloat deg) {
    return deg * (CGFloat)M_PI / 180.0;
}

@interface PRRingView ()
@property (nonatomic, strong) UILabel *timeLabel;
@property (nonatomic, strong) UILabel *phaseLabel;
@end

@implementation PRRingView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.opaque = NO;
        self.clipsToBounds = NO;
        self.layer.shouldRasterize = NO;

        _config = [PRConfig defaultConfig];
        _activeSegmentIndex = 0;
        _activePhase = PRPhaseStudy;
        _phaseProgress = 0.0;
        _remainingSeconds = 25.0 * 60.0;
        _isRunning = NO;

        _timeLabel = [[UILabel alloc] init];
        _timeLabel.textAlignment = NSTextAlignmentCenter;
        _timeLabel.textColor = [UIColor whiteColor];
        _timeLabel.font = [UIFont monospacedDigitSystemFontOfSize:22 weight:UIFontWeightBold];
        _timeLabel.adjustsFontSizeToFitWidth = YES;
        _timeLabel.minimumScaleFactor = 0.45;
        _timeLabel.layer.shadowColor = [UIColor blackColor].CGColor;
        _timeLabel.layer.shadowOpacity = 0.65;
        _timeLabel.layer.shadowRadius = 4.0;
        _timeLabel.layer.shadowOffset = CGSizeMake(0, 1);
        [self addSubview:_timeLabel];

        _phaseLabel = [[UILabel alloc] init];
        _phaseLabel.textAlignment = NSTextAlignmentCenter;
        _phaseLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.92];
        _phaseLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
        _phaseLabel.adjustsFontSizeToFitWidth = YES;
        _phaseLabel.minimumScaleFactor = 0.55;
        _phaseLabel.numberOfLines = 1;
        _phaseLabel.layer.shadowColor = [UIColor blackColor].CGColor;
        _phaseLabel.layer.shadowOpacity = 0.65;
        _phaseLabel.layer.shadowRadius = 3.0;
        _phaseLabel.layer.shadowOffset = CGSizeMake(0, 1);
        [self addSubview:_phaseLabel];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self updateLabels];
}

- (void)refreshDisplay {
    if (!self.config) return;
    self.alpha = self.config.overallOpacity;
    [self updateLabels];
    [self setNeedsDisplay];
}

- (void)updateLabels {
    if (!self.config) return;
    PRCenterTextMode mode = self.config.centerTextMode;
    CGFloat d = MIN(self.bounds.size.width, self.bounds.size.height);
    CGFloat innerDiameter = MAX(24.0, d - (self.config.ringThickness * 2.0) - 10.0);

    if (mode == PRCenterTextModeNone || d < 64.0) {
        self.timeLabel.hidden = YES;
        self.phaseLabel.hidden = YES;
        return;
    }

    self.timeLabel.hidden = NO;
    self.timeLabel.text = PRFormatDuration(self.remainingSeconds);

    CGFloat timeFontSize = MAX(12.0, MIN(40.0, innerDiameter * 0.28));
    self.timeLabel.font = [UIFont monospacedDigitSystemFontOfSize:timeFontSize weight:UIFontWeightBold];

    CGFloat cx = self.bounds.size.width * 0.5;
    CGFloat cy = self.bounds.size.height * 0.5;
    CGFloat textWidth = innerDiameter * 0.88;

    if (mode == PRCenterTextModeTimeOnly) {
        self.phaseLabel.hidden = YES;
        self.timeLabel.frame = CGRectMake(cx - textWidth * 0.5, cy - timeFontSize * 0.65, textWidth, timeFontSize * 1.3);
        return;
    }

    self.phaseLabel.hidden = NO;
    PRSegment *seg = nil;
    if (self.activeSegmentIndex >= 0 && self.activeSegmentIndex < (NSInteger)self.config.segments.count) {
        seg = self.config.segments[self.activeSegmentIndex];
    }
    NSString *phaseWord = (self.activePhase == PRPhaseStudy) ? @"STUDY" : @"BREAK";
    NSString *stateIcon = self.isRunning ? @"" : @"⏸ ";
    NSString *segName = seg.name.length > 0 ? seg.name : @"Part";
    self.phaseLabel.text = [NSString stringWithFormat:@"%@%@ · %@", stateIcon, phaseWord, segName];

    CGFloat phaseFontSize = MAX(8.5, MIN(16.0, innerDiameter * 0.115));
    self.phaseLabel.font = [UIFont systemFontOfSize:phaseFontSize weight:UIFontWeightSemibold];

    CGFloat timeH = timeFontSize * 1.18;
    CGFloat phaseH = phaseFontSize * 1.35;
    CGFloat totalH = timeH + phaseH + 2.0;
    self.timeLabel.frame = CGRectMake(cx - textWidth * 0.5, cy - totalH * 0.5, textWidth, timeH);
    self.phaseLabel.frame = CGRectMake(cx - textWidth * 0.5, CGRectGetMaxY(self.timeLabel.frame) + 2.0, textWidth, phaseH);
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx || !self.config || self.config.segments.count == 0) return;

    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGPoint center = CGPointMake(w * 0.5, h * 0.5);
    CGFloat minSide = MIN(w, h);
    CGFloat thickness = MIN(self.config.ringThickness, minSide * 0.42);
    CGFloat outerInset = 6.0;
    CGFloat radius = MAX(10.0, (minSide * 0.5) - outerInset - (thickness * 0.5));
    CGFloat innerEdge = MAX(4.0, radius - thickness * 0.5);

    // Subtle dark backing inside ring when text is shown so contrast stays readable over bright apps
    if (self.config.centerTextMode != PRCenterTextModeNone && self.config.fillOpacity < 0.30) {
        CGContextSaveGState(ctx);
        CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0.0 alpha:0.20].CGColor);
        CGContextAddArc(ctx, center.x, center.y, innerEdge, 0, (CGFloat)(M_PI * 2.0), 0);
        CGContextFillPath(ctx);
        CGContextRestoreGState(ctx);
    }

    NSArray<NSNumber *> *fractions = [self.config segmentFractions];
    NSInteger count = (NSInteger)self.config.segments.count;
    CGFloat gapDeg = (count > 1) ? self.config.gapDegrees : 0.0;
    CGFloat totalAvailableDeg = MAX(30.0, 360.0 - (gapDeg * count));

    // 0 deg in config = 12 o'clock (-90 deg in CoreGraphics radians)
    CGFloat cursorDeg = -90.0 + self.config.startAngleDeg;

    for (NSInteger i = 0; i < count; i++) {
        PRSegment *seg = self.config.segments[i];
        CGFloat frac = (CGFloat)fractions[i].doubleValue;
        CGFloat sweepDeg = MAX(1.5, frac * totalAvailableDeg);
        CGFloat startRad = PRDegToRad(cursorDeg);
        CGFloat endRad = PRDegToRad(cursorDeg + sweepDeg);
        BOOL isActive = (i == self.activeSegmentIndex);

        UIColor *baseColor = [seg uiColor];

        // Optional translucent pie wedge inside the segment
        if (self.config.fillOpacity > 0.005 && innerEdge > 4.0) {
            CGContextSaveGState(ctx);
            CGFloat sliceAlpha = isActive ? MIN(0.82, self.config.fillOpacity * 1.35) : self.config.fillOpacity * 0.72;
            CGContextSetFillColorWithColor(ctx, [baseColor colorWithAlphaComponent:sliceAlpha].CGColor);
            CGContextMoveToPoint(ctx, center.x, center.y);
            CGContextAddArc(ctx, center.x, center.y, innerEdge, startRad, endRad, 0);
            CGContextClosePath(ctx);
            CGContextFillPath(ctx);
            CGContextRestoreGState(ctx);
        }

        double segTotal = [seg totalMinutes];
        double studyRatio = seg.breakMinutes > 0.0 ? (seg.studyMinutes / segTotal) : 1.0;
        CGFloat studySweepDeg = sweepDeg * (CGFloat)studyRatio;
        CGFloat splitRad = PRDegToRad(cursorDeg + studySweepDeg);

        CGFloat baseTrackAlpha = isActive ? 0.38 : 0.56;
        CGFloat arcWidth = isActive ? (thickness + 2.5) : thickness;
        CGLineCap capStyle = (gapDeg >= 1.5 && !self.config.showStudyBreakSplit) ? kCGLineCapRound : kCGLineCapButt;

        if (self.config.showStudyBreakSplit && seg.breakMinutes > 0.0 && sweepDeg > 4.0) {
            // Study sub-arc
            CGContextSaveGState(ctx);
            CGContextSetLineWidth(ctx, arcWidth);
            CGContextSetLineCap(ctx, kCGLineCapButt);
            CGContextSetStrokeColorWithColor(ctx, [baseColor colorWithAlphaComponent:isActive ? 0.42 : 0.78].CGColor);
            CGContextAddArc(ctx, center.x, center.y, radius, startRad, splitRad, 0);
            CGContextStrokePath(ctx);
            CGContextRestoreGState(ctx);

            // Break sub-arc (lighter softer tint of segment color)
            CGContextSaveGState(ctx);
            CGContextSetLineWidth(ctx, arcWidth);
            CGContextSetLineCap(ctx, kCGLineCapButt);
            UIColor *breakColor = [self lighterVariantOfColor:baseColor alpha:(isActive ? 0.28 : 0.44)];
            CGContextSetStrokeColorWithColor(ctx, breakColor.CGColor);
            CGContextAddArc(ctx, center.x, center.y, radius, splitRad, endRad, 0);
            CGContextStrokePath(ctx);
            CGContextRestoreGState(ctx);

            // Subtle white hairline dividing study & break
            CGContextSaveGState(ctx);
            CGContextSetLineWidth(ctx, 1.5);
            CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.65].CGColor);
            CGFloat rIn = radius - arcWidth * 0.5;
            CGFloat rOut = radius + arcWidth * 0.5;
            CGContextMoveToPoint(ctx, center.x + cos(splitRad) * rIn, center.y + sin(splitRad) * rIn);
            CGContextAddLineToPoint(ctx, center.x + cos(splitRad) * rOut, center.y + sin(splitRad) * rOut);
            CGContextStrokePath(ctx);
            CGContextRestoreGState(ctx);
        } else {
            CGContextSaveGState(ctx);
            CGContextSetLineWidth(ctx, arcWidth);
            CGContextSetLineCap(ctx, capStyle);
            CGContextSetStrokeColorWithColor(ctx, [baseColor colorWithAlphaComponent:baseTrackAlpha].CGColor);
            CGContextAddArc(ctx, center.x, center.y, radius, startRad, endRad, 0);
            CGContextStrokePath(ctx);
            CGContextRestoreGState(ctx);
        }

        // Active progress fill & live marker dot
        if (isActive) {
            double clampedProg = fmin(1.0, fmax(0.0, self.phaseProgress));
            CGFloat progStartRad;
            CGFloat progEndRad;
            UIColor *progColor;

            if (self.config.showStudyBreakSplit && seg.breakMinutes > 0.0) {
                if (self.activePhase == PRPhaseStudy) {
                    progStartRad = startRad;
                    progEndRad = startRad + (splitRad - startRad) * (CGFloat)clampedProg;
                    progColor = [baseColor colorWithAlphaComponent:1.0];
                } else {
                    // Fill study portion completely, then sweep break portion
                    CGContextSaveGState(ctx);
                    CGContextSetLineWidth(ctx, arcWidth);
                    CGContextSetStrokeColorWithColor(ctx, [baseColor colorWithAlphaComponent:0.92].CGColor);
                    CGContextAddArc(ctx, center.x, center.y, radius, startRad, splitRad, 0);
                    CGContextStrokePath(ctx);
                    CGContextRestoreGState(ctx);

                    progStartRad = splitRad;
                    progEndRad = splitRad + (endRad - splitRad) * (CGFloat)clampedProg;
                    progColor = [self lighterVariantOfColor:baseColor alpha:0.96];
                }
            } else {
                progStartRad = startRad;
                progEndRad = startRad + (endRad - startRad) * (CGFloat)clampedProg;
                progColor = (self.activePhase == PRPhaseStudy)
                    ? [baseColor colorWithAlphaComponent:1.0]
                    : [self lighterVariantOfColor:baseColor alpha:0.95];
            }

            if (progEndRad > progStartRad + 0.002) {
                CGContextSaveGState(ctx);
                CGContextSetLineWidth(ctx, arcWidth);
                CGContextSetLineCap(ctx, kCGLineCapButt);
                CGContextSetStrokeColorWithColor(ctx, progColor.CGColor);
                CGContextAddArc(ctx, center.x, center.y, radius, progStartRad, progEndRad, 0);
                CGContextStrokePath(ctx);
                CGContextRestoreGState(ctx);
            }

            // Active border halo for instant glance readability
            CGContextSaveGState(ctx);
            CGContextSetLineWidth(ctx, 1.5);
            CGContextSetStrokeColorWithColor(ctx, [UIColor colorWithWhite:1.0 alpha:0.75].CGColor);
            CGContextAddArc(ctx, center.x, center.y, radius + arcWidth * 0.5 + 1.0, startRad, endRad, 0);
            CGContextStrokePath(ctx);
            CGContextRestoreGState(ctx);

            // Live glowing bead dot
            CGFloat dotX = center.x + cos(progEndRad) * radius;
            CGFloat dotY = center.y + sin(progEndRad) * radius;
            CGFloat dotR = MAX(4.0, MIN(9.0, arcWidth * 0.36));
            CGContextSaveGState(ctx);
            CGContextSetShadowWithColor(ctx, CGSizeZero, 6.0, [baseColor colorWithAlphaComponent:0.9].CGColor);
            CGContextSetFillColorWithColor(ctx, [UIColor whiteColor].CGColor);
            CGContextFillEllipseInRect(ctx, CGRectMake(dotX - dotR, dotY - dotR, dotR * 2.0, dotR * 2.0));
            CGContextRestoreGState(ctx);
        }

        cursorDeg += sweepDeg + gapDeg;
    }
}

- (UIColor *)lighterVariantOfColor:(UIColor *)color alpha:(CGFloat)alpha {
    CGFloat r = 0, g = 0, b = 0, a = 1;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) {
        return [color colorWithAlphaComponent:alpha];
    }
    return [UIColor colorWithRed:r + (1.0 - r) * 0.55
                           green:g + (1.0 - g) * 0.55
                            blue:b + (1.0 - b) * 0.55
                           alpha:alpha];
}

@end
