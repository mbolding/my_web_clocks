/* wmr_compass.c — per camera, a high-passed panorama on an azimuth x elevation grid about the world vertical.
 * A frame is resampled on that grid through the lens model and correlated with the panorama: a heading
 * error of the fusion is a pure azimuth shift between the two. */
#include "wmr_compass.h"
#include "wmr_device.h"
#include "wmr_fusion.h"

#include <math.h>
#include <stdlib.h>
#include <string.h>

#define DEG (M_PI / 180.0)
#define CELL (0.3 * DEG)
#define MAP_W 1200              /* 360 degrees */
#define MAP_H 267               /* 80 degrees above EL_MIN */
#define EL_MIN (-15.0 * DEG)    /* hands and desk move below */
#define BORDER 2.0              /* px of the frame edge left unused */
#define HP_RADIUS 5             /* cells: the local mean spans 3.3 degrees */
#define HP_UNIT 2               /* matching steps per grey level */
#define MIN_CELLS 4000          /* usable cells a frame must bring */
#define MIN_TEXTURE 3.0         /* grey levels rms left by the high-pass */
#define MIN_OVERLAP 3000        /* cells shared with the map for a shift to count */
#define SEARCH_BASE (5.0 * DEG)
#define SEARCH_RATE (0.5 * DEG) /* per second without a match: drift of a gyro bias never learned */
#define SEARCH_MAX (30.0 * DEG)
#define RANGE_MAX 100           /* SEARCH_MAX in cells */
#define SEARCH_EL 3             /* cells: gravity may be off by a degree while the head moves */
#define REFINE_RANGE 2          /* cells, once the frame is resampled on the measured heading */
#define MIN_SCORE 0.5
#define RIVAL_DIST 10           /* cells away from the best shift for a peak to count as another one */
#define RIVAL_RATIO 0.75        /* such a peak must stay under this fraction of the best */
#define BLEND_SCORE 0.7
#define BLEND_DIV 16            /* a mapped cell moves 1/16 of the way towards each matched frame */
#define GAIN 0.5
#define FULL_STEP (0.5 * DEG)   /* larger residuals are not noise: applied at once */

#define FIX 256                 /* map steps per matching step */
#define FIX_MAX (127 * FIX)
#define UNSEEN INT16_MIN
#define NO_SCORE (-2.0)

enum { MATCH_NONE, MATCH_FAIL, MATCH_OK };

typedef struct {
    wmr_cam_calib calib;
    double z_min;   /* cosine of the widest calibrated ray */
    int16_t *cell;  /* MAP_H x MAP_W, UNSEEN until written */
    int seen;
} compass_cam;

struct wmr_compass {
    compass_cam cam[2];
    double offset, quality, t_match;
    int locked, started;
    double cos_el[MAP_H], sin_el[MAP_H];

    /* Patch: the current frame on the map grid; local column j is map column col0 + j. */
    int col0, r0, r1, j0, j1;
    int lo[MAP_H], hi[MAP_H];    /* usable columns of each row */
    double ux[MAP_W], uy[MAP_W], uz[MAP_W];
    uint16_t *lum;               /* brightness, 1/16 grey level */
    uint8_t *hit;
    uint32_t *sum_lum, *sum_hit; /* integral images */
    int16_t *hp;                 /* high-passed brightness, map steps */
    int8_t *pv, *pm;             /* the same in matching steps, and its mask (0 or -1) */

    /* Map under the patch and its search margin, without wrap-around. */
    int8_t *wv, *wm;
    int ww, range;
};

static int wrap(int col)
{
    col %= MAP_W;
    return col < 0 ? col + MAP_W : col;
}

static int to_match(int v) { return (v + 128 * FIX + FIX / 2) / FIX - 128; }

