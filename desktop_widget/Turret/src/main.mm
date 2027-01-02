// Star Turret: window, headset and timing. The frame pacing follows WMR Desk (MIT, Copyright (c) 2026 Quentin Joly).
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#import <ImageIO/ImageIO.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#include <atomic>
#include <fcntl.h>
#include <pthread.h>
#include <sys/file.h>

#import "pads.h"
#import "render.h"
#import "sound.h"
extern "C" {
#include "wmr_rt.h"
void wmr_thread_realtime(double period_ms);
}

static const char *kDeskLock = "/tmp/wmr_desk.lock"; // WMR Desk and VR Planetarium hold this while they use the headset; so do we
static NSUserDefaults *store(void) { return NSUserDefaults.standardUserDefaults; }

// Starting and stopping the cameras blocks for a moment: off the main thread, and one at a time.
static dispatch_queue_t cameraQueue(void)
{
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ queue = dispatch_queue_create("star-turret.cameras", DISPATCH_QUEUE_SERIAL); });
    return queue;
}
static CGDirectDisplayID findHeadset(void)
{
    CGDirectDisplayID ids[16];
    uint32_t n = 0;
    CGGetActiveDisplayList(16, ids, &n);
    for (uint32_t i = 0; i < n; i++) {
        uint32_t v = CGDisplayVendorNumber(ids[i]), m = CGDisplayModelNumber(ids[i]);
        if ((v == 0x0472 && m == 0x7fce) || (v == 0x30ae && m == 0xb800)) return ids[i]; // Acer AH101, Lenovo Explorer
    }
    return kCGNullDirectDisplay;
}
static NSScreen *screenOf(CGDirectDisplayID d)
{
    for (NSScreen *s in NSScreen.screens) if ([s.deviceDescription[@"NSScreenNumber"] unsignedIntValue] == d) return s;
    return nil;
}

@interface GameWindow : NSWindow @end
@implementation GameWindow
- (BOOL)canBecomeKeyWindow { return YES; }
- (BOOL)canBecomeMainWindow { return YES; }
@end

// What the keyboard and, in a window, the mouse do.
@interface GameView : NSView { @public os_unfair_lock lock; Input in; double yaw, pitch; BOOL mouse; } @end // all guarded by lock
@implementation GameView
- (BOOL)acceptsFirstResponder { return YES; }
- (BOOL)acceptsFirstMouse:(NSEvent *)e { return YES; }
- (void)updateTrackingAreas
{
    for (NSTrackingArea *a in self.trackingAreas) [self removeTrackingArea:a];
    [self addTrackingArea:[[NSTrackingArea alloc] initWithRect:NSZeroRect options:NSTrackingMouseMoved | NSTrackingActiveInKeyWindow | NSTrackingInVisibleRect owner:self userInfo:nil]];
}
- (void)moved:(NSEvent *)e { if (!mouse) return; os_unfair_lock_lock(&lock); yaw -= e.deltaX * 0.003; pitch = fmax(-1.5, fmin(1.5, pitch - e.deltaY * 0.003)); os_unfair_lock_unlock(&lock); }
- (void)mouseMoved:(NSEvent *)e { [self moved:e]; }
- (void)mouseDragged:(NSEvent *)e { [self moved:e]; }
- (void)rightMouseDragged:(NSEvent *)e { [self moved:e]; }
- (void)set:(void (^)(Input *))f { os_unfair_lock_lock(&lock); f(&in); os_unfair_lock_unlock(&lock); }
- (void)mouseDown:(NSEvent *)e { [self set:^(Input *i) { i->fire = i->ok = true; }]; }
- (void)mouseUp:(NSEvent *)e { [self set:^(Input *i) { i->fire = false; }]; }
- (void)rightMouseDown:(NSEvent *)e { [self set:^(Input *i) { i->lock = true; }]; }
- (void)rightMouseUp:(NSEvent *)e { [self set:^(Input *i) { i->lock = false; }]; }
- (void)press:(int)code again:(BOOL)again
{
    [self set:^(Input *i) {
        switch (code) {
        case kVK_Space: case kVK_Return: i->fire = true; if (!again) i->ok = true; break;
        case kVK_ANSI_L: case kVK_Tab: i->lock = true; break;
        case kVK_ANSI_P: if (!again) i->pulse = true; break;
        case kVK_ANSI_V: if (!again) i->center = true; break;
        case kVK_Escape: if (!again) i->menu = true; break;
        case kVK_LeftArrow: if (!again) i->turn = -1; break;
        case kVK_RightArrow: if (!again) i->turn = 1; break;
        case kVK_UpArrow: i->up = 1; break;
        case kVK_DownArrow: i->up = -1; break;
        }
    }];
}
- (void)keyUp:(NSEvent *)e { int c = e.keyCode; [self set:^(Input *i) { if (c == kVK_Space || c == kVK_Return) i->fire = false; if (c == kVK_ANSI_L || c == kVK_Tab) i->lock = false; }]; }
- (void)letGo { [self set:^(Input *i) { i->fire = i->lock = false; }]; }
@end

