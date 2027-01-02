#import "sound.h"
#import <AVFoundation/AVFoundation.h>
#include "synth.h"

enum { kVoices = 20, kFlat = 8 };
@implementation Sound {
    dispatch_queue_t _q; // everything below belongs to it
    AVAudioEngine *_engine;
    AVAudioEnvironmentNode *_room;
    AVAudioPlayerNode *_tune;
    NSMutableArray<AVAudioPlayerNode *> *_near, *_flat;
    AVAudioPCMBuffer *_sounds[SndCount], *_music;
    int _next, _nextFlat;
    BOOL _playing, _stopped;
    double _retry;
    float _level;
    NSTimeInterval _turned;
}
static AVAudioPCMBuffer *fill(AVAudioFormat *f, std::vector<std::vector<float>> ch)
{
    AVAudioPCMBuffer *b = [[AVAudioPCMBuffer alloc] initWithPCMFormat:f frameCapacity:(AVAudioFrameCount)ch[0].size()];
    b.frameLength = (AVAudioFrameCount)ch[0].size();
    for (size_t c = 0; c < ch.size(); c++) memcpy(b.floatChannelData[c], ch[c].data(), ch[c].size() * sizeof(float));
    return b;
}
- (instancetype)init
{
    self = [super init];
    _q = dispatch_queue_create("star-turret.sound", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0));
    dispatch_async(_q, ^{ [self prepare]; });
    return self;
}
- (void)prepare
{
    AVAudioFormat *mono = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:kRate channels:1], *stereo = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:kRate channels:2];
    for (int i = 0; i < SndCount; i++) _sounds[i] = fill(mono, {sound((Snd)i)});
    _music = fill(stereo, {music(0), music(1)});
    _engine = [AVAudioEngine new]; _room = [AVAudioEnvironmentNode new]; _tune = [AVAudioPlayerNode new];
    [_engine attachNode:_room]; [_engine attachNode:_tune];
    [_engine connect:_room to:_engine.mainMixerNode format:stereo]; [_engine connect:_tune to:_engine.mainMixerNode format:stereo];
    _room.distanceAttenuationParameters.distanceAttenuationModel = AVAudioEnvironmentDistanceAttenuationModelInverse;
    _room.distanceAttenuationParameters.referenceDistance = 30; _room.distanceAttenuationParameters.rolloffFactor = 0.6;
    _near = [NSMutableArray array]; _flat = [NSMutableArray array];
    for (int i = 0; i < kVoices + kFlat; i++) {
        AVAudioPlayerNode *p = [AVAudioPlayerNode new];
        [_engine attachNode:p];
        [_engine connect:p to:i < kVoices ? (AVAudioNode *)_room : _engine.mainMixerNode format:mono];
        if (i < kVoices) p.renderingAlgorithm = AVAudio3DMixingRenderingAlgorithmAuto; // for the ears with headphones, left and right with speakers
        [i < kVoices ? _near : _flat addObject:p];
    }
    _engine.mainMixerNode.outputVolume = 0.8;
}
- (BOOL)ready
{
    if (_stopped || !_engine) return NO;
    if (_engine.isRunning) return YES;
    double now = NSProcessInfo.processInfo.systemUptime; // headphones going in or out stop the engine
    if (now < _retry) return NO;
    _retry = now + 1; _playing = NO;
    NSError *e = nil;
    if (![_engine startAndReturnError:&e]) { NSLog(@"sound: %@", e.localizedDescription); return NO; }
    return YES;
}
- (void)frame:(const std::vector<Event> &)events view:(const M3 &)v music:(BOOL)on loud:(BOOL)loud
{
    std::vector<Event> ev = events;
    M3 view = v;
    dispatch_async(_q, ^{
        if (![self ready]) return;
        if (on && !self->_playing) { [self->_tune scheduleBuffer:self->_music atTime:nil options:AVAudioPlayerNodeBufferLoops completionHandler:nil]; self->_tune.volume = self->_level = 0; [self->_tune play]; self->_playing = YES; }
        if (!on && self->_playing) { [self->_tune stop]; self->_playing = NO; }
        float want = loud ? 0.62f : 0.5f;
        if (self->_playing && fabsf(want - self->_level) > 0.002f) { self->_level += (want - self->_level) * 0.03f; self->_tune.volume = self->_level; }
        double now = NSProcessInfo.processInfo.systemUptime;
        if (now - self->_turned > 0.03) {
            self->_turned = now;
            V3 f = apply(view, {0, 0, -1}), u = apply(view, {0, 1, 0});
            self->_room.listenerVectorOrientation = AVAudioMake3DVectorOrientation(AVAudioMake3DVector((float)f.x, (float)f.y, (float)f.z), AVAudioMake3DVector((float)u.x, (float)u.y, (float)u.z));
        }
        for (const Event &e : ev) {
            AVAudioPlayerNode *p = e.placed ? self->_near[self->_next++ % kVoices] : self->_flat[self->_nextFlat++ % kFlat];
            [p stop];
            if (e.placed) p.position = AVAudioMake3DPoint((float)e.pos.x, (float)e.pos.y, (float)e.pos.z);
            p.volume = e.gain;
            [p scheduleBuffer:self->_sounds[e.snd] completionHandler:nil];
            [p play];
        }
    });
}
- (void)hush { dispatch_async(_q, ^{ self->_engine.mainMixerNode.outputVolume = 0; }); }
- (void)stop { dispatch_sync(_q, ^{ self->_stopped = YES; [self->_engine stop]; }); }
@end
