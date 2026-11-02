/*
 * gemm_omp.c - GEMM escalar paralelo por filas para E4.
 *
 * Uso: gemm_omp <N> <hilos>     (en gem5: -o "128 4", hilos = nucleos)
 *
 * Cada hilo calcula un bloque contiguo de filas de C: no hay escrituras
 * compartidas entre hilos (salvo, como mucho, en los bordes de linea de cache).
 *
 * Por defecto lanza los hilos con OpenMP. Si OpenMP falla en modo SE de gem5,
 * compilar con -DGEMM_USE_PTHREADS para usar pthreads (el kernel no cambia).
 */
#include <stdio.h>
#include <stdlib.h>

#include "common/args.h"
#include "common/bench.h"
#include "common/gemm.h"
#include "common/threads.h"

#ifndef GEMM_USE_PTHREADS
#include <omp.h>
#endif

typedef struct {
    unsigned threads;
} OmpContext;

typedef struct {
    const Matrix *a;
    const Matrix *b;
    Matrix       *c;
} GemmJob;

/* Trabajo de un hilo: su bloque de filas. */
static void gemm_worker(unsigned tid, unsigned nthreads, void *arg)
{
    const GemmJob *job = (const GemmJob *)arg;
    size_t begin, end;
    threads_partition(job->a->rows, tid, nthreads, &begin, &end);
    gemm_rows_scalar(job->a->data, job->b->data, job->c->data,
                     begin, end, job->a->cols, job->b->cols);
}

/* Estrategia de lanzamiento: la unica parte que depende de OpenMP/pthreads. */
static Status launch(unsigned nthreads, GemmJob *job)
{
#ifdef GEMM_USE_PTHREADS
    return threads_run(nthreads, gemm_worker, job);
#else
    #pragma omp parallel num_threads(nthreads)
    {
        /* omp puede entregar menos hilos de los pedidos: se reparte entre
         * los que realmente existen, asi ninguna fila queda sin calcular. */
        gemm_worker((unsigned)omp_get_thread_num(),
                    (unsigned)omp_get_num_threads(), job);
    }
    return STATUS_OK;
#endif
}

static Status gemm_parallel_kernel(const Matrix *a, const Matrix *b, Matrix *c,
                                   void *ctx)
{
    const OmpContext *oc = (const OmpContext *)ctx;
    if (oc == NULL || oc->threads == 0 || oc->threads > THREADS_MAX ||
        !gemm_shapes_ok(a, b, c))
        return STATUS_ERR_ARG;

    GemmJob job = { .a = a, .b = b, .c = c };
    return launch(oc->threads, &job);
}

int main(int argc, char **argv)
{
    size_t n = 0, threads = 0;
    if (argc != 3 ||
        args_parse_size(argv[1], 1, MATRIX_MAX_DIM, &n) != STATUS_OK ||
        args_parse_size(argv[2], 1, THREADS_MAX, &threads) != STATUS_OK) {
        fprintf(stderr, "Uso: %s <N> <hilos>   (1 <= N <= %u, 1 <= hilos <= %u)\n",
                argv[0], MATRIX_MAX_DIM, THREADS_MAX);
        return EXIT_FAILURE;
    }

    OmpContext ctx = { .threads = (unsigned)threads };
    printf("[gemm_omp] hilos solicitados = %u\n", ctx.threads);

    const BenchConfig cfg = { .name = "gemm_omp", .n = n };
    return bench_run_gemm(&cfg, gemm_parallel_kernel, &ctx) == STATUS_OK
               ? EXIT_SUCCESS : EXIT_FAILURE;
}
