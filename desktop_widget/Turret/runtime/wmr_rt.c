/* wmr_rt.c — runtime core: factory calibration, IMU fusion, pose prediction, camera frames. */
#include "wmr_rt.h"
#include "wmr_compass.h"
#include "wmr_device.h"
#include "wmr_fusion.h"

#include <dispatch/dispatch.h>
#include <math.h>
#include <os/lock.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Eye midpoint relative to the neck pivot, head frame (m). */
static const double NECK[3] = {0.0, 0.075, -0.080};

static os_unfair_lock g_lock = OS_UNFAIR_LOCK_INIT;
static wmr_calib g_calib;
static char *g_config_json;
static wmr_fusion g_fusion;
static unsigned g_flags;
static int g_running;
static int64_t g_clock_offset; /* host clock minus sensor clock */
static int g_clock_valid;
static int g_imu_count;
static uint64_t g_imu_window;
static float g_imu_hz;

static os_unfair_lock g_cam_lock = OS_UNFAIR_LOCK_INIT;
static uint8_t g_cam_img[2][WMR_CAM_W * WMR_CAM_H];
static uint64_t g_cam_id;
static int g_cam_count;
static uint64_t g_cam_window;
static float g_cam_hz;
static struct { int exposure, gain, wait; } g_ae[2];

/* Visual compass: a worker matches a camera frame a few times per second, and the heading it finds
 * in excess is taken out of every pose handed out, slowly enough to go unnoticed. */
static wmr_compass *g_compass;
static int g_compass_on;
static pthread_t g_compass_thread;
static dispatch_semaphore_t g_compass_wake;
static struct { uint8_t img[2][WMR_CAM_W * WMR_CAM_H]; double q[4], t; int busy; } g_compass_job;
static int g_compass_skip;
/* Guarded by g_lock. Heading in excess (rad): as measured, and as taken out so far. */
static double g_yaw_target, g_yaw_applied, g_yaw_base;
static double g_compass_quality, g_compass_coverage;
static double g_test_yaw, g_test_rate; /* drift injected for testing */
static int g_temperature_raw;

/* Ry(angle) * q: a turn about the world vertical. */
static void yaw_rotate(double angle, const double q[4], double out[4])
{
    double turn[4] = {0, sin(angle / 2), 0, cos(angle / 2)};
    wmr_quat_mul(turn, q, out);
}

static void imu_cb(const wmr_imu_packet *pkt, void *user)
{
    (void)user;
    double gyro[WMR_IMU_SAMPLES][3], accel[WMR_IMU_SAMPLES][3];
    for (int i = 0; i < WMR_IMU_SAMPLES; i++) {
        double g[3] = {pkt->gyro[i][0], pkt->gyro[i][1], pkt->gyro[i][2]};
        double a[3] = {pkt->accel[i][0], pkt->accel[i][1], pkt->accel[i][2]};
        wmr_calib_imu_apply(&g_calib.gyro, g, gyro[i]);
        wmr_calib_imu_apply(&g_calib.accel, a, accel[i]);
    }
    os_unfair_lock_lock(&g_lock);
    g_temperature_raw = pkt->temperature_raw;
    g_fusion.bias_enabled = wmr_dev_proximity() != 1;
    for (int i = 0; i < WMR_IMU_SAMPLES; i++) wmr_fusion_update(&g_fusion, pkt->ts_ns[i], gyro[i], accel[i]);
    /* Track the smallest observed transport delay; the slow creep follows clock drift. */
    int64_t offset = (int64_t)(pkt->host_ns - pkt->ts_ns[WMR_IMU_SAMPLES - 1]);
    /* A delay that grows by half a second at once is no drift: the headset restarted its clock (replugged).
     * Should it only be a late packet, the next one brings the offset back down. */
    if (!g_clock_valid || offset < g_clock_offset || offset - g_clock_offset > 500000000LL) g_clock_offset = offset;
    else g_clock_offset += 400;
    g_clock_valid = 1;
    /* 2 deg/s at most: a still scene does not seem to move. */
    double dt = WMR_IMU_SAMPLES * 1e-3, step = 0.035 * dt, gap = g_yaw_target - g_yaw_applied;
    g_yaw_applied += fmin(fmax(gap, -step), step);
    g_test_yaw += g_test_rate * dt;
    g_imu_count += WMR_IMU_SAMPLES;
    if (g_imu_window == 0) g_imu_window = pkt->host_ns;
    if (pkt->host_ns - g_imu_window >= 1000000000ULL) {
        g_imu_hz = g_imu_count * 1e9f / (float)(pkt->host_ns - g_imu_window);
        g_imu_count = 0;
        g_imu_window = pkt->host_ns;
    }
    os_unfair_lock_unlock(&g_lock);
}

