/*
 * args.h - Lectura segura de argumentos de linea de comandos.
 */
#ifndef ARGS_H
#define ARGS_H

#include <stddef.h>
#include "status.h"

/* Convierte `text` (solo digitos decimales) a size_t y exige min <= valor <= max.
 * Rechaza NULL, cadena vacia, signos, basura al final y desbordamientos. */
Status args_parse_size(const char *text, size_t min, size_t max, size_t *out);

#endif /* ARGS_H */
