#include "matrix.h"

#include <stdlib.h>

#include "mem.h"

Status matrix_create(Matrix *m, size_t rows, size_t cols)
{
    if (m == NULL)
        return STATUS_ERR_ARG;

    m->rows = 0;
    m->cols = 0;
    m->data = NULL;

    if (rows == 0 || cols == 0 ||
        rows > MATRIX_MAX_DIM || cols > MATRIX_MAX_DIM)
        return STATUS_ERR_ARG;

    void *buf = NULL;
    Status st = mem_alloc_aligned_zero(&buf, MATRIX_ALIGNMENT,
                                       rows * cols, sizeof(float));
    if (st != STATUS_OK)
        return st;

    m->rows = rows;
    m->cols = cols;
    m->data = (float *)buf;
    return STATUS_OK;
}

void matrix_destroy(Matrix *m)
{
    if (m == NULL)
        return;
    free(m->data);
    m->data = NULL;
    m->rows = 0;
    m->cols = 0;
}

void matrix_fill_pattern_a(Matrix *m)
{
    for (size_t i = 0; i < m->rows; ++i)
        for (size_t j = 0; j < m->cols; ++j)
            m->data[i * m->cols + j] = (float)((i * 31u + j * 17u) % 13u) / 4.0f;
}

void matrix_fill_pattern_b(Matrix *m)
{
    for (size_t i = 0; i < m->rows; ++i)
        for (size_t j = 0; j < m->cols; ++j)
            m->data[i * m->cols + j] = (float)((i * 11u + j * 5u) % 7u) / 4.0f;
}