@interface App : NSObject <NSApplicationDelegate, NSWindowDelegate, CAMetalDisplayLinkDelegate>
@property BOOL preview, quiet, demo; // quiet: a test window that leaves the keyboard alone; demo: a bot plays
@end

@implementation App {
    Game *_game;                       // the render thread's
    Render *_render;
    Sound *_sound;
    Pads *_pads;
    Bot _bot;
    id<MTLCommandQueue> _queue;
    CAMetalLayer *_layer;
    CAMetalDisplayLink *_link;
    NSThread *_thread;
    NSWindow *_window;
    GameView *_view;
    CGDirectDisplayID _headset;
    NSTimer *_timer;
    id _activity, _monitor;
    IOPMAssertionID _awake;
    int _deskLock;
    std::atomic_bool _stop, _wantsQuit, _pause;
    BOOL _tracking, _quitting, _wasActive;
    int _lost, _stall, _seconds;
    os_unfair_lock _lock;
    double _late, _lastPresented, _gpuSum, _gpuWorst; // guarded by _lock
    int _frames, _dropped;                            // guarded by _lock
    NSString *_say; double _sayFor;                   // guarded by _lock
    Options _opt; int _best[3];                       // guarded by _lock: as the game has them now
    std::atomic<double> _lastDraw;
    double _lastStep;
    dispatch_semaphore_t _inFlight;
}

- (void)applicationDidFinishLaunching:(NSNotification *)n { [self performSelector:@selector(setup) withObject:nil afterDelay:0]; } // not on the main queue: a message on screen would block it
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)a { return YES; }
- (void)applicationWillTerminate:(NSNotification *)n { [self tearDown]; }
- (void)applicationDidResignActive:(NSNotification *)n { [_view letGo]; }

// Messages appear on the main screen, where they can be read without the headset.
- (NSModalResponse)tell:(NSString *)title text:(NSString *)text buttons:(NSArray<NSString *> *)buttons
{
    NSAlert *a = [NSAlert new];
    a.messageText = title; a.informativeText = text;
    for (NSString *b in buttons) [a addButtonWithTitle:b];
    [NSApp activateIgnoringOtherApps:YES];
    return [a runModal];
}

- (void)setup
{
    _lock = OS_UNFAIR_LOCK_INIT;
    _deskLock = -1;
    _inFlight = dispatch_semaphore_create(2);
    if (!self.preview && ![self startHeadset]) return;
    id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
    _queue = [dev newCommandQueue];
    NSString *why = nil;
    _render = [[Render alloc] initWithDevice:dev error:&why];
    if (!_render) { [self tell:@"Star Turret cannot start" text:why ?: @"Unknown problem" buttons:@[@"Quit"]]; return [NSApp terminate:nil]; }
    _game = new Game((uint64_t)(NSDate.date.timeIntervalSince1970 * 1000));
    [store() registerDefaults:@{@"level" : @(Normal), @"around" : @YES, @"music" : @YES}];
    _game->opt.level = (int)MAX(0, MIN(2, [store() integerForKey:@"level"])); _game->opt.around = [store() boolForKey:@"around"]; _game->opt.music = [store() boolForKey:@"music"];
    for (int i = 0; i < 3; i++) _best[i] = _game->best[i] = (int)[store() integerForKey:[NSString stringWithFormat:@"best%d", i]];
    _opt = _game->opt;
    _sound = [Sound new];
    if (self.quiet) [_sound hush];
    _layer = [CAMetalLayer layer];
    _layer.device = dev;
    _layer.pixelFormat = MTLPixelFormatBGRA8Unorm_sRGB;
    _layer.framebufferOnly = YES;
    _layer.opaque = YES;
    _layer.maximumDrawableCount = 3;
    CGColorSpaceRef srgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    _layer.colorspace = srgb;
    CGColorSpaceRelease(srgb);
    if (self.preview) [self openPreview]; else if (![self openHeadset]) return;

    __weak App *weak = self;
    _monitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *e) {
        App *me = weak;
        if (!me || (e.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagControl)) || !me->_window.isKeyWindow) return e;
        if (e.keyCode == kVK_ANSI_Q && !e.isARepeat) me->_wantsQuit = true; else [me->_view press:e.keyCode again:e.isARepeat];
        return nil;
    }];
    _pads = [[Pads alloc] initWithBackground:!self.preview]; // in the headset another app in front must not stop it
    _pads.changed = ^(NSString *say, BOOL gone) { App *me = weak; if (!me) return; me->_render.padHelp = me->_pads.help ?: keyHelp(me.preview); if (gone) me->_pause = true; [me say:say for:4]; };
    _pads.quit = ^{ App *me = weak; if (me) me->_wantsQuit = true; };
    _render.padHelp = keyHelp(self.preview);
    _wasActive = YES;
    if (!self.quiet) { [self hotKey:kVK_ANSI_Q ident:1]; [self hotKey:kVK_ANSI_R ident:2]; }
    _thread = [[NSThread alloc] initWithTarget:self selector:@selector(renderThread) object:nil];
    _thread.qualityOfService = NSQualityOfServiceUserInteractive;
    [_thread start];
    _timer = [NSTimer scheduledTimerWithTimeInterval:0.25 target:self selector:@selector(tick) userInfo:nil repeats:YES];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(screensChanged) name:NSApplicationDidChangeScreenParametersNotification object:nil];
}
static NSString *keyHelp(BOOL window)
{
    return [NSString stringWithFormat:@"Keyboard\n\nSpace\tfire (hold)\nL\thold, look at ships, let go: missiles\nP\tpulse: clears everything near\nV\tcenter the view\nArrows\tturn the seat 30\u00b0\nEsc\tpause\nQ\tquit\n\n%@",
            window ? @"The mouse looks and fires, its right button is L.\nOr turn on a game controller." : @"Or turn on a game controller."];
}
- (void)say:(NSString *)t for:(double)s { os_unfair_lock_lock(&_lock); _say = t; _sayFor = s; os_unfair_lock_unlock(&_lock); }

