// The nine parts of the show and the transitions between them, as one fragment shader.
// Every part is a function of the pixel and the time alone, with nothing kept between
// frames, so any display can join at any moment and at any size.
//
// The Mac compiles this from source when the saver starts (the command-line tools have no
// Metal compiler), so a mistake here only shows at run time: try it with
// `build.sh raster --run`.
//
// Positions: p has y up, from -0.5 at the bottom of the screen to 0.5 at the top, with x on
// the same scale and 0 in the middle. Words come from a small texture Show.swift fills, one
// texel to a pixel of the font: the title in rows 0-7, the time in 8-15, the scroller's
// message in 16-23, and the rotozoomer's 16 x 16 tile below them.

#include <metal_stdlib>
using namespace metal;

struct Show {
    float4 screen;   // width and height in pixels, seconds since the show began, widest texel row
    float4 parts;    // the part on screen, the next one, how far across the change is (0-1), its kind
    float4 times;    // seconds into each of the two parts, and a random number for each
    float4 words;    // lengths in texels of the title, the time and the message
};

typedef texture2d<float> Words;

float texel(Words words, int x, int y) { return words.read(uint2(uint(x), uint(y))).r; }

// ---- shared from here to the entry point ----

float wrap(float x, float m) { return x - m * floor(x / m); }
float2 turn(float2 p, float a) { float c = cos(a), s = sin(a); return float2(c * p.x - s * p.y, s * p.x + c * p.y); }

float hash1(float n) { n = fract(n * 0.1031); n *= n + 33.33; n *= n + n; return fract(n); }
float hash2(float2 p) {
    float3 q = fract(float3(p.x, p.y, p.x) * 0.1031);
    q += dot(q, float3(q.y, q.z, q.x) + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash2(i), hash2(i + float2(1.0, 0.0)), f.x),
               mix(hash2(i + float2(0.0, 1.0)), hash2(i + float2(1.0, 1.0)), f.x), f.y);
}
float clouds(float2 p) {
    return noise(p) * 0.5 + noise(p * 2.03 + 17.1) * 0.28 + noise(p * 4.1 + 5.3) * 0.15 + noise(p * 8.3) * 0.07;
}

float3 hue(float h) { return 0.5 + 0.5 * cos(6.28318 * (h + float3(0.0, 0.33, 0.67))); }

// The fat pixels of a 240-line screen.
float2 chunky(float2 p) { return (floor(p * 240.0) + 0.5) / 240.0; }

// Whether a font pixel is lit; row 0 of a line of text is its top.
float lit(Words words, float x, float y, int line, float length) {
    if (x < 0.0 || y < 0.0 || y >= 8.0 || x >= length) return 0.0;
    return texel(words, int(x), int(y) + line * 8);
}

// A bright rounded bar: 1 along its middle, 0 at its edges.
float bar(float d, float width) { float x = clamp(1.0 - abs(d) / width, 0.0, 1.0); return x * (2.0 - x); }

