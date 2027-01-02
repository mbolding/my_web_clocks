#import "render.h"
#import <AppKit/AppKit.h>
#include <algorithm>
#include <simd/simd.h>
#include "shaders.h"

struct EyeU { simd_float4 view[3], proj; };
struct LensU { simd_float4 invAffine[3], center[3], k[3], tan, visible; };
struct FinalU { LensU eye[2]; simd_float4 size, flash; };
struct FaceU { simd_float4 right, up, forward; };
struct MeshV { float pos[3], normal[3], color[3], glow; };
struct MeshI { simd_float4 m[3], tint; };
struct GlowI { simd_float4 a, b, color, p; };
struct QuadU { simd_float4 at, right, up, color; };
enum { Ball, Streak, Ring, ArcUp, ArcDown, Arrow, Corners, Spot, Circle };
enum { kMeshes = 9, kMaxMesh = 256, kMaxGlow = 2400, kStars = 3200, kSlots = 3, kCube = 1536 };
enum { MeshDrone, MeshRusher, MeshCruiser, MeshCarrier, MeshPod, MeshShard, MeshTurret, MeshGuns, MeshMissile };

static simd_float4 f4(V3 v, double w = 0) { return simd_make_float4((float)v.x, (float)v.y, (float)v.z, (float)w); }
static simd_float4 rgb(double r, double g, double b) { return simd_make_float4((float)r, (float)g, (float)b, 0); }
static const simd_float4 kBlue = {0.10f, 0.55f, 0.75f, 0}, kAmber = {0.95f, 0.50f, 0.10f, 0}, kAlert = {1.0f, 0.10f, 0.05f, 0};

// ---- shapes, built from flat triangles

struct Builder {
    std::vector<MeshV> v;
    void tri(V3 a, V3 b, V3 c, simd_float3 col, float glow = 0)
    {
        V3 n = unit(cross(b - a, c - a));
        for (V3 p : {a, b, c}) v.push_back({{(float)p.x, (float)p.y, (float)p.z}, {(float)n.x, (float)n.y, (float)n.z}, {col.x, col.y, col.z}, glow});
    }
    void quad(V3 a, V3 b, V3 c, V3 d, simd_float3 col, float glow = 0) { tri(a, b, c, col, glow); tri(a, c, d, col, glow); }
    // A tube from a to b with n sides, ra and rb wide, closed at both ends.
    void tube(V3 a, V3 b, double ra, double rb, int n, simd_float3 col, float glow = 0, double flat = 1, double turn = 0)
    {
        V3 w = unit(b - a), r = unit(cross(w, fabs(w.y) > 0.9 ? V3{1, 0, 0} : V3{0, 1, 0})), u = cross(r, w);
        auto at = [&](V3 c, double rad, int i) { double t = (i + turn) * 2 * M_PI / n; return c + r * (cos(t) * rad) + u * (sin(t) * rad * flat); };
        for (int i = 0; i < n; i++) {
            V3 a0 = at(a, ra, i), a1 = at(a, ra, i + 1), b0 = at(b, rb, i), b1 = at(b, rb, i + 1);
            if (ra > 0) { tri(a0, b0, a1, col, glow); tri(a, a0, a1, col, glow); }
            if (rb > 0) { tri(a1, b0, b1, col, glow); tri(b, b1, b0, col, glow); }
        }
    }
    void ball(V3 c, double r, int n, simd_float3 col, float glow = 0, double squash = 1)
    {
        auto at = [&](int i, int j) { double a = i * 2 * M_PI / n, b = (j * 2.0 / n - 0.5) * M_PI; return c + V3{cos(a) * cos(b) * r, sin(b) * r * squash, sin(a) * cos(b) * r}; };
        for (int i = 0; i < n; i++) for (int j = 0; j < n / 2; j++) { if (j) tri(at(i, j), at(i + 1, j), at(i + 1, j + 1), col, glow); if (j < n / 2 - 1) tri(at(i, j), at(i + 1, j + 1), at(i, j + 1), col, glow); }
    }
    void fin(V3 a, V3 b, V3 c, double thick, simd_float3 col, float glow = 0)
    {
        V3 n = unit(cross(b - a, c - a)) * thick, m = (a + b + c) * (1 / 3.0);
        for (double s : {-1.0, 1.0}) { V3 t = m + n * s; tri(a, b, t, col, glow); tri(b, c, t, col, glow); tri(c, a, t, col, glow); }
    }
};
static const simd_float3 kHull = {0.60f, 0.62f, 0.68f}, kDark = {0.17f, 0.18f, 0.23f}, kPaint = {0.95f, 0.24f, 0.08f}, kLamp = {1, 1, 1}, kPurple = {0.42f, 0.28f, 0.62f}, kSteel = {0.085f, 0.095f, 0.115f}, kBlack = {0.045f, 0.05f, 0.06f};

