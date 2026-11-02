/*
 * bench.h - Banco de pruebas GEMM: orquesta preparacion, ROI y verificacion.
 *
 * Secuencia (igual a la del enunciado):
 *   init (fuera de ROI) -> roi_begin -> kernel -> roi_end -> check (fuera de ROI)
 */
#ifndef BENCH_H
#define BENCH_H

#include <stddef.h>
#include "gemm.h"
#include "status.h"

typedef struct {
    const char *name;   /* nombre del programa, para el resumen */
    size_t      n;      /* matrices cuadradas n x n             */
} BenchConfig;

/* Ejecuta el kernel y devuelve STATUS_OK si el resultado es correcto.
 * Libera toda la memoria que reserva, tambien en las rutas de error. */
Status bench_run_gemm(const BenchConfig *cfg, GemmKernel kernel, void *ctx);

#endif /* BENCH_H */