// 0. A flight through stars, with the title waving in front.
float3 stars(float2 p, float t, float seed, float aspect, float4 lengths, Words words) {
    float2 drift = float2(sin(t * 0.31), cos(t * 0.23)) * 0.12;
    float3 c = float3(0.01, 0.01, 0.05) + float3(0.10, 0.03, 0.20) * clouds(p * 2.0 + seed * 40.0 + t * 0.02);
    for (int i = 0; i < 12; i++) {
        float layer = float(i);
        float z = fract(layer / 12.0 + t * 0.07);
        float scale = mix(26.0, 1.2, z);
        float2 q = turn(p - drift, t * 0.05 + layer * 1.7) * scale + layer * 7.31 + seed * 90.0;
        float2 cell = floor(q);
        float2 star = float2(hash2(cell + 3.7), hash2(cell + 9.1)) * 0.6 + 0.2;
        float d = length(q - cell - star);
        float size = 0.02 + 0.05 * z;
        float glow = smoothstep(size, size * 0.3, d) + 0.012 / (d * d * 60.0 + 0.05) * z;
        float fade = smoothstep(0.0, 0.3, z) * smoothstep(1.0, 0.85, z) * step(0.35, hash2(cell + 5.5));
        c += mix(float3(0.7, 0.8, 1.0), float3(1.0, 0.85, 0.7), hash2(cell)) * glow * fade;
    }

    float px = min(aspect * 0.8 / lengths.x, 0.022);
    float come = 1.0 - smoothstep(1.0, 3.2, t);
    float2 g = float2(p.x / px + lengths.x * 0.5, 4.0 - p.y / px);
    g.y += sin(g.x * 0.07 + t * 2.0) * 2.2 - come * come * 45.0 + come * 9.0 * sin(g.x * 0.12 + t * 3.0);
    float shadow = lit(words, floor(g.x - 0.9), floor(g.y - 0.9), 0, lengths.x);
    c *= 1.0 - 0.75 * shadow;
    if (lit(words, floor(g.x), floor(g.y), 0, lengths.x) > 0.5) {
        // Chrome: sky above, a dark horizon, warm ground below, and a gleam passing over.
        float h = g.y / 7.0;
        float3 chrome = h < 0.5 ? mix(float3(0.15, 0.3, 0.8), float3(0.9, 0.97, 1.0), h * 2.0)
                                : mix(float3(0.35, 0.1, 0.25), float3(1.0, 0.8, 0.4), h * 2.0 - 1.0);
        float gleam = bar(g.x + g.y - wrap(t * 45.0, 260.0) + 20.0, 9.0);
        c = chrome + gleam * 0.8;
    }
    return c;
}

// 1. Copper bars weaving over a raster sky, a sine scroller, and all of it in the water.
float3 copper(float2 p, float t, float seed, float aspect, float4 lengths, Words words) {
    float shore = -0.27;
    float water = step(p.y, shore);
    float2 q = p;
    if (water > 0.5) {
        float depth = shore - p.y;
        q.y = shore + depth * 1.6;
        q.x += sin(depth * 90.0 / (0.25 + depth * 3.0) - t * 3.0) * (0.004 + depth * 0.05);
    }
    q = chunky(q);
    float up = (q.y - shore) / (0.5 - shore);
    float3 c = mix(float3(0.42, 0.10, 0.30), float3(0.02, 0.02, 0.14), smoothstep(0.0, 0.75, up));
    c += float3(0.9, 0.35, 0.1) * exp(-up * 9.0) * 0.6;

    // Two passes, so that bars on the far half of their loop go behind the near ones.
    for (int pass = 0; pass < 2; pass++) {
        for (int i = 0; i < 9; i++) {
            float a = t * 1.1 + float(i) * 0.34;
            float near = cos(a);
            if ((near > 0.0) != (pass == 1)) continue;
            float y = 0.17 + sin(a) * (0.17 + 0.07 * sin(t * 0.37 + seed * 6.0));
            float b = bar(q.y - y, 0.028 + 0.009 * near);
            if (b > 0.0) {
                float3 ink = hue(float(i) / 9.0 + t * 0.03 + seed);
                c = (ink * b + pow(b, 6.0) * 0.6) * (0.78 + 0.22 * near);
            }
        }
    }

    float px = 3.0 / 240.0;
    float along = q.x + aspect * 0.5;
    float x = (along + t * 0.62 - aspect) / px;
    float y = 4.0 - (q.y + 0.10 - sin(along * 4.2 + t * 2.4) * 0.065) / px;
    float letter = lit(words, floor(x), floor(y), 2, lengths.z);
    float shade = lit(words, floor(x - 0.67), floor(y - 0.67), 2, lengths.z);
    c = mix(c, c * 0.2, shade);
    if (letter > 0.5) c = mix(float3(1.0, 1.0, 0.85), hue(0.05 + q.y * 1.5 - t * 0.12), clamp(y / 8.0, 0.0, 1.0));

    if (water > 0.5) c = c * 0.5 + float3(0.0, 0.03, 0.09);
    c += float3(0.5, 0.4, 0.5) * smoothstep(0.006, 0.0, abs(p.y - shore));
    return c;
}

