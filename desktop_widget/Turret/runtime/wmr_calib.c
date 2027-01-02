/* wmr_calib.c — parses the factory calibration and derives head-frame transforms.
 * Conventions follow Monado's WMR driver: every "Rt" maps HT0 camera coordinates
 * into the described element's coordinates. */
#include "wmr_calib.h"
#include "wmr_json.h"

#include <math.h>
#include <string.h>

static void m3_mul(const double a[9], const double b[9], double o[9])
{
    double r[9];
    for (int i = 0; i < 3; i++)
        for (int j = 0; j < 3; j++)
            r[i * 3 + j] = a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j];
    memcpy(o, r, sizeof(r));
}

static void m3_t(const double a[9], double o[9])
{
    double r[9];
    for (int i = 0; i < 3; i++)
        for (int j = 0; j < 3; j++) r[i * 3 + j] = a[j * 3 + i];
    memcpy(o, r, sizeof(r));
}

static void m3_vec(const double a[9], const double v[3], double o[3])
{
    double r[3];
    for (int i = 0; i < 3; i++) r[i] = a[i * 3] * v[0] + a[i * 3 + 1] * v[1] + a[i * 3 + 2] * v[2];
    memcpy(o, r, sizeof(r));
}

static int m3_inv(const double a[9], double o[9])
{
    double c[9] = {
        a[4] * a[8] - a[5] * a[7], a[2] * a[7] - a[1] * a[8], a[1] * a[5] - a[2] * a[4],
        a[5] * a[6] - a[3] * a[8], a[0] * a[8] - a[2] * a[6], a[2] * a[3] - a[0] * a[5],
        a[3] * a[7] - a[4] * a[6], a[1] * a[6] - a[0] * a[7], a[0] * a[4] - a[1] * a[3],
    };
    double det = a[0] * c[0] + a[1] * c[3] + a[2] * c[6];
    if (fabs(det) < 1e-12) return -1;
    for (int i = 0; i < 9; i++) o[i] = c[i] / det;
    return 0;
}

static void m3_to_quat(const double m[9], double q[4])
{
    double tr = m[0] + m[4] + m[8];
    if (tr > 0) {
        double s = sqrt(tr + 1.0) * 2;
        q[3] = 0.25 * s;
        q[0] = (m[7] - m[5]) / s;
        q[1] = (m[2] - m[6]) / s;
        q[2] = (m[3] - m[1]) / s;
    } else if (m[0] > m[4] && m[0] > m[8]) {
        double s = sqrt(1.0 + m[0] - m[4] - m[8]) * 2;
        q[3] = (m[7] - m[5]) / s;
        q[0] = 0.25 * s;
        q[1] = (m[1] + m[3]) / s;
        q[2] = (m[2] + m[6]) / s;
    } else if (m[4] > m[8]) {
        double s = sqrt(1.0 + m[4] - m[0] - m[8]) * 2;
        q[3] = (m[2] - m[6]) / s;
        q[0] = (m[1] + m[3]) / s;
        q[1] = 0.25 * s;
        q[2] = (m[5] + m[7]) / s;
    } else {
        double s = sqrt(1.0 + m[8] - m[0] - m[4]) * 2;
        q[3] = (m[3] - m[1]) / s;
        q[0] = (m[2] + m[6]) / s;
        q[1] = (m[5] + m[7]) / s;
        q[2] = 0.25 * s;
    }
}

static void quat_to_m3(const double q[4], double m[9])
{
    double x = q[0], y = q[1], z = q[2], w = q[3];
    m[0] = 1 - 2 * (y * y + z * z); m[1] = 2 * (x * y - z * w);     m[2] = 2 * (x * z + y * w);
    m[3] = 2 * (x * y + z * w);     m[4] = 1 - 2 * (x * x + z * z); m[5] = 2 * (y * z - x * w);
    m[6] = 2 * (x * z - y * w);     m[7] = 2 * (y * z + x * w);     m[8] = 1 - 2 * (x * x + y * y);
}