/* Keeps the long-exposure frames around mid-grey so passthrough stays readable. */
static void auto_exposure(int cam, const uint8_t *img)
{
    if (g_ae[cam].wait > 0) { g_ae[cam].wait--; return; }
    unsigned sum = 0, n = 0;
    for (int y = 4; y < WMR_CAM_H; y += 8)
        for (int x = 4; x < WMR_CAM_W; x += 8) { sum += img[y * WMR_CAM_W + x]; n++; }
    double mean = (double)sum / n, target = 90.0;
    if (fabs(mean - target) < 14.0) return;
    double ratio = fmin(fmax(target / fmax(mean, 2.0), 0.5), 2.0);
    int exposure = g_ae[cam].exposure, gain = g_ae[cam].gain;
    if (ratio > 1.0) {
        if (exposure < 9000) exposure = (int)fmin(exposure * ratio, 9000);
        else gain = (int)fmin(gain * ratio, 255);
    } else {
        if (gain > 64) gain = (int)fmax(gain * ratio, 64);
        else exposure = (int)fmax(exposure * ratio, 60);
    }
    if (exposure == g_ae[cam].exposure && gain == g_ae[cam].gain) return;
    g_ae[cam].exposure = exposure;
    g_ae[cam].gain = gain;
    g_ae[cam].wait = 4; /* the sensor needs about three frames to apply a change */
    wmr_dev_cam_set_exposure(cam, (uint16_t)exposure, (uint16_t)gain);
}

/* Hands a frame to the compass worker, with the orientation the fusion had when it was exposed. */
static void compass_submit(const wmr_cam_frame *f)
{
    os_unfair_lock_lock(&g_lock);
    wmr_fusion fu = g_fusion;
    int64_t offset = g_clock_offset;
    double test_yaw = g_test_yaw;
    int busy = g_compass_job.busy;
    os_unfair_lock_unlock(&g_lock);
    /* The exposure is long: only a slow head gives a sharp frame. */
    double speed = sqrt(fu.w[0] * fu.w[0] + fu.w[1] * fu.w[1] + fu.w[2] * fu.w[2]);
    if (busy || fu.init_count <= 0 || speed > 0.17) return;
    g_compass_skip = 0;
    /* A frame arrives some 20 ms after its exposure. */
    double q[4], dt = (double)((int64_t)f->host_ns - (int64_t)fu.t_ns - offset) * 1e-9 - 0.02;
    wmr_fusion_predict(&fu, dt, q);
    yaw_rotate(test_yaw, q, g_compass_job.q);
    memcpy(g_compass_job.img[0], f->cam[0], sizeof(g_compass_job.img[0]));
    memcpy(g_compass_job.img[1], f->cam[1], sizeof(g_compass_job.img[1]));
    g_compass_job.t = (double)f->host_ns * 1e-9;
    os_unfair_lock_lock(&g_lock);
    g_compass_job.busy = 1;
    os_unfair_lock_unlock(&g_lock);
    dispatch_semaphore_signal(g_compass_wake);
}

static void *compass_main(void *arg)
{
    (void)arg;
    pthread_setname_np("wmr-compass");
    pthread_set_qos_class_self_np(QOS_CLASS_UTILITY, 0);
    double last_match = 0;
    for (;;) {
        dispatch_semaphore_wait(g_compass_wake, DISPATCH_TIME_FOREVER);
        if (!g_compass_on) break;
        int matched = 0;
        double quality = 0, t = g_compass_job.t;
        for (int cam = 0; cam < 2 && cam < g_calib.cam_count; cam++) {
            matched |= wmr_compass_update(g_compass, cam, g_compass_job.img[cam], g_compass_job.q, t);
            quality = fmax(quality, wmr_compass_quality(g_compass));
        }
        if (matched || last_match == 0) last_match = t;
        /* Texture in view that has matched nothing for a minute: the surroundings changed, a new map starts
         * from the heading found so far. In the dark nothing is attempted, and the map is kept. */
        double total = g_yaw_base + wmr_compass_offset(g_compass);
        int stale = !matched && quality > 0 && t - last_match > 60;
        if (stale) {
            wmr_compass_reset(g_compass);
            last_match = t;
        }
        os_unfair_lock_lock(&g_lock);
        if (stale) g_yaw_base = total;
        g_yaw_target = total;
        g_compass_quality = quality;
        g_compass_coverage = wmr_compass_coverage(g_compass);
        g_compass_job.busy = 0;
        os_unfair_lock_unlock(&g_lock);
    }
    return NULL;
}

