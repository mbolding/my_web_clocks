// geometry.h: small vector helpers, taken from WMR Desk (MIT, Copyright (c) 2026 Quentin Joly).
#pragma once
#include <math.h>
#include <string.h>
#include "wmr_rt.h"

struct V3 { double x, y, z; };
struct M3 { double m[9]; }; // row-major, column vectors
static inline M3 mul(const M3 &a, const M3 &b)
{
    M3 r;
    for (int i = 0; i < 3; i++)
        for (int j = 0; j < 3; j++) r.m[i * 3 + j] = a.m[i * 3] * b.m[j] + a.m[i * 3 + 1] * b.m[3 + j] + a.m[i * 3 + 2] * b.m[6 + j];
    return r;
}
static inline M3 transpose(const M3 &a)
{
    M3 r;
    for (int i = 0; i < 3; i++)
        for (int j = 0; j < 3; j++) r.m[i * 3 + j] = a.m[j * 3 + i];
    return r;
}
static inline V3 apply(const M3 &a, V3 v)
{
    return {a.m[0] * v.x + a.m[1] * v.y + a.m[2] * v.z, a.m[3] * v.x + a.m[4] * v.y + a.m[5] * v.z, a.m[6] * v.x + a.m[7] * v.y + a.m[8] * v.z};
}
static inline M3 fromArray(const double *m) { M3 r; memcpy(r.m, m, sizeof(r.m)); return r; }
static inline M3 fromQuat(wmr_quat q)
{
    double x = q.x, y = q.y, z = q.z, w = q.w;
    return {{1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w),
             2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w),
             2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)}};
}
static inline M3 rotX(double a) { return {{1, 0, 0, 0, cos(a), -sin(a), 0, sin(a), cos(a)}}; }
static inline M3 rotY(double a) { return {{cos(a), 0, sin(a), 0, 1, 0, -sin(a), 0, cos(a)}}; }
static inline M3 rotZ(double a) { return {{cos(a), -sin(a), 0, sin(a), cos(a), 0, 0, 0, 1}}; }