- (BOOL)startHeadset
{
    _deskLock = open(kDeskLock, O_CREAT | O_RDWR, 0600);
    if (_deskLock < 0 || flock(_deskLock, LOCK_EX | LOCK_NB) != 0) {
        [self tell:@"Another app is using the headset" text:@"Only one app can at a time. Quit WMR Desk or VR Planetarium (Control-Option-Command-Q quits either), then open Star Turret again." buttons:@[@"OK"]];
        [NSApp terminate:nil];
        return NO;
    }
    if (wmr_rt_init_flags(WMR_RT_CAMERAS) != 0)
        return [self offerPreview:@"The headset isn't answering" text:@"Plug in the headset's USB cable, wait about 10 seconds, then plug in HDMI and open Star Turret again."];
    _tracking = YES;
    wmr_rt_compass_enable(1); // the cameras only keep the front from drifting; no picture is kept
    // Worn from the start, the headset never lies still to measure its own drift: use the last measurement, by whichever app.
    NSArray *bias = [store() arrayForKey:@"gyroBias"];
    for (NSString *app in @[@"local.vr-planetarium", @"io.github.wmr-explorer.desk"])
        if (bias.count != 3) { bias = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("gyroBias"), (__bridge CFStringRef)app)); if (![bias isKindOfClass:NSArray.class]) bias = nil; }
    BOOL good = bias.count == 3;
    for (id b in good ? bias : @[]) good = good && [b respondsToSelector:@selector(doubleValue)] && fabs([b doubleValue]) < 0.05;
    if (good) wmr_rt_set_gyro_bias((wmr_vec3){[bias[0] floatValue], [bias[1] floatValue], [bias[2] floatValue]});
    for (int i = 0; i < 100 && !(_headset = findHeadset()); i++) [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
    if (!_headset)
        return [self offerPreview:@"The headset's screen isn't connected" text:@"Its USB is working, but the Mac doesn't see its screen. Plug in the headset's HDMI cable, wait a few seconds, and open Star Turret again."];
    return YES;
}
- (BOOL)offerPreview:(NSString *)title text:(NSString *)text
{
    if ([self tell:title text:text buttons:@[@"Quit", @"Play on This Screen Instead"]] != NSAlertSecondButtonReturn) { [NSApp terminate:nil]; return NO; }
    if (_tracking) { wmr_rt_shutdown(); _tracking = NO; }
    if (_deskLock >= 0) { close(_deskLock); _deskLock = -1; }
    self.preview = YES;
    return YES;
}