void wmr_rt_compass_enable(int on)
{
    on = on != 0;
    if (on == g_compass_on || !g_running) return;
    if (on) {
        if (!g_compass) g_compass = wmr_compass_create(&g_calib);
        if (!g_compass) return;
        if (!g_compass_wake) g_compass_wake = dispatch_semaphore_create(0);
        wmr_compass_reset(g_compass);
        os_unfair_lock_lock(&g_lock);
        /* A fresh map starts from what was taken out already: no jump. */
        g_yaw_base = g_yaw_target = g_yaw_applied;
        g_compass_job.busy = 0;
        os_unfair_lock_unlock(&g_lock);
        g_compass_on = 1;
        pthread_create(&g_compass_thread, NULL, compass_main, NULL);
    } else {
        g_compass_on = 0;
        dispatch_semaphore_signal(g_compass_wake);
        pthread_join(g_compass_thread, NULL);
        os_unfair_lock_lock(&g_lock);
        /* What was taken out stays out: the scene must not swing back. */
        g_yaw_target = g_yaw_applied;
        g_compass_quality = g_compass_coverage = 0;
        os_unfair_lock_unlock(&g_lock);
    }
}

void wmr_rt_debug_yaw_drift(double rad_per_s)
{
    os_unfair_lock_lock(&g_lock);
    g_test_rate = rad_per_s;
    os_unfair_lock_unlock(&g_lock);
}

static void cam_cb(const wmr_cam_frame *f, void *user)
{
    (void)user;
    os_unfair_lock_lock(&g_cam_lock);
    g_cam_count++;
    if (g_cam_window == 0) g_cam_window = f->host_ns;
    if (f->host_ns - g_cam_window >= 1000000000ULL) {
        g_cam_hz = g_cam_count * 1e9f / (float)(f->host_ns - g_cam_window);
        g_cam_count = 0;
        g_cam_window = f->host_ns;
    }
    if (f->slam) {
        memcpy(g_cam_img[0], f->cam[0], sizeof(g_cam_img[0]));
        memcpy(g_cam_img[1], f->cam[1], sizeof(g_cam_img[1]));
        g_cam_id++;
    }
    os_unfair_lock_unlock(&g_cam_lock);
    if (f->slam) {
        auto_exposure(0, f->cam[0]);
        auto_exposure(1, f->cam[1]);
        /* Three matches per second are plenty against a drift of a fraction of a degree per second. */
        if (g_compass_on && ++g_compass_skip >= 10) compass_submit(f);
    }
}

static void make_pose(const double q[4], wmr_pose *out)
{
    out->orientation = (wmr_quat){(float)q[0], (float)q[1], (float)q[2], (float)q[3]};
    out->position = (wmr_vec3){0, 0, 0};
    if (g_flags & WMR_RT_NO_NECK_MODEL) return;
    double p[3];
    wmr_quat_rotate(q, NECK, p);
    out->position = (wmr_vec3){(float)(p[0] - NECK[0]), (float)(p[1] - NECK[1]), (float)(p[2] - NECK[2])};
}

int wmr_rt_init(void) { return wmr_rt_init_flags(0); }

int wmr_rt_init_flags(unsigned flags)
{
    uint8_t *cfg = NULL;
    size_t cfg_size = 0;
    int ok = -1;
    for (int attempt = 0; attempt < 3 && ok != 0; attempt++) ok = wmr_dev_read_config(&cfg, &cfg_size);
    if (ok != 0) {
        fprintf(stderr, "[wmr] cannot read the headset configuration (is it plugged in?)\n");
        return -1;
    }
    g_config_json = (char *)cfg;
    if (wmr_calib_parse(g_config_json, &g_calib) != 0) {
        fprintf(stderr, "[wmr] unsupported calibration data\n");
        return -1;
    }
    g_flags = flags;
    wmr_fusion_init(&g_fusion);
    g_clock_valid = 0;
    if (wmr_dev_imu_start(imu_cb, NULL) != 0) {
        fprintf(stderr, "[wmr] cannot open the IMU\n");
        return -1;
    }
    g_running = 1;
    if (flags & WMR_RT_CAMERAS) wmr_rt_cameras_enable(1);
    return 0;
}

void wmr_rt_shutdown(void)
{
    if (!g_running) return;
    wmr_rt_compass_enable(0);
    g_running = 0;
    wmr_dev_cam_stop();
    wmr_dev_imu_stop();
    free(g_config_json);
    g_config_json = NULL;
}

