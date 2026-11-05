#define _POSIX_C_SOURCE 200809L
#include "mem.h"

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

Status mem_alloc_aligned_zero(void **out, size_t alignment,
                              size_t count, size_t elem_size)
{
    if (out == NULL)
        return STATUS_ERR_ARG;
    *out = NULL;

    if (elem_size == 0 || count == 0)
        return STATUS_ERR_ARG;
    if (count > SIZE_MAX / elem_size)          /* count * elem_size desborda */
        return STATUS_ERR_MEMORY;

    void *ptr = NULL;
    if (posix_memalign(&ptr, alignment, count * elem_size) != 0)
        return STATUS_ERR_MEMORY;

    memset(ptr, 0, count * elem_size);
    *out = ptr;
    return STATUS_OK;
}
