/* wmr_rt.h — small userspace runtime for the Lenovo Explorer (WMR) on macOS.
 *
 * Head pose convention: x right, y up, -z forward (OpenXR), world gravity
 * aligned, heading and origin arbitrary. Orientation comes from the IMU; the
 * position is a neck model, so the pose is 3DOF. */
#pragma once
#include <stdint.h>

#include "wmr_calib.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct { float x, y, z; } wmr_vec3;
typedef struct { float x, y, z, w; } wmr_quat;
typedef struct { wmr_quat orientation; wmr_vec3 position; } wmr_pose;

enum wmr_mode { WMR_MODE_NONE = 0, WMR_MODE_3DOF = 1, WMR_MODE_6DOF = 2 };

enum wmr_rt_flags {
    WMR_RT_CAMERAS = 1 << 0,       /* start the tracking cameras right away */
    WMR_RT_NO_NECK_MODEL = 1 << 1, /* keep the head position at the origin */
};

typedef struct {
    wmr_pose head;
    wmr_pose eyes[2];
    float ipd;
    uint64_t ts_ns;            /* host clock of the pose */
    int mode;                  /* enum wmr_mode */
    float imu_hz;              /* IMU samples per second */
    float cam_hz;              /* camera frames per second, 0 when off */
    wmr_vec3 angular_velocity; /* head frame, rad/s */
    wmr_vec3 gyro_bias;
    int resting;               /* headset detected as lying still */
    int worn;                  /* presence sensor: 1, 0, or -1 when unknown */
    float tilt_error_deg;
    float compass_offset_deg;  /* heading drift taken out so far by the visual compass */
    float compass_quality;     /* score of its last match, 0..1 (0 while it is off) */
    float compass_coverage;    /* part of the surroundings it has mapped, 0..1 */
    float temperature;         /* IMU chip, degrees Celsius (approximate: the scale is assumed) */
} wmr_state;

int wmr_rt_init(void);
int wmr_rt_init_flags(unsigned flags);
void wmr_rt_shutdown(void);

/* Latest pose, no extrapolation. Returns 0 while the runtime is tracking. */
int wmr_rt_get_state(wmr_state *out);

/* Starts from the gyro bias of an earlier run (as reported in wmr_state) instead of zero: a headset
 * worn from the start never rests long enough to measure it. */
void wmr_rt_set_gyro_bias(wmr_vec3 bias);

/* Head pose extrapolated to a host time (see wmr_rt_now_ns). */
int wmr_rt_predict(uint64_t host_ns, wmr_pose *head);
uint64_t wmr_rt_now_ns(void);

const char *wmr_rt_config_json(void);
const wmr_calib *wmr_rt_calib(void);

/* Tracking cameras, started on demand. */
int wmr_rt_cameras_enable(int on);
/* Removes the heading drift by watching the surroundings; needs the cameras running and some light. */
void wmr_rt_compass_enable(int on);
/* Test hook: makes the heading drift by that many radians per second, as a poor gyro would. */
void wmr_rt_debug_yaw_drift(double rad_per_s);
/* Copies the latest long-exposure frame (640x480 grey per camera) when it is newer than *frame_id. Returns 1 if copied. */
int wmr_rt_camera_copy(uint8_t *cam0, uint8_t *cam1, uint64_t *frame_id);

#ifdef __cplusplus
}
#endif
