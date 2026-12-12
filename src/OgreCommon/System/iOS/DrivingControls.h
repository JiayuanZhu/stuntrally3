#pragma once
#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, SRDrivingAction) { SRThrottle, SRBrake, SRHandbrake, SRSteer, SRRecover };
typedef NS_ENUM(NSInteger, SRPointerPhase) { SRPointerDown, SRPointerMove, SRPointerUp, SRPointerCancel };

@interface SRDrivingControls : UIView
@property(nonatomic, copy) void (^drivingAction)(SRDrivingAction, float);
@property(nonatomic, copy) void (^menuPointer)(SRPointerPhase, CGPoint);
@property(nonatomic, copy) void (^openMenu)(void);
@property(nonatomic) BOOL driving;
- (void)releaseInputs;
@end
