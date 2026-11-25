#!/usr/bin/env bash
# checks.sh - Verificaciones de dependencias (comandos, archivos, directorios).
#
# Propósito: responder una sola pregunta por función y devolver 4 si falta algo
# (código de "dependencia/archivo faltante" del contrato de los experimentos).
#
# Uso:  source scripts/lib/config.sh; source scripts/lib/logging.sh
#       source scripts/lib/checks.sh
# Ejemplo:
#   require_command awk || return $?

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    printf 'Error: checks.sh debe sourcearse, no ejecutarse.\n' >&2
    exit 2
fi
if [[ -n "${__PG5_CHECKS_SH:-}" ]]; then return 0; fi
readonly __PG5_CHECKS_SH=1

require_command() {
    local cmd="$1"
    if command -v "$cmd" >/dev/null 2>&1; then return 0; fi
    log_error "falta el comando requerido: $cmd"
    return 4
}

require_file() {
    local path="$1"
    if [[ -f "$path" ]]; then return 0; fi
    log_error "falta el archivo requerido: $path"
    return 4
}

require_dir() {
    local path="$1"
    if [[ -d "$path" ]]; then return 0; fi
    log_error "falta el directorio requerido: $path"
    return 4
}

# check_python_plot_deps <python> <parser>
# Delega SIEMPRE en "$python" "$parser" --check-deps (el mapeo módulo -> paquete
# apt vive sólo en parse_stats.py). Nunca instala nada ni ejecuta sudo.
# - Con DEPS_PREFLIGHT_DONE=1 (maestro ya imprimió el bloque) o en --dry-run:
#   sólo una línea corta.
# - En otro caso: imprime el bloque completo una vez y exporta la variable para
#   que los hijos y los hooks posteriores no lo repitan.
# Devuelve 0: en modo normal la falta de dependencias no rompe el pipeline.
check_python_plot_deps() {
    local python="$1" parser="$2" output rc=0
    if ! command -v "$python" >/dev/null 2>&1; then
        log_warn "intérprete no encontrado: $python (necesario para parse_stats.py)"
        return 0
    fi
    if output="$("$python" "$parser" --check-deps 2>&1)"; then
        return 0
    else
        rc=$?
    fi
    if (( rc != 4 )); then
        log_warn "no se pudo verificar dependencias con $python --check-deps (código $rc)"
        return 0
    fi
    if (( DRY_RUN == 1 )); then
        log_warn "dependencias faltantes (dry-run: ver docu_scripts.md)"
        return 0
    fi
    if deps_message_already_printed; then
        deps_short_warning
        return 0
    fi
    printf '%s\n' "$output" >&2
    export DEPS_PREFLIGHT_DONE=1
    DEPENDENCIES_WARNED=1   # local al proceso: este mismo script ya avisó
    return 0
}

# deps_message_already_printed - Verdadero si el maestro ya mostró el diagnóstico.
deps_message_already_printed() {
    [[ "${DEPS_PREFLIGHT_DONE:-0}" == "1" && "${DRY_RUN:-0}" != "1" ]]
}

# deps_short_warning - Una sola línea corta por proceso (no se repite en hooks).
deps_short_warning() {
    if [[ "${DEPENDENCIES_WARNED:-0}" == "1" ]]; then return 0; fi
    log_warn "dependencias faltantes, ver mensaje inicial / docu_scripts.md"
    DEPENDENCIES_WARNED=1
}

# Verifica que Docker responde con el comando configurado (DOCKER_CMD).
require_docker_access() {
    if "${DOCKER_CMD[@]}" info >/dev/null 2>&1; then
        return 0
    fi
    log_error "No se puede usar Docker sin contraseña (o el servicio no está activo)."
    log_error "Agrega tu usuario al grupo docker: sudo usermod -aG docker \$USER y reinicia la sesión,"
    log_error "o ejecuta con DOCKER_USE_SUDO=1 (pedirá contraseña)."
    return 4
}