- (void)openPreview
{
    _window = [[GameWindow alloc] initWithContentRect:NSMakeRect(0, 0, 1280, 800)
                                            styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable | NSWindowStyleMaskMiniaturizable
                                              backing:NSBackingStoreBuffered defer:NO];
    _window.title = @"Star Turret";
    _window.releasedWhenClosed = NO;
    _window.delegate = self;
    [self fillWindow];
    _view->mouse = YES;
    [self fitPreview];
    [_window center];
    if (self.quiet) return [_window orderFrontRegardless];
    [_window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}
- (BOOL)openHeadset
{
    const wmr_calib *cal = wmr_rt_calib();
    NSScreen *screen = nil;
    for (int i = 0; i < 40 && !(screen = screenOf(_headset)); i++) [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    if (!screen) {
        [self tell:@"The headset's screen isn't ready" text:@"Unplug its HDMI cable, plug it back in, and open Star Turret again." buttons:@[@"Quit"]];
        [NSApp terminate:nil];
        return NO;
    }
    int w = cal->eye[0].display_w, h = cal->eye[0].display_h;
    [_render setEyes:cal->eye count:2 width:w height:h];
    NSLog(@"drawing %@", _render.sizes);
    _layer.drawableSize = CGSizeMake(w, h);
    _window = [[GameWindow alloc] initWithContentRect:screen.frame styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    _window.level = NSScreenSaverWindowLevel;
    _window.opaque = YES; _window.hasShadow = NO; _window.backgroundColor = NSColor.blackColor;
    _window.releasedWhenClosed = NO;
    _window.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorIgnoresCycle | NSWindowCollectionBehaviorFullScreenAuxiliary;
    [self fillWindow];
    _layer.contentsScale = screen.backingScaleFactor;
    [_window setFrame:screen.frame display:YES];
    [_window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
    _activity = [NSProcessInfo.processInfo beginActivityWithOptions:NSActivityUserInitiated | NSActivityLatencyCritical reason:@"head-tracked rendering"];
    IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep, kIOPMAssertionLevelOn, CFSTR("Star Turret"), &_awake);
    return YES;
}
- (void)fillWindow
{
    _view = [[GameView alloc] initWithFrame:NSMakeRect(0, 0, _window.frame.size.width, _window.frame.size.height)];
    _view->lock = OS_UNFAIR_LOCK_INIT;
    _view.layer = _layer;
    _view.wantsLayer = YES;
    _window.contentView = _view;
    [_window makeFirstResponder:_view];
}
- (void)windowDidResize:(NSNotification *)n { [self fitPreview]; }
- (void)fitPreview
{
    if (!self.preview) return;
    double k = _window.backingScaleFactor;
    int w = (int)(_view.bounds.size.width * k), h = (int)(_view.bounds.size.height * k);
    if (w < 16 || h < 16) return;
    os_unfair_lock_lock(&_lock);
    wmr_eye_calib e = flatEye(w, h, 85);
    [_render setEyes:&e count:1 width:w height:h];
    _layer.contentsScale = k;
    _layer.drawableSize = CGSizeMake(w, h);
    os_unfair_lock_unlock(&_lock);
}

// Control-Option-Command keys work whatever app has the keyboard, and need no permission.
static OSStatus hotKeyPressed(EventHandlerCallRef next, EventRef event, void *user)
{
    EventHotKeyID k;
    GetEventParameter(event, kEventParamDirectObject, typeEventHotKeyID, NULL, sizeof(k), NULL, &k);
    App *me = (__bridge App *)user;
    if (k.id == 1) [NSApp terminate:nil];
    else { if (NSApp.isActive) [me->_view set:^(Input *i) { i->center = true; }]; [NSApp activateIgnoringOtherApps:YES]; [me->_window makeKeyAndOrderFront:nil]; }
    return noErr;
}
- (void)hotKey:(UInt32)key ident:(UInt32)ident
{
    static bool installed;
    if (!installed) {
        EventTypeSpec t = {kEventClassKeyboard, kEventHotKeyPressed};
        InstallApplicationEventHandler(hotKeyPressed, 1, &t, (__bridge void *)self, NULL);
        installed = true;
    }
    EventHotKeyRef ref;
    RegisterEventHotKey(key, controlKey | optionKey | cmdKey, (EventHotKeyID){'STUR', ident}, GetApplicationEventTarget(), 0, &ref);
}

// ---- drawing

- (void)attach
{
    [_link invalidate];
    _link = [[CAMetalDisplayLink alloc] initWithMetalLayer:_layer];
    _link.delegate = self;
    _link.preferredFrameLatency = 1;
    _link.preferredFrameRateRange = self.preview ? CAFrameRateRangeMake(30, 60, 60) : CAFrameRateRangeMake(60, 120, 90);
    [_link addToRunLoop:NSRunLoop.currentRunLoop forMode:NSDefaultRunLoopMode];
}
- (void)renderThread
{
    pthread_setname_np("turret-render");
    if (!self.preview) wmr_thread_realtime(1000.0 / 90.0);
    [self attach];
    double kicked = CACurrentMediaTime();
    while (!_stop) {
        @autoreleasepool { [NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.1]]; }
        double now = CACurrentMediaTime();
        // macOS sometimes stops calling the link although the window is still shown.
        if (!self.preview && now - _lastDraw > 1.5 && now - kicked > 4) { kicked = now; [self attach]; }
    }
    [_link invalidate];
    _link = nil;
}
- (void)metalDisplayLink:(CAMetalDisplayLink *)link needsUpdate:(CAMetalDisplayLinkUpdate *)update
{
    @autoreleasepool {
        if (dispatch_semaphore_wait(_inFlight, dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_MSEC)) != 0) return;
        double now = CACurrentMediaTime(), target = update.targetPresentationTimestamp, dt = _lastStep ? now - _lastStep : 0;
        _lastDraw = now; _lastStep = now;
        id<CAMetalDrawable> drawable = update.drawable;
        id<MTLCommandBuffer> cb = [_queue commandBuffer];
        dispatch_semaphore_t gate = _inFlight;
        os_unfair_lock_lock(&_lock);
        double late = _late;
        if (_say) { _game->say(_say.UTF8String, _sayFor); _say = nil; }
        os_unfair_lock_unlock(&_lock);
        Input in; double stick[2] = {0, 0};
        [_pads add:in look:stick];
        os_unfair_lock_lock(&_view->lock);
        Input &k = _view->in;
        in.fire |= k.fire; in.lock |= k.lock; in.ok |= k.ok; in.pulse |= k.pulse; in.menu |= k.menu; in.center |= k.center; if (k.turn) in.turn = k.turn; if (k.up) in.up = k.up;
        k.ok = k.pulse = k.menu = k.center = false; k.turn = k.up = 0;
        if (self.preview) { auto bend = [](double v) { return fabs(v) < 0.12 ? 0 : v * fabs(v); }; _view->yaw -= bend(stick[0]) * 2.6 * dt; _view->pitch = fmax(-1.5, fmin(1.5, _view->pitch + bend(stick[1]) * 1.8 * dt)); }
        double yaw = _view->yaw, pitch = _view->pitch;
        os_unfair_lock_unlock(&_view->lock);
        M3 head; V3 neck = {0, 0, 0};
        if (self.demo) { if (_game->state != Play) { in = {}; in.ok = true; } Input b; head = _bot.look(*_game, dt, b); if (_game->state == Play) in = b; }
        else if (_tracking) {
            wmr_pose p; // where the head will be when the light leaves the panel
            wmr_rt_predict((uint64_t)((target + late) * 1e9), &p);
            head = fromQuat(p.orientation); neck = {p.position.x, p.position.y, p.position.z};
        } else head = mul(rotY(yaw), rotX(pitch));
        if (_pause.exchange(false)) _game->pause();
        _game->step(dt, head, neck, in);
        if (_game->quit) _wantsQuit = true;
        [_sound frame:_game->events view:_game->view music:_game->opt.music loud:_game->state == Play];
        if (!self.demo) [_pads shake:_game->shakes];
        _game->events.clear(); _game->shakes.clear();
        os_unfair_lock_lock(&_lock); // the window may be changing size
        _opt = _game->opt; memcpy(_best, _game->best, sizeof(_best));
        [_render draw:cb target:drawable.texture game:*_game];
        os_unfair_lock_unlock(&_lock);
        [cb addCompletedHandler:^(id<MTLCommandBuffer> b) {
            dispatch_semaphore_signal(gate);
            double ms = (b.GPUEndTime - b.GPUStartTime) * 1e3;
            os_unfair_lock_lock(&self->_lock);
            self->_gpuSum += ms; self->_gpuWorst = fmax(self->_gpuWorst, ms);
            os_unfair_lock_unlock(&self->_lock);
        }];
        [drawable addPresentedHandler:^(id<MTLDrawable> d) {
            double when = d.presentedTime;
            if (when <= 0) return;
            os_unfair_lock_lock(&self->_lock);
            double l = when - target, gap = when - self->_lastPresented;
            if (l > -0.02 && l < 0.06) self->_late += 0.05 * (l - self->_late);
            if (!self.preview && gap > 1.5 / 90 && gap < 1) self->_dropped += (int)(gap * 90 + 0.5) - 1;
            self->_lastPresented = when;
            self->_frames++;
            os_unfair_lock_unlock(&self->_lock);
        }];
        [cb presentDrawable:drawable];
        [cb commit];
    }
}

// ---- four times a second

- (void)keep
{
    if (!_thread || self.demo) return;
    os_unfair_lock_lock(&_lock);
    Options o = _opt; int best[3]; memcpy(best, _best, sizeof(best));
    os_unfair_lock_unlock(&_lock);
    if ([store() integerForKey:@"level"] != o.level) [store() setInteger:o.level forKey:@"level"];
    if ([store() boolForKey:@"around"] != o.around) [store() setBool:o.around forKey:@"around"];
    if ([store() boolForKey:@"music"] != o.music) [store() setBool:o.music forKey:@"music"];
    for (int i = 0; i < 3; i++) { NSString *k = [NSString stringWithFormat:@"best%d", i]; if (best[i] > [store() integerForKey:k]) [store() setInteger:best[i] forKey:k]; }
}
- (void)tick
{
    [self keep];
    if (_wantsQuit) return [NSApp terminate:nil];
    if (++_seconds % 40 == 0) {
        os_unfair_lock_lock(&_lock);
        NSLog(@"%.1f frames a second, %d missed, drawing %.2f ms (worst %.2f)", _frames / 10.0, _dropped, _frames ? _gpuSum / _frames : 0, _gpuWorst);
        _frames = _dropped = 0; _gpuSum = _gpuWorst = 0;
        os_unfair_lock_unlock(&_lock);
    }
    if (_seconds % 120 == 20) [_pads checkBattery];
    if (!_tracking) return;
    if (NSApp.isActive && NSMouseInRect(NSEvent.mouseLocation, _window.frame, NO)) [NSCursor setHiddenUntilMouseMoves:YES];
    wmr_state st;
    int ok = wmr_rt_get_state(&st);
    _lost = ok == 0 ? 0 : _lost + 1;
    if (ok == 0 && st.resting && _seconds % 20 == 0) {
        NSArray *old = [store() arrayForKey:@"gyroBias"];
        wmr_vec3 b = st.gyro_bias;
        if (old.count != 3 || fabs([old[0] floatValue] - b.x) + fabs([old[1] floatValue] - b.y) + fabs([old[2] floatValue] - b.z) > 2e-4) [store() setObject:@[@(b.x), @(b.y), @(b.z)] forKey:@"gyroBias"];
    }
    BOOL pad = _pads.help != nil;
    if (_lost == 4) _pause = true;
    _render.warning = _lost > 3 ? @"Head tracking lost: check the headset's USB cable" : !NSApp.isActive && !pad ? @"Another app has the keyboard\nPress Control-Option-Command-R to take it back" : nil;
    if (_wasActive && !NSApp.isActive) { if (pad) [self say:@"Another app has the keyboard\nThe controller still works here" for:4]; else _pause = true; }
    _wasActive = NSApp.isActive;
    _stall = st.cam_hz < 1 ? _stall + 1 : 0;
    if (_stall > 16) { _stall = 0; dispatch_async(cameraQueue(), ^{ wmr_rt_cameras_enable(0); wmr_rt_cameras_enable(1); }); }
    if (_seconds % 40 == 0) NSLog(@"drift taken out: %.1f degrees; cameras %.0f Hz", st.compass_offset_deg, st.cam_hz);
}

// The headset was unplugged: leave, rather than land on the monitor.
- (void)screensChanged
{
    if (self.preview || _quitting) return;
    if (findHeadset() == _headset) {
        NSScreen *s = screenOf(_headset);
        if (s && !NSEqualRects(_window.frame, s.frame)) [_window setFrame:s.frame display:YES];
        return;
    }
    [_window orderOut:nil];
    [NSApp terminate:nil];
}
- (void)tearDown
{
    if (_quitting) return;
    _quitting = YES;
    [_timer invalidate];
    _stop = YES;
    for (int i = 0; i < 1000 && _thread && !_thread.isFinished; i++) usleep(2000);
    [_pads stop];
    [_sound stop];
    [self keep];
    [_window orderOut:nil];
    if (_awake) IOPMAssertionRelease(_awake);
    dispatch_sync(cameraQueue(), ^{}); // a camera restart under way ends before the runtime goes
    if (_tracking) wmr_rt_shutdown();
    if (_deskLock >= 0) close(_deskLock);
}
@end

// ---- pictures and measurements without a window

static BOOL savePNG(id<MTLTexture> t, NSString *path)
{
    size_t w = t.width, h = t.height;
    NSMutableData *px = [NSMutableData dataWithLength:w * h * 4];
    [t getBytes:px.mutableBytes bytesPerRow:w * 4 fromRegion:MTLRegionMake2D(0, 0, w, h) mipmapLevel:0];
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef c = CGBitmapContextCreate(px.mutableBytes, w, h, 8, w * 4, cs, (CGBitmapInfo)kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
    CGImageRef im = CGBitmapContextCreateImage(c);
    CGImageDestinationRef d = CGImageDestinationCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], CFSTR("public.png"), 1, NULL);
    CGImageDestinationAddImage(d, im, NULL);
    BOOL ok = CGImageDestinationFinalize(d);
    CFRelease(d); CGImageRelease(im); CGContextRelease(c); CGColorSpaceRelease(cs);
    return ok;
}

