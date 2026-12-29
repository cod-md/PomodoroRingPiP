#import "PRSettingsView.h"

@interface PRSliderActionBlock : NSObject
@property (nonatomic, copy) void (^handler)(UISlider *slider);
- (void)invoke:(UISlider *)sender;
@end

@implementation PRSliderActionBlock
- (void)invoke:(UISlider *)sender {
    if (self.handler) self.handler(sender);
}
@end

@interface PRButtonActionBlock : NSObject
@property (nonatomic, copy) void (^handler)(id sender);
- (void)invoke:(id)sender;
@end

@implementation PRButtonActionBlock
- (void)invoke:(id)sender {
    if (self.handler) self.handler(sender);
}
@end

@interface PRTextActionBlock : NSObject
@property (nonatomic, copy) void (^handler)(UITextField *field);
- (void)invoke:(UITextField *)sender;
@end

@implementation PRTextActionBlock
- (void)invoke:(UITextField *)sender {
    if (self.handler) self.handler(sender);
}
@end

@interface PRSettingsView () <UITextFieldDelegate>
@property (nonatomic, strong) UIVisualEffectView *blurView;
@property (nonatomic, strong) UISegmentedControl *tabControl;
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *contentStack;
@property (nonatomic, strong) NSMutableArray *actionTargets;
@property (nonatomic, assign) NSInteger editingSegmentIndex; // -1 = list view
@end

@implementation PRSettingsView

- (instancetype)initWithConfig:(PRConfig *)config {
    self = [super initWithFrame:CGRectMake(0, 0, 390, 560)];
    if (self) {
        _config = config;
        _actionTargets = [NSMutableArray array];
        _editingSegmentIndex = -1;

        self.layer.cornerRadius = 22.0;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.layer.shadowColor = [UIColor blackColor].CGColor;
        self.layer.shadowOpacity = 0.45;
        self.layer.shadowRadius = 22.0;
        self.layer.shadowOffset = CGSizeMake(0, 10);

        UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterialDark];
        _blurView = [[UIVisualEffectView alloc] initWithEffect:blur];
        _blurView.translatesAutoresizingMaskIntoConstraints = NO;
        _blurView.layer.cornerRadius = 22.0;
        _blurView.layer.cornerCurve = kCACornerCurveContinuous;
        _blurView.layer.masksToBounds = YES;
        _blurView.layer.borderWidth = 1.0;
        _blurView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.14].CGColor;
        [self addSubview:_blurView];

        UIView *host = _blurView.contentView;

        UILabel *titleLabel = [[UILabel alloc] init];
        titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        titleLabel.text = @"PomodoroRing";
        titleLabel.textColor = [UIColor whiteColor];
        titleLabel.font = [UIFont systemFontOfSize:18 weight:UIFontWeightBold];
        [host addSubview:titleLabel];

        UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        closeBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [closeBtn setTitle:@"Done" forState:UIControlStateNormal];
        closeBtn.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        [closeBtn setTitleColor:[UIColor systemTealColor] forState:UIControlStateNormal];
        [closeBtn addTarget:self action:@selector(handleClose) forControlEvents:UIControlEventTouchUpInside];
        [host addSubview:closeBtn];

        // Allow dragging the settings panel by its header
        UIPanGestureRecognizer *drag = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleHeaderDrag:)];
        [host addGestureRecognizer:drag];

        _tabControl = [[UISegmentedControl alloc] initWithItems:@[@"Parts", @"Look", @"Controls"]];
        _tabControl.translatesAutoresizingMaskIntoConstraints = NO;
        _tabControl.selectedSegmentIndex = 0;
        [_tabControl addTarget:self action:@selector(handleTabChange) forControlEvents:UIControlEventValueChanged];
        [host addSubview:_tabControl];

        _scrollView = [[UIScrollView alloc] init];
        _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
        _scrollView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
        [host addSubview:_scrollView];

        _contentStack = [[UIStackView alloc] init];
        _contentStack.translatesAutoresizingMaskIntoConstraints = NO;
        _contentStack.axis = UILayoutConstraintAxisVertical;
        _contentStack.spacing = 12.0;
        [_scrollView addSubview:_contentStack];

        [NSLayoutConstraint activateConstraints:@[
            [_blurView.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_blurView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [_blurView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_blurView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],

            [titleLabel.topAnchor constraintEqualToAnchor:host.topAnchor constant:16],
            [titleLabel.leadingAnchor constraintEqualToAnchor:host.leadingAnchor constant:18],

            [closeBtn.centerYAnchor constraintEqualToAnchor:titleLabel.centerYAnchor],
            [closeBtn.trailingAnchor constraintEqualToAnchor:host.trailingAnchor constant:-18],

            [_tabControl.topAnchor constraintEqualToAnchor:titleLabel.bottomAnchor constant:12],
            [_tabControl.leadingAnchor constraintEqualToAnchor:host.leadingAnchor constant:16],
            [_tabControl.trailingAnchor constraintEqualToAnchor:host.trailingAnchor constant:-16],

            [_scrollView.topAnchor constraintEqualToAnchor:_tabControl.bottomAnchor constant:12],
            [_scrollView.leadingAnchor constraintEqualToAnchor:host.leadingAnchor],
            [_scrollView.trailingAnchor constraintEqualToAnchor:host.trailingAnchor],
            [_scrollView.bottomAnchor constraintEqualToAnchor:host.bottomAnchor constant:-10],

            [_contentStack.topAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.topAnchor constant:2],
            [_contentStack.bottomAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.bottomAnchor constant:-14],
            [_contentStack.leadingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.leadingAnchor constant:16],
            [_contentStack.trailingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.trailingAnchor constant:-16],
        ]];

        [self reloadUI];
    }
    return self;
}

