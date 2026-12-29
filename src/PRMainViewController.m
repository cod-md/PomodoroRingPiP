#import "PRMainViewController.h"
#import "PRModels.h"
#import "PRPiPController.h"
#import "PRRingView.h"
#import "PRSettingsView.h"
#import <AudioToolbox/AudioToolbox.h>

@interface PRMainViewController () <PRSettingsViewDelegate, PRPiPControllerDelegate>
@property (nonatomic, strong) PRConfig *config;
@property (nonatomic, strong) PRPiPController *pipController;
@property (nonatomic, strong) UIView *previewCard;
@property (nonatomic, strong) PRRingView *ringView;
@property (nonatomic, strong) UIView *pipHostView;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UIButton *pipButton;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) PRSettingsView *settingsView;

@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *portraitConstraints;
@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *landscapeConstraints;

@property (nonatomic, assign) NSInteger activeSegmentIndex;
@property (nonatomic, assign) PRPhase activePhase;
@property (nonatomic, assign) NSTimeInterval remainingSeconds;
@property (nonatomic, assign) NSTimeInterval phaseTotalSeconds;
@property (nonatomic, assign) CFAbsoluteTime phaseEndTimestamp;
@property (nonatomic, assign) BOOL isRunning;
@property (nonatomic, strong, nullable) NSTimer *tickTimer;
@property (nonatomic, assign) CFAbsoluteTime lastPiPFrameTime;
@end

@implementation PRMainViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.06 green:0.07 blue:0.09 alpha:1.0];

    self.config = [PRConfig loadFromDisk];
    self.activeSegmentIndex = 0;
    self.activePhase = PRPhaseStudy;
    [self loadPhaseDuration];

    self.pipController = [[PRPiPController alloc] init];
    self.pipController.delegate = self;
    [self.pipController prepare];

    [self buildUI];
    [self refreshAllViewsForcePiP:YES];
    [self ensureTickTimer];
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return UIStatusBarStyleLightContent;
}

