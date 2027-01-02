// sound.h: plays the sounds of synth.h, each from where it happens around you. Any thread.
#import <Foundation/Foundation.h>
#include "game.h"
@interface Sound : NSObject
- (void)frame:(const std::vector<Event> &)events view:(const M3 &)view music:(BOOL)on loud:(BOOL)loud; // once a frame
- (void)hush; // runs, but is not heard: for tests
- (void)stop;
@end