- (void)handleHeaderDrag:(UIPanGestureRecognizer *)pan {
    if (!self.superview || !self.translatesAutoresizingMaskIntoConstraints) return;
    CGPoint loc = [pan locationInView:self];
    if (pan.state == UIGestureRecognizerStateBegan && loc.y > 54.0) {
        // Only drag from the top header bar so sliders/scroll work smoothly
        pan.enabled = NO;
        pan.enabled = YES;
        return;
    }
    CGPoint delta = [pan translationInView:self.superview];
    [pan setTranslation:CGPointZero inView:self.superview];
    CGPoint c = CGPointMake(self.center.x + delta.x, self.center.y + delta.y);
    CGRect b = self.superview.bounds;
    CGFloat halfW = self.bounds.size.width * 0.5;
    CGFloat halfH = self.bounds.size.height * 0.5;
    c.x = fmin(b.size.width - halfW + 40.0, fmax(halfW - 40.0, c.x));
    c.y = fmin(b.size.height - halfH + 60.0, fmax(halfH, c.y));
    self.center = c;
}

- (void)handleClose {
    [self endEditing:YES];
    if ([self.delegate respondsToSelector:@selector(settingsDidRequestClose)]) {
        [self.delegate settingsDidRequestClose];
    }
}

- (void)handleTabChange {
    [self endEditing:YES];
    self.editingSegmentIndex = -1;
    [self reloadUI];
}

- (void)notifyChange {
    [self.config normalize];
    if ([self.delegate respondsToSelector:@selector(settingsDidChangeConfig:)]) {
        [self.delegate settingsDidChangeConfig:self.config];
    }
}

- (void)reloadUI {
    [self.actionTargets removeAllObjects];
    for (UIView *sub in [self.contentStack.arrangedSubviews copy]) {
        [self.contentStack removeArrangedSubview:sub];
        [sub removeFromSuperview];
    }

    NSInteger tab = self.tabControl.selectedSegmentIndex;
    if (tab == 0) {
        if (self.editingSegmentIndex >= 0 && self.editingSegmentIndex < (NSInteger)self.config.segments.count) {
            [self buildSegmentEditorForIndex:self.editingSegmentIndex];
        } else {
            self.editingSegmentIndex = -1;
            [self buildPartsList];
        }
    } else if (tab == 1) {
        [self buildLookTab];
    } else {
        [self buildControlsTab];
    }
}

#pragma mark - Helpers

- (UIView *)makeCard {
    UIView *card = [[UIView alloc] init];
    card.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.075];
    card.layer.cornerRadius = 14.0;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.layer.borderWidth = 0.75;
    card.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.10].CGColor;
    return card;
}

- (UIStackView *)wrapStackInCard:(CGFloat)pad {
    UIView *card = [self makeCard];
    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10.0;
    [card addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:pad],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-pad],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:pad],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-pad],
    ]];
    [self.contentStack addArrangedSubview:card];
    return stack;
}