- (void)buildUI {
    self.previewCard = [[UIView alloc] init];
    self.previewCard.translatesAutoresizingMaskIntoConstraints = NO;
    self.previewCard.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.05];
    self.previewCard.layer.cornerRadius = 22.0;
    self.previewCard.layer.cornerCurve = kCACornerCurveContinuous;
    self.previewCard.layer.borderWidth = 1.0;
    self.previewCard.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.12].CGColor;
    [self.view addSubview:self.previewCard];

    // Hidden tiny host layer required by AVSampleBufferDisplayLayer to stay attached
    self.pipHostView = [[UIView alloc] init];
    self.pipHostView.translatesAutoresizingMaskIntoConstraints = NO;
    self.pipHostView.alpha = 0.01;
    self.pipHostView.userInteractionEnabled = NO;
    [self.previewCard addSubview:self.pipHostView];
    [self.pipHostView.layer addSublayer:self.pipController.displayLayer];

    self.ringView = [[PRRingView alloc] initWithFrame:CGRectMake(0, 0, 220, 220)];
    self.ringView.translatesAutoresizingMaskIntoConstraints = NO;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(togglePlayPause)];
    [self.ringView addGestureRecognizer:tap];
    [self.previewCard addSubview:self.ringView];

    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    self.statusLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.75];
    self.statusLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    self.statusLabel.numberOfLines = 2;
    [self.previewCard addSubview:self.statusLabel];

    self.playButton = [self makeButton:@"Start" bg:[UIColor colorWithRed:0.10 green:0.56 blue:0.62 alpha:0.95] sel:@selector(togglePlayPause)];
    UIButton *skipBtn = [self makeButton:@"Skip" bg:[UIColor colorWithWhite:1.0 alpha:0.14] sel:@selector(skipPhase)];
    UIButton *resetBtn = [self makeButton:@"Reset" bg:[UIColor colorWithWhite:1.0 alpha:0.14] sel:@selector(resetTimer)];
    self.pipButton = [self makeButton:@"Float in PiP" bg:[UIColor colorWithRed:0.46 green:0.35 blue:0.95 alpha:0.92] sel:@selector(handleTogglePiP)];

    UIStackView *btnRow1 = [[UIStackView alloc] initWithArrangedSubviews:@[self.playButton, skipBtn, resetBtn]];
    btnRow1.translatesAutoresizingMaskIntoConstraints = NO;
    btnRow1.axis = UILayoutConstraintAxisHorizontal;
    btnRow1.distribution = UIStackViewDistributionFillEqually;
    btnRow1.spacing = 8.0;
    [self.previewCard addSubview:btnRow1];

    [self.previewCard addSubview:self.pipButton];

    self.settingsView = [[PRSettingsView alloc] initWithConfig:self.config];
    self.settingsView.translatesAutoresizingMaskIntoConstraints = NO;
    self.settingsView.delegate = self;
    [self.view addSubview:self.settingsView];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.pipHostView.widthAnchor constraintEqualToConstant:64],
        [self.pipHostView.heightAnchor constraintEqualToConstant:64],
        [self.pipHostView.centerXAnchor constraintEqualToAnchor:self.ringView.centerXAnchor],
        [self.pipHostView.centerYAnchor constraintEqualToAnchor:self.ringView.centerYAnchor],

        [self.ringView.centerXAnchor constraintEqualToAnchor:self.previewCard.centerXAnchor],
        [self.ringView.topAnchor constraintEqualToAnchor:self.previewCard.topAnchor constant:16],
        [self.ringView.widthAnchor constraintEqualToAnchor:self.ringView.heightAnchor],
        [self.ringView.heightAnchor constraintLessThanOrEqualToConstant:280],
        [self.ringView.heightAnchor constraintGreaterThanOrEqualToConstant:150],
        [self.ringView.bottomAnchor constraintLessThanOrEqualToAnchor:self.statusLabel.topAnchor constant:-10],

        [self.statusLabel.leadingAnchor constraintEqualToAnchor:self.previewCard.leadingAnchor constant:14],
        [self.statusLabel.trailingAnchor constraintEqualToAnchor:self.previewCard.trailingAnchor constant:-14],
        [self.statusLabel.bottomAnchor constraintEqualToAnchor:btnRow1.topAnchor constant:-10],

        [btnRow1.leadingAnchor constraintEqualToAnchor:self.previewCard.leadingAnchor constant:14],
        [btnRow1.trailingAnchor constraintEqualToAnchor:self.previewCard.trailingAnchor constant:-14],
        [btnRow1.bottomAnchor constraintEqualToAnchor:self.pipButton.topAnchor constant:-8],
        [btnRow1.heightAnchor constraintEqualToConstant:40],

        [self.pipButton.leadingAnchor constraintEqualToAnchor:self.previewCard.leadingAnchor constant:14],
        [self.pipButton.trailingAnchor constraintEqualToAnchor:self.previewCard.trailingAnchor constant:-14],
        [self.pipButton.bottomAnchor constraintEqualToAnchor:self.previewCard.bottomAnchor constant:-14],
        [self.pipButton.heightAnchor constraintEqualToConstant:42],
    ]];

    NSLayoutConstraint *ringPrefH = [self.ringView.heightAnchor constraintEqualToConstant:230];
    ringPrefH.priority = UILayoutPriorityDefaultHigh;
    ringPrefH.active = YES;

    self.portraitConstraints = @[
        [self.previewCard.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],
        [self.previewCard.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:14],
        [self.previewCard.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-14],
        [self.previewCard.heightAnchor constraintLessThanOrEqualToAnchor:safe.heightAnchor multiplier:0.46],

        [self.settingsView.topAnchor constraintEqualToAnchor:self.previewCard.bottomAnchor constant:12],
        [self.settingsView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:14],
        [self.settingsView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-14],
        [self.settingsView.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-12],
    ];

    self.landscapeConstraints = @[
        [self.previewCard.topAnchor constraintEqualToAnchor:safe.topAnchor constant:14],
        [self.previewCard.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [self.previewCard.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-14],
        [self.previewCard.widthAnchor constraintEqualToAnchor:safe.widthAnchor multiplier:0.46],

        [self.settingsView.topAnchor constraintEqualToAnchor:safe.topAnchor constant:14],
        [self.settingsView.leadingAnchor constraintEqualToAnchor:self.previewCard.trailingAnchor constant:14],
        [self.settingsView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [self.settingsView.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-14],
    ];

    [self updateLayoutForSize:self.view.bounds.size];
}

- (UIButton *)makeButton:(NSString *)title bg:(UIColor *)bg sel:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    btn.backgroundColor = bg;
    btn.layer.cornerRadius = 11.0;
    btn.layer.cornerCurve = kCACornerCurveContinuous;
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.pipController.displayLayer.frame = self.pipHostView.bounds;
    [self updateLayoutForSize:self.view.bounds.size];
}

