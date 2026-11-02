/*
 * status.h - Codigos de resultado compartidos por todos los modulos.
 *
 * Ninguna funcion del proyecto llama a exit() ni aborta: devuelve un Status
 * y es main() quien decide como terminar (liberando antes sus recursos).
 */
#ifndef STATUS_H
#define STATUS_H

typedef enum {
    STATUS_OK = 0,
    STATUS_ERR_ARG,     /* argumento invalido o dimensiones inconsistentes */
    STATUS_ERR_MEMORY,  /* fallo de asignacion o desbordamiento de tamano  */
    STATUS_ERR_THREAD,  /* fallo al crear o esperar un hilo                */
    STATUS_ERR_VERIFY   /* el resultado calculado no coincide              */
} Status;

static inline const char *status_str(Status s)
{
    switch (s) {
    case STATUS_OK:         return "OK";
    case STATUS_ERR_ARG:    return "argumento invalido";
    case STATUS_ERR_MEMORY: return "error de memoria";
    case STATUS_ERR_THREAD: return "error de hilos";
    case STATUS_ERR_VERIFY: return "verificacion fallida";
    }
    return "estado desconocido";
}

#endif /* STATUS_H */
