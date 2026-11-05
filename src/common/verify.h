/*
 * verify.h - Comprobacion del resultado contra una referencia en double.
 */
#ifndef VERIFY_H
#define VERIFY_H

#include "matrix.h"
#include "status.h"

/* Recalcula cada C[i][j] acumulando en double y compara con tolerancia
 * relativa/absoluta. No reserva memoria. Devuelve STATUS_ERR_VERIFY si algun
 * elemento difiere (y lo informa por stderr). */
Status verify_gemm(const Matrix *a, const Matrix *b, const Matrix *c,
                   double tolerance);

#endif /* VERIFY_H */
