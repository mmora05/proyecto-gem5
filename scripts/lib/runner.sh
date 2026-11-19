#!/usr/bin/env bash
# runner.sh - Ejecución de comandos, pool de trabajos y lanzamiento de gem5.
#
# Propósito: abstracción de bajo nivel para los experimentos. Respeta DRY_RUN
# en TODOS los caminos y limita el paralelismo con MAX_JOBS. Los experimentos
# nunca hardcodean binarios ni rutas: usan gem5_run / run_cmd.
#
# Uso:  source scripts/lib/config.sh; source scripts/lib/logging.sh
#       source scripts/lib/runner.sh
# Ejemplo:
#   launch_job "o3_n64" exp_run_one "o3_n64"
#   wait_jobs || return $?

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    printf 'Error: runner.sh debe sourcearse, no ejecutarse.\n' >&2
    exit 2
fi
if [[ -n "${__PG5_RUNNER_SH:-}" ]]; then return 0; fi
readonly __PG5_RUNNER_SH=1

# El pool se reinicia al comenzar cada pipeline (varias corridas en un proceso).
JOB_PIDS=()
JOB_LABELS=()
declare -A JOB_STATUS=()
JOB_MAX_RC=0

reset_jobs() {
    JOB_PIDS=()
    JOB_LABELS=()
    JOB_STATUS=()
    JOB_MAX_RC=0
}

# format_cmd - Representación legible y citada de una orden (sólo para logs).
format_cmd() {
    local arg out=""
    for arg in "$@"; do
        out+=" $(printf '%q' "$arg")"
    done
    printf '%s' "$out"
}

# run_cmd <orden...> - Ejecuta o, con DRY_RUN=1, sólo la imprime por stderr.
run_cmd() {
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run]$(format_cmd "$@")"
        return 0
    fi
    log_debug "ejecutando:$(format_cmd "$@")"
    "$@"
}

# run_cmd_to_file <archivo> <orden...> - Igual que run_cmd con stdout redirigido.
# En dry-run NO se crea el archivo (el redireccionador real se omite).
run_cmd_to_file() {
    local output="$1"; shift
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run]$(format_cmd "$@") > $(printf '%q' "$output")"
        return 0
    fi
    mkdir -p "$(dirname "$output")"
    "$@" > "$output"
}

# wait_one_job - Espera el trabajo más antiguo y registra su código de salida.
wait_one_job() {
    (( ${#JOB_PIDS[@]} > 0 )) || return 0
    local pid="${JOB_PIDS[0]}" label="${JOB_LABELS[0]}" rc=0
    JOB_PIDS=("${JOB_PIDS[@]:1}")
    JOB_LABELS=("${JOB_LABELS[@]:1}")
    if wait "$pid"; then
        JOB_STATUS["$label"]=0
    else
        rc=$?
        JOB_STATUS["$label"]="$rc"
        if (( rc > JOB_MAX_RC )); then JOB_MAX_RC=$rc; fi
        log_error "trabajo '$label' falló con código $rc"
    fi
}

# launch_job <etiqueta> <orden...> - Lanza en background; bloquea si el pool está lleno.
launch_job() {
    local label="$1"; shift
    if (( DRY_RUN == 1 )); then
        run_cmd "$@"
        return 0
    fi
    if (( MAX_JOBS < 1 )); then MAX_JOBS=1; fi
    while (( ${#JOB_PIDS[@]} >= MAX_JOBS )); do wait_one_job; done
    log_debug "lanzando trabajo '$label'"
    ( "$@" ) &
    JOB_PIDS+=("$!")
    JOB_LABELS+=("$label")
}

# wait_jobs - Espera todos los trabajos; devuelve el mayor código de error.
wait_jobs() {
    while (( ${#JOB_PIDS[@]} > 0 )); do wait_one_job; done
    return "$JOB_MAX_RC"
}

# resolve_gem5_bin - Elige el ejecutable según GEM5_PROTOCOL (mesi|moesi).
# Nunca inventa una ruta: si no hay configuración, usa un marcador visible.
resolve_gem5_bin() {
    local bin="${GEM5_BIN:-}"
    case "${GEM5_PROTOCOL:-}" in
        mesi)  bin="${GEM5_BIN_MESI:-$bin}" ;;
        moesi) bin="${GEM5_BIN_MOESI:-$bin}" ;;
    esac
    if [[ -z "$bin" ]]; then
        log_warn "GEM5_BIN no configurado (TODO: ver README.md y scripts/env.sh; detalles en scripts/docu_scripts.md)"
        printf '%s' "GEM5_BIN_NO_CONFIGURADO"
    else
        printf '%s' "$bin"
    fi
}

# gem5_run <directorio_salida> [args de gem5...]
# Construye: [GEM5_PREFIX] GEM5_BIN GEM5_CONFIG -d <directorio_salida> args...
gem5_run() {
    (( $# >= 1 )) || { log_error "gem5_run requiere directorio de salida"; return 1; }
    local out_dir="$1"; shift
    local -a cmd=() prefix=()
    if [[ -n "${GEM5_PREFIX:-}" ]]; then
        read -r -a prefix <<< "$GEM5_PREFIX"
        cmd+=("${prefix[@]}")
    fi
    cmd+=("$(resolve_gem5_bin)")
    if [[ -z "${GEM5_CONFIG:-}" ]]; then
        log_warn "GEM5_CONFIG no configurado (TODO: se.py o configs/custom_se.py)"
    else
        cmd+=("$GEM5_CONFIG")
    fi
    cmd+=(-d "$out_dir" "$@")
    run_cmd "${cmd[@]}"
}