// All of them point along -z.
static std::vector<MeshV> shape(int which)
{
    Builder b;
    switch (which) {
    case MeshDrone: // a dart with swept wings and one eye
        b.tube({0, 0, -2.6}, {0, 0, -0.4}, 0.12, 0.85, 6, kHull, 0, 0.7); b.tube({0, 0, -0.4}, {0, 0, 1.6}, 0.85, 0.45, 6, kHull, 0, 0.7);
        for (double s : {-1.0, 1.0}) { b.fin({s * 0.5, 0, -1.0}, {s * 3.3, -0.5, 1.9}, {s * 0.4, 0, 1.4}, 0.14, kPaint); b.fin({s * 3.3, -0.5, 1.9}, {s * 3.2, 1.0, 2.3}, {s * 2.5, -0.35, 1.5}, 0.08, kHull); }
        b.ball({0, 0.25, -1.2}, 0.42, 8, kLamp, 1); b.tube({0, 0, 1.6}, {0, 0, 1.75}, 0.38, 0.3, 6, kLamp, 1, 0.7);
        break;
    case MeshRusher: { // a spiked mine
        b.ball({0, 0, 0}, 1.05, 8, kDark); b.ball({0, 0, 0}, 0.5, 6, kLamp, 1);
        for (int i = 0; i < 6; i++) { double a = i * M_PI / 3; V3 d = {cos(a), sin(a), 0}; b.tube(d * 0.8, d * 2.2, 0.28, 0, 4, kPaint); b.tube(d * 0.75 + V3{0, 0, -0.5}, d * 0.95 + V3{0, 0, -0.9}, 0.16, 0.10, 4, kLamp, 1); }
        b.tube({0, 0, -0.8}, {0, 0, -2.6}, 0.4, 0, 6, kPaint); b.tube({0, 0, -0.95}, {0, 0, -1.15}, 0.5, 0.5, 8, kLamp, 1);
        break; }
    case MeshCruiser: // long and heavy, seen from the side
        b.tube({0, 0, -9}, {0, 0, -3}, 0.9, 2.5, 8, kHull, 0, 0.6); b.tube({0, 0, -3}, {0, 0, 6}, 2.5, 2.1, 8, kHull, 0, 0.6); b.tube({0, 0, 6}, {0, 0, 8}, 2.1, 1.4, 8, kDark, 0, 0.6);
        b.tube({0, 1.2, 0}, {0, 2.9, 1}, 1.1, 0.6, 6, kHull); b.tube({0, 2.5, 0.6}, {0, 2.75, 0.8}, 0.82, 0.8, 6, kLamp, 1);
        for (double s : {-1.0, 1.0}) {
            b.fin({s * 2, 0, 0}, {s * 6.5, -1, 6}, {s * 1.8, 0, 6}, 0.3, kPaint); b.tube({s * 3.6, -0.5, 2.5}, {s * 3.6, -0.5, 7.5}, 0.7, 0.9, 8, kDark); b.tube({s * 3.6, -0.5, 7.5}, {s * 3.6, -0.5, 7.8}, 0.7, 0.6, 8, kLamp, 1);
            for (int i = 0; i < 5; i++) b.tube({s * 2.28, 0.35, -2.5 + i * 1.5}, {s * 2.28, 0.35, -1.7 + i * 1.5}, 0.17, 0.17, 4, kLamp, 1);
        }
        break;
    case MeshCarrier: // a core, and a ring for the pods
        b.ball({0, 0, 0}, 5.6, 14, kPurple); b.tube({0, 0, -4.9}, {0, 0, -6.3}, 2.6, 1.9, 10, kDark); b.tube({0, 0, -6.1}, {0, 0, -6.5}, 1.7, 1.4, 10, kLamp, 1);
        for (int i = 0; i < 28; i++) { double a = i * 2 * M_PI / 28, c = (i + 1) * 2 * M_PI / 28; V3 p = {cos(a) * 18, sin(a) * 18, 0}, q = {cos(c) * 18, sin(c) * 18, 0}; b.tube(p, q, 1.1, 1.1, 6, i % 2 ? kHull : kPurple); if (i % 2 == 0) b.tube(p * 0.95 + V3{0, 0, -0.9}, q * 0.95 + V3{0, 0, -0.9}, 0.2, 0.2, 4, kLamp, 1); }
        for (int i = 0; i < 4; i++) { double a = M_PI / 4 + i * M_PI / 2; V3 d = {cos(a), sin(a), 0}; b.tube(d * 5, d * 17.5, 0.8, 0.5, 6, kHull); }
        break;
    case MeshPod:
        b.ball({0, 0, 0}, 2.4, 10, kHull, 0, 0.9); b.tube({0, 0, -2}, {0, 0, -4}, 1.0, 0.7, 8, kDark); b.tube({0, 0, -3.9}, {0, 0, -4.2}, 0.55, 0.45, 8, kLamp, 1);
        for (int i = 0; i < 8; i++) { double a = i * M_PI / 4, c = a + M_PI / 4; b.tube({cos(a) * 2.9, sin(a) * 2.9, 0}, {cos(c) * 2.9, sin(c) * 2.9, 0}, 0.28, 0.28, 4, kLamp, 1); }
        break;
    case MeshShard: b.tri({-0.7, -0.5, 0}, {0.9, -0.2, 0.2}, {0, 0.8, -0.1}, kHull); b.tri({-0.7, -0.5, 0}, {0, 0.8, -0.1}, {0.1, 0, 0.6}, kDark); b.tri({0.9, -0.2, 0.2}, {0, 0.8, -0.1}, {0.1, 0, 0.6}, kPaint); break;
    case MeshTurret: { // the ring you sit in, a desk in front: something that stays still, for the eye
        const int n = 40; auto on = [&](double i, double r, double y) { double a = i * 2 * M_PI / n; return V3{sin(a) * r, y, -cos(a) * r}; };
        simd_float3 steel = kSteel, edge = {0.02f, 0.16f, 0.22f};
        for (int i = 0; i < n; i++) {
            b.quad(on(i, 1.15, -0.92), on(i + 1, 1.15, -0.92), on(i + 1, 1.45, -0.86), on(i, 1.45, -0.86), steel);
            b.quad(on(i, 1.15, -0.92), on(i + 1, 1.15, -0.92), on(i + 1, 1.0, -1.5), on(i, 1.0, -1.5), i % 5 ? kBlack : steel);
            b.quad(on(i, 1.15, -0.915), on(i + 1, 1.15, -0.915), on(i + 1, 1.165, -0.908), on(i, 1.165, -0.908), edge, 1);
            b.tri(on(i, 1.0, -1.5), on(i + 1, 1.0, -1.5), {0, -1.5, 0}, kBlack);
        }
        b.quad({-0.42, -0.80, -0.82}, {0.42, -0.80, -0.82}, {0.50, -0.58, -1.22}, {-0.50, -0.58, -1.22}, {0.035f, 0.045f, 0.06f});
        b.quad({-0.50, -0.58, -1.22}, {0.50, -0.58, -1.22}, {0.50, -0.92, -1.25}, {-0.50, -0.92, -1.25}, steel);
        b.quad({-0.42, -0.80, -0.82}, {0.42, -0.80, -0.82}, {0.42, -0.95, -0.84}, {-0.42, -0.95, -0.84}, steel);
        b.tube({-0.50, -0.58, -1.22}, {0.50, -0.58, -1.22}, 0.008, 0.008, 5, edge, 1);
        break; }
    case MeshGuns:
        for (double s : {-0.55, 0.55}) {
            b.tube({s * 1.5, -0.95, 0.15}, {s, -0.56, -0.7}, 0.06, 0.066, 10, kBlack); b.tube({s, -0.56, -0.7}, {s, -0.52, -1.5}, 0.066, 0.055, 10, kSteel); b.tube({s, -0.52, -1.5}, {s, -0.50, -2.25}, 0.035, 0.03, 8, kBlack); b.tube({s, -0.50, -2.2}, {s, -0.50, -2.3}, 0.045, 0.045, 8, kSteel);
            for (int i = 0; i < 3; i++) b.tube({s, -0.522, -1.05 - i * 0.13}, {s, -0.522, -1.09 - i * 0.13}, 0.070, 0.069, 10, kLamp, 1);
        }
        break;
    case MeshMissile: b.tube({0, 0, -0.9}, {0, 0, -0.4}, 0, 0.16, 6, kPaint); b.tube({0, 0, -0.4}, {0, 0, 0.7}, 0.16, 0.16, 6, kHull); b.tube({0, 0, 0.7}, {0, 0, 0.8}, 0.14, 0.1, 6, kLamp, 1); break;
    }
    return b.v;
}

