/*
-----------------------------------------------------------------------------
This source file is part of OGRE
(Object-oriented Graphics Rendering Engine)
For the latest info, see http://www.ogre3d.org/

Copyright (c) 2000-2016 Torus Knot Software Ltd

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.
-----------------------------------------------------------------------------
*/

#import "System/iOS/GameViewController.h"
#import "System/iOS/AppDelegate.h"

#import "DrivingControls.h"

#include <memory>
#include "pch.h"
#include "App.h"
#include "CInput.h"
#include "CGui.h"
#include "enet-wrapper.hpp"
#include <OgreWindow.h>

#include "GraphicsSystem.h"
#include "LogicSystem.h"
#include "GameState.h"

#include "System/MainEntryPoints.h"


@implementation GameViewController
{
    std::unique_ptr<App> _app;
    std::unique_ptr<net::ENetContainer> _network;
    GameState *_graphicsGameState;
    GraphicsSystem *_graphicsSystem;
    GameState *_logicGameState;
    LogicSystem *_logicSystem;
    double _accumulator;
    CADisplayLink *_timer;
    SRDrivingControls *_controls;

    double _timeSinceLast;
    CFTimeInterval _startTime;
}

-(void)dealloc
{
    [self shutdownOgre];
}

-(void)shutdownOgre
{
    if( _graphicsGameState )
    {
        _graphicsSystem->destroyScene();
        if( _logicSystem )
        {
            _logicSystem->destroyScene();
            _logicSystem->deinitialize();
        }
        _graphicsSystem->deinitialize();
    }

    MainEntryPoints::destroySystems( _graphicsGameState, _graphicsSystem,
                                     _logicGameState, _logicSystem );
    _graphicsGameState = 0;
    _graphicsSystem = 0;
    _logicGameState = 0;
    _logicSystem = 0;
    _app.reset();
    _network.reset();
}

-(void)viewDidLoad
{
    [super viewDidLoad];

    if( !_graphicsSystem )
    {
        _app = std::make_unique<App>();
        _app->LoadSettings();
        _network = std::make_unique<net::ENetContainer>();
        MainEntryPoints::createSystems( _app.get(), &_graphicsGameState, &_graphicsSystem,
                                        &_logicGameState, &_logicSystem );
        _graphicsSystem->initialize( MainEntryPoints::getWindowTitle() );
        if( _logicSystem )
            _logicSystem->initialize();

        _graphicsSystem->createScene01();
        if( _logicSystem )
            _logicSystem->createScene01();

        _graphicsSystem->createScene02();
        if( _logicSystem )
            _logicSystem->createScene02();

        _accumulator = MainEntryPoints::Frametime;
    }

    //Connect the UIView created by Ogre to our UIViewController
    Ogre::Window *renderWindow = _graphicsSystem->getRenderWindow();
    void *uiViewPtr = 0;
    renderWindow->getCustomAttribute( "UIView", &uiViewPtr );
    UIView *uiView = CFBridgingRelease( uiViewPtr );
    self.view = uiView;
    _controls = [[SRDrivingControls alloc] initWithFrame:uiView.bounds];
    _controls.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    __weak GameViewController *weakSelf = self;
    _controls.drivingAction = ^(SRDrivingAction action, float value) {
        [weakSelf setDrivingAction:action value:value];
    };
    _controls.menuPointer = ^(SRPointerPhase phase, CGPoint point) {
        [weakSelf handleMenuPointer:phase point:point];
    };
    _controls.openMenu = ^{ [weakSelf openGameMenu]; };
    [uiView addSubview:_controls];
}

- (void)setDrivingAction:(SRDrivingAction)action value:(float)value
{
    if (!_app || !_app->input) return;
    CInput &input = *_app->input;
    std::lock_guard<std::mutex> lock(input.mPlayerInputStateMutex);
    switch (action) {
        case SRThrottle: input.touchThrottle = value; break;
        case SRBrake: input.touchBrake = value; break;
        case SRHandbrake: input.touchHandbrake = value; break;
        case SRSteer: input.touchSteer = value; break;
        case SRRecover: input.touchRecover = value; break;
    }
}

- (void)openGameMenu
{
    if (_app && _app->gui && !_app->IsFocGui()) {
        [_controls releaseInputs];
        _app->gui->toggleGui(true);
    }
}

- (void)handleMenuPointer:(SRPointerPhase)phase point:(CGPoint)point
{
    if (!_app || !_app->mGui) return;
    auto &input = MyGUI::InputManager::getInstance();
    if (phase == SRPointerCancel) {
        input._resetMouseFocusWidget();
        return;
    }
    if (!_app->IsFocGui()) return;
    const CGSize bounds = _controls.bounds.size;
    if (bounds.width <= 0 || bounds.height <= 0) return;
    const auto size = MyGUI::RenderManager::getInstance().getViewSize();
    const int x = static_cast<int>(point.x * size.width / bounds.width);
    const int y = static_cast<int>(point.y * size.height / bounds.height);
    input.injectMouseMove(x, y, 0);
    if (phase == SRPointerDown) input.injectMousePress(x, y, MyGUI::MouseButton::Left);
    if (phase == SRPointerUp) input.injectMouseRelease(x, y, MyGUI::MouseButton::Left);
}

-(void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];

    //Create the timer required by Metal. iOS will call us at fixed intervals.
    if( _timer )
    {
        [_timer invalidate];
        _timer = nullptr;
    }
    // create a game loop timer using a display link
    _timer = [[UIScreen mainScreen] displayLinkWithTarget:self
                                                 selector:@selector(mainLoop)];
    _timer.preferredFramesPerSecond = 60;
    [_timer addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];

    _timeSinceLast = 1.0 / 60.0;
    _startTime = CACurrentMediaTime();
}

-(void)viewWillDisappear:(BOOL)animated
{
    [_controls releaseInputs];
    if( _timer )
    {
        [_timer invalidate];
        _timer = nullptr;
    }

    [super viewWillDisappear:animated];
}

-(void)mainLoop
{
    CFTimeInterval endTime = CACurrentMediaTime();
    _timeSinceLast = endTime - _startTime;
    _timeSinceLast = std::min( 1.0, _timeSinceLast ); //Prevent from going haywire.
    _startTime = endTime;

    while( _accumulator >= MainEntryPoints::Frametime && _logicSystem )
    {
        _logicSystem->beginFrameParallel();
        _logicSystem->update( static_cast<float>( MainEntryPoints::Frametime ) );
        _logicSystem->finishFrameParallel();

        _logicSystem->finishFrame();
        _graphicsSystem->finishFrame();

        _accumulator -= MainEntryPoints::Frametime;
    }

    _graphicsSystem->beginFrameParallel();
    _graphicsSystem->update( _timeSinceLast );
    _graphicsSystem->finishFrameParallel();
    if( !_logicSystem )
        _graphicsSystem->finishFrame();

    if (_logicSystem) _accumulator += _timeSinceLast;
    _controls.driving = _app && _app->mGui && !_app->bLoading && !_app->IsFocGui();
}

@end

int main(int argc, char * argv[]) {
    @autoreleasepool {
        MainEntryPoints::args.all.assign(argv, argv + argc);
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}