- (UIButton *)makeStyledButton:(NSString *)title bg:(UIColor *)bg handler:(void (^)(id sender))handler {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    btn.backgroundColor = bg;
    btn.layer.cornerRadius = 10.0;
    btn.layer.cornerCurve = kCACornerCurveContinuous;
    [btn.heightAnchor constraintEqualToConstant:38.0].active = YES;

    PRButtonActionBlock *act = [[PRButtonActionBlock alloc] init];
    act.handler = handler;
    [self.actionTargets addObject:act];
    [btn addTarget:act action:@selector(invoke:) forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (UISlider *)addSliderTo:(UIStackView *)stack
                    title:(NSString *)title
                    value:(float)value
                      min:(float)min
                      max:(float)max
                   format:(NSString * (^)(float v))fmt
                 onChange:(void (^)(float v))onChange {
    UIStackView *row = [[UIStackView alloc] init];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.distribution = UIStackViewDistributionEqualSpacing;

    UILabel *lbl = [[UILabel alloc] init];
    lbl.text = title;
    lbl.textColor = [UIColor colorWithWhite:1.0 alpha:0.88];
    lbl.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];

    UILabel *valLbl = [[UILabel alloc] init];
    valLbl.text = fmt(value);
    valLbl.textColor = [UIColor systemTealColor];
    valLbl.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightSemibold];

    [row addArrangedSubview:lbl];
    [row addArrangedSubview:valLbl];
    [stack addArrangedSubview:row];

    UISlider *slider = [[UISlider alloc] init];
    slider.minimumValue = min;
    slider.maximumValue = max;
    slider.value = value;
    slider.minimumTrackTintColor = [UIColor systemTealColor];

    PRSliderActionBlock *act = [[PRSliderActionBlock alloc] init];
    act.handler = ^(UISlider *s) {
        valLbl.text = fmt(s.value);
        onChange(s.value);
    };
    [self.actionTargets addObject:act];
    [slider addTarget:act action:@selector(invoke:) forControlEvents:UIControlEventValueChanged];
    [stack addArrangedSubview:slider];
    return slider;
}