/* Samples the frame at the map cells, for a fusion heading `heading` in excess. Returns 0 when no cell is in view. */
static int sample_frame(wmr_compass *c, const compass_cam *cc, const uint8_t *image, const double q[4], double heading, int box[4])
{
    const wmr_cam_calib *k = &cc->calib;
    /* Camera axes in the fusion world: a camera ray is three dot products with a cell direction. */
    double ax[3][3];
    for (int i = 0; i < 3; i++) {
        double col[3] = {k->R_head_cam[i], k->R_head_cam[3 + i], k->R_head_cam[6 + i]};
        wmr_quat_rotate(q, col, ax[i]);
    }
    double sin_c = ax[2][1], cos_c = fmax(sqrt(fmax(1 - sin_c * sin_c, 0)), 1e-9);
    c->col0 = (int)floor((atan2(-ax[2][0], -ax[2][2]) - heading) / CELL) - MAP_W / 2;

    /* Per row, the columns within the calibrated cone around the optical axis, which sits at column MAP_W / 2. */
    int half[MAP_H], reach = -1;
    for (int r = 0; r < MAP_H; r++) {
        double need = (cc->z_min - c->sin_el[r] * sin_c) / (c->cos_el[r] * cos_c);
        half[r] = need > 1 ? -1 : need < -1 ? MAP_W / 2 : (int)(acos(need) / CELL) + 1;
        if (half[r] > reach) reach = half[r];
    }
    if (reach < 0) return 0;
    int first = MAP_W / 2 - reach < 0 ? 0 : MAP_W / 2 - reach, last = MAP_W / 2 + reach >= MAP_W ? MAP_W - 1 : MAP_W / 2 + reach;
    for (int j = first; j <= last; j++) {
        double az = (c->col0 + j + 0.5) * CELL + heading, sa = sin(az), ca = cos(az);
        c->ux[j] = -sa * ax[0][0] - ca * ax[0][2];
        c->uy[j] = -sa * ax[1][0] - ca * ax[1][2];
        c->uz[j] = -sa * ax[2][0] - ca * ax[2][2];
    }

    memset(c->hit, 0, (size_t)MAP_H * MAP_W);
    double x_max = k->w - 1 - BORDER, y_max = k->h - 1 - BORDER;
    box[0] = MAP_H, box[1] = -1, box[2] = MAP_W, box[3] = -1;
    for (int r = 0; r < MAP_H; r++) {
        if (half[r] < 0) continue;
        double ce = c->cos_el[r], se = c->sin_el[r];
        double bx = se * ax[0][1], by = se * ax[1][1], bz = se * ax[2][1];
        int a = MAP_W / 2 - half[r] < first ? first : MAP_W / 2 - half[r], b = MAP_W / 2 + half[r] > last ? last : MAP_W / 2 + half[r];
        int seen = 0;
        for (int j = a; j <= b; j++) {
            double ray[3] = {ce * c->ux[j] + bx, ce * c->uy[j] + by, ce * c->uz[j] + bz}, pix[2];
            if (wmr_calib_cam_project(k, ray, pix) != 0) continue;
            if (pix[0] < BORDER || pix[0] > x_max || pix[1] < BORDER || pix[1] > y_max) continue;
            int x = (int)pix[0], y = (int)pix[1];
            double fx = pix[0] - x, fy = pix[1] - y;
            const uint8_t *p = image + (size_t)y * k->w + x, *n = p + k->w;
            double top = p[0] + fx * (p[1] - p[0]), bottom = n[0] + fx * (n[1] - n[0]);
            size_t i = (size_t)r * MAP_W + j;
            c->lum[i] = (uint16_t)((top + fy * (bottom - top)) * 16 + 0.5);
            c->hit[i] = 1;
            if (j < box[2]) box[2] = j;
            if (j > box[3]) box[3] = j;
            seen = 1;
        }
        if (!seen) continue;
        if (r < box[0]) box[0] = r;
        box[1] = r;
    }
    return box[1] >= 0;
}

/* Removes the local mean. A cell is kept when its whole neighbourhood was sampled, so that its value does not
 * depend on where the frame ends. Returns 1 when the patch has enough cells and texture. */