- (void)updateLayoutForSize:(CGSize)size {
    BOOL isWide = size.width >= 700 && size.width > size.height * 1.05;
    if (isWide) {
        [NSLayoutConstraint deactivateConstraints:self.portraitConstraints];
        [NSLayoutConstraint activateConstraints:self.landscapeConstraints];
    } else {
        [NSLayoutConstraint deactivateConstraints:self.landscapeConstraints];
        [NSLayoutConstraint activateConstraints:self.portraitConstraints];
    }
}

#pragma mark - Timer

- (void)loadPhaseDuration {
    if (self.config.segments.count == 0) return;
    if (self.activeSegmentIndex < 0 || self.activeSegmentIndex >= (NSInteger)self.config.segments.count) {
        self.activeSegmentIndex = 0;
    }
    PRSegment *seg = self.config.segments[self.activeSegmentIndex];
    double mins = (self.activePhase == PRPhaseStudy) ? seg.studyMinutes : seg.breakMinutes;
    if (mins <= 0.0) {
        self.activePhase = PRPhaseStudy;
        mins = MAX(0.5, seg.studyMinutes);
    }
    self.phaseTotalSeconds = mins * 60.0;
    self.remainingSeconds = self.phaseTotalSeconds;
    self.phaseEndTimestamp = CFAbsoluteTimeGetCurrent() + self.remainingSeconds;
}

