// render.h: draws the game. Knows nothing about windows or the headset.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include "game.h"
#include "wmr_calib.h"

wmr_eye_calib flatEye(int w, int h, double fovDegrees);

@interface Render : NSObject
- (instancetype)initWithDevice:(id<MTLDevice>)device error:(NSString **)error;
// One per eye; count 1 draws a plain window.
- (void)setEyes:(const wmr_eye_calib *)eyes count:(int)count width:(int)w height:(int)h;
@property (atomic) NSString *warning;   // stays in view until nil
@property (atomic) NSString *padHelp;   // the buttons, shown in the menus
- (void)draw:(id<MTLCommandBuffer>)cb target:(id<MTLTexture>)target game:(const Game &)g;
@property (readonly) NSString *sizes;
@end