static int high_pass(wmr_compass *c, const int box[4])
{
    int r0 = box[0], r1 = box[1], j0 = box[2], j1 = box[3], bw = j1 - j0 + 1, stride = bw + 1;
    uint32_t *sl = c->sum_lum, *sh = c->sum_hit;
    memset(sl, 0, stride * sizeof(*sl));
    memset(sh, 0, stride * sizeof(*sh));
    for (int r = r0; r <= r1; r++) {
        /* Cells out of view hold stale brightness: harmless, their windows are rejected on the hit count. */
        const uint16_t *lum = c->lum + (size_t)r * MAP_W + j0;
        const uint8_t *hit = c->hit + (size_t)r * MAP_W + j0;
        uint32_t *l = sl + (size_t)(r - r0 + 1) * stride, *h = sh + (size_t)(r - r0 + 1) * stride, al = 0, ah = 0;
        l[0] = h[0] = 0;
        for (int j = 0; j < bw; j++) {
            al += lum[j];
            ah += hit[j];
            l[j + 1] = l[j + 1 - stride] + al;
            h[j + 1] = h[j + 1 - stride] + ah;
        }
    }

    int64_t cells = 0, s1 = 0, s2 = 0;
    c->r0 = MAP_H, c->r1 = -1, c->j0 = MAP_W, c->j1 = -1;
    for (int r = r0; r <= r1; r++) {
        c->lo[r] = MAP_W, c->hi[r] = -1;
        /* The window is cut at the edges of the band, the same way for every frame. */
        int ra = r - HP_RADIUS < 0 ? 0 : r - HP_RADIUS, rb = r + HP_RADIUS >= MAP_H ? MAP_H - 1 : r + HP_RADIUS;
        if (ra < r0 || rb > r1) continue;
        uint32_t n = (uint32_t)(rb - ra + 1) * (2 * HP_RADIUS + 1);
        float scale = (float)(HP_UNIT * FIX) / 16 / n;
        const uint32_t *lt = sl + (size_t)(ra - r0) * stride, *lb = sl + (size_t)(rb - r0 + 1) * stride;
        const uint32_t *ht = sh + (size_t)(ra - r0) * stride, *hb = sh + (size_t)(rb - r0 + 1) * stride;
        size_t row = (size_t)r * MAP_W;
        memset(c->pv + row + j0, 0, bw);
        memset(c->pm + row + j0, 0, bw);
        for (int j = j0 + HP_RADIUS; j <= j1 - HP_RADIUS; j++) {
            int a = j - HP_RADIUS - j0, b = j + HP_RADIUS + 1 - j0;
            if (hb[b] - hb[a] - ht[b] + ht[a] != n) continue;
            int32_t d = (int32_t)(c->lum[row + j] * n) - (int32_t)(lb[b] - lb[a] - lt[b] + lt[a]);
            int v = (int)(d * scale);
            v = v > FIX_MAX ? FIX_MAX : v < -FIX_MAX ? -FIX_MAX : v;
            int m = to_match(v);
            c->hp[row + j] = (int16_t)v;
            c->pv[row + j] = (int8_t)m;
            c->pm[row + j] = -1;
            if (c->hi[r] < 0) c->lo[r] = j;
            c->hi[r] = j;
            cells++;
            s1 += m;
            s2 += m * m;
        }
        if (c->hi[r] < 0) continue;
        if (c->r1 < 0) c->r0 = r;
        c->r1 = r;
        if (c->lo[r] < c->j0) c->j0 = c->lo[r];
        if (c->hi[r] > c->j1) c->j1 = c->hi[r];
    }
    if (cells < MIN_CELLS) return 0;
    double mean = (double)s1 / cells, var = (double)s2 / cells - mean * mean;
    return var >= (MIN_TEXTURE * HP_UNIT) * (MIN_TEXTURE * HP_UNIT);
}

/* Copies the map under the patch, widened by the search range, into rows without wrap-around. */
static void unwrap_map(wmr_compass *c, const compass_cam *cc, int range)
{
    c->range = range;
    c->ww = c->j1 - c->j0 + 1 + 2 * range;
    int start = wrap(c->col0 + c->j0 - range);
    for (int wr = 0; wr <= c->r1 - c->r0 + 2 * SEARCH_EL; wr++) {
        int r = c->r0 + wr - SEARCH_EL;
        int8_t *v = c->wv + (size_t)wr * c->ww, *m = c->wm + (size_t)wr * c->ww;
        if (r < 0 || r >= MAP_H) {
            memset(v, 0, c->ww);
            memset(m, 0, c->ww);
            continue;
        }
        const int16_t *row = cc->cell + (size_t)r * MAP_W;
        for (int i = 0, col = start; i < c->ww; i++, col = col + 1 == MAP_W ? 0 : col + 1) {
            int x = row[col];
            m[i] = x == UNSEEN ? 0 : -1;
            v[i] = x == UNSEEN ? 0 : (int8_t)to_match(x);
        }
    }
}

/* Sums of one row for the correlation: count, patch, map, their squares and the product, over the cells both have. */
static void row_sums(const int8_t *restrict pv, const int8_t *restrict pm, const int8_t *restrict wv, const int8_t *restrict wm,
                     int len, int64_t sum[6])
{
    int n = 0, p = 0, w = 0, pp = 0, ww = 0, pw = 0;
    for (int i = 0; i < len; i++) {
        int a = pv[i] & wm[i], b = wv[i] & pm[i];
        n += pm[i] & wm[i] & 1;
        p += a;
        w += b;
        pp += a * a;
        ww += b * b;
        pw += a * b;
    }
    sum[0] += n, sum[1] += p, sum[2] += w, sum[3] += pp, sum[4] += ww, sum[5] += pw;
}

/* Zero-mean normalised correlation of the patch with the map shifted by (s, e) cells, over one row out of `step`.
 * NO_SCORE when they share too few cells or too little texture. */
