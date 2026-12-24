// Shows the game's 240 x 160 picture at the size of the window. Each of its pixels stays a
// crisp block with only its edge blended, so that blocks look alike even when the window isn't
// a whole number of times bigger. With `about.z` on it adds the grid of dots and the
// sheen of a handheld's screen.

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
    float2 size = float2(240.0, 160.0), uv = in.position.xy / about.xy, spot = uv * size;
    float2 scale = max(about.xy / size, 1.0);
    // Between the middles of two pixels, change over within one pixel of the window.
    float2 whole = floor(spot - 0.5) + 0.5, part = spot - whole;
    part = clamp((part - 0.5) * scale + 0.5, 0.0, 1.0);
    float3 c = picture.sample(smooth, (whole + part) / size).rgb;
    if (about.z > 0.5) {
        // Dark gaps between the dots, fainter where there's no room to show them.
        float2 edge = min(fract(spot), 1.0 - fract(spot)) * scale;
        float room = clamp((min(scale.x, scale.y) - 2.0) * 0.5, 0.0, 1.0);
        float gap = min(smoothstep(0.0, 0.9, edge.x), smoothstep(0.0, 0.9, edge.y));
        c *= mix(1.0, 0.8 + 0.2 * gap, room);
        // A little of the light behind the screen, and a sheen across the top.
        c = c * 1.04 + 0.012;
        c += 0.03 * smoothstep(0.55, 0.0, uv.y + uv.x * 0.25);
    }
    return float4(c, 1.0);
}
