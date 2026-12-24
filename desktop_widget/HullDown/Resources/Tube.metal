// Shows the game's 384 x 216 picture at the size of the window. Each of its pixels stays a
// crisp block with only its edge blended, so that blocks look alike even when the window isn't
// a whole number of times bigger. With `about.z` on it adds an old monitor's dark lines, a
// glow round bright things and dimmer corners.

#include <metal_stdlib>
using namespace metal;

struct Corner { float4 position [[position]]; };

vertex Corner corner(uint i [[vertex_id]]) {
    // One triangle that covers the window.
    Corner c;
    c.position = float4(i == 1 ? 3.0 : -1.0, i == 2 ? 3.0 : -1.0, 0.0, 1.0);
    return c;
}

fragment float4 glass(Corner in [[stage_in]], constant float4 &about [[buffer(0)]],
                      texture2d<float> picture [[texture(0)]]) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    float2 size = float2(384.0, 216.0), uv = in.position.xy / about.xy, spot = uv * size;
    float2 scale = max(about.xy / size, 1.0);
    // Between the middles of two pixels, change over within one pixel of the window.
    float2 whole = floor(spot - 0.5) + 0.5, part = spot - whole;
    part = clamp((part - 0.5) * scale + 0.5, 0.0, 1.0);
    float3 c = picture.sample(smooth, (whole + part) / size).rgb;
    if (about.z > 0.5) {
        float3 glow = float3(0.0);
        for (int y = -2; y <= 2; y++) {
            for (int x = -2; x <= 2; x++) {
                float2 off = float2(float(x), float(y)) * 1.7;
                float3 near = picture.sample(smooth, (spot + off) / size).rgb;
                glow += near * near * exp(-dot(off, off) * 0.16);
            }
        }
        // Each line is brightest along its middle, less so where there's no room to show it.
        float line = 0.5 + 0.5 * cos((fract(spot.y) - 0.5) * 6.28318);
        float room = clamp((scale.y - 2.0) * 0.5, 0.0, 1.0);
        c *= mix(1.0, 0.72 + 0.36 * line, room);
        c += glow * 0.075;
        float2 off = uv - 0.5;
        c *= 1.0 - 0.45 * dot(off, off);
    }
    return float4(c, 1.0);
}