wmr_eye_calib flatEye(int w, int h, double fov)
{
    wmr_eye_calib e;
    memset(&e, 0, sizeof(e));
    double f = w / 2.0 / tan(fov * kDeg / 2);
    e.display_w = w; e.display_h = h;
    double a[9] = {f, 0, w / 2.0, 0, f, h / 2.0, 0, 0, 1}, i[9] = {1 / f, 0, -w / 2.0 / f, 0, 1 / f, -h / 2.0 / f, 0, 0, 1}, r[9] = {1, 0, 0, 0, -1, 0, 0, 0, -1};
    memcpy(e.affine, a, sizeof(a)); memcpy(e.inv_affine, i, sizeof(i)); memcpy(e.R_head_eye, r, sizeof(r));
    for (int c = 0; c < 3; c++) { e.center[c][0] = w / 2.0; e.center[c][1] = h / 2.0; }
    e.visible_center[0] = w / 2.0; e.visible_center[1] = h / 2.0; e.visible_radius = 1e5;
    e.tan_max[0] = w / 2.0 / f; e.tan_max[1] = h / 2.0 / f; e.tan_min[0] = -e.tan_max[0]; e.tan_min[1] = -e.tan_max[1];
    return e;
}

@interface Label : NSObject { @public id<MTLTexture> tex; double w, h, used; } @end // in letter heights
@implementation Label @end

@implementation Render {
    id<MTLDevice> _device;
    id<MTLCommandQueue> _queue;
    id<MTLRenderPipelineState> _sky, _mesh, _glow, _word, _final;
    id<MTLDepthStencilState> _solid, _light, _over, _behind;
    id<MTLTexture> _cube, _msaa, _depth, _scene;
    id<MTLBuffer> _meshes, _stars, _inst[kSlots], _lights[kSlots];
    int _first[kMeshes], _length[kMeshes];
    wmr_eye_calib _eyes[2];
    int _eyeCount, _w, _h, _ew, _eh, _slot;
    NSMutableDictionary<NSString *, Label *> *_labels;
    double _now;
    id<MTLRenderCommandEncoder> _enc;
    std::vector<GlowI> _g;
}

- (id<MTLRenderPipelineState>)pipe:(id<MTLLibrary>)lib v:(NSString *)v f:(NSString *)f format:(MTLPixelFormat)format samples:(int)n blend:(BOOL)blend error:(NSString **)error
{
    MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
    d.vertexFunction = [lib newFunctionWithName:v]; d.fragmentFunction = [lib newFunctionWithName:f];
    d.rasterSampleCount = n;
    if (n > 1) d.depthAttachmentPixelFormat = MTLPixelFormatDepth32Float;
    MTLRenderPipelineColorAttachmentDescriptor *a = d.colorAttachments[0];
    a.pixelFormat = format;
    if (blend) { // light has no alpha and only adds; words cover
        a.blendingEnabled = YES;
        a.sourceRGBBlendFactor = MTLBlendFactorOne; a.destinationRGBBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
    }
    NSError *e = nil;
    id<MTLRenderPipelineState> p = [_device newRenderPipelineStateWithDescriptor:d error:&e];
    if (!p) *error = e.localizedDescription;
    return p;
}

