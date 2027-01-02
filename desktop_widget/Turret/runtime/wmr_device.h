/* wmr_device.h — hardware access: factory config, IMU and proximity (HID), tracking cameras (USB). */
#pragma once
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define WMR_CAM_W 640
#define WMR_CAM_H 480
#define WMR_IMU_SAMPLES 4

typedef struct {
    uint64_t ts_ns[WMR_IMU_SAMPLES];  /* sensor clock */
    float gyro[WMR_IMU_SAMPLES][3];   /* rad/s, raw sensor axes */
    float accel[WMR_IMU_SAMPLES][3];  /* m/s^2, raw sensor axes */
    uint64_t host_ns;                 /* host uptime clock when the packet was read */
    int16_t temperature_raw;          /* of the IMU chip, unscaled */
} wmr_imu_packet;

typedef struct {
    const uint8_t *cam[2];            /* WMR_CAM_W x WMR_CAM_H, 8-bit grey */
    uint64_t ts_ns;                   /* sensor clock, middle of the exposure */
    uint64_t host_ns;
    int slam;                         /* 1 = long exposure frame, 0 = short exposure (controller LEDs) */
    uint16_t exposure;
} wmr_cam_frame;

typedef void (*wmr_imu_cb)(const wmr_imu_packet *pkt, void *user);
typedef void (*wmr_cam_cb)(const wmr_cam_frame *frame, void *user);

/* Host clock shared by every timestamp of the runtime (mach uptime, ns). */
uint64_t wmr_host_now_ns(void);

/* Gives the calling thread real-time scheduling; needed where timers get coalesced. */
void wmr_thread_realtime(double period_ms);

/* Reads the decrypted factory config JSON into a malloc'd, NUL-terminated buffer. Returns 0 on success. */
int wmr_dev_read_config(uint8_t **out_data, size_t *out_size);

/* The IMU thread reopens the device by itself after an unplug or a sleep. */
int wmr_dev_imu_start(wmr_imu_cb cb, void *user);
void wmr_dev_imu_stop(void);
/* 0 while the headset is not answering. */
int wmr_dev_imu_alive(void);

/* Headset presence sensor: 1 worn, 0 not worn, -1 unknown. */
int wmr_dev_proximity(void);

int wmr_dev_cam_start(wmr_cam_cb cb, void *user);
void wmr_dev_cam_stop(void);
int wmr_dev_cam_running(void);

/* Exposure 60..9000, gain 16..255, per camera (0 = HT0, 1 = HT1). */
int wmr_dev_cam_set_exposure(int cam, uint16_t exposure, uint16_t gain);

#ifdef __cplusplus
}
#endif
