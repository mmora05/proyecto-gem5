/*
 * threads.h - Lanzador de hilos POSIX y reparto de trabajo.
 *
 * Los programas multihilo dependen de ThreadWorker (una funcion por hilo) y
 * no de pthreads directamente, de modo que gemm_omp puede cambiar de OpenMP a
 * pthreads sin tocar el kernel.
 */
#ifndef THREADS_H
#define THREADS_H

#include <stddef.h>
#include "status.h"

#define THREADS_MAX 64u

typedef void (*ThreadWorker)(unsigned tid, unsigned nthreads, void *arg);

/* Ejecuta fn en `nthreads` hilos (tid = 0..nthreads-1) y espera a todos.
 * Si falla la creacion de algun hilo, espera a los ya creados y devuelve
 * STATUS_ERR_THREAD. */
Status threads_run(unsigned nthreads, ThreadWorker fn, void *arg);

/* Reparto equilibrado de `total` elementos: el hilo `tid` recibe
 * [*begin, *end). Los hilos con tid < total % nthreads reciben uno extra. */
static inline void threads_partition(size_t total, unsigned tid,
                                     unsigned nthreads,
                                     size_t *begin, size_t *end)
{
    const size_t base  = total / nthreads;
    const size_t extra = total % nthreads;
    const size_t t     = tid;
    *begin = t * base + (t < extra ? t : extra);
    *end   = *begin + base + (t < extra ? 1u : 0u);
}

#endif /* THREADS_H */
