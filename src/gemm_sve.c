/*
 * gemm_sve.c - GEMM vectorizado con ARM SVE (intrinsecos ACLE) para E3.
 *
 * Uso: gemm_sve <N>
 *
 * Mismo orden de bucles (i-k-j) que la version escalar. El bucle interno
 * recorre j de svcntw() en svcntw() elementos, con un predicado que cubre el
 * resto (sin bucle de cola). El codigo no depende de la longitud vectorial
 * (VLA): el mismo binario sirve para VL = 128..1024 bits; el valor lo fija
 * gem5 y se imprime al inicio para dejar constancia en cada corrida.
 *
 * Compilar con -O3 -march=armv8-a+sve.
 */
#include <stdio.h>
#include <stdlib.h>

#include "common/args.h"
#include "common/bench.h"
#include "common/gemm.h"

#if !defined(__ARM_FEATURE_SVE)
#error "gemm_sve.c requiere compilar para AArch64 con SVE (-march=armv8-a+sve)"
#endif
#include <arm_sve.h>

static Status gemm_sve_kernel(const Matrix *a, const Matrix *b, Matrix *c,
                              void *ctx)
{
    (void)ctx;
    if (!gemm_shapes_ok(a, b, c))
        return STATUS_ERR_ARG;

    const size_t m = a->rows, k_dim = a->cols, n = b->cols;
    const size_t step = (size_t)svcntw();           /* floats por registro */

    for (size_t i = 0; i < m; ++i) {
        float *restrict c_row = c->data + i * n;
        memset(c_row, 0, n * sizeof(float));

        for (size_t k = 0; k < k_dim; ++k) {
            const svfloat32_t a_ik = svdup_n_f32(a->data[i * k_dim + k]);
            const float *restrict b_row = b->data + k * n;

            for (size_t j = 0; j < n; j += step) {
                const svbool_t pg = svwhilelt_b32_u64(j, n);
                const svfloat32_t vb = svld1_f32(pg, b_row + j);
                const svfloat32_t vc = svld1_f32(pg, c_row + j);
                svst1_f32(pg, c_row + j, svmla_f32_x(pg, vc, a_ik, vb));
            }
        }
    }
    return STATUS_OK;
}

int main(int argc, char **argv)
{
    size_t n = 0;
    if (argc != 2 ||
        args_parse_size(argv[1], 1, MATRIX_MAX_DIM, &n) != STATUS_OK) {
        fprintf(stderr, "Uso: %s <N>   (1 <= N <= %u)\n",
                argv[0], MATRIX_MAX_DIM);
        return EXIT_FAILURE;
    }

    printf("[gemm_sve] longitud vectorial SVE = %llu bits\n",
           (unsigned long long)svcntb() * 8ull);

    const BenchConfig cfg = { .name = "gemm_sve", .n = n };
    return bench_run_gemm(&cfg, gemm_sve_kernel, NULL) == STATUS_OK
               ? EXIT_SUCCESS : EXIT_FAILURE;
}