- (void)addSwitchTo:(UIStackView *)stack
              title:(NSString *)title
                 on:(BOOL)isOn
           onChange:(void (^)(BOOL on))onChange {
    UIStackView *row = [[UIStackView alloc] init];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 8.0;

    UILabel *lbl = [[UILabel alloc] init];
    lbl.text = title;
    lbl.textColor = [UIColor colorWithWhite:1.0 alpha:0.90];
    lbl.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    lbl.numberOfLines = 0;

    UISwitch *sw = [[UISwitch alloc] init];
    sw.on = isOn;
    sw.onTintColor = [UIColor systemTealColor];
    [sw setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    PRButtonActionBlock *act = [[PRButtonActionBlock alloc] init];
    act.handler = ^(id sender) {
        UISwitch *s = (UISwitch *)sender;
        onChange(s.isOn);
    };
    [self.actionTargets addObject:act];
    [sw addTarget:act action:@selector(invoke:) forControlEvents:UIControlEventValueChanged];

    [row addArrangedSubview:lbl];
    [row addArrangedSubview:sw];
    [stack addArrangedSubview:row];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    return YES;
}

#pragma mark - Parts Tab

- (void)buildPartsList {
    __weak typeof(self) weakSelf = self;

    UIStackView *summary = [self wrapStackInCard:12.0];
    UILabel *sumLabel = [[UILabel alloc] init];
    sumLabel.textColor = [UIColor colorWithWhite:1.0 alpha:0.86];
    sumLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    sumLabel.numberOfLines = 0;
    sumLabel.text = [NSString stringWithFormat:@"%lu part(s) · Study %.0fm · Break %.0fm\nUse ▲/▼ to move where each part sits clockwise.",
                     (unsigned long)self.config.segments.count,
                     [self.config totalStudyMinutes],
                     [self.config totalBreakMinutes]];
    [summary addArrangedSubview:sumLabel];

    UIButton *addBtn = [self makeStyledButton:@"+ Add Part"
                                           bg:[UIColor colorWithRed:0.10 green:0.56 blue:0.62 alpha:0.9]
                                      handler:^(id sender) {
        __strong typeof(weakSelf) s = weakSelf;
        if (!s || s.config.segments.count >= 16) return;
        NSArray<NSString *> *palette = PRPaletteHexColors();
        NSString *hex = palette[s.config.segments.count % palette.count];
        PRSegment *newSeg = [PRSegment segmentWithName:[NSString stringWithFormat:@"Part %lu", (unsigned long)s.config.segments.count + 1]
                                              colorHex:hex
                                          studyMinutes:25
                                          breakMinutes:5
                                          customWeight:0];
        [s.config.segments addObject:newSeg];
        s.editingSegmentIndex = (NSInteger)s.config.segments.count - 1;
        [s notifyChange];
        [s reloadUI];
    }];
    [summary addArrangedSubview:addBtn];

    NSArray<NSNumber *> *fracs = [self.config segmentFractions];
    for (NSInteger i = 0; i < (NSInteger)self.config.segments.count; i++) {
        PRSegment *seg = self.config.segments[i];
        double pct = fracs[i].doubleValue * 100.0;
        double deg = fracs[i].doubleValue * 360.0;

        UIStackView *card = [self wrapStackInCard:10.0];
        UIStackView *row = [[UIStackView alloc] init];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.alignment = UIStackViewAlignmentCenter;
        row.spacing = 10.0;

        UIView *dot = [[UIView alloc] init];
        dot.translatesAutoresizingMaskIntoConstraints = NO;
        dot.backgroundColor = [seg uiColor];
        dot.layer.cornerRadius = 11.0;
        dot.layer.borderWidth = 1.5;
        dot.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.5].CGColor;
        [dot.widthAnchor constraintEqualToConstant:22.0].active = YES;
        [dot.heightAnchor constraintEqualToConstant:22.0].active = YES;

        UIStackView *info = [[UIStackView alloc] init];
        info.axis = UILayoutConstraintAxisVertical;
        info.spacing = 2.0;

        UILabel *nameLbl = [[UILabel alloc] init];
        nameLbl.text = [NSString stringWithFormat:@"%ld. %@", (long)i + 1, seg.name];
        nameLbl.textColor = [UIColor whiteColor];
        nameLbl.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];

        UILabel *metaLbl = [[UILabel alloc] init];
        metaLbl.text = [NSString stringWithFormat:@"Study %gm · Break %gm · %.0f%% (%.0f°%@)",
                        seg.studyMinutes, seg.breakMinutes, pct, deg,
                        seg.customWeight > 0.01 ? @" custom" : @""];
        metaLbl.textColor = [UIColor colorWithWhite:1.0 alpha:0.68];
        metaLbl.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightRegular];

        [info addArrangedSubview:nameLbl];
        [info addArrangedSubview:metaLbl];

        UIButton *upBtn = [self makeIconButton:@"▲" enabled:(i > 0) handler:^(id sender) {
            __strong typeof(weakSelf) s = weakSelf;
            if (!s || i <= 0) return;
            [s.config.segments exchangeObjectAtIndex:i withObjectAtIndex:i - 1];
            [s notifyChange];
            [s reloadUI];
        }];
        UIButton *dnBtn = [self makeIconButton:@"▼" enabled:(i < (NSInteger)self.config.segments.count - 1) handler:^(id sender) {
            __strong typeof(weakSelf) s = weakSelf;
            if (!s || i >= (NSInteger)s.config.segments.count - 1) return;
            [s.config.segments exchangeObjectAtIndex:i withObjectAtIndex:i + 1];
            [s notifyChange];
            [s reloadUI];
        }];
        UIButton *editBtn = [self makeIconButton:@"Edit" enabled:YES handler:^(id sender) {
            __strong typeof(weakSelf) s = weakSelf;
            if (!s) return;
            s.editingSegmentIndex = i;
            [s reloadUI];
        }];
        [editBtn setTitleColor:[UIColor systemTealColor] forState:UIControlStateNormal];

        [row addArrangedSubview:dot];
        [row addArrangedSubview:info];
        [row addArrangedSubview:upBtn];
        [row addArrangedSubview:dnBtn];
        [row addArrangedSubview:editBtn];
        [card addArrangedSubview:row];
    }
}

