// shaders.h: the scene is drawn flat for each eye, then bent through the headset's own lens model, once per colour.
// The lens maths follows WMR Desk (MIT, Copyright (c) 2026 Quentin Joly).
static const char *kShaders = R"METAL(
#include <metal_stdlib>
using namespace metal;
struct EyeU { float4 view[3], proj; };                     // world -> eye (x right, y down, z forward); proj: scale and offset
struct LensU { float4 invAffine[3], center[3], k[3], tan, visible; }; // tan: min x, min y, 1/width, 1/height
struct FinalU { LensU eye[2]; float4 size, flash; };       // size: w, h, width of one eye, number of eyes
struct FaceU { float4 right, up, forward; };

static float3 toEye(float3 p, constant EyeU &e) { float4 v = float4(p, 1); return float3(dot(e.view[0], v), dot(e.view[1], v), dot(e.view[2], v)); }
static float4 clip(float3 v, constant EyeU &e) { return float4(v.x * e.proj.x + v.z * e.proj.y, -(v.y * e.proj.z + v.z * e.proj.w), 0.08, v.z); } // depth runs from 1 (near) to 0 (far)

struct Full { float4 pos [[position]]; float2 uv; };
vertex Full fullVert(uint i [[vertex_id]]) { float2 p = float2(i == 1 ? 3 : -1, i == 2 ? 3 : -1); return {float4(p, 0, 1), p}; }

