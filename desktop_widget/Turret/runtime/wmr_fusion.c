/* wmr_fusion.c — gyro integration with a slow gravity correction and a
 * gyro-bias estimate taken while the headset rests. */
#include "wmr_fusion.h"

#include <math.h>
#include <string.h>

#define INIT_SAMPLES 100
#define ACCEL_LP_TAU 0.25      /* s */
#define TILT_TAU 1.0           /* s, proportional correction time constant */
#define TILT_RATE_MIN 0.05     /* rad/s, hidden even when the head is still */
#define TILT_RATE_MAX 0.6      /* rad/s, only reached during fast head motion */
#define PREDICT_TAU 0.012      /* s */
#define ACCEL_GATE 1.0         /* m/s^2 away from rest: sample ignored for tilt */

/* Resting detector, per axis over a window. Measured on the desk: gyro std 0.0019..0.0025 rad/s,
 * accel std 0.013..0.018 m/s^2, consecutive window means within 0.0002 rad/s. */
#define STILL_GYRO_STD 0.004   /* rad/s */
#define STILL_ACCEL_STD 0.04   /* m/s^2 */
#define STILL_MEAN_STEP 0.0008 /* rad/s between consecutive window means */
#define STILL_WINDOWS 6        /* about 3 s: longer than a head can hold perfectly still */
#define BIAS_MAX 0.05          /* rad/s, anything larger is motion, not bias */

void wmr_quat_mul(const double a[4], const double b[4], double out[4])
{
    double r[4];
    r[0] = a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1];
    r[1] = a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0];
    r[2] = a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3];
    r[3] = a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2];
    memcpy(out, r, sizeof(r));
}

void wmr_quat_rotate(const double q[4], const double v[3], double out[3])
{
    /* v + 2*qv x (qv x v + w*v) */
    double cx = q[1] * v[2] - q[2] * v[1] + q[3] * v[0];
    double cy = q[2] * v[0] - q[0] * v[2] + q[3] * v[1];
    double cz = q[0] * v[1] - q[1] * v[0] + q[3] * v[2];
    double r[3];
    r[0] = v[0] + 2 * (q[1] * cz - q[2] * cy);
    r[1] = v[1] + 2 * (q[2] * cx - q[0] * cz);
    r[2] = v[2] + 2 * (q[0] * cy - q[1] * cx);
    memcpy(out, r, sizeof(r));
}

void wmr_quat_from_rotvec(const double rv[3], double out[4])
{
    double angle = sqrt(rv[0] * rv[0] + rv[1] * rv[1] + rv[2] * rv[2]);
    double s = angle > 1e-9 ? sin(angle / 2) / angle : 0.5;
    out[0] = rv[0] * s;
    out[1] = rv[1] * s;
    out[2] = rv[2] * s;
    out[3] = cos(angle / 2);
}

static void quat_normalize(double q[4])
{
    double n = sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]);
    if (n > 0)
        for (int i = 0; i < 4; i++) q[i] /= n;
}

void wmr_fusion_init(wmr_fusion *f)
{
    memset(f, 0, sizeof(*f));
    f->q[3] = 1.0;
    f->g_ref = 9.81;
    f->bias_enabled = 1;
}

/* Shortest rotation bringing the measured up direction onto +Y: leaves heading untouched. */
static void align_to_gravity(wmr_fusion *f, const double up_head[3])
{
    double n = sqrt(up_head[0] * up_head[0] + up_head[1] * up_head[1] + up_head[2] * up_head[2]);
    if (n < 1e-6) return;
    double u[3] = {up_head[0] / n, up_head[1] / n, up_head[2] / n};
    double axis[3] = {-u[2], 0, u[0]}; /* u x (0,1,0) */
    double s = sqrt(axis[0] * axis[0] + axis[2] * axis[2]);
    double angle = atan2(s, u[1]);
    double rv[3] = {0, 0, 0};
    if (s > 1e-9) {
        rv[0] = axis[0] / s * angle;
        rv[2] = axis[2] / s * angle;
    } else if (u[1] < 0) {
        rv[0] = M_PI; /* upside down: any horizontal axis works */
    }
    wmr_quat_from_rotvec(rv, f->q);
    f->g_ref = n;
    f->accel_lp[0] = 0;
    f->accel_lp[1] = n;
    f->accel_lp[2] = 0;
}