- (UIButton *)makeIconButton:(NSString *)title enabled:(BOOL)enabled handler:(void (^)(id sender))handler {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    [btn setTitle:title forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightBold];
    [btn setTitleColor:(enabled ? [UIColor whiteColor] : [UIColor colorWithWhite:1.0 alpha:0.25]) forState:UIControlStateNormal];
    btn.enabled = enabled;
    btn.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.08];
    btn.layer.cornerRadius = 7.0;
    [btn setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [btn.heightAnchor constraintEqualToConstant:30.0].active = YES;
    [btn.widthAnchor constraintGreaterThanOrEqualToConstant:title.length <= 2 ? 28.0 : 42.0].active = YES;

    PRButtonActionBlock *act = [[PRButtonActionBlock alloc] init];
    act.handler = handler;
    [self.actionTargets addObject:act];
    [btn addTarget:act action:@selector(invoke:) forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)buildSegmentEditorForIndex:(NSInteger)idx {
    __weak typeof(self) weakSelf = self;
    PRSegment *seg = self.config.segments[idx];

    UIButton *backBtn = [self makeStyledButton:@"‹ Back to All Parts"
                                            bg:[UIColor colorWithWhite:1.0 alpha:0.12]
                                       handler:^(id sender) {
        __strong typeof(weakSelf) s = weakSelf;
        if (!s) return;
        [s endEditing:YES];
        s.editingSegmentIndex = -1;
        [s reloadUI];
    }];
    [self.contentStack addArrangedSubview:backBtn];

    // Name & Durations
    UIStackView *basic = [self wrapStackInCard:12.0];
    UILabel *nameTitle = [[UILabel alloc] init];
    nameTitle.text = @"Part Name";
    nameTitle.textColor = [UIColor colorWithWhite:1.0 alpha:0.85];
    nameTitle.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    [basic addArrangedSubview:nameTitle];

    UITextField *nameField = [[UITextField alloc] init];
    nameField.text = seg.name;
    nameField.textColor = [UIColor whiteColor];
    nameField.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.28];
    nameField.layer.cornerRadius = 8.0;
    nameField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 10)];
    nameField.leftViewMode = UITextFieldViewModeAlways;
    nameField.delegate = self;
    [nameField.heightAnchor constraintEqualToConstant:36.0].active = YES;
    PRTextActionBlock *nameAct = [[PRTextActionBlock alloc] init];
    nameAct.handler = ^(UITextField *tf) {
        seg.name = tf.text.length > 0 ? tf.text : @"Part";
        [weakSelf notifyChange];
    };
    [self.actionTargets addObject:nameAct];
    [nameField addTarget:nameAct action:@selector(invoke:) forControlEvents:UIControlEventEditingChanged];
    [basic addArrangedSubview:nameField];

    [self addSliderTo:basic
                title:@"Study Time"
                value:(float)seg.studyMinutes
                  min:0.5f
                  max:120.0f
               format:^NSString *(float v) {
                   return (v < 10.0f && fabsf(v - roundf(v)) > 0.1f)
                       ? [NSString stringWithFormat:@"%.1f min", v]
                       : [NSString stringWithFormat:@"%.0f min", roundf(v)];
               }
             onChange:^(float v) {
                 seg.studyMinutes = (v < 10.0f) ? (roundf(v * 2.0f) / 2.0f) : roundf(v);
                 [weakSelf notifyChange];
             }];

    [self addSliderTo:basic
                title:@"Break Time"
                value:(float)seg.breakMinutes
                  min:0.0f
                  max:60.0f
               format:^NSString *(float v) {
                   float r = roundf(v);
                   return r <= 0.0f ? @"No break" : [NSString stringWithFormat:@"%.0f min", r];
               }
             onChange:^(float v) {
                 seg.breakMinutes = roundf(v);
                 [weakSelf notifyChange];
             }];

    // Circle Size / Proportion
    UIStackView *sizeCard = [self wrapStackInCard:12.0];
    BOOL isCustom = seg.customWeight > 0.01;
    [self addSwitchTo:sizeCard
                title:@"Custom Size on Circle (ignore time ratio)"
                   on:isCustom
             onChange:^(BOOL on) {
                 seg.customWeight = on ? MAX(10.0, round([seg totalMinutes])) : 0.0;
                 [weakSelf notifyChange];
                 [weakSelf reloadUI];
             }];

    if (isCustom) {
        [self addSliderTo:sizeCard
                    title:@"Relative Arc Size (Weight)"
                    value:(float)seg.customWeight
                      min:1.0f
                      max:100.0f
                   format:^NSString *(float v) {
                       return [NSString stringWithFormat:@"%.0f", roundf(v)];
                   }
                 onChange:^(float v) {
                     seg.customWeight = roundf(v);
                     [weakSelf notifyChange];
                 }];
    }

    // Color Picker
    UIStackView *colorCard = [self wrapStackInCard:12.0];
    UILabel *cTitle = [[UILabel alloc] init];
    cTitle.text = @"Part Color";
    cTitle.textColor = [UIColor colorWithWhite:1.0 alpha:0.9];
    cTitle.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    [colorCard addArrangedSubview:cTitle];

    UITextField *hexField = [[UITextField alloc] init];
    hexField.text = seg.colorHex;
    hexField.textColor = [UIColor whiteColor];
    hexField.font = [UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightBold];
    hexField.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.28];
    hexField.layer.cornerRadius = 8.0;
    hexField.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
    hexField.autocorrectionType = UITextAutocorrectionTypeNo;
    hexField.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 10, 10)];
    hexField.leftViewMode = UITextFieldViewModeAlways;
    hexField.delegate = self;
    [hexField.heightAnchor constraintEqualToConstant:34.0].active = YES;

    UIView *previewSwatch = [[UIView alloc] init];
    previewSwatch.backgroundColor = [seg uiColor];
    previewSwatch.layer.cornerRadius = 8.0;
    previewSwatch.layer.borderWidth = 1.0;
    previewSwatch.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.5].CGColor;
    [previewSwatch.widthAnchor constraintEqualToConstant:44.0].active = YES;
    [previewSwatch.heightAnchor constraintEqualToConstant:34.0].active = YES;

    UIStackView *hexRow = [[UIStackView alloc] initWithArrangedSubviews:@[previewSwatch, hexField]];
    hexRow.axis = UILayoutConstraintAxisHorizontal;
    hexRow.spacing = 8.0;
    [colorCard addArrangedSubview:hexRow];

    NSArray<NSString *> *palette = PRPaletteHexColors();
    UIStackView *swatchRow1 = [[UIStackView alloc] init];
    swatchRow1.axis = UILayoutConstraintAxisHorizontal;
    swatchRow1.distribution = UIStackViewDistributionFillEqually;
    swatchRow1.spacing = 6.0;
    UIStackView *swatchRow2 = [[UIStackView alloc] init];
    swatchRow2.axis = UILayoutConstraintAxisHorizontal;
    swatchRow2.distribution = UIStackViewDistributionFillEqually;
    swatchRow2.spacing = 6.0;

    for (NSInteger p = 0; p < (NSInteger)palette.count; p++) {
        NSString *pHex = palette[p];
        UIButton *sw = [UIButton buttonWithType:UIButtonTypeCustom];
        sw.backgroundColor = PRColorFromHex(pHex, 1.0);
        sw.layer.cornerRadius = 10.0;
        sw.layer.borderWidth = [[seg.colorHex uppercaseString] isEqualToString:pHex] ? 2.5 : 1.0;
        sw.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.85].CGColor;
        [sw.heightAnchor constraintEqualToConstant:30.0].active = YES;
        PRButtonActionBlock *act = [[PRButtonActionBlock alloc] init];
        act.handler = ^(id sender) {
            seg.colorHex = pHex;
            [weakSelf notifyChange];
            [weakSelf reloadUI];
        };
        [self.actionTargets addObject:act];
        [sw addTarget:act action:@selector(invoke:) forControlEvents:UIControlEventTouchUpInside];
        if (p < 5) [swatchRow1 addArrangedSubview:sw];
        else [swatchRow2 addArrangedSubview:sw];
    }
    [colorCard addArrangedSubview:swatchRow1];
    [colorCard addArrangedSubview:swatchRow2];

    __block CGFloat cr = 0, cg = 0, cb = 0, ca = 1;
    [[seg uiColor] getRed:&cr green:&cg blue:&cb alpha:&ca];

    void (^applyRGB)(void) = ^{
        UIColor *newC = [UIColor colorWithRed:cr green:cg blue:cb alpha:1.0];
        seg.colorHex = PRHexFromColor(newC);
        hexField.text = seg.colorHex;
        previewSwatch.backgroundColor = newC;
        [weakSelf notifyChange];
    };

    [self addSliderTo:colorCard title:@"Red" value:(float)(cr * 255.0) min:0 max:255
               format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f", roundf(v)]; }
             onChange:^(float v) { cr = v / 255.0; applyRGB(); }];
    [self addSliderTo:colorCard title:@"Green" value:(float)(cg * 255.0) min:0 max:255
               format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f", roundf(v)]; }
             onChange:^(float v) { cg = v / 255.0; applyRGB(); }];
    [self addSliderTo:colorCard title:@"Blue" value:(float)(cb * 255.0) min:0 max:255
               format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f", roundf(v)]; }
             onChange:^(float v) { cb = v / 255.0; applyRGB(); }];

    PRTextActionBlock *hexAct = [[PRTextActionBlock alloc] init];
    hexAct.handler = ^(UITextField *tf) {
        NSString *txt = [tf.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (![txt hasPrefix:@"#"]) txt = [@"#" stringByAppendingString:txt];
        if (txt.length == 7) {
            seg.colorHex = txt.uppercaseString;
            previewSwatch.backgroundColor = [seg uiColor];
            [weakSelf notifyChange];
        }
    };
    [self.actionTargets addObject:hexAct];
    [hexField addTarget:hexAct action:@selector(invoke:) forControlEvents:UIControlEventEditingDidEnd];

    if (self.config.segments.count > 1) {
        UIButton *delBtn = [self makeStyledButton:@"Delete This Part"
                                               bg:[UIColor colorWithRed:0.85 green:0.22 blue:0.22 alpha:0.85]
                                          handler:^(id sender) {
            __strong typeof(weakSelf) s = weakSelf;
            if (!s || s.config.segments.count <= 1) return;
            [s.config.segments removeObjectAtIndex:idx];
            s.editingSegmentIndex = -1;
            [s notifyChange];
            [s reloadUI];
        }];
        [self.contentStack addArrangedSubview:delBtn];
    }
}