static double score_at(const wmr_compass *c, int s, int e, int step)
{
    int64_t sum[6] = {0, 0, 0, 0, 0, 0};
    for (int r = c->r0; r <= c->r1; r += step) {
        if (c->hi[r] < c->lo[r]) continue;
        size_t p = (size_t)r * MAP_W + c->lo[r];
        size_t w = (size_t)(r - c->r0 + e + SEARCH_EL) * c->ww + (c->lo[r] - c->j0 + s + c->range);
        row_sums(c->pv + p, c->pm + p, c->wv + w, c->wm + w, c->hi[r] - c->lo[r] + 1, sum);
    }
    double n = (double)sum[0];
    if (n * step < MIN_OVERLAP) return NO_SCORE;
    double vp = n * sum[3] - (double)sum[1] * sum[1], vw = n * sum[4] - (double)sum[2] * sum[2];
    double floor = n * n * (MIN_TEXTURE * HP_UNIT) * (MIN_TEXTURE * HP_UNIT);
    if (vp < floor || vw < floor) return NO_SCORE;
    return (n * sum[5] - (double)sum[1] * sum[2]) / sqrt(vp * vw);
}

/* Finds the shift of the patch on the map: content the patch holds at column j sits at column j + shift of the map. */
static int match_patch(wmr_compass *c, const compass_cam *cc, int range, double *shift, double *score)
{
    if (!cc->seen) return MATCH_NONE;
    unwrap_map(c, cc, range);

    /* Coarse pass on half of the rows and of the elevation shifts. */
    double peak[2 * RANGE_MAX + 1], best = NO_SCORE;
    int bs = 0, be = 0;
    for (int s = -range; s <= range; s++) peak[s + range] = NO_SCORE;
    for (int e = 1 - SEARCH_EL; e < SEARCH_EL; e += 2)
        for (int s = -range; s <= range; s++) {
            double v = score_at(c, s, e, 2);
            if (v > peak[s + range]) peak[s + range] = v;
            if (v > best) best = v, bs = s, be = e;
        }
    if (best == NO_SCORE) return MATCH_NONE;
    *score = best;
    for (int s = -range; s <= range; s++)
        if (abs(s - bs) > RIVAL_DIST && peak[s + range] > RIVAL_RATIO * best) return MATCH_FAIL;

    double fine = NO_SCORE;
    int fs = bs, fe = be;
    for (int e = be - 1; e <= be + 1; e++)
        for (int s = bs - 1; s <= bs + 1; s++) {
            if (abs(s) > range || abs(e) > SEARCH_EL) continue;
            double v = score_at(c, s, e, 1);
            if (v > fine) fine = v, fs = s, fe = e;
        }
    *score = fine;
    if (fine < MIN_SCORE || abs(fs) >= range) return MATCH_FAIL;

    /* Parabola through the peak and its two neighbours in azimuth. */
    double left = score_at(c, fs - 1, fe, 1), right = score_at(c, fs + 1, fe, 1), bend = left - 2 * fine + right;
    if (left == NO_SCORE || right == NO_SCORE || bend >= 0) return MATCH_FAIL;
    *shift = fs + fmax(-0.5, fmin(0.5, 0.5 * (left - right) / bend));
    return MATCH_OK;
}

/* Fills the cells never seen; mapped ones follow the frame slowly when asked to. */
static void write_patch(wmr_compass *c, compass_cam *cc, int blend)
{
    for (int r = c->r0; r <= c->r1; r++) {
        int16_t *row = cc->cell + (size_t)r * MAP_W;
        size_t p = (size_t)r * MAP_W;
        for (int j = c->lo[r], col = wrap(c->col0 + j); j <= c->hi[r]; j++, col = col + 1 == MAP_W ? 0 : col + 1) {
            if (!c->pm[p + j]) continue;
            int v = c->hp[p + j];
            if (row[col] == UNSEEN) {
                row[col] = (int16_t)v;
                cc->seen++;
            } else if (blend) {
                row[col] = (int16_t)(row[col] + (v - row[col]) / BLEND_DIV);
            }
        }
    }
}

static int build_patch(wmr_compass *c, const compass_cam *cc, const uint8_t *image, const double q[4], double heading)
{
    int box[4];
    return sample_frame(c, cc, image, q, heading, box) && high_pass(c, box);
}