static void resting_detector(wmr_fusion *f, const double gyro[3], const double accel[3])
{
    for (int i = 0; i < 3; i++) {
        f->win_gsum[i] += gyro[i];
        f->win_gsq[i] += gyro[i] * gyro[i];
        f->win_asum[i] += accel[i];
        f->win_asq[i] += accel[i] * accel[i];
    }
    if (++f->win_n < WMR_FUSION_WINDOW) return;

    double n = f->win_n, gmean[3];
    int quiet = 1;
    for (int i = 0; i < 3; i++) {
        gmean[i] = f->win_gsum[i] / n;
        double gvar = f->win_gsq[i] / n - gmean[i] * gmean[i];
        double amean = f->win_asum[i] / n;
        double avar = f->win_asq[i] / n - amean * amean;
        if (gvar > STILL_GYRO_STD * STILL_GYRO_STD || avar > STILL_ACCEL_STD * STILL_ACCEL_STD) quiet = 0;
        if (fabs(gmean[i] - f->prev_gmean[i]) > STILL_MEAN_STEP || fabs(gmean[i]) > BIAS_MAX) quiet = 0;
    }
    f->still_windows = quiet ? f->still_windows + 1 : 0;
    f->still = f->still_windows >= STILL_WINDOWS;
    /* The first quiet window may still contain the end of a movement: skip it. */
    if (f->still_windows == 2) memcpy(f->still_gsum, gmean, sizeof(gmean));
    else if (f->still_windows > 2)
        for (int i = 0; i < 3; i++) f->still_gsum[i] += gmean[i];
    if (f->still && f->bias_enabled) {
        /* The first estimate already averages several seconds: take it as is. */
        double periods = f->still_windows - 1, gain = f->still_windows == STILL_WINDOWS ? 1.0 : 0.3;
        for (int i = 0; i < 3; i++) {
            double mean = f->still_gsum[i] / periods;
            f->bias[i] += gain * (mean - f->bias[i]);
        }
    }
    memcpy(f->prev_gmean, gmean, sizeof(gmean));
    f->win_n = 0;
    memset(f->win_gsum, 0, sizeof(f->win_gsum));
    memset(f->win_gsq, 0, sizeof(f->win_gsq));
    memset(f->win_asum, 0, sizeof(f->win_asum));
    memset(f->win_asq, 0, sizeof(f->win_asq));
}

void wmr_fusion_update(wmr_fusion *f, uint64_t t_ns, const double gyro[3], const double accel[3])
{
    if (!f->started) {
        f->started = 1;
        f->t_ns = t_ns;
        return;
    }
    double dt = (double)(int64_t)(t_ns - f->t_ns) * 1e-9;
    f->t_ns = t_ns;
    if (dt <= 0 || dt > 0.1) dt = 0.001;

    if (f->init_count < INIT_SAMPLES) {
        for (int i = 0; i < 3; i++) f->init_accel[i] += accel[i];
        if (++f->init_count == INIT_SAMPLES) {
            double mean[3] = {f->init_accel[0] / INIT_SAMPLES, f->init_accel[1] / INIT_SAMPLES, f->init_accel[2] / INIT_SAMPLES};
            align_to_gravity(f, mean);
        }
        return;
    }

    resting_detector(f, gyro, accel);

    double rv[3], dq[4];
    for (int i = 0; i < 3; i++) {
        f->w[i] = gyro[i] - f->bias[i];
        rv[i] = f->w[i] * dt;
    }
    wmr_quat_from_rotvec(rv, dq);
    wmr_quat_mul(f->q, dq, f->q);

    double a_len = sqrt(accel[0] * accel[0] + accel[1] * accel[1] + accel[2] * accel[2]);
    if (fabs(a_len - f->g_ref) < ACCEL_GATE) {
        double a_world[3];
        wmr_quat_rotate(f->q, accel, a_world);
        double alpha = dt / ACCEL_LP_TAU;
        for (int i = 0; i < 3; i++) f->accel_lp[i] += alpha * (a_world[i] - f->accel_lp[i]);
    }

    /* Rotate the estimate so the filtered specific force points along +Y. */
    double n = sqrt(f->accel_lp[0] * f->accel_lp[0] + f->accel_lp[1] * f->accel_lp[1] + f->accel_lp[2] * f->accel_lp[2]);
    if (n > 1.0) {
        double u[3] = {f->accel_lp[0] / n, f->accel_lp[1] / n, f->accel_lp[2] / n};
        double axis[3] = {-u[2], 0, u[0]};
        double s = sqrt(axis[0] * axis[0] + axis[2] * axis[2]);
        double angle = atan2(s, u[1]);
        f->tilt_error = angle;
        if (s > 1e-7) {
            double w_len = sqrt(f->w[0] * f->w[0] + f->w[1] * f->w[1] + f->w[2] * f->w[2]);
            double limit = fmin(fmax(0.3 * w_len, TILT_RATE_MIN), TILT_RATE_MAX);
            double step = fmin(angle / TILT_TAU, limit) * dt;
            double crv[3] = {axis[0] / s * step, 0, axis[2] / s * step}, cq[4];
            wmr_quat_from_rotvec(crv, cq);
            wmr_quat_mul(cq, f->q, f->q);
            wmr_quat_rotate(cq, f->accel_lp, f->accel_lp);
        }
    }
    quat_normalize(f->q);

    double a = fmin(1.0, dt / PREDICT_TAU);
    for (int i = 0; i < 3; i++) f->w_smooth[i] += a * (f->w[i] - f->w_smooth[i]);
}

void wmr_fusion_predict(const wmr_fusion *f, double dt, double q_out[4])
{
    if (dt < 0) dt = 0;
    if (dt > 0.1) dt = 0.1;
    double rv[3] = {f->w_smooth[0] * dt, f->w_smooth[1] * dt, f->w_smooth[2] * dt}, dq[4];
    wmr_quat_from_rotvec(rv, dq);
    wmr_quat_mul(f->q, dq, q_out);
    quat_normalize(q_out);
}