// --shot out.png [--calib headset.json] [--play seconds] [--wave n] [--seed n] [--look az,alt] [--bench] [--paused]
static int offscreen(NSArray<NSString *> *a)
{
    NSString *(^opt)(NSString *, NSString *) = ^(NSString *n, NSString *d) { NSUInteger i = [a indexOfObject:n]; return i != NSNotFound && i + 1 < a.count ? a[i + 1] : d; };
    id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
    id<MTLCommandQueue> q = [dev newCommandQueue];
    NSString *why = nil;
    Render *r = [[Render alloc] initWithDevice:dev error:&why];
    if (!r) { fprintf(stderr, "%s\n", why.UTF8String); return 1; }
    int w = opt(@"--width", @"1280").intValue, h = w * 5 / 8;
    NSString *cal = opt(@"--calib", nil);
    static wmr_calib c;
    if (cal) {
        NSString *j = [NSString stringWithContentsOfFile:cal encoding:NSUTF8StringEncoding error:nil];
        if (!j || wmr_calib_parse(j.UTF8String, &c) != 0) { fprintf(stderr, "bad calibration\n"); return 1; }
        w = c.eye[0].display_w; h = c.eye[0].display_h;
        [r setEyes:c.eye count:2 width:w height:h];
    } else { wmr_eye_calib e = flatEye(w, h, opt(@"--fov", @"85").doubleValue); [r setEyes:&e count:1 width:w height:h]; }
    r.padHelp = keyHelp(NO);
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm_sRGB width:w height:h mipmapped:NO];
    td.usage = MTLTextureUsageRenderTarget; td.storageMode = MTLStorageModeShared;
    id<MTLTexture> t = [dev newTextureWithDescriptor:td];
    Game g(opt(@"--seed", @"1").intValue); Bot bot;
    double dt = 1 / 90.0, gpu = 0, gpuMax = 0, cpu = 0, cpuMax = 0; int count = 0;
    auto draw = [&](bool measure) {
        @autoreleasepool {
            id<MTLCommandBuffer> cb = [q commandBuffer];
            double c0 = CACurrentMediaTime();
            [r draw:cb target:t game:g];
            double took = CACurrentMediaTime() - c0;
            [cb commit]; [cb waitUntilCompleted];
            if (cb.error) fprintf(stderr, "GPU: %s\n", cb.error.localizedDescription.UTF8String);
            if (!measure) return;
            double ms = cb.GPUEndTime - cb.GPUStartTime;
            gpu += ms; gpuMax = fmax(gpuMax, ms); cpu += took; cpuMax = fmax(cpuMax, took); count++;
        }
    };
    g.step(dt, rotY(0), {0, 0, 0}, {});
    if (double secs = opt(@"--play", @"0").doubleValue) {
        g.start(opt(@"--wave", @"1").intValue);
        for (double s = 0; s < secs && g.state == Play; s += dt) { Input in; M3 head = bot.look(g, dt, in); g.step(dt, head, {0, 0, 0}, in); g.events.clear(); }
        if ([a containsObject:@"--bench"]) { draw(false); for (int i = 0; i < 900; i++) { Input in; M3 head = bot.look(g, dt, in); g.shield = 100; g.step(dt, head, {0, 0, 0}, in); g.events.clear(); draw(true); } }
    }
    NSArray *l = [opt(@"--look", @"") componentsSeparatedByString:@","];
    if (l.count == 2) { M3 head = mul(rotY(-[l[0] doubleValue] * kDeg), rotX([l[1] doubleValue] * kDeg)); for (int i = 0; i < 40; i++) g.step(g.state == Play ? 0.002 : dt, head, {0, 0, 0}, {}); }
    if ([a containsObject:@"--paused"]) g.pause();
    // Where a far point and a near one should land in each eye, for check_pixels.py.
    if ([a containsObject:@"--mark"]) {
        g.enemies.clear(); g.orbs.clear(); g.bolts.clear(); g.puffs.clear(); g.state = Play; g.kills = 99; g.bannerFor = 0;
        for (V3 p : {V3{9, 0, -40}, V3{-12, 9, -30}, V3{-2, -3, -20}, V3{4, 6, -14}, V3{1.0, 0.6, -2}}) {
            g.puffs.push_back({p, {0, 0, 0}, {1, 1, 1}, len(p) * 0.006, 0, 1, 1, 0});
            if (cal) for (int e = 0; e < 2; e++) {
                V3 v = apply(transpose(mul(g.view, fromArray(c.eye[e].R_head_eye))), p - apply(g.view, {c.eye[e].pos_head[0], c.eye[e].pos_head[1], c.eye[e].pos_head[2]}));
                double at[2][2]; wmr_calib_tan_to_pixel(&c.eye[e], 0, v.x / v.z, v.y / v.z, at[0]); wmr_calib_tan_to_pixel(&c.eye[e], 2, v.x / v.z, v.y / v.z, at[1]);
                printf("mark eye %d: red %.1f %.1f blue %.1f %.1f\n", e, at[0][0], at[0][1], at[1][0], at[1][1]);
            }
        }
    }
    draw(false);
    printf("%s | state %d wave %d score %d shield %.0f enemies %zu orbs %zu\n", r.sizes.UTF8String, g.state, g.wave, g.score, g.shield, g.enemies.size(), g.orbs.size());
    if (count) printf("%d frames: GPU %.2f ms (worst %.2f), CPU %.2f ms (worst %.2f)\n", count, gpu / count * 1e3, gpuMax * 1e3, cpu / count * 1e3, cpuMax * 1e3);
    NSString *out = opt(@"--shot", nil);
    return !out || savePNG(t, out) ? 0 : 1;
}

