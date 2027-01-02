// pads.h: the game controller: finds it, reads it, shakes it. Main thread, except where it says otherwise.
#import <GameController/GameController.h>
#include "game.h"

@interface Pads : NSObject
// background: also while another app is in front.
- (instancetype)initWithBackground:(BOOL)background;
@property (atomic, readonly) NSString *help;              // its buttons, nil without one
@property (copy) void (^changed)(NSString *say, BOOL gone);  // what to tell the player
@property (copy) void (^quit)(void);
- (void)add:(Input &)in look:(double[2])look;             // adds what is held and what was pressed since; look: the right stick. Any thread.
- (void)shake:(const std::vector<Shake> &)s;               // any thread
- (void)checkBattery;
- (void)stop;
@end
// For tests: the same buttons on a made-up controller.
@interface Pads (Test)
- (void)use:(GCController *)c;
- (void)pollAt:(double)now;
@end
