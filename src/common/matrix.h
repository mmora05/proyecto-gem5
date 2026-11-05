/*
 * matrix.h - Matriz densa de float en orden por filas (row-major).
 *
 * El modulo es dueno de la memoria: matrix_create reserva (alineada a 64 B,
 * igual al tamano de linea de cache) y matrix_destroy libera y deja la
 * estructura inutilizable (data = NULL), por lo que llamar a destroy dos
 * veces es seguro.
 */
#ifndef MATRIX_H
#define MATRIX_H

#include <stddef.h>
#include "status.h"

#define MATRIX_ALIGNMENT 64u
#define MATRIX_MAX_DIM   4096u   /* tope defensivo contra tamanos absurdos */

typedef struct {
    size_t rows;
    size_t cols;
    float *data;   /* rows * cols elementos, fila i empieza en data + i*cols */
} Matrix;

Status matrix_create(Matrix *m, size_t rows, size_t cols);
void   matrix_destroy(Matrix *m);

/* Rellenos deterministas: valores multiplos de 0.25 acotados. Asi todas las
 * sumas y productos son exactos en float, sin importar el orden de
 * acumulacion (escalar, SVE o multihilo dan exactamente el mismo C). */
void matrix_fill_pattern_a(Matrix *m);
void matrix_fill_pattern_b(Matrix *m);

#endif /* MATRIX_H */
