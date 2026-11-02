/*
 * false_sharing.c - Microbenchmark de falso compartido para E5.
 *
 * Uso: false_sharing <hilos> <pad|nopad> [iteraciones]
 *      (en gem5: -o "4 nopad")
 *
 * Cada hilo incrementa SU PROPIO contador; no hay datos realmente
 * compartidos. La unica diferencia entre las dos disposiciones es la
 * separacion entre contadores:
 *   nopad: contadores contiguos (8 B)  -> varios caen en la misma linea de
 *          cache de 64 B y cada escritura invalida la linea en los demas
 *          nucleos (falso compartido).
 *   pad:   un contador por linea de 64 B -> sin falso compartido.
 */
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "common/args.h"
#include "common/mem.h"
#include "common/roi.h"
#include "common/threads.h"

#define CACHE_LINE_BYTES        64u
#define DEFAULT_ITERATIONS      100000u
#define MAX_ITERATIONS          1000000000u

/* Disposicion de los contadores: se agregan opciones sin tocar el resto. */
typedef struct {
    const char *name;
    size_t      stride_bytes;   /* distancia entre contadores consecutivos */
} CounterLayout;

static const CounterLayout LAYOUTS[] = {
    { "nopad", sizeof(uint64_t) },
    { "pad",   CACHE_LINE_BYTES },
};

static const CounterLayout *find_layout(const char *name)
{
    for (size_t i = 0; i < sizeof LAYOUTS / sizeof LAYOUTS[0]; ++i)
        if (strcmp(name, LAYOUTS[i].name) == 0)
            return &LAYOUTS[i];
    return NULL;
}

typedef struct {
    unsigned char *base;         /* buffer alineado a 64 B */
    size_t         stride_bytes;
    uint64_t       iterations;
} CounterSet;

static volatile uint64_t *counter_at(const CounterSet *cs, unsigned tid)
{
    return (volatile uint64_t *)(cs->base + (size_t)tid * cs->stride_bytes);
}

/* Evidencia de alineacion: informa donde cae cada contador y en cuantas
 * lineas de cache distintas quedan. Se llama ANTES de la ROI. */
static void report_layout(const CounterSet *cs, unsigned nthreads,
                          const CounterLayout *layout)
{
    const uintptr_t base = (uintptr_t)cs->base;
    printf("[false_sharing] layout=%s separacion=%zu B base=0x%" PRIxPTR
           " (base mod %u = %u)\n",
           layout->name, layout->stride_bytes, base, CACHE_LINE_BYTES,
           (unsigned)(base % CACHE_LINE_BYTES));

    unsigned  distinct = 0;
    uintptr_t prev_line = 0;
    for (unsigned t = 0; t < nthreads; ++t) {
        const uintptr_t addr = (uintptr_t)counter_at(cs, t);
        const uintptr_t line = addr / CACHE_LINE_BYTES;
        if (t == 0 || line != prev_line)
            ++distinct;
        prev_line = line;
        printf("  hilo %u: direccion=0x%" PRIxPTR " linea_de_cache=0x%" PRIxPTR "\n",
               t, addr, line);
    }
    printf("  lineas de cache distintas: %u de %u hilos\n", distinct, nthreads);
}

static void counter_worker(unsigned tid, unsigned nthreads, void *arg)
{
    (void)nthreads;
    const CounterSet *cs = (const CounterSet *)arg;
    volatile uint64_t *slot = counter_at(cs, tid);   /* volatile: fuerza la
                                  escritura a memoria en cada iteracion */
    for (uint64_t it = 0; it < cs->iterations; ++it)
        *slot = *slot + 1u;
}

static Status check_counters(const CounterSet *cs, unsigned nthreads)
{
    for (unsigned t = 0; t < nthreads; ++t) {
        if (*counter_at(cs, t) != cs->iterations) {
            fprintf(stderr, "contador %u = %llu, esperado %llu\n", t,
                    (unsigned long long)*counter_at(cs, t),
                    (unsigned long long)cs->iterations);
            return STATUS_ERR_VERIFY;
        }
    }
    return STATUS_OK;
}

static Status run(unsigned nthreads, const CounterLayout *layout,
                  uint64_t iterations)
{
    void *buf = NULL;
    Status st = mem_alloc_aligned_zero(&buf, CACHE_LINE_BYTES, nthreads,
                                       layout->stride_bytes);
    if (st != STATUS_OK)
        return st;

    CounterSet cs = { .base = (unsigned char *)buf,
                      .stride_bytes = layout->stride_bytes,
                      .iterations = iterations };

    report_layout(&cs, nthreads, layout);

    roi_begin();                                   /* ---- inicio ROI ---- */
    st = threads_run(nthreads, counter_worker, &cs);
    roi_end();                                     /* ---- fin ROI ------- */

    if (st == STATUS_OK)
        st = check_counters(&cs, nthreads);

    free(buf);
    return st;
}

int main(int argc, char **argv)
{
    size_t threads = 0, iterations = DEFAULT_ITERATIONS;
    const CounterLayout *layout = NULL;

    const int args_ok =
        (argc == 3 || argc == 4) &&
        args_parse_size(argv[1], 1, THREADS_MAX, &threads) == STATUS_OK &&
        (layout = find_layout(argv[2])) != NULL &&
        (argc == 3 ||
         args_parse_size(argv[3], 1, MAX_ITERATIONS, &iterations) == STATUS_OK);

    if (!args_ok) {
        fprintf(stderr,
                "Uso: %s <hilos> <pad|nopad> [iteraciones]\n"
                "     1 <= hilos <= %u, 1 <= iteraciones <= %u\n",
                argv[0], THREADS_MAX, MAX_ITERATIONS);
        return EXIT_FAILURE;
    }

    const Status st = run((unsigned)threads, layout, (uint64_t)iterations);
    printf("[false_sharing] hilos=%zu layout=%s iteraciones=%zu resultado=%s\n",
           threads, layout->name, iterations,
           st == STATUS_OK ? "CORRECTO" : status_str(st));
    return st == STATUS_OK ? EXIT_SUCCESS : EXIT_FAILURE;
}