// --pad: presses buttons of a made-up controller, through Apple's framework and our own table.
static int padTest(void)
{
    GCController *c = [GCController controllerWithExtendedGamepad];
    GCExtendedGamepad *g = c.extendedGamepad;
    Pads *p = [[Pads alloc] initWithBackground:NO];
    __block int quits = 0, bad = 0; __block double now = 100;
    p.quit = ^{ quits++; };
    [p use:c];
    void (^wait)(double) = ^(double s) { for (double e = now + s; now < e; now += 1 / 120.0) { [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.002]]; [p pollAt:now]; } };
    Input (^take)(void) = ^{ Input i; double l[2]; [p add:i look:l]; return i; };
    void (^check)(BOOL, const char *) = ^(BOOL ok, const char *what) { printf("%s %s\n", ok ? "ok  " : "FAIL", what); bad += !ok; };
    wait(0.05); take();
    [g.rightTrigger setValue:1]; wait(0.05); Input i = take(); check(i.fire && i.ok, "R2 fires and picks"); i = take(); check(i.fire && !i.ok, "  held: still fires, picks only once");
    [g.rightTrigger setValue:0]; wait(0.05); check(!take().fire, "  let go");
    for (GCControllerButtonInput *b in @[g.buttonA, g.buttonB, g.buttonX, g.buttonY]) { [b setValue:1]; wait(0.03); i = take(); [b setValue:0]; wait(0.03); take(); check(i.fire && i.ok, "a face button fires too, whatever macOS calls it"); }
    [g.leftTrigger setValue:1]; wait(0.05); check(take().lock, "L2 locks"); [g.leftTrigger setValue:0]; wait(0.05); check(!take().lock, "  let go");
    [g.leftShoulder setValue:1]; wait(0.05); check(take().pulse, "L: pulse"); wait(0.05); check(!take().pulse, "  once"); [g.leftShoulder setValue:0]; wait(0.05);
    [g.rightShoulder setValue:1]; wait(0.05); check(take().center, "R: center"); [g.rightShoulder setValue:0]; wait(0.05);
    [g.dpad setValueForXAxis:1 yAxis:0]; wait(0.5); check(take().turn == 1, "D-pad right: turn right"); wait(0.5); check(take().turn == 0, "  once"); [g.dpad setValueForXAxis:0 yAxis:0]; wait(0.05);
    [g.leftThumbstick setValueForXAxis:-0.9 yAxis:0.2]; wait(0.1); i = take(); check(i.turn == -1 && !i.up, "left stick left: turn left"); [g.leftThumbstick setValueForXAxis:-0.45 yAxis:0]; wait(0.1); check(!take().turn, "  a loose stick does not repeat"); [g.leftThumbstick setValueForXAxis:0 yAxis:0]; wait(0.05);
    [g.dpad setValueForXAxis:0 yAxis:-1]; wait(0.1); check(take().up == -1, "D-pad down: next line"); [g.dpad setValueForXAxis:0 yAxis:0]; wait(0.05); take();
    [g.buttonMenu setValue:1]; wait(0.1); check(!take().menu, "+ waits until it is let go"); [g.buttonMenu setValue:0]; wait(0.05); check(take().menu && !quits, "  then pauses");
    [g.buttonMenu setValue:1]; wait(2.2); check(quits == 1, "+ held for two seconds quits"); [g.buttonMenu setValue:0]; wait(0.05); check(!take().menu, "  and does not pause as well");
    [g.rightTrigger setValue:1]; wait(0.05); [p use:c]; wait(0.1); i = take(); check(!i.ok, "a button held while the controller connects picks nothing");
    printf(bad ? "FAILED\n" : "all good\n");
    return bad != 0;
}

