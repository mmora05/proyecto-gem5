/*
 * mem.h - Asignacion alineada, puesta a cero y con comprobacion de desbordamiento.
 */
#ifndef MEM_H
#define MEM_H

#include <stddef.h>
#include "status.h"

/* Reserva count * elem_size bytes, alineados a `alignment` (potencia de 2,
 * multiplo de sizeof(void *)) e inicializados a cero. Devuelve
 * STATUS_ERR_MEMORY si count * elem_size desborda o si malloc falla.
 * En caso de error *out queda en NULL. Liberar con free(). */
Status mem_alloc_aligned_zero(void **out, size_t alignment,
                              size_t count, size_t elem_size);

#endif /* MEM_H */