- (instancetype)initWithDevice:(id<MTLDevice>)device error:(NSString **)error
{
    self = [super init];
    _device = device; _queue = [device newCommandQueue];
    _labels = [NSMutableDictionary dictionary];
    NSError *e = nil;
    id<MTLLibrary> lib = [device newLibraryWithSource:@(kShaders) options:nil error:&e];
    if (!lib) { *error = e.localizedDescription; return nil; }
    const MTLPixelFormat hdr = MTLPixelFormatRG11B10Float;
    id<MTLRenderPipelineState> paint = [self pipe:lib v:@"fullVert" f:@"paintFrag" format:hdr samples:1 blend:NO error:error];
    _sky = [self pipe:lib v:@"skyVert" f:@"skyFrag" format:hdr samples:4 blend:NO error:error];
    _mesh = [self pipe:lib v:@"meshVert" f:@"meshFrag" format:hdr samples:4 blend:NO error:error];
    _glow = [self pipe:lib v:@"glowVert" f:@"glowFrag" format:hdr samples:4 blend:YES error:error];
    _word = [self pipe:lib v:@"wordVert" f:@"wordFrag" format:hdr samples:4 blend:YES error:error];
    _final = [self pipe:lib v:@"fullVert" f:@"finalFrag" format:MTLPixelFormatBGRA8Unorm_sRGB samples:1 blend:NO error:error];
    if (!paint || !_sky || !_mesh || !_glow || !_word || !_final) return nil;
    MTLDepthStencilDescriptor *dd = [MTLDepthStencilDescriptor new];
    dd.depthCompareFunction = MTLCompareFunctionGreater; dd.depthWriteEnabled = YES; _solid = [device newDepthStencilStateWithDescriptor:dd];
    dd.depthWriteEnabled = NO; _light = [device newDepthStencilStateWithDescriptor:dd];
    dd.depthCompareFunction = MTLCompareFunctionEqual; _behind = [device newDepthStencilStateWithDescriptor:dd]; // where the depth is still clear
    dd.depthCompareFunction = MTLCompareFunctionAlways; _over = [device newDepthStencilStateWithDescriptor:dd];

    std::vector<MeshV> all;
    for (int i = 0; i < kMeshes; i++) { auto v = shape(i); _first[i] = (int)all.size(); _length[i] = (int)v.size(); all.insert(all.end(), v.begin(), v.end()); }
    _meshes = [device newBufferWithBytes:all.data() length:all.size() * sizeof(MeshV) options:MTLResourceStorageModeShared];
    for (int i = 0; i < kSlots; i++) { _inst[i] = [device newBufferWithLength:kMaxMesh * sizeof(MeshI) options:MTLResourceStorageModeShared]; _lights[i] = [device newBufferWithLength:kMaxGlow * sizeof(GlowI) options:MTLResourceStorageModeShared]; }

    std::vector<GlowI> stars;
    uint32_t r = 12345;
    auto rnd = [&] { r ^= r << 13; r ^= r >> 17; r ^= r << 5; return r / 4294967296.0; };
    while (stars.size() < kStars) {
        V3 d = {rnd() * 2 - 1, rnd() * 2 - 1, rnd() * 2 - 1};
        if (dot(d, d) > 1 || dot(d, d) < 0.01 || angle(d, {-0.72, -0.16, -0.68}) < 19) continue; // none in front of the planet
        double m = pow(rnd(), 5), heat = rnd(), size = 6000 * tan((0.075 + 0.07 * m) * kDeg), k = 0.10 + 1.5 * m;
        stars.push_back({f4(unit(d) * 6000, size), simd_make_float4(0, 0, 0, Ball), rgb(k * (0.75 + 0.25 * heat), k * 0.85, k * (1.1 - 0.35 * heat)), {0, 0, 0, 0}});
    }
    _stars = [device newBufferWithBytes:stars.data() length:stars.size() * sizeof(GlowI) options:MTLResourceStorageModeShared];

    MTLTextureDescriptor *td = [MTLTextureDescriptor textureCubeDescriptorWithPixelFormat:hdr size:kCube mipmapped:NO];
    td.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead; td.storageMode = MTLStorageModePrivate;
    _cube = [device newTextureWithDescriptor:td];
    static const double F[6][9] = {{0, 0, -1, 0, 1, 0, 1, 0, 0}, {0, 0, 1, 0, 1, 0, -1, 0, 0}, {1, 0, 0, 0, 0, -1, 0, 1, 0}, {1, 0, 0, 0, 0, 1, 0, -1, 0}, {1, 0, 0, 0, 1, 0, 0, 0, 1}, {-1, 0, 0, 0, 1, 0, 0, 0, -1}}; // right, up, forward of each face
    id<MTLCommandBuffer> cb = [_queue commandBuffer];
    for (int i = 0; i < 6; i++) {
        MTLRenderPassDescriptor *p = [MTLRenderPassDescriptor new];
        p.colorAttachments[0].texture = _cube; p.colorAttachments[0].slice = i; p.colorAttachments[0].loadAction = MTLLoadActionDontCare; p.colorAttachments[0].storeAction = MTLStoreActionStore;
        id<MTLRenderCommandEncoder> c = [cb renderCommandEncoderWithDescriptor:p];
        FaceU f = {f4({F[i][0], F[i][1], F[i][2]}), f4({F[i][3], F[i][4], F[i][5]}), f4({F[i][6], F[i][7], F[i][8]})};
        [c setRenderPipelineState:paint]; [c setFragmentBytes:&f length:sizeof(f) atIndex:0];
        [c drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [c endEncoding];
    }
    [cb commit]; [cb waitUntilCompleted];
    if (cb.error) { *error = cb.error.localizedDescription; return nil; }
    return self;
}

- (void)setEyes:(const wmr_eye_calib *)eyes count:(int)count width:(int)w height:(int)h
{
    memcpy(_eyes, eyes, sizeof(wmr_eye_calib) * count);
    _eyeCount = count; _w = w; _h = h;
    // As many pixels as the panel has in the middle of the lens, and a little more.
    double k = count > 1 ? 1.1 : 1.0, wide = 0, high = 0;
    for (int i = 0; i < count; i++) { wide = fmax(wide, fabs(eyes[i].affine[0]) * (eyes[i].tan_max[0] - eyes[i].tan_min[0])); high = fmax(high, fabs(eyes[i].affine[4]) * (eyes[i].tan_max[1] - eyes[i].tan_min[1])); }
    _ew = (int)fmin(4096, wide * k) & ~1; _eh = (int)fmin(4096, high * k) & ~1;
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRG11B10Float width:_ew * count height:_eh mipmapped:NO];
    td.storageMode = MTLStorageModePrivate; td.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
    _scene = [_device newTextureWithDescriptor:td];
    td.textureType = MTLTextureType2DMultisample; td.sampleCount = 4; td.storageMode = MTLStorageModeMemoryless; td.usage = MTLTextureUsageRenderTarget;
    _msaa = [_device newTextureWithDescriptor:td];
    td.pixelFormat = MTLPixelFormatDepth32Float;
    _depth = [_device newTextureWithDescriptor:td];
}
- (NSString *)sizes { return [NSString stringWithFormat:@"%d x %d for each of %d eyes", _ew, _eh, _eyeCount]; }

// ---- words