// 2. Plasma, lit from one side as if it were poured.
float swirl(float2 p, float t, float seed) {
    float2 c = float2(sin(t * 0.33 + seed * 6.0), cos(t * 0.41)) * 0.45;
    float v = sin(p.x * 7.0 + t * 0.9) + sin(turn(p, 0.9 + t * 0.07).y * 9.0 - t * 0.7);
    v += sin(length(p - c) * 15.0 - t * 1.3) + sin(length(p + c.yx * 1.3) * 11.0 + t);
    return v * 0.25;
}
float3 plasma(float2 p, float t, float seed) {
    float v = swirl(p, t, seed);
    float e = 0.004;
    float2 slope = float2(swirl(p + float2(e, 0.0), t, seed) - v, swirl(p + float2(0.0, e), t, seed) - v) / e;
    float3 n = normalize(float3(-slope * 0.35, 1.0));
    float3 light = normalize(float3(-0.5, 0.6, 0.6));
    float3 c = 0.5 + 0.5 * cos(6.28318 * (v * 0.9 + t * 0.04 + seed + float3(0.0, 0.18, 0.42)));
    c *= 0.35 + 0.8 * clamp(dot(n, light), 0.0, 1.0);
    return c + pow(clamp(dot(n, normalize(light + float3(0.0, 0.0, 1.0))), 0.0, 1.0), 40.0) * 0.45;
}

// 3. A winding tunnel of tiles with lamps going by.
float3 tunnel(float2 p, float t, float seed) {
    float2 q = p;
    // Bend it: the further down, the more the middle has moved.
    for (int i = 0; i < 3; i++) {
        float far = 0.20 / (length(q) + 0.13);
        q = p - float2(sin(t * 0.5 + far * 0.8) - sin(t * 0.5), cos(t * 0.37 + far * 0.7) - cos(t * 0.37)) * 0.22;
    }
    float r = length(q);
    float z = 0.33 / (r + 0.0005);
    float a = atan2(q.y, q.x) / 6.28318 + 0.03 * z * sin(t * 0.3) + t * 0.02;
    float2 uv = float2(a * 16.0, z * 2.2 + t * 2.6);
    float2 cell = floor(uv), f = fract(uv);
    float2 rim = min(f, 1.0 - f);
    float blur = clamp(z * 0.05, 0.02, 0.5);
    float grout = smoothstep(0.03, 0.05 + blur, min(rim.x, rim.y));
    float column = wrap(cell.x, 16.0);
    float check = wrap(column + cell.y, 2.0);
    float3 ink = mix(hue(cell.y * 0.021 + seed + 0.45) * 0.38, hue(cell.y * 0.021 + seed), check);
    float3 c = ink * (0.25 + 0.75 * grout) * (0.8 + 0.4 * hash2(float2(column, cell.y)));
    c += (f.y - 0.5) * 0.10 * grout;
    float lamp = exp(-14.0 * abs(fract(uv.y / 8.0) - 0.5));
    c += hue(floor(uv.y / 8.0) * 0.27 + seed + 0.4) * lamp * 0.9;
    c *= exp(-z * 0.30) * 1.5 * smoothstep(0.015, 0.09, r);
    return c + hue(t * 0.03 + seed + 0.5) * exp(-r * 12.0) * 0.30;
}

