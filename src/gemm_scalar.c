/*
 * gemm_scalar.c - GEMM escalar (C = A x B, float) para E1, E2 y como base de E3.
 *
 * Uso: gemm_scalar <N>        (matrices N x N, 1 <= N <= MATRIX_MAX_DIM)
 *
 * Compilar SIN autovectorizar (-O2 -fno-tree-vectorize), de lo contrario GCC
 * puede usar NEON y la "linea base escalar" dejaria de serlo.
 */
#include <stdio.h>
#include <stdlib.h>

#include "common/args.h"
#include "common/bench.h"
#include "common/gemm.h"

static Status gemm_scalar_kernel(const Matrix *a, const Matrix *b, Matrix *c,
                                 void *ctx)
{
    (void)ctx;
    if (!gemm_shapes_ok(a, b, c))
        return STATUS_ERR_ARG;

    gemm_rows_scalar(a->data, b->data, c->data, 0, a->rows, a->cols, b->cols);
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

    const BenchConfig cfg = { .name = "gemm_scalar", .n = n };
    return bench_run_gemm(&cfg, gemm_scalar_kernel, NULL) == STATUS_OK
               ? EXIT_SUCCESS : EXIT_FAILURE;
}