int main(int argc, char **argv)
{
    @autoreleasepool {
        NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
        if ([args containsObject:@"--shot"] || [args containsObject:@"--bench"]) return offscreen(args);
        if ([args containsObject:@"--pad"]) return padTest();
        NSApplication *app = NSApplication.sharedApplication;
        App *d = [App new];
        d.preview = [args containsObject:@"--preview"]; d.quiet = [args containsObject:@"--quiet"]; d.demo = [args containsObject:@"--demo"];
        app.activationPolicy = d.quiet ? NSApplicationActivationPolicyAccessory : NSApplicationActivationPolicyRegular;
        app.delegate = d;
        NSMenu *bar = [NSMenu new], *menu = [NSMenu new];
        NSMenuItem *item = [bar addItemWithTitle:@"" action:nil keyEquivalent:@""];
        [menu addItemWithTitle:@"Quit Star Turret" action:@selector(terminate:) keyEquivalent:@"q"];
        item.submenu = menu;
        app.mainMenu = bar;
        static dispatch_source_t sources[2];
        int sig[2] = {SIGINT, SIGTERM};
        for (int i = 0; i < 2; i++) {
            signal(sig[i], SIG_IGN);
            sources[i] = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, (uintptr_t)sig[i], 0, dispatch_get_main_queue());
            dispatch_source_set_event_handler(sources[i], ^{ [NSApp terminate:nil]; });
            dispatch_resume(sources[i]);
        }
        [app run];
    }
    return 0;
}
