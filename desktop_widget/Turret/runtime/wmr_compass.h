/* wmr_compass.h — visual compass: heading drift of the IMU fusion, measured by the tracking cameras.
 * Each camera keeps a panorama of the surroundings about the world vertical; a later frame that lands
 * shifted in azimuth on that panorama tells how far the fusion heading has drifted since.
 * The scene is assumed far away and static. */
#pragma once
#include <stdint.h>

#include "wmr_calib.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct wmr_compass wmr_compass;

wmr_compass *wmr_compass_create(const wmr_calib *calib);
void wmr_compass_destroy(wmr_compass *c);

/* Forgets the map and the offset. */
void wmr_compass_reset(wmr_compass *c);

/* One 640x480 grey frame of camera `cam` (0 or 1) taken at time t (seconds, any monotonic origin) while the fusion
 * reported orientation q (head -> world, never corrected by the caller). Returns 1 when the frame matched the map. */
int wmr_compass_update(wmr_compass *c, int cam, const uint8_t *image, const double q[4], double t);

/* Heading the fusion has in excess, in radians: Ry(-offset) * q is the drift-free orientation. */
double wmr_compass_offset(const wmr_compass *c);

/* Score of the last match, 0..1, and the fraction of the horizon band mapped so far, 0..1. */
double wmr_compass_quality(const wmr_compass *c);
double wmr_compass_coverage(const wmr_compass *c);

#ifdef __cplusplus
}
#endif