/* Rotation halfway between two nearby rotations. */
static void m3_mid(const double a[9], const double b[9], double o[9])
{
    double qa[4], qb[4], q[4];
    m3_to_quat(a, qa);
    m3_to_quat(b, qb);
    double dot = qa[0] * qb[0] + qa[1] * qb[1] + qa[2] * qb[2] + qa[3] * qb[3];
    double n = 0;
    for (int i = 0; i < 4; i++) {
        q[i] = qa[i] + (dot < 0 ? -qb[i] : qb[i]);
        n += q[i] * q[i];
    }
    n = sqrt(n);
    for (int i = 0; i < 4; i++) q[i] /= n;
    quat_to_m3(q, o);
}

static int parse_rt(const char *obj, double rot[9], double trans[3])
{
    const char *rt = wj_get(obj, "Rt");
    if (wj_nums(wj_get(rt, "Rotation"), rot, 9) != 9) return -1;
    if (wj_nums(wj_get(rt, "Translation"), trans, 3) != 3) return -1;
    return 0;
}

static double poly(const double k[3], double r2) { return 1.0 + r2 * (k[0] + r2 * (k[1] + r2 * k[2])); }

void wmr_calib_pixel_to_tan(const wmr_eye_calib *e, int ch, double px, double py, double tan_xy[2])
{
    double dx = px - e->center[ch][0], dy = py - e->center[ch][1];
    double d = poly(e->k[ch], dx * dx + dy * dy);
    double p[3] = {dx * d + e->center[ch][0], dy * d + e->center[ch][1], 1.0}, v[3];
    m3_vec(e->inv_affine, p, v);
    tan_xy[0] = v[0] / v[2];
    tan_xy[1] = v[1] / v[2];
}

int wmr_calib_tan_to_pixel(const wmr_eye_calib *e, int ch, double tx, double ty, double pix[2])
{
    double t[3] = {tx, ty, 1.0}, u[3];
    m3_vec(e->affine, t, u);
    double vx = u[0] / u[2] - e->center[ch][0], vy = u[1] / u[2] - e->center[ch][1];
    double ru = sqrt(vx * vx + vy * vy);
    if (ru < 1e-9) {
        pix[0] = e->center[ch][0];
        pix[1] = e->center[ch][1];
        return 0;
    }
    const double *k = e->k[ch];
    double rd = ru * 0.75;
    int ok = -1;
    for (int i = 0; i < 40; i++) {
        double r2 = rd * rd;
        double f = rd * poly(k, r2) - ru;
        double df = 1.0 + r2 * (3 * k[0] + r2 * (5 * k[1] + r2 * 7 * k[2]));
        if (fabs(df) < 1e-9) break;
        double step = f / df;
        rd -= step;
        if (fabs(step) < 1e-7) { ok = 0; break; }
    }
    pix[0] = e->center[ch][0] + vx * rd / ru;
    pix[1] = e->center[ch][1] + vy * rd / ru;
    return ok;
}

int wmr_calib_cam_project(const wmr_cam_calib *c, const double ray[3], double pix[2])
{
    if (ray[2] <= 1e-6) return -1;
    double xp = ray[0] / ray[2] - c->codx, yp = ray[1] / ray[2] - c->cody;
    double xp2 = xp * xp, yp2 = yp * yp, xyp = xp * yp, rs = xp2 + yp2;
    if (rs > c->metric_radius * c->metric_radius) return -1;
    double a = 1 + rs * (c->k[0] + rs * (c->k[1] + rs * c->k[2]));
    double b = 1 + rs * (c->k[3] + rs * (c->k[4] + rs * c->k[5]));
    double d = b != 0 ? a / b : a;
    /* Azure Kinect "rational 6KT": the tangential cross terms carry no factor 2. */
    double xd = xp * d + (rs + 2 * xp2) * c->p2 + xyp * c->p1 + c->codx;
    double yd = yp * d + (rs + 2 * yp2) * c->p1 + xyp * c->p2 + c->cody;
    pix[0] = xd * c->fx + c->cx;
    pix[1] = yd * c->fy + c->cy;
    return 0;
}

void wmr_calib_imu_apply(const wmr_imu_calib *s, const double raw[3], double out_head[3])
{
    double v[3];
    m3_vec(s->mix, raw, v);
    for (int i = 0; i < 3; i++) v[i] += s->bias[i];
    m3_vec(s->R_head_sensor, v, out_head);
}