// 4. The rotozoomer, over a field of cats.
float3 rotozoom(float2 p, float t, float seed, Words words) {
    float2 q = chunky(p);
    float zoom = 62.0 + 38.0 * sin(t * 0.43 - 1.2);
    float2 u = turn(q, t * 0.2 + 0.9 * sin(t * 0.5)) * zoom;
    u += float2(sin(t * 0.3), cos(t * 0.24)) * 40.0 + t * 5.0;
    float2 tile = floor(u / 16.0);
    float2 f = floor(u - tile * 16.0);
    float check = wrap(tile.x + tile.y, 2.0);
    float3 ground = hue(0.55 + seed + (tile.x + tile.y) * 0.02 + t * 0.02);
    ground = check > 0.5 ? ground * 0.75 : ground * 0.28 + 0.03;
    float level = texel(words, int(f.x), 24 + int(15.0 - f.y));
    float pick = hash2(tile + 11.0);
    float3 fur = pick < 0.3 ? float3(0.95, 0.55, 0.2) : pick < 0.55 ? float3(0.55, 0.57, 0.66)
               : pick < 0.8 ? float3(0.96, 0.92, 0.84) : float3(0.18, 0.16, 0.24);
    // Every so often one of them blinks.
    float blink = step(0.95, fract(t * 0.35 + hash2(tile) * 7.0));
    float3 c = ground;
    if (level > 0.1) c = fur;
    if (level > 0.35) c = fur * 0.62;
    if (level > 0.6) c = mix(float3(0.65, 1.0, 0.45), fur * 0.4, blink);
    if (level > 0.9) c = float3(1.0, 0.55, 0.62);
    return c * (1.08 - 0.5 * dot(p, p));
}

// 5. Metaballs, molten and shiny.
float3 blobs(float2 p, float t, float seed, float aspect) {
    float field = 0.0;
    float2 slope = float2(0.0);
    float3 ink = float3(0.0);
    float reach = min(aspect * 0.5, 0.75) - 0.12;
    for (int i = 0; i < 8; i++) {
        float n = float(i) + seed * 50.0;
        float2 at = float2(sin(t * (0.35 + 0.3 * hash1(n)) + n * 2.4) * reach,
                           sin(t * (0.45 + 0.3 * hash1(n + 9.0)) + n * 4.1) * 0.36);
        float size = 0.085 + 0.065 * hash1(n + 4.0);
        float2 d = p - at;
        float w = size * size / (dot(d, d) + 0.00001);
        field += w;
        slope -= 2.0 * d * w / (dot(d, d) + 0.00001);
        ink += hue(float(i) * 0.09 + seed + t * 0.02) * w;
    }
    ink /= field;

    float2 g = turn(p, 0.3) * 14.0 + float2(t * 0.5, 0.0);
    float2 dot2 = fract(g) - 0.5;
    float size2 = 0.10 + 0.16 * clamp(field, 0.0, 1.0);
    float3 back = mix(float3(0.02, 0.02, 0.07), float3(0.10, 0.04, 0.16), p.y + 0.5);
    back += ink * 0.35 * smoothstep(size2 + 0.05, size2 - 0.05, length(dot2)) + ink * 0.14 * field * field;

    // A lone blob's field falls off as (size / distance) squared, which makes this a sphere.
    float rim = 1.0 / max(field, 1.0);
    // Where blobs meet, the slope passes through nothing and its direction flips, so it fades
    // out there instead of leaving a crease.
    float2 tilt = -slope / sqrt(dot(slope, slope) + 40.0 * field * field) * sqrt(rim);
    float3 n = float3(tilt, sqrt(1.0 - dot(tilt, tilt)));
    float3 bounce = reflect(float3(0.0, 0.0, -1.0), n);
    float sky = 0.5 + 0.5 * sin(bounce.y * 5.0 + bounce.x * 3.0 + t * 0.6);
    float3 c = ink * (0.30 + 0.75 * clamp(dot(n, normalize(float3(-0.4, 0.7, 0.6))), 0.0, 1.0));
    c += mix(ink, float3(1.0), 0.4) * sky * 0.22;
    c += pow(clamp(dot(bounce, normalize(float3(-0.4, 0.6, 0.7))), 0.0, 1.0), 24.0) * 0.9;
    return mix(back, c, smoothstep(0.98, 1.05, field));
}