#pragma mark - Look Tab

- (void)buildLookTab {
    __weak typeof(self) weakSelf = self;

    UIStackView *card = [self wrapStackInCard:12.0];
    [self addSliderTo:card
                title:@"Circle Transparency (Opacity)"
                value:(float)(self.config.overallOpacity * 100.0)
                  min:5.0f
                  max:100.0f
               format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f%%", roundf(v)]; }
             onChange:^(float v) {
                 weakSelf.config.overallOpacity = v / 100.0;
                 [weakSelf notifyChange];
             }];

    [self addSliderTo:card
                title:@"Inner Slice Fill"
                value:(float)(self.config.fillOpacity * 100.0)
                  min:0.0f
                  max:70.0f
               format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f%%", roundf(v)]; }
             onChange:^(float v) {
                 weakSelf.config.fillOpacity = v / 100.0;
                 [weakSelf notifyChange];
             }];

    [self addSliderTo:card
                title:@"Circle Size"
                value:(float)self.config.diameter
                  min:72.0f
                  max:340.0f
               format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f pt", roundf(v)]; }
             onChange:^(float v) {
                 weakSelf.config.diameter = roundf(v);
                 [weakSelf notifyChange];
             }];

    [self addSliderTo:card
                title:@"Ring Thickness"
                value:(float)self.config.ringThickness
                  min:4.0f
                  max:44.0f
               format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f pt", roundf(v)]; }
             onChange:^(float v) {
                 weakSelf.config.ringThickness = roundf(v);
                 [weakSelf notifyChange];
             }];

    UIStackView *layoutCard = [self wrapStackInCard:12.0];
    [self addSliderTo:layoutCard
                title:@"Start Rotation (Where Part 1 Begins)"
                value:(float)self.config.startAngleDeg
                  min:0.0f
                  max:360.0f
               format:^NSString *(float v) { return [NSString stringWithFormat:@"%.0f°", roundf(v)]; }
             onChange:^(float v) {
                 weakSelf.config.startAngleDeg = roundf(v);
                 [weakSelf notifyChange];
             }];

    [self addSliderTo:layoutCard
                title:@"Gap Between Parts"
                value:(float)self.config.gapDegrees
                  min:0.0f
                  max:12.0f
               format:^NSString *(float v) { return [NSString stringWithFormat:@"%.1f°", v]; }
             onChange:^(float v) {
                 weakSelf.config.gapDegrees = v;
                 [weakSelf notifyChange];
             }];

    [self addSwitchTo:layoutCard
                title:@"Split Each Part into Study / Break Arcs"
                   on:self.config.showStudyBreakSplit
             onChange:^(BOOL on) {
                 weakSelf.config.showStudyBreakSplit = on;
                 [weakSelf notifyChange];
             }];

    UILabel *centerTitle = [[UILabel alloc] init];
    centerTitle.text = @"Center Readout";
    centerTitle.textColor = [UIColor colorWithWhite:1.0 alpha:0.9];
    centerTitle.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    [layoutCard addArrangedSubview:centerTitle];

    UISegmentedControl *centerSeg = [[UISegmentedControl alloc] initWithItems:@[@"Full", @"Time", @"None"]];
    centerSeg.selectedSegmentIndex = (NSInteger)self.config.centerTextMode;
    PRButtonActionBlock *segAct = [[PRButtonActionBlock alloc] init];
    segAct.handler = ^(id sender) {
        UISegmentedControl *sc = (UISegmentedControl *)sender;
        weakSelf.config.centerTextMode = (PRCenterTextMode)sc.selectedSegmentIndex;
        [weakSelf notifyChange];
    };
    [self.actionTargets addObject:segAct];
    [centerSeg addTarget:segAct action:@selector(invoke:) forControlEvents:UIControlEventValueChanged];
    [layoutCard addArrangedSubview:centerSeg];
}

