#include <initializer_list>
#import "DrivingControls.h"

@implementation SRDrivingControls {
    UISlider *_steering;
    UIStackView *_pedals;
    UIStackView *_options;
    UITouch *_menuTouch;
}

- (UIButton *)button:(NSString *)title {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    button.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.60];
    button.layer.cornerRadius = 8;
    [button.widthAnchor constraintGreaterThanOrEqualToConstant:66].active = YES;
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    return button;
}

- (UIButton *)button:(NSString *)title forAction:(SRDrivingAction)action {
    UIButton *button = [self button:title];
    button.tag = action;
    [button addTarget:self action:@selector(pressed:) forControlEvents:UIControlEventTouchDown | UIControlEventTouchDragEnter];
    [button addTarget:self action:@selector(released:) forControlEvents:UIControlEventTouchUpInside |
        UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventTouchDragExit];
    return button;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.multipleTouchEnabled = YES;
    _steering = [[UISlider alloc] init];
    _steering.accessibilityLabel = @"Steering";
    _steering.value = 0.5f;
    [_steering addTarget:self action:@selector(steer) forControlEvents:UIControlEventValueChanged];
    [_steering addTarget:self action:@selector(centerSteering) forControlEvents:UIControlEventTouchUpInside |
        UIControlEventTouchUpOutside | UIControlEventTouchCancel];

    UIButton *menu = [self button:@"Menu"];
    [menu addTarget:self action:@selector(showMenu) forControlEvents:UIControlEventTouchUpInside];
    _options = [[UIStackView alloc] initWithArrangedSubviews:@[menu, [self button:@"Recover" forAction:SRRecover]]];
    _pedals = [[UIStackView alloc] initWithArrangedSubviews:@[[self button:@"Handbrake" forAction:SRHandbrake],
        [self button:@"Brake" forAction:SRBrake], [self button:@"Gas" forAction:SRThrottle]]];
    _pedals.spacing = _options.spacing = 6;
    for (UIView *view in @[_pedals, _steering, _options]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:view];
    }
    UILayoutGuide *safe = self.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [_options.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [_options.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-10],
        [_pedals.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-10],
        [_pedals.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-10],
        [_steering.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [_steering.centerYAnchor constraintEqualToAnchor:_pedals.centerYAnchor],
        [_steering.widthAnchor constraintEqualToAnchor:safe.widthAnchor multiplier:0.30],
        [_steering.heightAnchor constraintEqualToConstant:52]
    ]];
    _steering.hidden = _pedals.hidden = _options.hidden = YES;
    return self;
}

- (void)setDriving:(BOOL)driving {
    if (_driving == driving) return;
    [self releaseInputs];
    _driving = driving;
    _steering.hidden = _pedals.hidden = _options.hidden = !driving;
}

- (void)pressed:(UIButton *)button { if (_driving && self.drivingAction) self.drivingAction((SRDrivingAction)button.tag, 1); }
- (void)released:(UIButton *)button { if (self.drivingAction) self.drivingAction((SRDrivingAction)button.tag, 0); }
- (void)steer { if (self.drivingAction) self.drivingAction(SRSteer, _steering.value); }
- (void)centerSteering { _steering.value = 0.5f; [self steer]; }
- (void)showMenu { if (self.openMenu) self.openMenu(); }

- (void)releaseInputs {
    if (_menuTouch && self.menuPointer) self.menuPointer(SRPointerCancel, CGPointZero);
    _menuTouch = nil;
    if (self.drivingAction) {
        for (SRDrivingAction a : {SRThrottle, SRBrake, SRHandbrake, SRRecover}) self.drivingAction(a, 0);
        [self centerSteering];
    }
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_driving || _menuTouch || !self.menuPointer) return;
    _menuTouch = touches.anyObject;
    self.menuPointer(SRPointerDown, [_menuTouch locationInView:self]);
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_menuTouch && [touches containsObject:_menuTouch] && self.menuPointer)
        self.menuPointer(SRPointerMove, [_menuTouch locationInView:self]);
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_menuTouch && [touches containsObject:_menuTouch]) {
        CGPoint point = [_menuTouch locationInView:self];
        _menuTouch = nil;
        if (self.menuPointer) self.menuPointer(SRPointerUp, point);
    }
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_menuTouch && [touches containsObject:_menuTouch]) {
        _menuTouch = nil;
        if (self.menuPointer) self.menuPointer(SRPointerCancel, CGPointZero);
    }
}
@end
