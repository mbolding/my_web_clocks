/* wmr_device.c — Lenovo Explorer hardware access on macOS (hidapi + libusb).
 * Protocol taken from Monado's WMR driver. */
#include "wmr_device.h"
#include "wmr_config_key.h"

#include <hidapi.h>
#include <libusb.h>

#include <mach/mach.h>
#include <mach/mach_time.h>
#include <mach/thread_policy.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define HOLO_VID 0x045e
#define HOLO_PID 0x0659
/* The "QHMD" companion device (presence sensor) carries the ID of the headset's maker. IDs from Monado. */
static const struct { unsigned short vid, pid; const char *name; } COMPANIONS[] = {
    {0x17ef, 0xb801, "Lenovo Explorer"},
    {0x0502, 0xb0d6, "Acer AH101"},
    {0x0502, 0xb0d5, "Acer AH100"},
};

#define WMR_MAGIC 0x2B6F6C44 /* "Dlo+" */
#define CAM_EP_OUT 0x05
#define CAM_EP_IN 0x85
#define CAM_CMD_GAIN 0x80
#define CAM_CMD_ON 0x81
#define CAM_CMD_OFF 0x82
#define CAM_CHUNK 0x6000
#define CAM_CHUNK_HDR 32
#define CAM_FOOTER 26
#define CAM_PAYLOAD (2 * WMR_CAM_W * (WMR_CAM_H + 1))
#define CAM_FRAME_XFER 616538 /* 25 full chunks + header + 2106 + footer */
#define CAM_XFER_SIZE 617472  /* rounded up to the 1024-byte USB3 packet size */

uint64_t wmr_host_now_ns(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW); }

void wmr_thread_realtime(double period_ms)
{
    mach_timebase_info_data_t tb;
    mach_timebase_info(&tb);
    double ms = 1e6 * tb.denom / tb.numer;
    thread_time_constraint_policy_data_t p = {
        .period = (uint32_t)(period_ms * ms),
        .computation = (uint32_t)(period_ms * 0.2 * ms),
        .constraint = (uint32_t)(period_ms * 0.5 * ms),
        .preemptible = 1,
    };
    mach_port_t self = mach_thread_self();
    thread_policy_set(self, THREAD_TIME_CONSTRAINT_POLICY, (thread_policy_t)&p, THREAD_TIME_CONSTRAINT_POLICY_COUNT);
    mach_port_deallocate(mach_task_self(), self);
}

static uint64_t rd64(const uint8_t *p)
{
    uint64_t v = 0;
    for (int i = 0; i < 8; i++) v |= (uint64_t)p[i] << (8 * i);
    return v;
}

/* ---------------- factory config ---------------- */
static int config_cmd_sync(hid_device *holo, uint8_t type, uint8_t *buf, int len)
{
    uint8_t cmd[64] = {0x02, type};
    if (hid_write(holo, cmd, sizeof(cmd)) <= 0) return -1;
    for (int tries = 0; tries < 50; tries++) {
        int n = hid_read_timeout(holo, buf, len, 200);
        if (n < 1) return -1;
        if (buf[0] == 0x02) return n;
    }
    return -1;
}

static int read_config_part(hid_device *holo, uint8_t type, uint8_t *data, int len)
{
    uint8_t buf[64] = {0};
    int size = config_cmd_sync(holo, 0x0b, buf, sizeof(buf));
    if (size != 33 || buf[0] != 0x02) return -1;
    size = config_cmd_sync(holo, type, buf, sizeof(buf));
    if (size != 33 || buf[0] != 0x02) return -1;
    int off = 0;
    for (;;) {
        size = config_cmd_sync(holo, 0x08, buf, sizeof(buf));
        if (size != 33 || (buf[1] != 0x01 && buf[1] != 0x02)) return -1;
        if (buf[1] != 0x01) break;
        if (buf[2] > size - 3 || off + buf[2] > len) return -1;
        memcpy(data + off, buf + 3, buf[2]);
        off += buf[2];
    }
    return off;
}

