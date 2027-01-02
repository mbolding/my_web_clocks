// The ways of macOS with controllers (gestures on Start and Select, which motor to shake, plain haptic players only)
// are the same as in the Swift games next door: Magpie/Pads.swift and Shared/Pixels/Rumble.swift.
#import "pads.h"
#import <CoreHaptics/CoreHaptics.h>
#import <QuartzCore/QuartzCore.h>
#import <os/lock.h>

enum { BFace, BL, BR, BL2, BR2, BMinus, BPlus, BCount };

@implementation Pads {
    GCController *_pad;
    BOOL _test, _background, _low;
    dispatch_source_t _timer;
    bool _was[BCount], _spent;
    double _plusSince; int _wayX, _wayY;
    os_unfair_lock _lock;
    Input _in; double _look[2];        // guarded by _lock
    dispatch_queue_t _shake;
    CHHapticEngine *_engine; NSMutableArray *_players; double _quietUntil, _broke; // on _shake
}

- (instancetype)initWithBackground:(BOOL)background
{
    self = [super init];
    _lock = OS_UNFAIR_LOCK_INIT; _background = background;
    _shake = dispatch_queue_create("star-turret.rumble", DISPATCH_QUEUE_SERIAL);
    _players = [NSMutableArray array];
    GCController.shouldMonitorBackgroundEvents = background;
    for (NSNotificationName n in @[GCControllerDidConnectNotification, GCControllerDidDisconnectNotification, GCControllerDidBecomeCurrentNotification])
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(noticed:) name:n object:nil];
    dispatch_async(dispatch_get_main_queue(), ^{ [self choose:nil]; });
    return self;
}
- (void)noticed:(NSNotification *)n
{
    GCController *gone = [n.name isEqualToString:GCControllerDidDisconnectNotification] ? n.object : nil;
    dispatch_async(dispatch_get_main_queue(), ^{ [self choose:gone]; });
}
// Several notices come at once when a cable takes over from Bluetooth: only a real change counts.
- (void)choose:(GCController *)gone
{
    if (!_shake || _test) return;
    GCController *want = nil;
    for (GCController *c in GCController.controllers) if (c != gone && c.extendedGamepad && (!want || c == GCController.current)) want = c;
    if (want == _pad) return;
    BOOL had = _pad != nil;
    [self use:want];
    _test = NO;
    [self rumbleFor:want];
    if (!want) {
        if (_timer) { dispatch_source_cancel(_timer); _timer = nil; }
        NSLog(@"controller gone");
        if (had && self.changed) self.changed(@"Controller disconnected", YES);
        return;
    }
    NSString *name = want.vendorName ?: want.productCategory;
    NSLog(@"controller: %@ (%@)", name, want.productCategory);
    GCDeviceBattery *b = want.battery;
    if (self.changed) self.changed(b.batteryLevel > 0 ? [NSString stringWithFormat:@"%@ connected, battery %.0f%%", name, b.batteryLevel * 100] : [name stringByAppendingString:@" connected"], NO);
    if (_timer) return;
    _timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(_timer, DISPATCH_TIME_NOW, NSEC_PER_SEC / 120, NSEC_PER_MSEC / 2);
    __weak Pads *weak = self;
    dispatch_source_set_event_handler(_timer, ^{ [weak pollAt:CACurrentMediaTime()]; });
    dispatch_resume(_timer);
}
- (void)use:(GCController *)c
{
    _pad = c; _test = YES; _low = NO;
    for (bool &w : _was) w = true; // whatever is down when a controller arrives was not pressed for us
    _plusSince = 1e18; _wayX = _wayY = 9;
    os_unfair_lock_lock(&_lock); _in = {}; _look[0] = _look[1] = 0; os_unfair_lock_unlock(&_lock);
    // macOS would otherwise keep these for itself, for screenshots and the like.
    for (NSString *b in @[GCInputButtonMenu, GCInputButtonOptions]) c.physicalInputProfile.buttons[b].preferredSystemGestureState = GCSystemGestureStateDisabled;
    _help = nil;
    if (!c) return;
    NSString *kind = [NSString stringWithFormat:@"%@ %@", c.vendorName ?: @"", c.productCategory ?: @""];
    BOOL xbox = [kind localizedCaseInsensitiveContainsString:@"xbox"], sony = [kind localizedCaseInsensitiveContainsString:@"dualsh"] || [kind localizedCaseInsensitiveContainsString:@"dualse"];
    _help = [NSString stringWithFormat:@"%@\n\nR2\tfire (hold)\nL2\thold, look at ships, let go: missiles\nL\tpulse: clears everything near\nR\tcenter the view\nD-pad\tturn the seat 30\u00b0 (left stick too)\n%@\tpause; hold 2 seconds to quit\n\nLook to aim. Left of the sight: your shield.\nRight of it: the heat of the guns.",
             c.vendorName ?: @"Controller", xbox ? @"Menu" : sony ? @"Options" : @"+"];
}

