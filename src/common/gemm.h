/*
 * gemm.h - Contrato comun de los kernels GEMM (C = A x B, float).
 *
 * - GemmKernel es la interfaz que implementa cada variante (escalar, SVE,
 *   multihilo). El banco de pruebas depende solo de esta interfaz.
 * - Un kernel SOBRESCRIBE C (no acumula sobre su contenido previo).
 * - Todas las variantes usan el mismo orden de bucles (i-k-j), para que las
 *   comparaciones entre ellas midan la microarquitectura y no la cache.
 */
#ifndef GEMM_H
#define GEMM_H

#include <stdbool.h>
#include <stddef.h>
#include <string.h>

#include "matrix.h"
#include "status.h"

typedef Status (*GemmKernel)(const Matrix *a, const Matrix *b, Matrix *c,
                             void *ctx);

/* Valida que (M x K) * (K x N) = (M x N) y que los punteros sean validos. */
static inline bool gemm_shapes_ok(const Matrix *a, const Matrix *b,
                                  const Matrix *c)
{
    return a != NULL && b != NULL && c != NULL &&
           a->data != NULL && b->data != NULL && c->data != NULL &&
           a->cols == b->rows && c->rows == a->rows && c->cols == b->cols;
}

/*
 * Nucleo escalar para las filas [row_begin, row_end) de C.
 * Es la unica implementacion escalar del proyecto: la reutilizan
 * gemm_scalar y gemm_omp (principio DRY). Precondicion: gemm_shapes_ok()
 * y row_end <= filas de A.
 */
static inline void gemm_rows_scalar(const float *restrict a,
                                    const float *restrict b,
                                    float *restrict c,
                                    size_t row_begin, size_t row_end,
                                    size_t k_dim, size_t n_dim)
{
    for (size_t i = row_begin; i < row_end; ++i) {
        float *c_row = c + i * n_dim;
        memset(c_row, 0, n_dim * sizeof(float));
        for (size_t k = 0; k < k_dim; ++k) {
            const float a_ik = a[i * k_dim + k];
            const float *b_row = b + k * n_dim;
            for (size_t j = 0; j < n_dim; ++j)
                c_row[j] += a_ik * b_row[j];
        }
    }
}

#endif /* GEMM_H */