// 6. A glass solid, checkered, that swells from a cube to a rhombic dodecahedron and back.
float3 glass(float2 p, float t, float seed, float aspect) {
    float stripe = fract((p.x + p.y) * 3.0 - t * 0.12);
    float3 c = mix(float3(0.03, 0.05, 0.16), float3(0.06, 0.10, 0.27), smoothstep(0.49, 0.51, stripe) * smoothstep(1.0, 0.98, stripe));
    c *= 1.25 - 1.1 * length(p);

    p /= min(1.0, aspect);   // smaller on a tall screen, to fit
    float hop = abs(sin(t * 1.6)), side = sin(t * 0.47) * max(aspect * 0.5 - 0.42, 0.0) * 0.8;
    float2 q = p - float2(side, hop * 0.15 - 0.06);
    float2 floorSpot = float2(p.x - side, (p.y + 0.42) * 5.0);
    c *= 1.0 - (0.75 - 0.35 * hop) * smoothstep(0.34, 0.05, length(floorSpot));

    float3 from = float3(0.0, 0.0, 4.0), ray = normalize(float3(q, -1.35));
    float ax = t * 0.7 + seed * 6.0, ay = t * 0.53, az = t * 0.31;
    from.yz = turn(from.yz, ax); ray.yz = turn(ray.yz, ax);
    from.xz = turn(from.xz, ay); ray.xz = turn(ray.xz, ay);
    from.xy = turn(from.xy, az); ray.xy = turn(ray.xy, az);

    // Clip the ray by all 24 faces: four to each side of a cube, leaning by k.
    float k = 0.5 + 0.5 * sin(t * 0.6);
    float in1 = -100.0, in2 = -100.0, out1 = 100.0, out2 = 100.0, inFace = 0.0, outFace = 0.0;
    float3 inN = float3(0.0), outN = float3(0.0);
    bool miss = false;
    for (int i = 0; i < 24; i++) {
        int wall = i / 4, lean = i - wall * 4;
        float s = wall < 3 ? 1.0 : -1.0;
        float l = (lean == 0 || lean == 3) ? k : -k;
        // The two leans along each other axis alternate round the side, so colours check.
        float3 n = (lean == 0 || lean == 2) ? float3(l, 0.0, s) : float3(0.0, l, s);
        int axis = wall < 3 ? wall : wall - 3;
        if (axis == 1) n = n.zxy;
        if (axis == 2) n = n.yzx;
        n = normalize(n);
        // Keep the corners of the cube where they are as the sides fill out.
        float apart = 0.78 * (1.0 + k * 0.55) / sqrt(1.0 + k * k);
        float along = dot(ray, n), h = (apart - dot(from, n));
        if (abs(along) < 0.00001) { if (h < 0.0) miss = true; continue; }
        float at = h / along;
        float face = (lean == 0 || lean == 2) ? 0.0 : 1.0;
        if (along < 0.0) {
            if (at > in1) { in2 = in1; in1 = at; inFace = face; inN = n; } else if (at > in2) in2 = at;
        } else {
            if (at < out1) { out2 = out1; out1 = at; outFace = face; outN = n; } else if (at < out2) out2 = at;
        }
    }
    if (!miss && in1 < out1) {
        float3 tint = pow(hue(t * 0.03 + seed), float3(1.6));
        float3 light = normalize(from + float3(0.0, 0.0, 0.001));
        float backLit = 0.35 + 0.65 * abs(dot(outN, light));
        float frontLit = 0.18 + 0.68 * clamp(dot(inN, light), 0.0, 1.0);
        float3 behind = mix(tint, float3(1.0), outFace) * backLit;
        c = mix(c, behind, outFace > 0.5 ? 0.42 : 0.55);
        c += 0.25 * smoothstep(0.03, 0.0, out2 - out1);
        float3 front = mix(tint, float3(0.92, 0.95, 1.0), inFace) * frontLit;
        c = mix(c, front, inFace > 0.5 ? 0.55 : 0.60);
        c += 0.35 * smoothstep(0.02, 0.0, in1 - in2) + pow(clamp(dot(inN, light), 0.0, 1.0), 50.0) * 0.12;
    }
    return c;
}