static int parse_display(const char *d, wmr_calib *c)
{
    const char *eye_name = wj_get(d, "AssignedEye");
    int idx = wj_str_eq(eye_name, "CALIBRATION_DisplayEyeLeft") ? 0 : wj_str_eq(eye_name, "CALIBRATION_DisplayEyeRight") ? 1 : -1;
    if (idx < 0) return -1;
    wmr_eye_calib *e = &c->eye[idx];
    if (wj_nums(wj_get(d, "Affine"), e->affine, 9) != 9 || m3_inv(e->affine, e->inv_affine) != 0) return -1;
    e->display_w = (int)wj_num(wj_get(d, "DisplayWidth"));
    e->display_h = (int)wj_num(wj_get(d, "DisplayHeight"));
    const char *vc = wj_get(d, "VisibleAreaCenter");
    e->visible_center[0] = wj_num(wj_get(vc, "X"));
    e->visible_center[1] = wj_num(wj_get(vc, "Y"));
    e->visible_radius = wj_num(wj_get(d, "VisibleAreaRadius"));
    if (parse_rt(d, e->rot, e->trans) != 0) return -1;
    static const char *names[3] = {"DistortionRed", "DistortionGreen", "DistortionBlue"};
    for (int ch = 0; ch < 3; ch++) {
        const char *dist = wj_get(d, names[ch]);
        if (!wj_str_eq(wj_get(dist, "ModelType"), "CALIBRATION_DisplayDistortionModelPolynomial3K")) return -1;
        double p[5];
        if (wj_nums(wj_get(dist, "ModelParameters"), p, 5) != 5) return -1;
        e->center[ch][0] = p[0];
        e->center[ch][1] = p[1];
        memcpy(e->k[ch], p + 2, 3 * sizeof(double));
    }
    return 0;
}

static int parse_imu(const char *s, wmr_calib *c)
{
    const char *type = wj_get(s, "SensorType");
    wmr_imu_calib *t = wj_str_eq(type, "CALIBRATION_InertialSensorType_Gyro") ? &c->gyro
                     : wj_str_eq(type, "CALIBRATION_InertialSensorType_Accelerometer") ? &c->accel : NULL;
    if (!t) return 0;
    if (parse_rt(s, t->rot, t->trans) != 0) return -1;
    /* Temperature polynomials: only the constant terms are populated on these headsets. */
    double mix[36], bias[12];
    if (wj_nums(wj_get(s, "MixingMatrixTemperatureModel"), mix, 36) != 36) return -1;
    if (wj_nums(wj_get(s, "BiasTemperatureModel"), bias, 12) != 12) return -1;
    for (int i = 0; i < 9; i++) t->mix[i] = mix[i * 4];
    for (int i = 0; i < 3; i++) t->bias[i] = bias[i * 4];
    return 0;
}

static int parse_camera(const char *cam, wmr_calib *c)
{
    if (!wj_str_eq(wj_get(cam, "Purpose"), "CALIBRATION_CameraPurposeHeadTracking")) return 0;
    const char *loc = wj_get(cam, "Location");
    int idx = wj_str_eq(loc, "CALIBRATION_CameraLocationHT0") ? 0 : wj_str_eq(loc, "CALIBRATION_CameraLocationHT1") ? 1 : -1;
    if (idx < 0) return 0;
    wmr_cam_calib *k = &c->cam[idx];
    k->w = (int)wj_num(wj_get(cam, "SensorWidth"));
    k->h = (int)wj_num(wj_get(cam, "SensorHeight"));
    const char *intr = wj_get(cam, "Intrinsics");
    if (!wj_str_eq(wj_get(intr, "ModelType"), "CALIBRATION_LensDistortionModelRational6KT")) return -1;
    double p[15];
    if (wj_nums(wj_get(intr, "ModelParameters"), p, 15) != 15) return -1;
    k->cx = p[0] * k->w;
    k->cy = p[1] * k->h;
    k->fx = p[2] * k->w;
    k->fy = p[3] * k->h;
    memcpy(k->k, p + 4, 6 * sizeof(double));
    k->codx = p[10];
    k->cody = p[11];
    k->p2 = p[12];
    k->p1 = p[13];
    k->metric_radius = p[14];
    if (parse_rt(cam, k->rot, k->trans) != 0) return -1;
    if (idx + 1 > c->cam_count) c->cam_count = idx + 1;
    return 0;
}