int wmr_dev_read_config(uint8_t **out_data, size_t *out_size)
{
    hid_device *holo = hid_open(HOLO_VID, HOLO_PID, NULL);
    if (!holo) return -1;
    hid_set_nonblocking(holo, 1);

    uint8_t meta[84] = {0};
    int size = read_config_part(holo, 0x06, meta, sizeof(meta));
    if (size < 2) { hid_close(holo); return -1; }
    int data_size = meta[0] | (meta[1] << 8);
    if (data_size <= 0) { hid_close(holo); return -1; }
    uint8_t *data = calloc(1, data_size + 1);
    if (!data) { hid_close(holo); return -1; }
    size = read_config_part(holo, 0x04, data, data_size);
    hid_close(holo);
    if (size < 8) { free(data); return -1; }

    uint32_t json_start = data[0] | (data[1] << 8) | (data[2] << 16) | ((uint32_t)data[3] << 24);
    uint32_t json_size = data[4] | (data[5] << 8) | (data[6] << 16) | ((uint32_t)data[7] << 24);
    if (json_start >= (uint32_t)size || json_size > (uint32_t)size - json_start || json_size < 3) {
        free(data);
        return -1;
    }
    /* The JSON sits after a 2-byte prefix and is XOR-obfuscated with a fixed key. */
    uint8_t *j = data + json_start + 2;
    size_t n = json_size - 2;
    for (size_t i = 0; i < n; i++) j[i] ^= wmr_config_key[i % sizeof(wmr_config_key)];
    memmove(data, j, n);
    data[n] = 0;
    *out_data = data;
    *out_size = n;
    return 0;
}

/* ---------------- IMU + proximity ---------------- */
static hid_device *g_imu;
static hid_device *g_companion;
static pthread_t g_imu_th;
static volatile int g_imu_run;
static volatile int g_imu_alive;
static volatile int g_proximity = -1;
static wmr_imu_cb g_imu_cb;
static void *g_imu_user;

static void poll_proximity(void)
{
    if (!g_companion) return;
    uint8_t buf[64];
    int n;
    while ((n = hid_read_timeout(g_companion, buf, sizeof(buf), 0)) > 0)
        if (n >= 2 && buf[0] == 0x01) g_proximity = buf[1] ? 1 : 0;
}

static void decode_imu(const uint8_t *buf, wmr_imu_packet *pkt)
{
    const uint8_t *gyro_ts = buf + 1 + 8;     /* after id and 4 temperatures */
    pkt->temperature_raw = (int16_t)(buf[1] | (buf[2] << 8));
    const uint8_t *gyro = gyro_ts + 32;       /* int16 [3][32] */
    const uint8_t *accel = gyro + 192 + 32;   /* int32 [3][4], after 4 accel timestamps */
    for (int i = 0; i < WMR_IMU_SAMPLES; i++) {
        pkt->ts_ns[i] = rd64(gyro_ts + 8 * i) * 100ULL;
        for (int axis = 0; axis < 3; axis++) {
            /* Each sample is the mean of 8 consecutive 8 kHz gyro readings, in mrad/s. */
            int sum = 0;
            for (int j = 0; j < 8; j++) {
                const uint8_t *p = gyro + 2 * (axis * 32 + 8 * i + j);
                sum += (int16_t)(p[0] | (p[1] << 8));
            }
            pkt->gyro[i][axis] = sum * 0.001f * 0.125f;
            const uint8_t *a = accel + 4 * (axis * 4 + i);
            int32_t v = (int32_t)(a[0] | (a[1] << 8) | (a[2] << 16) | ((uint32_t)a[3] << 24));
            pkt->accel[i][axis] = v * 0.001f;
        }
    }
}

static hid_device *companion_open(void)
{
    static int told;
    for (size_t i = 0; i < sizeof(COMPANIONS) / sizeof(COMPANIONS[0]); i++) {
        hid_device *dev = hid_open(COMPANIONS[i].vid, COMPANIONS[i].pid, NULL);
        if (!dev) continue;
        if (!told) fprintf(stderr, "[wmr] presence sensor: %s\n", COMPANIONS[i].name);
        told = 1;
        return dev;
    }
    return NULL;
}

static int imu_open(void)
{
    g_imu = hid_open(HOLO_VID, HOLO_PID, NULL);
    if (!g_imu) return -1;
    hid_set_nonblocking(g_imu, 1);
    uint8_t on[64] = {0x02, 0x07};
    if (hid_write(g_imu, on, sizeof(on)) <= 0) {
        hid_close(g_imu);
        g_imu = NULL;
        return -1;
    }
    if (!g_companion) g_companion = companion_open();
    if (g_companion) hid_set_nonblocking(g_companion, 1);
    return 0;
}