- (void)ensureTickTimer {
    if (self.tickTimer) return;
    __weak typeof(self) weakSelf = self;
    NSTimer *t = [NSTimer timerWithTimeInterval:0.25 repeats:YES block:^(NSTimer * _Nonnull timer) {
        [weakSelf handleTick];
    }];
    [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
    self.tickTimer = t;
}

- (void)handleTick {
    if (self.isRunning) {
        NSTimeInterval left = self.phaseEndTimestamp - CFAbsoluteTimeGetCurrent();
        if (left <= 0.0) {
            [self playTransitionAlert];
            [self advancePhase];
            [self refreshAllViewsForcePiP:YES];
            return;
        }
        self.remainingSeconds = left;
    }
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    BOOL pushPiP = (now - self.lastPiPFrameTime) >= 0.95;
    [self refreshAllViewsForcePiP:pushPiP];
}

- (void)togglePlayPause {
    if (self.isRunning) {
        self.remainingSeconds = MAX(0.0, self.phaseEndTimestamp - CFAbsoluteTimeGetCurrent());
        self.isRunning = NO;
    } else {
        if (self.remainingSeconds <= 0.1) [self loadPhaseDuration];
        self.phaseEndTimestamp = CFAbsoluteTimeGetCurrent() + self.remainingSeconds;
        self.isRunning = YES;
    }
    if (self.config.hapticEnabled) {
        UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [g impactOccurred];
    }
    [self.pipController invalidatePlaybackState];
    [self refreshAllViewsForcePiP:YES];
}

- (void)skipPhase {
    [self advancePhase];
    [self refreshAllViewsForcePiP:YES];
}

- (void)advancePhase {
    if (self.config.segments.count == 0) return;
    PRSegment *cur = self.config.segments[self.activeSegmentIndex];
    if (self.activePhase == PRPhaseStudy && cur.breakMinutes > 0.0) {
        self.activePhase = PRPhaseBreak;
        [self loadPhaseDuration];
        return;
    }
    NSInteger nextIdx = self.activeSegmentIndex + 1;
    if (nextIdx >= (NSInteger)self.config.segments.count) {
        if (!self.config.loopCycle) {
            self.activeSegmentIndex = 0;
            self.activePhase = PRPhaseStudy;
            self.isRunning = NO;
            [self loadPhaseDuration];
            [self.pipController invalidatePlaybackState];
            return;
        }
        nextIdx = 0;
    }
    self.activeSegmentIndex = nextIdx;
    self.activePhase = PRPhaseStudy;
    [self loadPhaseDuration];
}

- (void)resetTimer {
    self.isRunning = NO;
    self.activeSegmentIndex = 0;
    self.activePhase = PRPhaseStudy;
    [self loadPhaseDuration];
    [self.pipController invalidatePlaybackState];
    [self refreshAllViewsForcePiP:YES];
}

- (void)handleTogglePiP {
    [self refreshAllViewsForcePiP:YES];
    [self.pipController togglePiP];
}

- (void)playTransitionAlert {
    if (self.config.hapticEnabled) {
        UINotificationFeedbackGenerator *g = [[UINotificationFeedbackGenerator alloc] init];
        [g notificationOccurred:UINotificationFeedbackTypeSuccess];
    }
    if (self.config.soundEnabled) {
        AudioServicesPlaySystemSound(1057);
    }
}

- (void)refreshAllViewsForcePiP:(BOOL)forcePiP {
    [self.config normalize];
    if (self.activeSegmentIndex >= (NSInteger)self.config.segments.count) {
        self.activeSegmentIndex = 0;
        self.activePhase = PRPhaseStudy;
        [self loadPhaseDuration];
    }
    double prog = self.phaseTotalSeconds > 0.0 ? (1.0 - (self.remainingSeconds / self.phaseTotalSeconds)) : 0.0;
    prog = fmin(1.0, fmax(0.0, prog));

    self.ringView.config = self.config;
    self.ringView.activeSegmentIndex = self.activeSegmentIndex;
    self.ringView.activePhase = self.activePhase;
    self.ringView.phaseProgress = prog;
    self.ringView.remainingSeconds = self.remainingSeconds;
    self.ringView.isRunning = self.isRunning;
    [self.ringView refreshDisplay];

    PRSegment *seg = self.config.segments[self.activeSegmentIndex];
    NSString *phaseStr = self.activePhase == PRPhaseStudy ? @"STUDY" : @"BREAK";
    self.statusLabel.text = [NSString stringWithFormat:@"%@ · %@ (%@)\nTap circle to %@ · %@",
                             seg.name, phaseStr, PRFormatDuration(self.remainingSeconds),
                             self.isRunning ? @"pause" : @"start",
                             self.pipController.isActive ? @"Floating in PiP" : @"Ready for PiP"];

    [self.playButton setTitle:(self.isRunning ? @"Pause" : @"Start") forState:UIControlStateNormal];
    [self.pipButton setTitle:(self.pipController.isActive ? @"Stop Floating PiP" : @"Float in PiP") forState:UIControlStateNormal];

    if (forcePiP) {
        self.lastPiPFrameTime = CFAbsoluteTimeGetCurrent();
        [self.pipController renderConfig:self.config
                            segmentIndex:self.activeSegmentIndex
                                   phase:self.activePhase
                           phaseProgress:prog
                        remainingSeconds:self.remainingSeconds
                               isRunning:self.isRunning];
    }
}

#pragma mark - PRPiPControllerDelegate

- (void)pipDidRequestSetPlaying:(BOOL)playing {
    if (playing != self.isRunning) {
        [self togglePlayPause];
    }
}

- (void)pipDidChangeActiveState:(BOOL)active {
    (void)active;
    [self refreshAllViewsForcePiP:YES];
}

- (BOOL)pipIsTimerRunning {
    return self.isRunning;
}

#pragma mark - PRSettingsViewDelegate

- (void)settingsDidChangeConfig:(PRConfig *)config {
    self.config = config;
    [self.config saveToDisk];
    if (!self.isRunning) [self loadPhaseDuration];
    [self refreshAllViewsForcePiP:YES];
}

- (void)settingsDidRequestClose {
    [self.view endEditing:YES];
}

- (void)settingsDidRequestTogglePlay {
    [self togglePlayPause];
}

- (void)settingsDidRequestSkipPhase {
    [self skipPhase];
}

- (void)settingsDidRequestResetTimer {
    [self resetTimer];
}

- (void)settingsDidRequestResetPosition {
    [self handleTogglePiP];
}

- (void)settingsDidRequestHideCircle {
    [self.pipController stopPiP];
}

- (void)settingsDidRequestResetDefaults {
    self.config = [PRConfig defaultConfig];
    [self.config saveToDisk];
    [self resetTimer];
    self.settingsView.config = self.config;
    [self.settingsView reloadUI];
}

- (BOOL)settingsIsTimerRunning {
    return self.isRunning;
}

@end
