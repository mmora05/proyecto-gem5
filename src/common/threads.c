#include "threads.h"

#include <pthread.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
typedef struct {
    ThreadWorker fn;
    void        *arg;
    unsigned     tid;
    unsigned     nthreads;
} ThreadSlot;

static void *thread_entry(void *p)
{
    const ThreadSlot *slot = (const ThreadSlot *)p;
    slot->fn(slot->tid, slot->nthreads, slot->arg);
    return NULL;
}

// Status threads_run(unsigned nthreads, ThreadWorker fn, void *arg)
// {
//     if (fn == NULL || nthreads == 0 || nthreads > THREADS_MAX)
//         return STATUS_ERR_ARG;

//     pthread_t  *handles = calloc(nthreads, sizeof *handles);
//     ThreadSlot *slots   = calloc(nthreads, sizeof *slots);
//     if (handles == NULL || slots == NULL) {
//         free(handles);
//         free(slots);
//         return STATUS_ERR_MEMORY;
//     }

//     Status   st      = STATUS_OK;
//     unsigned created = 0;

//     for (unsigned t = 0; t < nthreads; ++t) {
//         slots[t] = (ThreadSlot){ .fn = fn, .arg = arg,
//                                  .tid = t, .nthreads = nthreads };
//         if (pthread_create(&handles[t], NULL, thread_entry, &slots[t]) != 0) {
//             st = STATUS_ERR_THREAD;
//             break;
//         }
//         ++created;
//     }

//     for (unsigned t = 0; t < created; ++t)
//         if (pthread_join(handles[t], NULL) != 0)
//             st = STATUS_ERR_THREAD;

//     free(handles);
//     free(slots);
//     return st;
// }


Status threads_run(unsigned nthreads, ThreadWorker fn, void *arg)
{
    if (fn == NULL || nthreads == 0 || nthreads > THREADS_MAX)
        return STATUS_ERR_ARG;

    if (nthreads == 1) {
        fn(0, 1, arg);
        return STATUS_OK;
    }

    const unsigned worker_count = nthreads - 1;
    pthread_t *handles = calloc(worker_count, sizeof *handles);
    ThreadSlot *slots = calloc(worker_count, sizeof *slots);
    if (handles == NULL || slots == NULL) {
        free(handles);
        free(slots);
        return STATUS_ERR_MEMORY;
    }

    Status st = STATUS_OK;
    unsigned created = 0;

    /* El hilo principal se reserva el tid 0. */
    for (unsigned i = 0; i < worker_count; ++i) {
        const unsigned tid = i + 1;
        slots[i] = (ThreadSlot){
            .fn = fn,
            .arg = arg,
            .tid = tid,
            .nthreads = nthreads,
        };

        const int rc = pthread_create(&handles[i], NULL, thread_entry, &slots[i]);
        if (rc != 0) {
            fprintf(stderr, "pthread_create (tid=%u): %s (%d)\n",
                    tid, strerror(rc), rc);
            st = STATUS_ERR_THREAD;
            break;
        }
        ++created;
    }

    if (st == STATUS_OK)
        fn(0, nthreads, arg);

    /* Esperamos a los hilos creados incluso si falla un lanzamiento. */
    for (unsigned i = 0; i < created; ++i)
        if (pthread_join(handles[i], NULL) != 0)
            st = STATUS_ERR_THREAD;

    free(handles);
    free(slots);
    return st;
}