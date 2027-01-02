/* wmr_fusion.h — 3DOF head orientation from gyro + accelerometer.
 * Inputs are in the head frame (x right, y up, z backward). The world frame is
 * gravity aligned (y up) with an arbitrary heading. Quaternions are (x, y, z, w). */
#pragma once
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define WMR_FUSION_WINDOW 512

typedef struct {
    double q[4];          /* head -> world */
    double bias[3];       /* residual gyro bias, estimated while the headset rests */
    double w[3];          /* latest bias-corrected angular velocity */
    double w_smooth[3];   /* low-passed, used for prediction */
    double accel_lp[3];   /* low-passed specific force in the world frame */
    double g_ref;         /* accelerometer norm at rest */
    uint64_t t_ns;
    int started;
    int init_count;
    double init_accel[3];
    int still;            /* 1 while the headset is detected as resting */
    double tilt_error;    /* last measured angle between estimated and measured up (rad) */

    int bias_enabled;     /* clear while the headset is worn: a head is never still enough */

    /* resting detector */
    int win_n;
    double win_gsum[3], win_gsq[3], win_asum[3], win_asq[3];
    double prev_gmean[3];
    double still_gsum[3];
    int still_windows;
} wmr_fusion;

void wmr_fusion_init(wmr_fusion *f);

/* Feed one sample. t_ns is the sensor timestamp. */
void wmr_fusion_update(wmr_fusion *f, uint64_t t_ns, const double gyro[3], const double accel[3]);

/* Orientation extrapolated dt seconds past the last sample. */
void wmr_fusion_predict(const wmr_fusion *f, double dt, double q_out[4]);

/* Quaternion helpers shared with the runtime. */
void wmr_quat_mul(const double a[4], const double b[4], double out[4]);
void wmr_quat_rotate(const double q[4], const double v[3], double out[3]);
void wmr_quat_from_rotvec(const double rv[3], double out[4]);

#ifdef __cplusplus
}
#endif