// ---- the sky, painted once onto the faces of a cube
static float hash(float3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
static float noise(float3 x)
{
    float3 i = floor(x), f = fract(x); f = f * f * f * (f * (f * 6 - 15) + 10);
    return mix(mix(mix(hash(i), hash(i + float3(1, 0, 0)), f.x), mix(hash(i + float3(0, 1, 0)), hash(i + float3(1, 1, 0)), f.x), f.y),
               mix(mix(hash(i + float3(0, 0, 1)), hash(i + float3(1, 0, 1)), f.x), mix(hash(i + float3(0, 1, 1)), hash(i + float3(1, 1, 1)), f.x), f.y), f.z);
}
static float fbm(float3 p, int n) { float a = 0.5, s = 0; for (int i = 0; i < n; i++) { s += a * noise(p); p = p * 2.03 + 11.7; a *= 0.5; } return s; }
constant float3 kSun = float3(0.62, 0.42, -0.66);
fragment float4 paintFrag(Full in [[stage_in]], constant FaceU &f [[buffer(0)]])
{
    float3 d = normalize(f.forward.xyz + f.right.xyz * in.uv.x + f.up.xyz * in.uv.y), sun = normalize(kSun);
    float3 warp = float3(fbm(d * 2.1 + 3, 4), fbm(d * 2.1 + 17, 4), fbm(d * 2.1 + 31, 4)) - 0.5;
    float cloud = smoothstep(0.42f, 0.95f, fbm(d * 2.4 + warp * 2.2, 7)), other = smoothstep(0.45f, 0.9f, fbm(d * 1.7 - warp * 2.6 + 9, 6)), dust = smoothstep(0.45f, 0.75f, fbm(d * 4 + warp * 3 + 23, 6));
    float3 c = float3(0.0012, 0.0016, 0.0042) + cloud * mix(float3(0.10, 0.018, 0.085), float3(0.24, 0.07, 0.05), cloud) * 0.36 + other * float3(0.004, 0.022, 0.040);
    c *= 1 - 0.75 * dust;
    float s = max(dot(d, sun), 0.0f);
    c += float3(1.0, 0.72, 0.42) * (smoothstep(0.99962f, 0.99975f, s) * 4 + 0.45 * pow(s, 2200.0f) + 0.10 * pow(s, 90.0f) + 0.035 * pow(s, 9.0f));
    // A planet with a ring, low on the left.
    float3 at = normalize(float3(-0.72, -0.16, -0.68)), m = at * 10; float R = 3.1;
    float b = dot(d, m), h = b * b - dot(m, m) + R * R;
    float3 axis = normalize(float3(0.28, 0.93, 0.22));
    float ringT = dot(m, axis) / dot(d, axis); float3 rp = d * ringT - m; float rr = length(rp) / R;
    float ring = ringT > 0 ? smoothstep(1.32f, 1.36f, rr) * (1 - smoothstep(2.15f, 2.2f, rr)) * (0.35 + 0.65 * noise(float3(rr * 26, 1, 1))) * (1 - 0.8 * smoothstep(1.70f, 1.72f, rr) * (1 - smoothstep(1.77f, 1.79f, rr))) : 0;
    float hitT = 1e9;
    if (h > 0 && b > 0) {
        hitT = b - sqrt(h);
        float3 n = (d * hitT - m) / R; float lat = dot(n, axis);
        float band = fbm(float3(lat * 7 + 0.5 * fbm(n * 3, 4), lat * 2, 1), 5);
        float3 g = mix(float3(0.34, 0.16, 0.08), float3(0.55, 0.42, 0.28), smoothstep(0.3f, 0.65f, band));
        float lit = max(dot(n, sun), 0.0f), rim = pow(1 - max(-dot(n, d), 0.0f), 3.0f);
        float aa = smoothstep(0.0f, 0.25f, h);
        c = mix(c, g * (lit * 0.75 + 0.008) + float3(0.5, 0.32, 0.2) * rim * (0.03 + lit * 0.5), aa);
    } else if (b > 0) c += float3(0.35, 0.2, 0.1) * 0.25 * exp(h * 0.9) * smoothstep(-0.4f, 0.8f, dot(normalize(d * b - m), sun));
    if (ring > 0 && ringT < hitT) {
        float sh = dot(-rp, sun), away = length(rp + sun * sh); // the planet's shadow falls across it
        float lit = sh > 0 && away < R ? 0.08 : 1;
        c = mix(c, float3(0.42, 0.33, 0.24) * 0.55 * lit, ring * 0.75);
    }
    return float4(c, 1);
}
struct SkyV { float4 pos [[position]]; float3 dir; };
vertex SkyV skyVert(uint i [[vertex_id]], constant EyeU &e [[buffer(0)]])
{
    float2 p = float2(i == 1 ? 3 : -1, i == 2 ? 3 : -1);
    float3 v = float3((p.x - e.proj.y) / e.proj.x, (-p.y - e.proj.w) / e.proj.z, 1);
    return {float4(p, 0, 1), e.view[0].xyz * v.x + e.view[1].xyz * v.y + e.view[2].xyz * v.z};
}
fragment float4 skyFrag(SkyV in [[stage_in]], texturecube<float> sky [[texture(0)]])
{
    constexpr sampler s(filter::linear);
    return float4(sky.sample(s, in.dir).rgb, 1);
}

// ---- solid things
struct MeshV { packed_float3 pos, normal; packed_float3 color; float glow; };
struct MeshI { float4 m[3], tint; };                       // tint.a: how much it flashes white
struct Solid { float4 pos [[position]]; float3 world, normal, color; float glow, flash; };
vertex Solid meshVert(uint v [[vertex_id]], uint i [[instance_id]], constant EyeU &e [[buffer(0)]], const device MeshV *mesh [[buffer(1)]], const device MeshI *inst [[buffer(2)]])
{
    MeshV p = mesh[v]; MeshI q = inst[i]; float4 a = float4(p.pos, 1); float3 n = p.normal;
    Solid o;
    o.world = float3(dot(q.m[0], a), dot(q.m[1], a), dot(q.m[2], a));
    o.normal = float3(dot(q.m[0].xyz, n), dot(q.m[1].xyz, n), dot(q.m[2].xyz, n));
    o.pos = clip(toEye(o.world, e), e);
    o.color = float3(p.color) * (p.glow > 0 ? q.tint.rgb : float3(1)); o.glow = p.glow; o.flash = q.tint.a;
    return o;
}
fragment float4 meshFrag(Solid in [[stage_in]], constant EyeU &e [[buffer(0)]])
{
    float3 back = -(e.view[0].xyz * e.view[0].w + e.view[1].xyz * e.view[1].w + e.view[2].xyz * e.view[2].w); // where the eye is
    float3 v = normalize(back - in.world), n = normalize(in.normal), sun = normalize(kSun);
    if (dot(n, v) < 0) n = -n;
    float lit = max(dot(n, sun), 0.0f), fill = 0.5 + 0.5 * n.y, rim = pow(1 - max(dot(n, v), 0.0f), 4.0f), spec = pow(max(dot(n, normalize(sun + v)), 0.0f), 40.0f);
    float3 c = in.color * (float3(1.0, 0.85, 0.68) * lit * 0.95 + float3(0.10, 0.13, 0.22) * fill + 0.05) + float3(0.5, 0.4, 0.3) * spec * 0.35 + float3(0.05, 0.09, 0.16) * rim;
    c = mix(c, in.color * 1.6, in.glow) + in.flash * float3(0.55, 0.45, 0.35);
    return float4(c, 1);
}

// ---- light: bolts, sparks, rings and everything drawn on the sight
struct Glow { float4 a, b, color, p; };                    // a: place and half width; b: other end and shape; p: for arcs and arrows
struct Lit { float4 pos [[position]]; float2 uv; float3 color; float4 p; float shape [[flat]]; };
vertex Lit glowVert(uint v [[vertex_id]], uint i [[instance_id]], constant EyeU &e [[buffer(0)]], const device Glow *all [[buffer(1)]])
{
    Glow g = all[i];
    float2 q = float2(v & 1, v >> 1) * 2 - 1;
    Lit o; o.uv = q; o.color = g.color.rgb; o.p = g.p; o.shape = g.b.w; o.pos = float4(0, 0, -2, 1);
    float3 a = toEye(g.a.xyz, e);
    if (g.b.w == 1) { // a streak from a to b
        float3 b = toEye(g.b.xyz, e);
        if (a.z < 0.1 && b.z < 0.1) return o;
        if (a.z < 0.1) a = mix(b, a, (b.z - 0.1) / (b.z - a.z)); else if (b.z < 0.1) b = mix(a, b, (a.z - 0.1) / (a.z - b.z));
        float3 along = normalize(b - a + float3(0, 0, 1e-5)), side = cross(along, normalize(a + b)); side = length(side) > 1e-4 ? normalize(side) : float3(1, 0, 0);
        o.pos = clip((q.x > 0 ? b + along * g.a.w : a - along * g.a.w) + side * q.y * g.a.w, e);
        return o;
    }
    if (a.z < 0.1) return o;
    float3 r = float3(1, 0, 0), u = float3(0, -1, 0);
    if (g.b.w != 1 && g.p.w != 0) { float c = cos(g.p.w), s = sin(g.p.w); float3 r2 = r * c - u * s; u = u * c + r * s; r = r2; } // p.w: turned clockwise
    o.pos = clip(a + (r * q.x + u * q.y) * g.a.w, e);
    return o;
}
fragment float4 glowFrag(Lit in [[stage_in]])
{
    float r = length(in.uv), px = max(fwidth(r), 1e-4), a = 0;
    int shape = int(in.shape);
    if (shape == 0) a = pow(max(0.0f, 1 - r), 2.0f) * 1.2;                                             // a soft ball
    else if (shape == 1) { float y = abs(in.uv.y), ends = 1 - smoothstep(0.75f, 1.0f, abs(in.uv.x)); a = (pow(1 - y, 2.0f) + (1 - smoothstep(0.15f, 0.3f, y))) * ends; }
    else if (shape == 2) a = exp(-pow((r - 0.9) * 22, 2.0f));                                          // a soft ring
    else if (shape == 3 || shape == 4) {                                                              // an arc around the sight: p = from, to, filled up to (radians, clockwise from the top)
        float at = atan2(in.uv.x, in.uv.y);
        float in0 = smoothstep(in.p.x - px, in.p.x + px, at) * (1 - smoothstep(in.p.y - px, in.p.y + px, at));
        float full = shape == 3 ? (1 - smoothstep(in.p.z - px, in.p.z + px, at)) : smoothstep(in.p.z - px, in.p.z + px, at);
        float band = smoothstep(0.90 - px, 0.90 + px, r) * (1 - smoothstep(0.985 - px, 0.985 + px, r));
        a = band * in0 * (0.16 + 0.84 * full);
    } else if (shape == 5) { float2 p = in.uv; float d = max(abs(p.x) * 0.85 + (p.y - 0.8) * 0.55, -0.5 - p.y + abs(p.x) * 0.35), w = max(fwidth(d), 1e-4); a = 1 - smoothstep(-w, w, d); } // an arrowhead
    else if (shape == 6) { float d = abs(max(abs(in.uv.x), abs(in.uv.y)) - 0.88), corner = step(0.45f, min(abs(in.uv.x), abs(in.uv.y))); a = (1 - smoothstep(0.05f, 0.05f + px * 1.5f, d)) * corner; } // the corners of a square
    else if (shape == 7) a = 1 - smoothstep(1 - 2 * px, 1.0f, r);                                      // a dot
    else if (shape == 8) a = 1 - smoothstep(0.09f, 0.09f + px * 1.5f, abs(r - 0.88));                     // a crisp ring
    return float4(in.color * a, 0);
}

// ---- words
struct QuadU { float4 at, right, up, color; };
struct Words { float4 pos [[position]]; float2 uv; };
vertex Words wordVert(uint v [[vertex_id]], constant EyeU &e [[buffer(0)]], constant QuadU &q [[buffer(1)]])
{
    float2 c = float2(v & 1, v >> 1) * 2 - 1;
    float3 p = toEye(q.at.xyz + q.right.xyz * c.x + q.up.xyz * c.y, e);
    return {p.z < 0.1 ? float4(0, 0, -2, 1) : clip(p, e), c * float2(0.5, -0.5) + 0.5};
}
fragment float4 wordFrag(Words in [[stage_in]], constant QuadU &q [[buffer(1)]], texture2d<float> tex [[texture(0)]])
{
    constexpr sampler s(filter::linear, mip_filter::linear, address::clamp_to_edge);
    if (q.at.w > 0) { // a plate; at.w is its width over its height
        float2 h = float2(q.at.w, 1), c = abs(in.uv * 2 - 1) * h - (h - 0.14); float d = length(max(c, 0)) + min(max(c.x, c.y), 0.0f) - 0.14, a = q.color.a * (1 - smoothstep(-0.01f, 0.01f, d));
        return float4((q.color.rgb + float3(0.02, 0.09, 0.12) * smoothstep(-0.03f, -0.015f, d)) * a, a);
    }
    float a = tex.sample(s, in.uv).r * q.color.a;
    return float4(q.color.rgb * a, a);
}

// ---- onto the panel
fragment float4 finalFrag(Full in [[stage_in]], constant FinalU &u [[buffer(0)]], texture2d<float> scene [[texture(0)]])
{
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 px = in.pos.xy;
    int eye = px.x < u.size.z ? 0 : 1;
    constant LensU &e = u.eye[eye];
    float away = distance(px, e.visible.xy), edge = clamp(e.visible.z - away, 0.0f, 1.0f);
    if (edge <= 0) return float4(0, 0, 0, 1);
    float3 out;
    float half_ = 0.5 / scene.get_width() * u.size.w;
    for (int c = 0; c < 3; c++) {
        float2 d = px - e.center[c].xy; float r2 = dot(d, d), f = 1 + r2 * (e.k[c].x + r2 * (e.k[c].y + r2 * e.k[c].z));
        float3 q = float3(d * f + e.center[c].xy, 1), t = float3(dot(e.invAffine[0].xyz, q), dot(e.invAffine[1].xyz, q), dot(e.invAffine[2].xyz, q));
        float2 uv = (t.xy / t.z - e.tan.xy) * e.tan.zw;
        bool seen = all(uv > 0) && all(uv < 1);
        out[c] = seen ? scene.sample(s, float2((clamp(uv.x, half_, 1 - half_) + eye) / u.size.w, uv.y), level(0))[c] : 0;
    }
    out += u.flash.rgb * smoothstep(0.35f, 1.0f, away / u.size.z * 2) * u.flash.a;
    out = out / (1 + 0.18 * max(out - 0.6, 0.0f));
    float n = fract(52.9829189 * fract(dot(px + u.flash.w * 7, float2(0.06711056, 0.00583715)))) - 0.5;
    return float4(max(out * edge + n * 0.0012 * edge, 0.0f), 1);
}
)METAL";