static void imu_close(void)
{
    if (g_imu) hid_close(g_imu);
    if (g_companion) hid_close(g_companion);
    g_imu = NULL;
    g_companion = NULL;
}

static void *imu_thread(void *arg)
{
    (void)arg;
    pthread_setname_np("wmr-imu");
    wmr_thread_realtime(4.0);
    uint64_t last_packet = wmr_host_now_ns();
    while (g_imu_run) {
        /* Unplugged or back from sleep: keep trying to get the stream back. */
        if (!g_imu) {
            if (imu_open() != 0) { usleep(500000); continue; }
            last_packet = wmr_host_now_ns();
        }
        uint8_t buf[512];
        int n = hid_read_timeout(g_imu, buf, sizeof(buf), 100);
        uint64_t now = wmr_host_now_ns();
        if (n < 0 || now - last_packet > 1500000000ULL) {
            g_imu_alive = 0;
            imu_close();
            continue;
        }
        poll_proximity();
        if (n < 345 || buf[0] != 0x01) continue;
        last_packet = now;
        g_imu_alive = 1;
        wmr_imu_packet pkt;
        pkt.host_ns = now;
        decode_imu(buf, &pkt);
        if (g_imu_cb) g_imu_cb(&pkt, g_imu_user);
    }
    return NULL;
}

int wmr_dev_imu_start(wmr_imu_cb cb, void *user)
{
    if (imu_open() != 0) return -1;
    g_imu_cb = cb;
    g_imu_user = user;
    g_imu_run = 1;
    g_imu_alive = 1;
    if (pthread_create(&g_imu_th, NULL, imu_thread, NULL) != 0) {
        imu_close();
        g_imu_run = 0;
        g_imu_alive = 0;
        return -1;
    }
    return 0;
}

int wmr_dev_imu_alive(void) { return g_imu_alive; }

void wmr_dev_imu_stop(void)
{
    if (!g_imu_run) return;
    g_imu_run = 0;
    pthread_join(g_imu_th, NULL);
    imu_close();
    g_imu_alive = 0;
}

int wmr_dev_proximity(void) { return g_proximity; }

/* ---------------- tracking cameras ---------------- */
static libusb_context *g_usb;
static libusb_device_handle *g_cam;
static pthread_t g_cam_th;
static volatile int g_cam_run;
static volatile int g_cam_alive;
static wmr_cam_cb g_cam_cb;
static void *g_cam_user;

static int cam_send(const void *cmd, int len)
{
    int transferred = 0;
    return libusb_bulk_transfer(g_cam, CAM_EP_OUT, (unsigned char *)cmd, len, &transferred, 1000);
}

static int cam_set_active(int on)
{
    struct __attribute__((packed)) { uint32_t magic, len, cmd; } c = {WMR_MAGIC, 12, on ? CAM_CMD_ON : CAM_CMD_OFF};
    return cam_send(&c, sizeof(c));
}

int wmr_dev_cam_set_exposure(int cam, uint16_t exposure, uint16_t gain)
{
    if (!g_cam) return -1;
    struct __attribute__((packed)) {
        uint32_t magic, len;
        uint16_t cmd, camera_id, exposure, gain, camera_id2;
    } c = {WMR_MAGIC, 18, CAM_CMD_GAIN, (uint16_t)cam, exposure, gain, (uint16_t)cam};
    return cam_send(&c, sizeof(c));
}

/* Strips the per-chunk headers: raw transfer -> 1280 x 481 payload (row 0 is metadata). */
static int unpack_frame(const uint8_t *raw, int raw_len, uint8_t *payload)
{
    if (raw_len < CAM_FRAME_XFER) return -1;
    size_t got = 0, off = 0;
    while (got < CAM_PAYLOAD) {
        size_t chunk = CAM_CHUNK - CAM_CHUNK_HDR;
        if (chunk > CAM_PAYLOAD - got) chunk = CAM_PAYLOAD - got;
        if (memcmp(raw + off, "Dlo+", 4) != 0) return -1;
        memcpy(payload + got, raw + off + CAM_CHUNK_HDR, chunk);
        got += chunk;
        off += CAM_CHUNK_HDR + chunk;
    }
    return off + CAM_FOOTER == CAM_FRAME_XFER ? (int)off : -1;
}

