/*
 * roi.h - Marcadores de la region de interes (ROI).
 *
 * Los programas dependen de esta abstraccion (roi_begin / roi_end) y no de
 * m5ops directamente. Con -DUSE_M5OPS (y libm5.a enlazada) los marcadores
 * reinician y vuelcan las estadisticas de gem5. Sin esa macro son no-ops, de
 * modo que el mismo codigo corre en x86 nativo o en QEMU para validar.
 */
#ifndef ROI_H
#define ROI_H

#ifdef USE_M5OPS
#include <gem5/m5ops.h>

static inline void roi_begin(void) { m5_reset_stats(0, 0); }
static inline void roi_end(void)   { m5_dump_stats(0, 0); }
#else
static inline void roi_begin(void) { }
static inline void roi_end(void)   { }
#endif

#endif /* ROI_H */
