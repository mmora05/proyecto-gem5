#!/usr/bin/env bash
# logging.sh - Funciones de registro: todo va a STDERR y los colores sólo con TTY.
#
# Propósito: centralizar el formato de mensajes. No decide qué se registra,
# solo cómo se muestra (responsabilidad única).
#
# Uso:  source scripts/lib/logging.sh
# Ejemplo:
#   log_info "iniciando"; log_warn "sin implementar"; log_debug "x=$x"

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    printf 'Error: logging.sh debe sourcearse, no ejecutarse.\n' >&2
    exit 2
fi
if [[ -n "${__PG5_LOGGING_SH:-}" ]]; then return 0; fi
readonly __PG5_LOGGING_SH=1

#Devuelve la secuencia de color sólo si stderr es un terminal y NO_COLOR está vacío.
_log_color() {
    local code="$1"
    if [[ -t 2 && -z "${NO_COLOR:-}" ]]; then
        printf '\033[%sm' "$code"
    fi
}

_log_line() {
    local level="$1" color="$2"; shift 2
    printf '%s[%s]%s %s\n' "$(_log_color "$color")" "$level" \
        "$(_log_color 0)" "$*" >&2
}

log_info()  { _log_line INFO 32 "$@"; }
log_warn()  { _log_line WARN 33 "$@"; }
log_error() { _log_line ERROR 31 "$@"; }

# log_debug sólo emite cuando VERBOSE=1.
log_debug() {
    (( VERBOSE == 1 )) || return 0
    _log_line DEBUG 36 "$@"
}