- (Label *)label:(NSString *)text
{
    Label *l = _labels[text];
    if (l) { l->used = _now; return l; }
    if (_labels.count > 150) for (NSString *k in _labels.allKeys) if (_now - _labels[k]->used > 3) [_labels removeObjectForKey:k];
    const double em = 64;
    NSMutableParagraphStyle *p = [NSMutableParagraphStyle new];
    p.alignment = [text containsString:@"\t"] ? NSTextAlignmentLeft : NSTextAlignmentCenter;
    p.tabStops = @[[[NSTextTab alloc] initWithTextAlignment:NSTextAlignmentLeft location:em * 4.8 options:@{}]];
    p.lineSpacing = em * 0.15;
    NSMutableAttributedString *a = [[NSMutableAttributedString alloc] initWithString:text attributes:@{
        NSFontAttributeName : [NSFont monospacedDigitSystemFontOfSize:em weight:NSFontWeightSemibold], NSForegroundColorAttributeName : NSColor.whiteColor, NSParagraphStyleAttributeName : p}];
    NSMutableParagraphStyle *left = [p mutableCopy]; left.alignment = NSTextAlignmentLeft; // measured as if set left: an empty centred line would count the whole width
    NSMutableAttributedString *m = [a mutableCopy];
    [m addAttribute:NSParagraphStyleAttributeName value:left range:NSMakeRange(0, m.length)];
    NSRect b = [m boundingRectWithSize:NSMakeSize(4000, 4000) options:NSStringDrawingUsesLineFragmentOrigin];
    size_t w = (size_t)ceil(b.size.width) + 12, h = (size_t)ceil(b.size.height) + 12;
    NSMutableData *px = [NSMutableData dataWithLength:w * h];
    CGColorSpaceRef grey = CGColorSpaceCreateDeviceGray();
    CGContextRef c = CGBitmapContextCreate(px.mutableBytes, w, h, 8, w, grey, (CGBitmapInfo)kCGImageAlphaNone);
    CGColorSpaceRelease(grey);
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithCGContext:c flipped:NO];
    [a drawWithRect:NSMakeRect(6, 6, w - 12, h - 12) options:NSStringDrawingUsesLineFragmentOrigin];
    [NSGraphicsContext restoreGraphicsState];
    CGContextRelease(c);
    l = [Label new];
    // Two halvings, made here: text seen small must not flicker.
    MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatR8Unorm width:w height:h mipmapped:NO];
    td.mipmapLevelCount = w > 8 && h > 8 ? 3 : 1;
    l->tex = [_device newTextureWithDescriptor:td];
    [l->tex replaceRegion:MTLRegionMake2D(0, 0, w, h) mipmapLevel:0 withBytes:px.bytes bytesPerRow:w];
    std::vector<uint8_t> from((uint8_t *)px.bytes, (uint8_t *)px.bytes + w * h);
    size_t fw = w, fh = h;
    for (int level = 1; level < (int)td.mipmapLevelCount; level++) {
        size_t tw = fw / 2, th = fh / 2;
        std::vector<uint8_t> to(tw * th);
        for (size_t y = 0; y < th; y++) for (size_t x = 0; x < tw; x++) to[y * tw + x] = (from[2 * y * fw + 2 * x] + from[2 * y * fw + 2 * x + 1] + from[(2 * y + 1) * fw + 2 * x] + from[(2 * y + 1) * fw + 2 * x + 1]) / 4;
        [l->tex replaceRegion:MTLRegionMake2D(0, 0, tw, th) mipmapLevel:level withBytes:to.data() bytesPerRow:tw];
        from = to; fw = tw; fh = th;
    }
    l->w = w / em; l->h = h / em; l->used = _now;
    _labels[text] = l;
    return l;
}
// size: the height of a letter in metres.
- (void)words:(NSString *)text at:(V3)p right:(V3)r up:(V3)u size:(double)size color:(simd_float4)color plate:(BOOL)plate eye:(const EyeU *)eyes
{
    Label *l = [self label:text];
    QuadU q = {f4(p), f4(r * (l->w * size / 2)), f4(u * (l->h * size / 2)), color}, back = q;
    double w = l->w / 2 + 0.9, h = l->h / 2 + 0.6;
    back.at.w = (float)(w / h); back.right = f4(r * (w * size)); back.up = f4(u * (h * size)); back.color = simd_make_float4(0.004f, 0.010f, 0.018f, 0.88f);
    [_enc setRenderPipelineState:_word];
    for (int pass = plate ? 0 : 1; pass < 2; pass++) for (int e = 0; e < _eyeCount; e++) {
        [self eye:e of:eyes];
        [_enc setVertexBytes:pass ? &q : &back length:sizeof(q) atIndex:1]; [_enc setFragmentBytes:pass ? &q : &back length:sizeof(q) atIndex:1];
        [_enc setFragmentTexture:l->tex atIndex:0];
        [_enc drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
    }
}
- (void)eye:(int)e of:(const EyeU *)eyes
{
    [_enc setViewport:(MTLViewport){(double)e * _ew, 0, (double)_ew, (double)_eh, 0, 1}];
    [_enc setScissorRect:(MTLScissorRect){(NSUInteger)(e * _ew), 0, (NSUInteger)_ew, (NSUInteger)_eh}];
    [_enc setVertexBytes:&eyes[e] length:sizeof(EyeU) atIndex:0]; [_enc setFragmentBytes:&eyes[e] length:sizeof(EyeU) atIndex:0];
}

// ---- the picture

static MeshI place(V3 p, V3 r, V3 u, V3 f, double k, simd_float4 tint) // f: where its nose points
{
    return {{simd_make_float4((float)(r.x * k), (float)(u.x * k), (float)(-f.x * k), (float)p.x), simd_make_float4((float)(r.y * k), (float)(u.y * k), (float)(-f.y * k), (float)p.y),
             simd_make_float4((float)(r.z * k), (float)(u.z * k), (float)(-f.z * k), (float)p.z)}, tint};
}
static MeshI aimed(V3 p, V3 f, double roll, double k, simd_float4 tint)
{
    V3 r = cross(f, {0, 1, 0});
    r = dot(r, r) < 1e-6 ? V3{1, 0, 0} : unit(r);
    V3 u = cross(r, f);
    return place(p, r * cos(roll) + u * sin(roll), u * cos(roll) - r * sin(roll), f, k, tint);
}

- (void)light:(int)shape at:(V3)p size:(double)s color:(simd_float4)c { _g.push_back({f4(p, s), simd_make_float4(0, 0, 0, shape), c, {0, 0, 0, 0}}); }
- (void)streak:(V3)a to:(V3)b size:(double)s color:(simd_float4)c { _g.push_back({f4(a, s), f4(b, Streak), c, {0, 0, 0, 0}}); }

- (void)draw:(id<MTLCommandBuffer>)cb target:(id<MTLTexture>)target game:(const Game &)g
{
    _now = g.time;
    _slot = (_slot + 1) % kSlots;
    EyeU eyes[2];
    FinalU fin;
    memset(&fin, 0, sizeof(fin));
    V3 mid = (_eyeCount > 1 ? apply(g.view, V3{(_eyes[0].pos_head[0] + _eyes[1].pos_head[0]) / 2, (_eyes[0].pos_head[1] + _eyes[1].pos_head[1]) / 2, (_eyes[0].pos_head[2] + _eyes[1].pos_head[2]) / 2}) : V3{0, 0, 0}) + g.eyes;
    for (int i = 0; i < _eyeCount; i++) {
        const wmr_eye_calib &e = _eyes[i];
        M3 back = transpose(mul(g.view, fromArray(e.R_head_eye)));
        V3 at = g.eyes + apply(g.view, {e.pos_head[0], e.pos_head[1], e.pos_head[2]}), t = apply(back, at) * -1;
        for (int k = 0; k < 3; k++) eyes[i].view[k] = simd_make_float4((float)back.m[k * 3], (float)back.m[k * 3 + 1], (float)back.m[k * 3 + 2], (float)(k == 0 ? t.x : k == 1 ? t.y : t.z));
        double w = e.tan_max[0] - e.tan_min[0], h = e.tan_max[1] - e.tan_min[1];
        eyes[i].proj = simd_make_float4((float)(2 / w), (float)(-(e.tan_max[0] + e.tan_min[0]) / w), (float)(2 / h), (float)(-(e.tan_max[1] + e.tan_min[1]) / h));
        LensU &l = fin.eye[i];
        for (int c = 0; c < 3; c++) {
            l.invAffine[c] = simd_make_float4((float)e.inv_affine[c * 3], (float)e.inv_affine[c * 3 + 1], (float)e.inv_affine[c * 3 + 2], 0);
            l.center[c] = simd_make_float4((float)e.center[c][0], (float)e.center[c][1], 0, 0); l.k[c] = simd_make_float4((float)e.k[c][0], (float)e.k[c][1], (float)e.k[c][2], 0);
        }
        l.tan = simd_make_float4((float)e.tan_min[0], (float)e.tan_min[1], (float)(1 / w), (float)(1 / h));
        l.visible = simd_make_float4((float)e.visible_center[0], (float)e.visible_center[1], (float)e.visible_radius, 0);
    }
    fin.size = simd_make_float4(_w, _h, (float)_w / _eyeCount, _eyeCount);
    fin.flash = g.hurt > 0 ? simd_make_float4(0.55f, 0.03f, 0.01f, (float)(g.hurt * 0.8)) : simd_make_float4(0.02f, 0.25f, 0.35f, (float)fmax(0, 0.5 - g.pulseAge));

    // solid things, sorted by shape
    std::vector<MeshI> by[kMeshes];
    for (auto &e : g.enemies) {
        V3 in = unit(e.pos * -1), fly = unit(e.vel);
        simd_float4 tint = e.kind == Rusher ? rgb(1, 0.14, 0.05) : e.kind == Pod || e.kind == Carrier ? rgb(0.75, 0.3, 1) : e.kind == Cruiser ? rgb(1, 0.55, 0.2) : rgb(1, 0.5, 0.12);
        double ready = e.kind != Rusher && e.age > 2 ? fmax(0, 1 - e.fireIn / 0.7) : 0; // it lights up before it shoots
        if (g.guarded(e)) tint *= 0.25f;
        if (e.kind == Rusher) tint *= (float)(0.6 + 0.6 * fabs(sin(e.age * (3 + 200 / (e.r + 20)))));
        tint *= (float)(0.7 + 0.9 * ready); tint.w = (float)(e.flash * 0.8);
        V3 nose = e.kind == Drone ? unit(fly * 0.55 + in * 0.7) : e.kind == Cruiser ? unit(fly + in * 0.25) : in;
        double roll = e.kind == Drone ? -e.vaz * 0.035 : e.kind == Rusher ? e.age * 3 : e.kind == Carrier ? -e.age * 0.35 : 0;
        by[e.kind].push_back(aimed(e.pos, nose, roll, e.kind == Drone ? 1.3 : 1.1, tint)); // the meshes are in the order of Kind
        if (ready > 0 && e.kind != Carrier) [self light:Ball at:e.pos + in * (g.radius(e.kind) * 0.8) size:0.6 + 1.8 * ready color:rgb(1 * ready, 0.3 * ready, 0.1 * ready)];
        V3 tail = e.pos - nose * (e.kind == Drone ? 1.7 : e.kind == Cruiser ? 8 : 1);
        if (e.kind == Drone) [self light:Ball at:tail size:1.1 color:rgb(0.5, 0.22, 0.06)];
        if (e.kind == Rusher) [self light:Ball at:e.pos size:3.4 color:rgb(0.5, 0.05, 0.02)];
        if (e.kind == Cruiser) [self light:Ball at:tail size:4 color:rgb(0.35, 0.16, 0.05)];
        if (e.kind == Carrier && g.guarded(e)) { [self light:Circle at:e.pos size:8.5 color:rgb(0.16, 0.06, 0.3)]; [self light:Ball at:e.pos size:11 color:rgb(0.14, 0.05, 0.28)]; }
    }
    for (auto &s : g.shards) { double a = (2 - s.life) * len(s.spin); by[MeshShard].push_back(aimed(s.pos, unit(s.spin), a, s.size * fmin(1, s.life * 2), simd_make_float4(1, 1, 1, 0))); }
    for (auto &m : g.missiles) if (m.wait <= 0) { by[MeshMissile].push_back(aimed(m.pos, unit(m.vel), 0, 1, rgb(1, 0.7, 0.3))); [self light:Ball at:m.pos - unit(m.vel) * 0.9 size:0.8 color:rgb(1, 0.55, 0.2)]; }
    V3 zero = {0, 0, 0}; M3 seat = rotY(-g.seat * kDeg);
    by[MeshTurret].push_back(place(zero, apply(seat, {1, 0, 0}), {0, 1, 0}, apply(seat, {0, 0, -1}), 1, simd_make_float4(1, 1, 1, 0)));
    double h = g.heat;
    by[MeshGuns].push_back(place(zero, apply(g.gun, {1, 0, 0}), apply(g.gun, {0, 1, 0}), apply(g.gun, {0, 0, -1}), 1, rgb(0.02 + 0.6 * h, 0.16 * (1 - h) + 0.03, 0.24 * (1 - h))));

    for (auto &b : g.bolts) [self streak:b.pos - unit(b.vel) * fmin(4.5, b.flown) to:b.pos size:0.025 + 0.0022 * b.flown color:rgb(0.18, 0.85, 1.1)];
    for (auto &o : g.orbs) { double k = 0.85 + 0.15 * sin(o.age * 14); [self light:Ball at:o.pos size:1.7 * k color:rgb(1, 0.13, 0.06)]; [self light:Ball at:o.pos size:0.65 color:rgb(1, 0.75, 0.5)]; }
    for (auto &p : g.puffs) {
        float k = (float)(p.life / p.span);
        simd_float4 c = simd_make_float4(p.color[0] * k, p.color[1] * k, p.color[2] * k, 0);
        if (p.shape == Streak) [self streak:p.pos - p.vel * 0.05 to:p.pos size:p.size color:c]; else [self light:p.shape at:p.pos size:p.size color:c];
    }
    if (g.pulseAge < 0.9) for (int i = 0; i < 48; i++) { // a ring of light running outwards
        double a = i * 7.5, r = 4 + 110 * g.pulseAge, k = (0.9 - g.pulseAge);
        for (double alt : {-4.0, 12.0}) [self streak:polar(a, alt, r) to:polar(a + 7.5, alt, r) size:0.5 + r * 0.012 color:rgb(0.1 * k, 0.7 * k, 1.0 * k)];
    }
    // the small radar on the desk: where things are, seen from above
    V3 dx = {1, 0, 0}, dy = unit({0, 0.22, -0.40}), desk = {0, -0.685, -1.02};
    auto onDesk = [&](double x, double y) { return apply(seat, desk + dx * x + dy * y + V3{0, 0.006, 0.003}); };
    for (int i = 0; i < 36; i++) for (double r : {0.155, 0.078}) { double a = i * M_PI / 18, c = a + M_PI / 18; [self streak:onDesk(sin(a) * r, cos(a) * r) to:onDesk(sin(c) * r, cos(c) * r) size:0.0016 color:kBlue * 0.35f]; }
    V3 look = apply(transpose(seat), g.gaze()); double la = atan2(look.x, -look.z);
    for (double s : {-0.5, 0.5}) [self streak:onDesk(0, 0) to:onDesk(sin(la + s) * 0.155, cos(la + s) * 0.155) size:0.0014 color:kBlue * 0.45f];
    for (auto &e : g.enemies) { V3 p = apply(transpose(seat), e.pos); double r = fmin(1, hypot(p.x, p.z) / 130) * 0.155, a = atan2(p.x, -p.z); [self light:Spot at:onDesk(sin(a) * r, cos(a) * r) size:e.kind >= Cruiser ? 0.0085 : 0.006 color:e.kind == Rusher ? kAlert : kAmber]; }
    for (auto &o : g.orbs) { V3 p = apply(transpose(seat), o.pos); double r = fmin(1, hypot(p.x, p.z) / 130) * 0.155, a = atan2(p.x, -p.z); [self light:Spot at:onDesk(sin(a) * r, cos(a) * r) size:0.003 color:kAlert]; }
    size_t inWorld = _g.size();

    // the sight, at the distance of what it rests on, so that both eyes agree
    V3 f = g.gaze(), r = apply(g.view, {1, 0, 0}), u = apply(g.view, {0, 1, 0});
    if (g.state == Play) {
        double d = g.reach; V3 at = mid + f * d;
        auto deg = [&](double a) { return d * tan(a * kDeg); };
        simd_float4 c = g.hot > 0 ? kAlert : g.onTarget ? kAmber : kBlue;
        [self light:Circle at:at size:deg(g.onTarget ? 0.75 : 0.95) color:c * 0.9f];
        [self light:Spot at:at size:deg(0.09) color:c];
        auto arc = [&](int shape, double from, double to, double full, double size, simd_float4 col) { _g.push_back({f4(at, deg(size)), simd_make_float4(0, 0, 0, shape), col, simd_make_float4((float)(from * kDeg), (float)(to * kDeg), (float)((from + (to - from) * full) * kDeg), 0)}); };
        arc(ArcUp, -130, -50, g.shield / 100, 3.4, (g.shield < 30 ? kAlert : kBlue) * 0.8f);      // left: the shield
        arc(ArcDown, 50, 130, 1 - g.heat, 3.4, (g.hot > 0 ? kAlert : kAmber) * 0.8f);              // right: the heat of the guns, rising from below
        std::vector<int> seen;
        for (int id : g.locked) {
            const Enemy *e = g.find(id);
            int n = (int)std::count(seen.begin(), seen.end(), id);
            seen.push_back(id);
            if (e) _g.push_back({f4(e->pos, g.radius(e->kind) * (1.25 + 0.3 * n)), simd_make_float4(0, 0, 0, Corners), kAmber, simd_make_float4(0, 0, 0, (float)(M_PI / 4 * (n + 1e-3)))});
        }
        // arrows to what is out of view: the three most pressing
        struct Far { double score; V3 pos; simd_float4 c; };
        std::vector<Far> far;
        for (auto &e : g.enemies) if (e.kind != Pod && angle(f, e.pos) > 32) far.push_back({e.kind == Rusher ? e.r : e.r + 120, e.pos, e.kind == Rusher ? kAlert : kAmber * 0.6f});
        for (auto &o : g.orbs) if (angle(f, o.pos) > 32) far.push_back({len(o.pos) * 1.5, o.pos, kAlert});
        std::sort(far.begin(), far.end(), [](const Far &a, const Far &b) { return a.score < b.score; });
        for (size_t i = 0; i < far.size() && i < 3; i++) {
            V3 p = apply(transpose(g.view), far[i].pos); double a = atan2(p.x, p.y);
            V3 q = mid + unit(f + (r * sin(a) + u * cos(a)) * tan(9 * kDeg)) * d;
            _g.push_back({f4(q, deg(0.75)), simd_make_float4(0, 0, 0, Arrow), far[i].c, simd_make_float4(0, 0, 0, (float)a + 1e-5f)});
        }
    }
    if (_g.size() > kMaxGlow) _g.resize(kMaxGlow);
    inWorld = std::min(inWorld, _g.size());
    memcpy(_lights[_slot].contents, _g.data(), _g.size() * sizeof(GlowI));
    MeshI *out = (MeshI *)_inst[_slot].contents;
    int from[kMeshes], count[kMeshes], n = 0;
    for (int i = 0; i < kMeshes; i++) { from[i] = n; count[i] = std::min((int)by[i].size(), kMaxMesh - n); memcpy(out + n, by[i].data(), count[i] * sizeof(MeshI)); n += count[i]; }

    MTLRenderPassDescriptor *p = [MTLRenderPassDescriptor new];
    p.colorAttachments[0].texture = _msaa; p.colorAttachments[0].resolveTexture = _scene; p.colorAttachments[0].loadAction = MTLLoadActionClear; p.colorAttachments[0].storeAction = MTLStoreActionMultisampleResolve;
    p.depthAttachment.texture = _depth; p.depthAttachment.loadAction = MTLLoadActionClear; p.depthAttachment.clearDepth = 0; p.depthAttachment.storeAction = MTLStoreActionDontCare;
    _enc = [cb renderCommandEncoderWithDescriptor:p];
    for (int e = 0; e < _eyeCount; e++) {
        [self eye:e of:eyes];
        [_enc setDepthStencilState:_solid]; [_enc setRenderPipelineState:_mesh];
        [_enc setVertexBuffer:_meshes offset:0 atIndex:1];
        for (int i = 0; i < kMeshes; i++) if (count[i]) { [_enc setVertexBuffer:_inst[_slot] offset:from[i] * sizeof(MeshI) atIndex:2]; [_enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:_first[i] vertexCount:_length[i] instanceCount:count[i]]; }
        // the sky last, where nothing stands in front of it
        [_enc setDepthStencilState:_behind]; [_enc setRenderPipelineState:_sky]; [_enc setFragmentTexture:_cube atIndex:0];
        [_enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [_enc setDepthStencilState:_light]; [_enc setRenderPipelineState:_glow];
        [_enc setVertexBuffer:_stars offset:0 atIndex:1]; [_enc drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4 instanceCount:kStars];
        [_enc setVertexBuffer:_lights[_slot] offset:0 atIndex:1]; if (inWorld) [_enc drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4 instanceCount:inWorld];
        [_enc setDepthStencilState:_over];
        if (_g.size() > inWorld) [_enc drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4 instanceCount:_g.size() - inWorld baseInstance:inWorld];
    }
    _g.clear();

    // words on the desk
    V3 sr = apply(seat, {1, 0, 0}), su = apply(seat, dy);
    simd_float4 soft = simd_make_float4(0.25f, 0.62f, 0.75f, 1), warm = simd_make_float4(0.95f, 0.62f, 0.22f, 1), pale = simd_make_float4(0.75f, 0.82f, 0.86f, 1);
    NSString *(^dots)(int, int) = ^(int have, int of) { NSMutableString *s = [NSMutableString string]; for (int i = 0; i < of; i++) [s appendString:i < have ? @"\u25cf" : @"\u25cb"]; return (NSString *)s; };
    [_enc setDepthStencilState:_light];
    [self words:[NSString stringWithFormat:@"SCORE\n%d\n%@", g.score, g.chain > 1 ? [NSString stringWithFormat:@"x%d", g.chain] : @" "] at:onDesk(-0.31, 0) right:sr up:su size:0.034 color:soft plate:NO eye:eyes];
    [self words:[NSString stringWithFormat:@"WAVE %d\nSHIELD %d\nPULSE %@", g.wave, (int)ceil(g.shield), dots(g.pulses, 3)] at:onDesk(0.31, 0) right:sr up:su size:0.030 color:g.state == Play && g.shield < 30 ? warm : soft plate:NO eye:eyes];
    [_enc setDepthStencilState:_over];
    if (g.state == Play) {
        V3 b = polar(g.seat, 13, 9), br = apply(seat, {1, 0, 0});
        // Words come where you look, level, so that they are not missed behind you.
        V3 flat = unit({f.x, 0, f.z}); if (hypot(f.x, f.z) > 0.2) { b = mid + unit(flat + V3{0, 0.24, 0}) * 9; br = unit(cross(flat, {0, 1, 0})); }
        if (g.bannerFor > 0) [self words:@(g.banner.c_str()) at:b right:br up:{0, 1, 0} size:0.62 color:simd_make_float4(0.95f, 0.75f, 0.35f, (float)fmin(1, g.bannerFor * 2)) plate:NO eye:eyes];
        NSString *hint = nil;
        if (g.salvo > 0 && !g.onTarget && g.wave < 3) hint = nil;
        else if (g.wave == 1 && g.kills < 2) hint = @"Look at a ship and hold R2";
        else if (g.wave == 2 && g.kills < 9 && g.missiles.empty()) hint = @"Missiles: hold L2, look at several ships, let go";
        else if (g.wave == 3 && g.pulses > 0 && g.orbs.size() > 2) hint = @"Too much coming in? L clears it all away";
        if (hint && g.bannerFor <= 0) [self words:hint at:b right:br up:{0, 1, 0} size:0.36 color:pale plate:NO eye:eyes];
    } else {
        NSMutableString *s = [NSMutableString string];
        if (g.state == Title) [s appendString:@"STAR TURRET\n\n"];
        if (g.state == Paused) [s appendString:@"Paused\n\n"];
        if (g.state == Over) [s appendFormat:@"Your turret is gone\n\nWave %d, %d points%@\nBest: %d\n\n", g.wave, g.score, g.newBest ? @", a new best" : @"", g.best[g.opt.level]];
        auto lines = g.menu();
        for (size_t i = 0; i < lines.size(); i++) [s appendFormat:(int)i == g.pick ? @"\u25b8  %s  \u25c2\n" : @"%s\n", lines[i].c_str()];
        if (g.state == Title && g.best[g.opt.level]) [s appendFormat:@"\nBest: %d", g.best[g.opt.level]]; else [s deleteCharactersInRange:NSMakeRange(s.length - 1, 1)];
        V3 c = polar(g.seat, 4, 3.2);
        [self words:s at:c right:sr up:{0, 1, 0} size:0.15 color:pale plate:YES eye:eyes];
        if (self.padHelp) { double az = g.seat + 48; [self words:self.padHelp at:polar(az, 4, 3.2) right:apply(rotY(-az * kDeg), {1, 0, 0}) up:{0, 1, 0} size:0.095 color:pale plate:YES eye:eyes]; }
    }
    NSString *note = self.warning ?: g.noteFor > 0 ? @(g.note.c_str()) : nil;
    if (note) [self words:note at:mid + unit(f - u * tan(13 * kDeg)) * 3 right:r up:u size:0.11 color:warm plate:YES eye:eyes];
    [_enc endEncoding];
    _enc = nil;

    p = [MTLRenderPassDescriptor new];
    p.colorAttachments[0].texture = target; p.colorAttachments[0].loadAction = MTLLoadActionDontCare; p.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLRenderCommandEncoder> last = [cb renderCommandEncoderWithDescriptor:p];
    [last setRenderPipelineState:_final]; [last setFragmentBytes:&fin length:sizeof(fin) atIndex:0]; [last setFragmentTexture:_scene atIndex:0];
    [last drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [last endEncoding];
}
@end