// 7. A square bar twisting across the screen.
float3 twister(float2 p, float t, float seed) {
    float band = p.y * 9.0 + t * 0.3;
    float3 c = hue(floor(band) * 0.06 + seed) * (0.05 + 0.09 * bar(fract(band) - 0.5, 0.5));
    for (int strand = 0; strand < 2; strand++) {
        // The thin one behind is further off and darker.
        float near = float(strand);
        float size = mix(0.075, 0.17, near);
        float speed = mix(-0.8, 1.0, near);
        float twist = t * 1.1 * speed + sin(p.x * 1.7 + t * 0.6 * speed) * (2.2 + 1.2 * sin(t * 0.23)) + near + seed;
        float y = p.y - sin(p.x * 1.6 + t * 0.9 + near * 2.0) * mix(0.30, 0.10, near);
        float reach = size * 1.41421;
        c *= 1.0 - 0.45 * near * smoothstep(reach * 1.5, reach * 0.7, abs(y + 0.03));
        for (int i = 0; i < 4; i++) {
            float a = twist + float(i) * 1.570796;
            float low = sin(a) * reach, high = sin(a + 1.570796) * reach;
            if (high <= low || y < low || y > high) continue;
            float v = (y - low) / (high - low);
            float facing = (high - low) / (2.0 * size);
            float2 uv = float2(p.x * 1.5 / size * 0.25 + t * 0.4 * speed, v * 2.0);
            float check = wrap(floor(uv.x * 2.0) + floor(uv.y), 2.0);
            float3 ink = hue(float(i) * 0.25 + seed + t * 0.02);
            float3 face = mix(ink, float3(1.0, 0.97, 0.9), check * 0.75) * (0.12 + 0.88 * facing * facing);
            face += pow(facing, 24.0) * 0.18;
            face *= 1.0 - 0.6 * smoothstep(0.46, 0.5, abs(v - 0.5));
            c = face * mix(0.45, 1.0, near);
        }
    }
    return c;
}

// 8. Fire, with the time burning in it.
float3 fire(float2 p, float t, float aspect, float4 lengths, Words words) {
    float2 q = (floor(p * 160.0) + 0.5) / 160.0;
    float up = q.y + 0.5;
    float rise = clouds(float2(q.x * 7.0, q.y * 4.5 - t * 1.7));
    float lick = clouds(float2(q.x * 15.0 + 9.0, q.y * 8.0 - t * 2.9));
    float heat = clamp((rise * 0.75 + lick * 0.55) * 1.35 - up * 1.75, 0.0, 1.0);

    float px = floor(min(aspect * 0.62 / lengths.y, 0.032) * 160.0) / 160.0;
    float sway = (noise(float2(q.y * 9.0 - t * 3.0, q.x * 5.0)) - 0.5);
    float digits = 0.0, burn = 0.0;
    for (int i = 0; i < 18; i++) {
        float back = float(i) / 18.0;
        float x = q.x + sway * back * 0.11;
        float y = q.y - 0.06 - back * 0.19;
        float l = lit(words, floor(x / px + lengths.y * 0.5 - 0.5), floor(4.0 - y / px), 1, lengths.y);
        if (i == 0) digits = l;
        burn = max(burn, l * (1.0 - back) * (0.45 + 0.95 * lick));
    }
    heat = max(heat, max(heat * 0.6 + burn * 0.72, digits * (0.80 + 0.2 * rise)));
    heat = floor(clamp(heat, 0.0, 1.0) * 28.0) / 28.0;
    float3 c = float3(smoothstep(0.02, 0.42, heat), smoothstep(0.28, 0.80, heat), smoothstep(0.68, 1.0, heat));
    c += float3(0.02, 0.0, 0.05);
    // Embers.
    float2 e = float2(q.x * 26.0 + sin(q.y * 7.0 + t) * 0.7, q.y * 16.0 - t * 3.2);
    float spark = step(0.985, hash2(floor(e))) * step(length(fract(e) - 0.5), 0.13);
    return c + float3(1.0, 0.5, 0.15) * spark * (1.0 - up) * step(heat, 0.3);
}

