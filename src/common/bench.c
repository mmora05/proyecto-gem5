#include "bench.h"

#include <stdio.h>

#include "matrix.h"
#include "roi.h"
#include "verify.h"

#define VERIFY_TOLERANCE 1e-4

Status bench_run_gemm(const BenchConfig *cfg, GemmKernel kernel, void *ctx)
{
    if (cfg == NULL || kernel == NULL || cfg->name == NULL)
        return STATUS_ERR_ARG;

    Matrix a = {0}, b = {0}, c = {0};
    Status st;

    if ((st = matrix_create(&a, cfg->n, cfg->n)) != STATUS_OK) goto cleanup;
    if ((st = matrix_create(&b, cfg->n, cfg->n)) != STATUS_OK) goto cleanup;
    if ((st = matrix_create(&c, cfg->n, cfg->n)) != STATUS_OK) goto cleanup;

    matrix_fill_pattern_a(&a);
    matrix_fill_pattern_b(&b);

    roi_begin();                       /* ---- inicio ROI ---- */
    st = kernel(&a, &b, &c, ctx);
    roi_end();                         /* ---- fin ROI ------- */
    if (st != STATUS_OK)
        goto cleanup;

    st = verify_gemm(&a, &b, &c, VERIFY_TOLERANCE);

cleanup:
    matrix_destroy(&a);
    matrix_destroy(&b);
    matrix_destroy(&c);
    printf("[%s] N=%zu resultado=%s\n", cfg->name, cfg->n,
           st == STATUS_OK ? "CORRECTO" : status_str(st));
    return st;
}
