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
// #include <stdio.h>
// #include <stdlib.h>

// #include "common/args.h"
// #include "common/bench.h"
// #include "common/gemm.h"

// #if !defined(__ARM_FEATURE_SVE)
// #error "gemm_sve.c requiere compilar para AArch64 con SVE (-march=armv8-a+sve)"
// #endif
// #include <arm_sve.h>

// static Status gemm_sve_kernel(const Matrix *a, const Matrix *b, Matrix *c,
//                               void *ctx)
// {
//     (void)ctx;
//     if (!gemm_shapes_ok(a, b, c))
//         return STATUS_ERR_ARG;

//     const size_t m = a->rows, k_dim = a->cols, n = b->cols;
//     const size_t step = (size_t)svcntw();           /* floats por registro */

//     for (size_t i = 0; i < m; ++i) {
//         float *restrict c_row = c->data + i * n;
//         memset(c_row, 0, n * sizeof(float));

//         for (size_t k = 0; k < k_dim; ++k) {
//             const svfloat32_t a_ik = svdup_n_f32(a->data[i * k_dim + k]);
//             const float *restrict b_row = b->data + k * n;

//             for (size_t j = 0; j < n; j += step) {
//                 const svbool_t pg = svwhilelt_b32_u64(j, n);
//                 const svfloat32_t vb = svld1_f32(pg, b_row + j);
//                 const svfloat32_t vc = svld1_f32(pg, c_row + j);
//                 svst1_f32(pg, c_row + j, svmla_f32_x(pg, vc, a_ik, vb));
//             }
//         }
//     }
//     return STATUS_OK;
// }

// int main(int argc, char **argv)
// {
//     size_t n = 0;
//     if (argc != 2 ||
//         args_parse_size(argv[1], 1, MATRIX_MAX_DIM, &n) != STATUS_OK) {
//         fprintf(stderr, "Uso: %s <N>   (1 <= N <= %u)\n",
//                 argv[0], MATRIX_MAX_DIM);
//         return EXIT_FAILURE;
//     }

//     printf("[gemm_sve] longitud vectorial SVE = %llu bits\n",
//            (unsigned long long)svcntb() * 8ull);

//     const BenchConfig cfg = { .name = "gemm_sve", .n = n };
//     return bench_run_gemm(&cfg, gemm_sve_kernel, NULL) == STATUS_OK
//                ? EXIT_SUCCESS : EXIT_FAILURE;
// }

/* GEMM por filas con ARM SVE. Uso: gemm_sve <N> [hilos]. */
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>

#include "common/args.h"
#include "common/bench.h"
#include "common/gemm.h"
#include "common/threads.h"

#if !defined(__ARM_FEATURE_SVE)
#error "Compilar para AArch64 con SVE (-march=armv8-a+sve)"
#endif
#include <arm_sve.h>

typedef struct {
    const Matrix *a;
    const Matrix *b;
    Matrix *c;
    size_t expected_lanes;
    atomic_bool vl_mismatch;
} GemmSveJob;

static void gemm_sve_worker(unsigned tid, unsigned nthreads, void *context)
{
    GemmSveJob *job = context;
    const Matrix *a = job->a, *b = job->b;
    Matrix *c = job->c;
    const size_t lanes = svcntw();

    if (lanes != job->expected_lanes) {
        atomic_store_explicit(&job->vl_mismatch, 1, memory_order_relaxed);
        return;
    }

    size_t begin, end;
    threads_partition(a->rows, tid, nthreads, &begin, &end);
    const size_t k_dim = a->cols, n = b->cols;

    for (size_t i = begin; i < end; ++i) {
        float *restrict c_row = c->data + i * n;
        memset(c_row, 0, n * sizeof(float));

        for (size_t k = 0; k < k_dim; ++k) {
            const svfloat32_t a_ik = svdup_n_f32(a->data[i * k_dim + k]);
            const float *restrict b_row = b->data + k * n;

            for (size_t j = 0; j < n; j += lanes) {
                const svbool_t pg = svwhilelt_b32_u64(j, n);
                const svfloat32_t vb = svld1_f32(pg, b_row + j);
                const svfloat32_t vc = svld1_f32(pg, c_row + j);
                svst1_f32(pg, c_row + j, svmla_f32_x(pg, vc, a_ik, vb));
            }
        }
    }
}

static Status gemm_sve_kernel(const Matrix *a, const Matrix *b, Matrix *c,
                              void *context)
{
    if (!gemm_shapes_ok(a, b, c))
        return STATUS_ERR_ARG;

    GemmSveJob job = {
        .a = a,
        .b = b,
        .c = c,
        .expected_lanes = svcntw(),
        .vl_mismatch = 0,
    };
    const unsigned threads = *(const unsigned *)context;
    const Status status = threads_run(threads, gemm_sve_worker, &job);
    if (status != STATUS_OK)
        return status;

    if (atomic_load_explicit(&job.vl_mismatch, memory_order_relaxed)) {
        fprintf(stderr, "[gemm_sve] VL distinto entre hilos\n");
        return STATUS_ERR_THREAD;
    }
    return STATUS_OK;
}

int main(int argc, char **argv)
{
    size_t n = 0, requested_threads = 1;
    if ((argc != 2 && argc != 3) ||
        args_parse_size(argv[1], 1, MATRIX_MAX_DIM, &n) != STATUS_OK ||
        (argc == 3 &&
         args_parse_size(argv[2], 1, THREADS_MAX, &requested_threads) != STATUS_OK)) {
        fprintf(stderr, "Uso: %s <N> [hilos]\n", argv[0]);
        return EXIT_FAILURE;
    }

    unsigned threads = (unsigned)requested_threads;
    printf("[gemm_sve] longitud vectorial SVE = %llu bits\n",
           (unsigned long long)svcntb() * 8ull);
    printf("[gemm_sve] hilos solicitados = %u\n", threads);

    const BenchConfig cfg = { .name = "gemm_sve", .n = n };
    return bench_run_gemm(&cfg, gemm_sve_kernel, &threads) == STATUS_OK
               ? EXIT_SUCCESS : EXIT_FAILURE;
}