/* Crosshair through the distortion centre out to the panel edges, as Monado does. */
static void compute_fov(wmr_eye_calib *e, int view)
{
    e->tan_min[0] = e->tan_min[1] = 0;
    e->tan_max[0] = e->tan_max[1] = 0;
    double half = e->display_w / 2.0;
    for (int ch = 0; ch < 3; ch++) {
        double cx = e->center[ch][0], cy = e->center[ch][1];
        double pts[4][2] = {{view * half, cy}, {(view + 1) * half, cy}, {cx, 0}, {cx, e->display_h}};
        for (int i = 0; i < 4; i++) {
            double t[2];
            wmr_calib_pixel_to_tan(e, ch, pts[i][0], pts[i][1], t);
            for (int a = 0; a < 2; a++) {
                if (t[a] < e->tan_min[a]) e->tan_min[a] = t[a];
                if (t[a] > e->tan_max[a]) e->tan_max[a] = t[a];
            }
        }
    }
}

int wmr_calib_parse(const char *json, wmr_calib *c)
{
    memset(c, 0, sizeof(*c));
    const char *info = wj_get(json, "CalibrationInformation");
    const char *displays = wj_get(info, "Displays"), *sensors = wj_get(info, "InertialSensors");
    const char *cameras = wj_get(info, "Cameras");
    if (!displays || !sensors) return -1;

    const char *it;
    for (int i = 0; (it = wj_at(displays, i)); i++)
        if (parse_display(it, c) != 0) return -1;
    for (int i = 0; (it = wj_at(sensors, i)); i++)
        if (parse_imu(it, c) != 0) return -1;
    for (int i = 0; cameras && (it = wj_at(cameras, i)); i++)
        if (parse_camera(it, c) != 0) return -1;
    if (c->eye[0].display_w == 0 || c->eye[1].display_w == 0 || c->gyro.mix[0] == 0 || c->accel.mix[0] == 0) return -1;

    /* "me" = middle of the eyes, still in WMR axes. */
    double R_me_ht0[9], t_me[3];
    m3_mid(c->eye[0].rot, c->eye[1].rot, R_me_ht0);
    for (int i = 0; i < 3; i++) t_me[i] = 0.5 * (c->eye[0].trans[i] + c->eye[1].trans[i]);
    const double flip[9] = {1, 0, 0, 0, -1, 0, 0, 0, -1};
    double R_head_ht0[9];
    m3_mul(flip, R_me_ht0, R_head_ht0);

    double rt[9], o[3];
    wmr_imu_calib *imus[2] = {&c->gyro, &c->accel};
    for (int i = 0; i < 2; i++) {
        m3_t(imus[i]->rot, rt);
        m3_mul(R_head_ht0, rt, imus[i]->R_head_sensor);
    }
    for (int e = 0; e < 2; e++) {
        wmr_eye_calib *eye = &c->eye[e];
        m3_t(eye->rot, rt);
        m3_mul(R_head_ht0, rt, eye->R_head_eye);
        m3_vec(rt, eye->trans, o);
        for (int i = 0; i < 3; i++) o[i] = -o[i];
        m3_vec(R_me_ht0, o, o);
        for (int i = 0; i < 3; i++) o[i] += t_me[i];
        m3_vec(flip, o, eye->pos_head);
        compute_fov(eye, e);
    }
    for (int k = 0; k < c->cam_count; k++) {
        wmr_cam_calib *cam = &c->cam[k];
        m3_t(cam->rot, rt);
        m3_mul(R_head_ht0, rt, cam->R_head_cam);
        m3_vec(rt, cam->trans, o);
        for (int i = 0; i < 3; i++) o[i] = -o[i];
        m3_vec(R_me_ht0, o, o);
        for (int i = 0; i < 3; i++) o[i] += t_me[i];
        m3_vec(flip, o, cam->pos_head);
    }
    double d[3];
    for (int i = 0; i < 3; i++) d[i] = c->eye[1].pos_head[i] - c->eye[0].pos_head[i];
    c->ipd = sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
    return 0;
}
