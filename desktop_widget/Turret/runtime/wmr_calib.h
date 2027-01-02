/* wmr_calib.h — factory calibration of a WMR headset, parsed from its JSON blob.
 *
 * Frames: "eye"/"cam" use WMR axes (x right, y down, z forward), "head" uses
 * OpenXR axes (x right, y up, z backward) centred between the eyes.
 * Matrices are 3x3 row-major and map column vectors: v_dst = M * v_src. */
#pragma once

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    int display_w, display_h;      /* full panel, both eyes */
    double affine[9];              /* view-plane tangents -> undistorted panel pixels */
    double inv_affine[9];
    double center[3][2];           /* distortion centre per colour channel (R, G, B) */
    double k[3][3];                /* radial polynomial per colour channel */
    double visible_center[2];
    double visible_radius;         /* panel pixels */
    double rot[9], trans[3];       /* HT0 camera -> eye */
    double R_head_eye[9];
    double pos_head[3];
    double tan_min[2], tan_max[2]; /* field of view on the view plane (x right, y down) */
} wmr_eye_calib;

typedef struct {
    double rot[9], trans[3];       /* HT0 camera -> sensor */
    double mix[9];
    double bias[3];
    double R_head_sensor[9];
} wmr_imu_calib;

typedef struct {
    int w, h;
    double fx, fy, cx, cy;         /* pixels */
    double k[6], p1, p2, codx, cody, metric_radius;
    double rot[9], trans[3];       /* HT0 camera -> this camera */
    double R_head_cam[9];
    double pos_head[3];
} wmr_cam_calib;

typedef struct {
    wmr_eye_calib eye[2];          /* 0 = left, 1 = right */
    wmr_imu_calib gyro, accel;
    wmr_cam_calib cam[2];          /* head tracking cameras HT0 (left), HT1 (right) */
    int cam_count;
    double ipd;
} wmr_calib;

/* Returns 0 on success. */
int wmr_calib_parse(const char *json, wmr_calib *out);

/* Panel pixel -> tangent coordinates on the eye's view plane, for one colour channel. */
void wmr_calib_pixel_to_tan(const wmr_eye_calib *e, int channel, double px, double py, double tan_xy[2]);

/* Inverse of wmr_calib_pixel_to_tan. Returns 0 when the solver converged. */
int wmr_calib_tan_to_pixel(const wmr_eye_calib *e, int channel, double tx, double ty, double pix[2]);

/* Ray in the camera frame -> pixel. Returns 0 when the ray is inside the calibrated field. */
int wmr_calib_cam_project(const wmr_cam_calib *c, const double ray[3], double pix[2]);

/* Raw sensor sample -> calibrated sample in the head frame. */
void wmr_calib_imu_apply(const wmr_imu_calib *s, const double raw[3], double out_head[3]);

#ifdef __cplusplus
}
#endif