#pragma mark - Controls Tab

- (void)buildControlsTab {
    __weak typeof(self) weakSelf = self;

    UIStackView *timerCard = [self wrapStackInCard:12.0];
    BOOL running = [self.delegate respondsToSelector:@selector(settingsIsTimerRunning)]
        ? [self.delegate settingsIsTimerRunning] : NO;
    UIButton *playBtn = [self makeStyledButton:(running ? @"Pause Timer" : @"Start Timer")
                                            bg:[UIColor colorWithRed:0.10 green:0.56 blue:0.62 alpha:0.92]
                                       handler:^(id sender) {
        if ([weakSelf.delegate respondsToSelector:@selector(settingsDidRequestTogglePlay)]) {
            [weakSelf.delegate settingsDidRequestTogglePlay];
        }
        [weakSelf reloadUI];
    }];
    UIButton *skipBtn = [self makeStyledButton:@"Skip to Next Phase / Part"
                                            bg:[UIColor colorWithWhite:1.0 alpha:0.14]
                                       handler:^(id sender) {
        if ([weakSelf.delegate respondsToSelector:@selector(settingsDidRequestSkipPhase)]) {
            [weakSelf.delegate settingsDidRequestSkipPhase];
        }
    }];
    UIButton *resetBtn = [self makeStyledButton:@"Reset Cycle to Part 1"
                                             bg:[UIColor colorWithWhite:1.0 alpha:0.14]
                                        handler:^(id sender) {
        if ([weakSelf.delegate respondsToSelector:@selector(settingsDidRequestResetTimer)]) {
            [weakSelf.delegate settingsDidRequestResetTimer];
        }
    }];
    [timerCard addArrangedSubview:playBtn];
    [timerCard addArrangedSubview:skipBtn];
    [timerCard addArrangedSubview:resetBtn];

    UIStackView *optsCard = [self wrapStackInCard:12.0];
    [self addSwitchTo:optsCard title:@"Loop Circle Automatically" on:self.config.loopCycle
             onChange:^(BOOL on) { weakSelf.config.loopCycle = on; [weakSelf notifyChange]; }];
    [self addSwitchTo:optsCard title:@"Sound Alert on Phase Change" on:self.config.soundEnabled
             onChange:^(BOOL on) { weakSelf.config.soundEnabled = on; [weakSelf notifyChange]; }];
    [self addSwitchTo:optsCard title:@"Haptic Feedback" on:self.config.hapticEnabled
             onChange:^(BOOL on) { weakSelf.config.hapticEnabled = on; [weakSelf notifyChange]; }];
    [self addSwitchTo:optsCard title:@"Touch Pass-Through (Apple Pencil Ghost Mode)" on:self.config.touchThrough
             onChange:^(BOOL on) { weakSelf.config.touchThrough = on; [weakSelf notifyChange]; }];

    UILabel *hint = [[UILabel alloc] init];
    hint.text = @"Tip: When Ghost Mode is ON or the circle is hidden, re-enable it anytime in Settings → PomodoroRing.";
    hint.textColor = [UIColor colorWithWhite:1.0 alpha:0.65];
    hint.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightRegular];
    hint.numberOfLines = 0;
    [optsCard addArrangedSubview:hint];

    UIStackView *miscCard = [self wrapStackInCard:12.0];
    UIButton *posBtn = [self makeStyledButton:@"Reset Circle Position"
                                           bg:[UIColor colorWithWhite:1.0 alpha:0.14]
                                      handler:^(id sender) {
        if ([weakSelf.delegate respondsToSelector:@selector(settingsDidRequestResetPosition)]) {
            [weakSelf.delegate settingsDidRequestResetPosition];
        }
    }];
    UIButton *hideBtn = [self makeStyledButton:@"Hide Floating Circle"
                                            bg:[UIColor colorWithRed:0.70 green:0.42 blue:0.10 alpha:0.85]
                                       handler:^(id sender) {
        if ([weakSelf.delegate respondsToSelector:@selector(settingsDidRequestHideCircle)]) {
            [weakSelf.delegate settingsDidRequestHideCircle];
        }
    }];
    UIButton *defBtn = [self makeStyledButton:@"Reset All Defaults"
                                           bg:[UIColor colorWithRed:0.85 green:0.22 blue:0.22 alpha:0.85]
                                      handler:^(id sender) {
        if ([weakSelf.delegate respondsToSelector:@selector(settingsDidRequestResetDefaults)]) {
            [weakSelf.delegate settingsDidRequestResetDefaults];
        }
    }];
    [miscCard addArrangedSubview:posBtn];
    [miscCard addArrangedSubview:hideBtn];
    [miscCard addArrangedSubview:defBtn];
}

@end