static void *cam_thread(void *arg)
{
    (void)arg;
    pthread_setname_np("wmr-cam");
    /* A stream left on by a killed process stalls the endpoint: reset it before starting. */
    cam_set_active(0);
    libusb_clear_halt(g_cam, CAM_EP_IN);
    libusb_clear_halt(g_cam, CAM_EP_OUT);
    usleep(100000);
    cam_set_active(1);
    wmr_dev_cam_set_exposure(0, 6000, 127);
    wmr_dev_cam_set_exposure(1, 6000, 127);

    uint8_t *raw = malloc(CAM_XFER_SIZE);
    uint8_t *payload = malloc(CAM_PAYLOAD);
    uint8_t *img[2] = {malloc(WMR_CAM_W * WMR_CAM_H), malloc(WMR_CAM_W * WMR_CAM_H)};
    while (g_cam_run) {
        int actual = 0;
        int r = libusb_bulk_transfer(g_cam, CAM_EP_IN, raw, CAM_XFER_SIZE, &actual, 2000);
        if (r != 0 && r != LIBUSB_ERROR_TIMEOUT) {
            fprintf(stderr, "[wmr] camera read failed: %s\n", libusb_error_name(r));
            if (r != LIBUSB_ERROR_OVERFLOW) break;
            libusb_clear_halt(g_cam, CAM_EP_IN);
            continue;
        }
        uint64_t host = wmr_host_now_ns();
        int off = unpack_frame(raw, actual, payload);
        if (off < 0) continue;
        const uint8_t *footer = raw + off;
        uint64_t start = rd64(footer) * 100ULL, end = rd64(footer + 8) * 100ULL;
        int frametype = footer[24] | (footer[25] << 8);
        const size_t row = 2 * WMR_CAM_W;
        for (int y = 0; y < WMR_CAM_H; y++) {
            memcpy(img[0] + y * WMR_CAM_W, payload + (y + 1) * row, WMR_CAM_W);
            memcpy(img[1] + y * WMR_CAM_W, payload + (y + 1) * row + WMR_CAM_W, WMR_CAM_W);
        }
        wmr_cam_frame f = {
            .cam = {img[0], img[1]},
            .ts_ns = start + (end - start) / 2,
            .host_ns = host,
            .slam = frametype == 0,
            .exposure = (uint16_t)(payload[6] << 8 | payload[7]),
        };
        if (g_cam_cb) g_cam_cb(&f, g_cam_user);
    }
    g_cam_alive = 0;
    cam_set_active(0);
    free(raw);
    free(payload);
    free(img[0]);
    free(img[1]);
    return NULL;
}

int wmr_dev_cam_start(wmr_cam_cb cb, void *user)
{
    if (g_cam && g_cam_alive) return 0;
    wmr_dev_cam_stop(); /* reaps a stream that died on a USB error */
    if (libusb_init(&g_usb) < 0) return -1;
    g_cam = libusb_open_device_with_vid_pid(g_usb, HOLO_VID, HOLO_PID);
    if (!g_cam || libusb_claim_interface(g_cam, 3) < 0) {
        if (g_cam) libusb_close(g_cam);
        libusb_exit(g_usb);
        g_cam = NULL;
        g_usb = NULL;
        return -1;
    }
    g_cam_cb = cb;
    g_cam_user = user;
    g_cam_run = 1;
    g_cam_alive = 1;
    if (pthread_create(&g_cam_th, NULL, cam_thread, NULL) != 0) {
        g_cam_run = 0;
        g_cam_alive = 0;
        libusb_release_interface(g_cam, 3);
        libusb_close(g_cam);
        libusb_exit(g_usb);
        g_cam = NULL;
        g_usb = NULL;
        return -1;
    }
    return 0;
}

void wmr_dev_cam_stop(void)
{
    if (!g_cam) return;
    g_cam_run = 0;
    pthread_join(g_cam_th, NULL);
    libusb_release_interface(g_cam, 3);
    libusb_close(g_cam);
    libusb_exit(g_usb);
    g_cam = NULL;
    g_usb = NULL;
}

int wmr_dev_cam_running(void) { return g_cam != NULL && g_cam_alive; }
