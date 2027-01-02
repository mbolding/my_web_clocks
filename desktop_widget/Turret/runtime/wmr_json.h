/* wmr_json.h — minimal non-allocating JSON reader, enough for the headset calibration blob. */
#pragma once
#include <stdlib.h>
#include <string.h>

#define WJ_MAX_DEPTH 64 /* nesting: the calibration needs about 6 */

static inline const char *wj_ws(const char *p)
{
    while (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r') p++;
    return p;
}

static inline const char *wj_skip_string(const char *p)
{
    if (*p != '"') return NULL;
    for (p++; *p && *p != '"'; p++)
        if (*p == '\\' && p[1]) p++;
    return *p == '"' ? p + 1 : NULL;
}

/* Returns the first character after the value starting at p, or NULL on malformed input. */
static inline const char *wj_skip_nested(const char *p, int depth)
{
    if (depth > WJ_MAX_DEPTH) return NULL;
    p = wj_ws(p);
    if (*p == '"') return wj_skip_string(p);
    if (*p == '{' || *p == '[') {
        char open = *p, close = open == '{' ? '}' : ']';
        p = wj_ws(p + 1);
        if (*p == close) return p + 1;
        for (;;) {
            if (open == '{') {
                p = wj_skip_string(wj_ws(p));
                if (!p) return NULL;
                p = wj_ws(p);
                if (*p != ':') return NULL;
                p++;
            }
            p = wj_skip_nested(p, depth + 1);
            if (!p) return NULL;
            p = wj_ws(p);
            if (*p == ',') { p++; continue; }
            return *p == close ? p + 1 : NULL;
        }
    }
    const char *s = p;
    while (*p && !strchr(",]} \t\r\n", *p)) p++;
    return p > s ? p : NULL;
}

static inline const char *wj_skip(const char *p) { return wj_skip_nested(p, 0); }

/* Value of `key` in the object at `obj`, or NULL. */
static inline const char *wj_get(const char *obj, const char *key)
{
    if (!obj) return NULL;
    const char *p = wj_ws(obj);
    if (*p != '{') return NULL;
    size_t klen = strlen(key);
    p = wj_ws(p + 1);
    while (*p == '"') {
        const char *kend = wj_skip_string(p);
        if (!kend) return NULL;
        int match = (size_t)(kend - p - 2) == klen && memcmp(p + 1, key, klen) == 0;
        p = wj_ws(kend);
        if (*p != ':') return NULL;
        p = wj_ws(p + 1);
        if (match) return p;
        p = wj_skip(p);
        if (!p) return NULL;
        p = wj_ws(p);
        if (*p != ',') return NULL;
        p = wj_ws(p + 1);
    }
    return NULL;
}

/* Element `idx` of the array at `arr`, or NULL when out of range. */
static inline const char *wj_at(const char *arr, int idx)
{
    if (!arr) return NULL;
    const char *p = wj_ws(arr);
    if (*p != '[') return NULL;
    p = wj_ws(p + 1);
    for (int i = 0; *p && *p != ']'; i++) {
        if (i == idx) return p;
        p = wj_skip(p);
        if (!p) return NULL;
        p = wj_ws(p);
        if (*p != ',') return NULL;
        p = wj_ws(p + 1);
    }
    return NULL;
}

static inline double wj_num(const char *v) { return v ? strtod(wj_ws(v), NULL) : 0.0; }

/* Reads up to n numbers from an array, returns how many were read. */
static inline int wj_nums(const char *arr, double *out, int n)
{
    int i = 0;
    for (; i < n; i++) {
        const char *e = wj_at(arr, i);
        if (!e) break;
        out[i] = wj_num(e);
    }
    return i;
}

static inline int wj_str_eq(const char *v, const char *s)
{
    if (!v) return 0;
    v = wj_ws(v);
    size_t n = strlen(s);
    return *v == '"' && strncmp(v + 1, s, n) == 0 && v[n + 1] == '"';
}