float3 part(int which, float2 p, float t, float seed, float aspect, float4 lengths, Words words) {
    if (which == 0) return stars(p, t, seed, aspect, lengths, words);
    if (which == 1) return copper(p, t, seed, aspect, lengths, words);
    if (which == 2) return plasma(p, t, seed);
    if (which == 3) return tunnel(p, t, seed);
    if (which == 4) return rotozoom(p, t, seed, words);
    if (which == 5) return blobs(p, t, seed, aspect);
    if (which == 6) return glass(p, t, seed, aspect);
    if (which == 7) return twister(p, t, seed);
    return fire(p, t, aspect, lengths, words);
}

// Picks which of the two parts this pixel shows during a change, so that only one is ever
// worked out, and adds the light along the edge between them.
float3 picture(float2 at, float4 screen, float4 parts, float4 times, float4 lengths, Words words) {
    float aspect = screen.x / screen.y;
    float2 p = (at - 0.5 * screen.xy) / screen.y;
    float2 raw = p;
    float across = parts.z, glow = 0.0;
    bool next = false;
    if (across > 0.0) {
        int kind = int(parts.w + 0.5);
        float ease = across * across * (3.0 - 2.0 * across);
        if (kind == 0) {           // blocks, sweeping from the left
            float2 block = floor(p * 14.0);
            float when = (block.x / 14.0 / aspect + 0.5) * 0.6 + hash2(block + 50.0) * 0.36;
            next = ease > when + 0.02;
            glow = smoothstep(0.08, 0.0, abs(ease - when - 0.02)) * 0.6;
        } else if (kind == 1) {    // raster blinds
            float slat = fract(p.y * 10.0 + 0.5);
            float when = slat * 0.7 + (0.5 - p.y) * 0.28;
            next = ease > when + 0.01;
            glow = smoothstep(0.05, 0.0, abs(ease - when - 0.01)) * 0.7;
        } else if (kind == 2) {    // an iris with a bright rim
            float edge = ease * (0.5 * length(float2(aspect, 1.0)) + 0.1) - 0.05;
            next = length(p) < edge;
            glow = smoothstep(0.035, 0.0, abs(length(p) - edge)) * 0.9;
        } else if (kind == 3) {    // mosaic
            float tiles = mix(240.0, 9.0, 1.0 - abs(2.0 * ease - 1.0));
            p = (floor(p * tiles) + 0.5) / tiles;
            next = across > 0.5;
        } else {                   // lines pulled out to both sides
            float line = floor(p.y * 40.0);
            float way = wrap(line, 2.0) * 2.0 - 1.0;
            float shift = ease * ease * (aspect + 0.1);
            next = (p.x * way + aspect * 0.5) < shift;
            if (!next) p.x -= way * shift;
        }
    }
    float3 c = next ? part(int(parts.y + 0.5), p, times.y, times.w, aspect, lengths, words)
                    : part(int(parts.x + 0.5), p, times.x, times.z, aspect, lengths, words);
    c += glow * smoothstep(0.0, 0.08, across) * smoothstep(1.0, 0.92, across);
    // The tube: faint lines, darker corners, and a fade in from black.
    c *= 0.95 + 0.05 * cos(raw.y * 240.0 * 6.28318);
    float2 corner = raw / float2(aspect, 1.0);
    c *= 1.0 - 0.55 * dot(corner, corner);
    return clamp(c, float3(0.0), float3(1.0)) * smoothstep(0.0, 1.5, screen.z);
}

// ---- entry point ----

struct Corner { float4 position [[position]]; };

vertex Corner corner(uint i [[vertex_id]]) {
    // One triangle that covers the screen.
    Corner c;
    c.position = float4(i == 1 ? 3.0 : -1.0, i == 2 ? 3.0 : -1.0, 0.0, 1.0);
    return c;
}

fragment float4 frame(Corner in [[stage_in]], constant Show &show [[buffer(0)]], Words words [[texture(0)]]) {
    float2 at = float2(in.position.x, show.screen.y - in.position.y);
    return float4(picture(at, show.screen, show.parts, show.times, show.words, words), 1.0);
}