wmr_compass *wmr_compass_create(const wmr_calib *calib)
{
    if (!calib || calib->cam_count < 2) return NULL;
    wmr_compass *c = calloc(1, sizeof(*c));
    if (!c) return NULL;
    size_t cells = (size_t)MAP_H * MAP_W, window = (size_t)(MAP_H + 2 * SEARCH_EL) * (MAP_W + 2 * RANGE_MAX);
    c->lum = calloc(cells, sizeof(*c->lum));
    c->hit = malloc(cells);
    c->sum_lum = malloc((size_t)(MAP_H + 1) * (MAP_W + 1) * sizeof(*c->sum_lum));
    c->sum_hit = malloc((size_t)(MAP_H + 1) * (MAP_W + 1) * sizeof(*c->sum_hit));
    c->hp = malloc(cells * sizeof(*c->hp));
    c->pv = malloc(cells);
    c->pm = malloc(cells);
    c->wv = malloc(window);
    c->wm = malloc(window);
    int ok = c->lum && c->hit && c->sum_lum && c->sum_hit && c->hp && c->pv && c->pm && c->wv && c->wm;
    for (int i = 0; i < 2; i++) {
        compass_cam *cc = &c->cam[i];
        cc->calib = calib->cam[i];
        /* The calibrated field is a disc on the view plane, slightly off the optical axis. */
        double reach = cc->calib.metric_radius + hypot(cc->calib.codx, cc->calib.cody);
        cc->z_min = 1 / sqrt(1 + reach * reach);
        cc->cell = malloc(cells * sizeof(*cc->cell));
        ok = ok && cc->cell && cc->calib.w == WMR_CAM_W && cc->calib.h == WMR_CAM_H;
    }
    if (!ok) {
        wmr_compass_destroy(c);
        return NULL;
    }
    for (int r = 0; r < MAP_H; r++) {
        c->cos_el[r] = cos(EL_MIN + (r + 0.5) * CELL);
        c->sin_el[r] = sin(EL_MIN + (r + 0.5) * CELL);
    }
    wmr_compass_reset(c);
    return c;
}

void wmr_compass_destroy(wmr_compass *c)
{
    if (!c) return;
    free(c->cam[0].cell);
    free(c->cam[1].cell);
    free(c->lum);
    free(c->hit);
    free(c->sum_lum);
    free(c->sum_hit);
    free(c->hp);
    free(c->pv);
    free(c->pm);
    free(c->wv);
    free(c->wm);
    free(c);
}

void wmr_compass_reset(wmr_compass *c)
{
    for (int i = 0; i < 2; i++) {
        for (size_t k = 0; k < (size_t)MAP_H * MAP_W; k++) c->cam[i].cell[k] = UNSEEN;
        c->cam[i].seen = 0;
    }
    c->offset = c->quality = c->t_match = 0;
    c->locked = c->started = 0;
}

int wmr_compass_update(wmr_compass *c, int cam, const uint8_t *image, const double q[4], double t)
{
    if (cam < 0 || cam > 1) return 0;
    compass_cam *cc = &c->cam[cam];
    c->quality = 0;
    if (!build_patch(c, cc, image, q, c->offset)) return 0;

    double waited = c->started && t > c->t_match ? t - c->t_match : 0, shift = 0, score = 0;
    int range = (int)(fmin(SEARCH_BASE + SEARCH_RATE * waited, SEARCH_MAX) / CELL + 0.5);
    int found = match_patch(c, cc, range, &shift, &score);
    if (found == MATCH_NONE) {
        /* New area: it joins the map on the current offset. */
        write_patch(c, cc, 0);
        if (!c->started) c->started = 1, c->t_match = t;
        return 0;
    }
    c->quality = fmax(0, fmin(1, score));
    if (found != MATCH_OK) return 0;

    /* Resampled on the measured heading, the frame lines up with the map cells: the residual shift loses its
     * interpolation bias and the patch can be written as it is. */
    double heading = c->offset - shift * CELL;
    if (!build_patch(c, cc, image, q, heading) || match_patch(c, cc, REFINE_RANGE, &shift, &score) != MATCH_OK) return 0;
    heading -= shift * CELL;
    c->quality = fmax(0, fmin(1, score));

    double residual = heading - c->offset;
    c->offset = remainder(c->offset + (!c->locked || fabs(residual) > FULL_STEP ? 1.0 : GAIN) * residual, 2 * M_PI);
    c->locked = c->started = 1;
    c->t_match = t;
    write_patch(c, cc, score >= BLEND_SCORE);
    return 1;
}

double wmr_compass_offset(const wmr_compass *c) { return c->offset; }
double wmr_compass_quality(const wmr_compass *c) { return c->quality; }
double wmr_compass_coverage(const wmr_compass *c) { return (c->cam[0].seen + c->cam[1].seen) / (2.0 * MAP_H * MAP_W); }