int wmr_rt_get_state(wmr_state *out)
{
    os_unfair_lock_lock(&g_lock);
    wmr_fusion f = g_fusion;
    int64_t offset = g_clock_offset;
    float imu_hz = g_imu_hz;
    double yaw = g_test_yaw - g_yaw_applied, removed = g_yaw_applied, quality = g_compass_quality, coverage = g_compass_coverage;
    os_unfair_lock_unlock(&g_lock);

    memset(out, 0, sizeof(*out));
    int tracking = g_running && wmr_dev_imu_alive() && f.init_count > 0 && f.q[3] == f.q[3];
    double q[4];
    yaw_rotate(yaw, f.q, q);
    make_pose(q, &out->head);
    out->compass_offset_deg = (float)(removed * 180.0 / M_PI);
    out->compass_quality = (float)quality;
    out->compass_coverage = (float)coverage;
    /* Scale of the InvenSense chips these headsets are thought to carry. */
    out->temperature = (float)(g_temperature_raw / 326.8 + 25.0);
    for (int e = 0; e < 2; e++) {
        double w[3];
        wmr_quat_rotate(q, g_calib.eye[e].pos_head, w);
        out->eyes[e].orientation = out->head.orientation;
        out->eyes[e].position = (wmr_vec3){out->head.position.x + (float)w[0], out->head.position.y + (float)w[1],
                                           out->head.position.z + (float)w[2]};
    }
    out->ipd = (float)g_calib.ipd;
    out->ts_ns = f.t_ns + offset;
    out->mode = tracking ? WMR_MODE_3DOF : WMR_MODE_NONE;
    out->imu_hz = imu_hz;
    out->cam_hz = wmr_dev_cam_running() ? g_cam_hz : 0;
    out->angular_velocity = (wmr_vec3){(float)f.w[0], (float)f.w[1], (float)f.w[2]};
    out->gyro_bias = (wmr_vec3){(float)f.bias[0], (float)f.bias[1], (float)f.bias[2]};
    out->resting = f.still;
    out->worn = wmr_dev_proximity();
    out->tilt_error_deg = (float)(f.tilt_error * 180.0 / M_PI);
    return tracking ? 0 : -1;
}

void wmr_rt_set_gyro_bias(wmr_vec3 bias)
{
    os_unfair_lock_lock(&g_lock);
    g_fusion.bias[0] = bias.x;
    g_fusion.bias[1] = bias.y;
    g_fusion.bias[2] = bias.z;
    os_unfair_lock_unlock(&g_lock);
}

uint64_t wmr_rt_now_ns(void) { return wmr_host_now_ns(); }

int wmr_rt_predict(uint64_t host_ns, wmr_pose *head)
{
    os_unfair_lock_lock(&g_lock);
    wmr_fusion f = g_fusion;
    int64_t offset = g_clock_offset;
    int valid = g_clock_valid;
    double yaw = g_test_yaw - g_yaw_applied;
    os_unfair_lock_unlock(&g_lock);
    double raw[4], q[4];
    double dt = valid ? (double)((int64_t)host_ns - (int64_t)f.t_ns - offset) * 1e-9 : 0.0;
    wmr_fusion_predict(&f, dt, raw);
    yaw_rotate(yaw, raw, q);
    make_pose(q, head);
    return g_running && valid ? 0 : -1;
}

const char *wmr_rt_config_json(void) { return g_config_json; }
const wmr_calib *wmr_rt_calib(void) { return &g_calib; }

int wmr_rt_cameras_enable(int on)
{
    if (!on) {
        wmr_dev_cam_stop();
        return 0;
    }
    if (wmr_dev_cam_running()) return 0;
    for (int i = 0; i < 2; i++) {
        g_ae[i].exposure = 6000;
        g_ae[i].gain = 127;
        g_ae[i].wait = 6;
    }
    g_cam_window = 0;
    g_cam_count = 0;
    if (wmr_dev_cam_start(cam_cb, NULL) != 0) {
        fprintf(stderr, "[wmr] cannot start the tracking cameras\n");
        return -1;
    }
    return 0;
}

int wmr_rt_camera_copy(uint8_t *cam0, uint8_t *cam1, uint64_t *frame_id)
{
    int copied = 0;
    os_unfair_lock_lock(&g_cam_lock);
    if (g_cam_id != *frame_id) {
        if (cam0) memcpy(cam0, g_cam_img[0], sizeof(g_cam_img[0]));
        if (cam1) memcpy(cam1, g_cam_img[1], sizeof(g_cam_img[1]));
        *frame_id = g_cam_id;
        copied = 1;
    }
    os_unfair_lock_unlock(&g_cam_lock);
    return copied;
}
