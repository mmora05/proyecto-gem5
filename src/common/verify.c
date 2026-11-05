#include "verify.h"

#include <math.h>
#include <stdio.h>

Status verify_gemm(const Matrix *a, const Matrix *b, const Matrix *c,
                   double tolerance)
{
    if (a == NULL || b == NULL || c == NULL ||
        a->data == NULL || b->data == NULL || c->data == NULL ||
        a->cols != b->rows || c->rows != a->rows || c->cols != b->cols)
        return STATUS_ERR_ARG;

    const size_t m = a->rows, k_dim = a->cols, n = b->cols;

    for (size_t i = 0; i < m; ++i) {
        for (size_t j = 0; j < n; ++j) {
            double ref = 0.0;
            for (size_t k = 0; k < k_dim; ++k)
                ref += (double)a->data[i * k_dim + k] *
                       (double)b->data[k * n + j];

            const double got   = (double)c->data[i * n + j];
            const double scale = fabs(ref) > 1.0 ? fabs(ref) : 1.0;
            if (fabs(got - ref) > tolerance * scale) {
                fprintf(stderr,
                        "verify: C[%zu][%zu] = %.6f, esperado %.6f\n",
                        i, j, got, ref);
                return STATUS_ERR_VERIFY;
            }
        }
    }
    return STATUS_OK;
}