static int way(double v, int was) { return v > (was > 0 ? 0.35 : 0.55) ? 1 : v < (was < 0 ? -0.35 : -0.55) ? -1 : 0; }
- (void)pollAt:(double)now
{
    GCExtendedGamepad *g = _pad.extendedGamepad;
    if (!g) return;
    bool down[BCount] = {g.buttonA.pressed || g.buttonB.pressed || g.buttonX.pressed || g.buttonY.pressed, (bool)g.leftShoulder.pressed, (bool)g.rightShoulder.pressed,
                         g.leftTrigger.value > 0.3f, g.rightTrigger.value > 0.3f, (bool)g.buttonOptions.pressed, (bool)g.buttonMenu.pressed};
    bool hit[BCount], up[BCount];
    for (int i = 0; i < BCount; i++) { hit[i] = down[i] && !_was[i]; up[i] = !down[i] && _was[i]; _was[i] = down[i]; }
    double x = fabs(g.dpad.xAxis.value) > 0.5 ? g.dpad.xAxis.value : g.leftThumbstick.xAxis.value, y = fabs(g.dpad.yAxis.value) > 0.5 ? g.dpad.yAxis.value : g.leftThumbstick.yAxis.value;
    if (fabs(x) > fabs(y)) y = 0; else x = 0; // one way at a time
    int wx = way(x, _wayX == 9 ? 0 : _wayX), wy = way(y, _wayY == 9 ? 0 : _wayY);
    int turn = _wayX != 9 && wx != _wayX ? wx : 0, climb = _wayY != 9 && wy != _wayY ? wy : 0;
    if (_wayX != 9 || !wx) _wayX = wx;
    if (_wayY != 9 || !wy) _wayY = wy;
    if (hit[BPlus]) { _plusSince = now; _spent = false; }
    BOOL leave = down[BPlus] && !_spent && now - _plusSince >= 2;
    if (leave) _spent = true;
    os_unfair_lock_lock(&_lock);
    _in.fire = down[BR2] || down[BFace]; _in.lock = down[BL2];
    _in.ok |= hit[BR2] || hit[BFace]; _in.pulse |= hit[BL]; _in.center |= hit[BR];
    _in.menu |= (up[BPlus] && !_spent && _plusSince < 1e17) || hit[BMinus];
    if (turn) _in.turn = turn;
    if (climb) _in.up = climb;
    _look[0] = g.rightThumbstick.xAxis.value; _look[1] = g.rightThumbstick.yAxis.value;
    os_unfair_lock_unlock(&_lock);
    if (leave && self.quit) self.quit();
}
- (void)add:(Input &)in look:(double[2])look
{
    os_unfair_lock_lock(&_lock);
    in.fire |= _in.fire; in.lock |= _in.lock; in.ok |= _in.ok; in.pulse |= _in.pulse; in.menu |= _in.menu; in.center |= _in.center;
    if (_in.turn) in.turn = _in.turn;
    if (_in.up) in.up = _in.up;
    _in.ok = _in.pulse = _in.menu = _in.center = false; _in.turn = _in.up = 0;
    look[0] = _look[0]; look[1] = _look[1];
    os_unfair_lock_unlock(&_lock);
}
- (void)checkBattery
{
    GCDeviceBattery *b = _pad.battery;
    BOOL low = b && b.batteryLevel > 0 && b.batteryLevel <= 0.15 && b.batteryState == GCDeviceBatteryStateDischarging;
    if (low && !_low && self.changed) self.changed([NSString stringWithFormat:@"The controller's battery is low: %.0f%%", b.batteryLevel * 100], NO);
    if (low || b.batteryLevel > 0.2) _low = low;
}

// ---- rumble. On its own queue: starting an engine can take a while.

- (void)rumbleFor:(GCController *)c
{
    dispatch_async(_shake, ^{
        [self->_engine stopWithCompletionHandler:nil];
        self->_engine = nil; [self->_players removeAllObjects]; self->_quietUntil = self->_broke = 0;
        GCDeviceHaptics *h = c.haptics;
        if (!h) return;
        // The handles: on some controllers the default is a motor that barely moves.
        self->_engine = [h createEngineWithLocality:[h.supportedLocalities containsObject:GCHapticsLocalityHandles] ? GCHapticsLocalityHandles : GCHapticsLocalityDefault];
        self->_engine.playsHapticsOnly = YES;
        self->_engine.autoShutdownEnabled = NO;
    });
}
- (void)shake:(const std::vector<Shake> &)all
{
    if (all.empty()) return;
    Shake s = all[0];
    for (auto &o : all) if (o.strength > s.strength) s = o;
    dispatch_async(_shake, ^{
        double now = CACurrentMediaTime();
        // Ten new players a second are enough; only something stronger cuts in, and a pad that fails gets a rest.
        if (!self->_engine || now < self->_broke || (s.strength < 0.3f && now < self->_quietUntil)) return;
        self->_quietUntil = now + fmax(0.09, s.length);
        NSError *bad = nil;
        CHHapticEvent *v = [[CHHapticEvent alloc] initWithEventType:CHHapticEventTypeHapticContinuous parameters:@[
            [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticIntensity value:s.strength],
            [[CHHapticEventParameter alloc] initWithParameterID:CHHapticEventParameterIDHapticSharpness value:s.sharpness]] relativeTime:0 duration:s.length];
        id<CHHapticPatternPlayer> p = nil;
        if ([self->_engine startAndReturnError:&bad]) { CHHapticPattern *w = [[CHHapticPattern alloc] initWithEvents:@[v] parameters:@[] error:&bad]; p = w ? [self->_engine createPlayerWithPattern:w error:&bad] : nil; } // plain players: macOS 26 gives up on a pad asked for the advanced kind
        if (![p startAtTime:CHHapticTimeImmediate error:&bad]) { NSLog(@"rumble: %@", bad.localizedDescription); self->_broke = now + 5; return; }
        [self->_players addObject:p]; // one let go of too soon is cut off
        if (self->_players.count > 12) [self->_players removeObjectAtIndex:0];
    });
}
- (void)stop
{
    [NSNotificationCenter.defaultCenter removeObserver:self];
    if (_timer) { dispatch_source_cancel(_timer); _timer = nil; }
    _pad = nil;
    [self rumbleFor:nil];
    dispatch_sync(_shake, ^{});
}
@end
