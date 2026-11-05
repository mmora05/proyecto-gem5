#include "args.h"

#include <ctype.h>
#include <errno.h>
#include <stdlib.h>

Status args_parse_size(const char *text, size_t min, size_t max, size_t *out)
{
    if (text == NULL || out == NULL || text[0] == '\0')
        return STATUS_ERR_ARG;

    /* strtoull acepta espacios y signos; aqui solo se admiten digitos. */
    for (const char *p = text; *p != '\0'; ++p)
        if (!isdigit((unsigned char)*p))
            return STATUS_ERR_ARG;

    errno = 0;
    char *end = NULL;
    const unsigned long long value = strtoull(text, &end, 10);
    if (errno != 0 || end == text || *end != '\0')
        return STATUS_ERR_ARG;
    if (value < min || value > max)
        return STATUS_ERR_ARG;

    *out = (size_t)value;
    return STATUS_OK;
}
