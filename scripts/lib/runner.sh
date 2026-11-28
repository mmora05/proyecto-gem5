#!/usr/bin/env bash
# runner.sh - Ejecución de comandos, pool de trabajos y lanzamiento de gem5.
#
# Propósito: abstracción de bajo nivel para los experimentos. Respeta DRY_RUN
# en TODOS los caminos y limita el paralelismo con MAX_JOBS. Los experimentos
# nunca hardcodean binarios ni rutas: usan gem5_run / run_cmd.
#
# gem5_run admite GEM5_MODE=native|docker|auto: en Docker monta el repo en la
# MISMA ruta absoluta y usa --user para no crear archivos como root. La
# resolución del entorno se hace una vez por proceso y el experimento no sabe
# si el simulador corre en el host o en un contenedor (DIP).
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

# Estado resuelto de gem5 (una vez por proceso).
GEM5_ACTIVE_MODE=""
GEM5_ACTIVE_BIN=""
GEM5_ACTIVE_CONFIG=""
GEM5_CPU_TYPES_CACHE=""
declare -a GEM5_CMD_PREFIX=()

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

# run_cmd_to_log <archivo> <orden...> - Redirige stdout Y stderr de una corrida.
run_cmd_to_log() {
    local log="$1"; shift
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run]$(format_cmd "$@") > $(printf '%q' "$log") 2>&1"
        return 0
    fi
    mkdir -p "$(dirname "$log")"
    "$@" > "$log" 2>&1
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
        # Ejecutar el hook: es exp_run_one quien construye (y en dry-run imprime)
        # la orden completa; imprimir sólo "exp_run_one ETIQUETA" sería inútil.
        "$@"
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

# --- Resolución del entorno de gem5 -----------------------------------------

# gem5_try_native - Busca un gem5.opt y un se.py utilizables en el host.
# Silencioso en modo auto; con GEM5_MODE=native informa del motivo del fallo.
gem5_try_native() {
    local quiet="${1:-0}" candidate bin="" cfg=""
    local -a bins=() cfgs=()
    for candidate in \
        "${GEM5_BIN:-}" \
        "${GEM5_ROOT:-}/build/ARM/gem5.opt" \
        "$REPO_ROOT/third_party/gem5/build/ARM/gem5.opt" \
        "/opt/gem5/build/ARM/gem5.opt"; do
        [[ -n "$candidate" && -x "$candidate" ]] && bins+=("$candidate")
    done
    if (( ${#bins[@]} == 0 )); then
        (( quiet )) || log_error "GEM5_MODE=native: no se encontró gem5.opt ejecutable en el host"
        return 4
    fi
    for candidate in \
        "${GEM5_CONFIG:-}" \
        "${GEM5_ROOT:-}/configs/deprecated/example/se.py" \
        "$REPO_ROOT/third_party/gem5/configs/deprecated/example/se.py" \
        "/opt/gem5/configs/deprecated/example/se.py"; do
        [[ -n "$candidate" && -f "$candidate" ]] && cfgs+=("$candidate")
    done
    if (( ${#cfgs[@]} == 0 )); then
        (( quiet )) || log_error "GEM5_MODE=native: no se encontró se.py en el host"
        return 4
    fi
    bin="${bins[0]}"
    cfg="${cfgs[0]}"
    # Si el usuario fijó GEM5_ROOT, preferimos su par binario/config.
    if [[ -n "${GEM5_ROOT:-}" ]]; then
        [[ -x "$GEM5_ROOT/build/ARM/gem5.opt" ]] && bin="$GEM5_ROOT/build/ARM/gem5.opt"
        [[ -f "$GEM5_ROOT/configs/deprecated/example/se.py" ]] && cfg="$GEM5_ROOT/configs/deprecated/example/se.py"
    fi
    GEM5_ACTIVE_MODE=native
    GEM5_ACTIVE_BIN="$bin"
    GEM5_ACTIVE_CONFIG="$cfg"
    GEM5_CMD_PREFIX=()
    return 0
}

# gem5_try_docker - Verifica Docker y que la imagen tenga binario/config.
gem5_try_docker() {
    local quiet="${1:-0}" out rc=0
    if ! command -v docker >/dev/null 2>&1; then
        (( quiet )) || log_error "GEM5_MODE=docker: no se encontró el comando docker"
        return 4
    fi
    if out="$(docker image inspect "$GEM5_DOCKER_IMAGE" --format '{{.Id}}' 2>&1)"; then
        :
    else
        rc=$?
        if [[ "$out" == *"permission denied"* ]]; then
            (( quiet )) || log_error "docker: permission denied. Ejecuta tú: sudo docker image inspect $GEM5_DOCKER_IMAGE"
        else
            (( quiet )) || log_error "imagen Docker no disponible ($GEM5_DOCKER_IMAGE): $out"
        fi
        return "$rc"
    fi
    GEM5_CMD_PREFIX=(docker run --rm --user "$(id -u):$(id -g)" \
        -v "$REPO_ROOT:$REPO_ROOT" -w "$REPO_ROOT" "$GEM5_DOCKER_IMAGE")
    # Comprobación única de rutas dentro de la imagen.
    if ! "${GEM5_CMD_PREFIX[@]}" test -x "$GEM5_BIN" >/dev/null 2>&1; then
        (( quiet )) || log_error "Docker: no existe $GEM5_BIN en $GEM5_DOCKER_IMAGE"
        return 4
    fi
    if ! "${GEM5_CMD_PREFIX[@]}" test -f "$GEM5_CONFIG" >/dev/null 2>&1; then
        (( quiet )) || log_error "Docker: no existe $GEM5_CONFIG en $GEM5_DOCKER_IMAGE"
        return 4
    fi
    GEM5_ACTIVE_MODE=docker
    GEM5_ACTIVE_BIN="$GEM5_BIN"
    GEM5_ACTIVE_CONFIG="$GEM5_CONFIG"
    return 0
}

gem5_resolve_runtime() {
    [[ -n "$GEM5_ACTIVE_MODE" ]] && return 0
    local quiet=0
    case "${GEM5_MODE:-auto}" in
        native)
            gem5_try_native "$quiet" || return $? ;;
        docker)
            gem5_try_docker "$quiet" || return $? ;;
        auto)
            if gem5_try_native 1; then
                log_info "gem5 nativo detectado: $GEM5_ACTIVE_BIN"
            elif gem5_try_docker 1; then
                log_info "gem5 native no disponible; usando Docker ($GEM5_DOCKER_IMAGE)"
            else
                log_error "no hay gem5 utilizable ni en el host ni en Docker ($GEM5_DOCKER_IMAGE)"
                log_error "usa GEM5_MODE=native|docker y GEM5_BIN/GEM5_CONFIG/GEM5_DOCKER_IMAGE"
                return 4
            fi ;;
        *)
            log_error "GEM5_MODE inválido: ${GEM5_MODE} (usa native|docker|auto)"
            return 4 ;;
    esac
    log_debug "gem5: mode=$GEM5_ACTIVE_MODE bin=$GEM5_ACTIVE_BIN config=$GEM5_ACTIVE_CONFIG"
    return 0
}

# gem5_check_available - Validación pública usada por exp_validate.
gem5_check_available() {
    gem5_resolve_runtime || return $?
    return 0
}

# gem5_version_info - "descripcion commit" del gem5 resuelto.
gem5_version_info() {
    gem5_resolve_runtime || return $?
    local root desc sha
    if [[ "$GEM5_ACTIVE_MODE" == docker ]]; then
        root=/opt/gem5
    else
        root="$(dirname "$(dirname "$(dirname "$GEM5_ACTIVE_BIN")")")"
    fi
    # -c safe.directory: dentro de Docker se corre con --user y /opt/gem5 es de root.
    desc="$("${GEM5_CMD_PREFIX[@]}" git -c safe.directory="$root" -C "$root" describe --tags --always 2>/dev/null || printf 'desconocida')"
    sha="$("${GEM5_CMD_PREFIX[@]}" git -c safe.directory="$root" -C "$root" rev-parse HEAD 2>/dev/null || printf 'desconocido')"
    printf '%s %s' "$desc" "$sha"
}

# gem5_list_cpu_types - Salida de --list-cpu-types (cacheada por proceso).
gem5_list_cpu_types() {
    if [[ -n "$GEM5_CPU_TYPES_CACHE" ]]; then
        printf '%s\n' "$GEM5_CPU_TYPES_CACHE"
        return 0
    fi
    (( DRY_RUN == 1 )) && return 0
    gem5_resolve_runtime || return $?
    local out rc=0
    # gem5 abre m5out/stats.txt incluso para --list-cpu-types; m5out/ no se toca,
    # así que se usa un directorio de sondeo dentro de results/.
    local probe_dir="$RESULTS_DIR/.gem5_probe_$$"
    mkdir -p "$probe_dir"
    if out="$("${GEM5_CMD_PREFIX[@]}" "$GEM5_ACTIVE_BIN" -d "$probe_dir" "$GEM5_ACTIVE_CONFIG" --list-cpu-types 2>/dev/null)"; then
        rc=0
    else
        rc=$?
    fi
    rm -rf -- "$probe_dir"
    if (( rc != 0 )); then
        log_error "no se pudo consultar la lista de tipos de CPU de gem5 (código $rc)"
        return 4
    fi
    GEM5_CPU_TYPES_CACHE="$out"
    printf '%s\n' "$out"
    return 0
}

# gem5_check_cpu_type <nombre> - Fallo con 4 si la versión no lo soporta.
gem5_check_cpu_type() {
    local cpu_type="$1" list
    (( DRY_RUN == 1 )) && return 0
    if list="$(gem5_list_cpu_types)"; then :; else return $?; fi
    if grep -qwF -- "$cpu_type" <<< "$list"; then return 0; fi
    log_error "tipo de CPU '$cpu_type' no disponible en esta versión de gem5"
    return 4
}

# resolve_gem5_bin - Elige el ejecutable según GEM5_PROTOCOL (mesi|moesi).
resolve_gem5_bin() {
    local bin="${GEM5_ACTIVE_BIN:-${GEM5_BIN:-}}"
    case "${GEM5_PROTOCOL:-}" in
        mesi)  [[ -n "${GEM5_BIN_MESI:-}" && "$GEM5_BIN_MESI" != "$GEM5_BIN" ]] && bin="$GEM5_BIN_MESI" ;;
        moesi) [[ -n "${GEM5_BIN_MOESI:-}" && "$GEM5_BIN_MOESI" != "$GEM5_BIN" ]] && bin="$GEM5_BIN_MOESI" ;;
    esac
    if [[ -z "$bin" ]]; then
        log_error "GEM5_BIN no configurado (ver scripts/docu_scripts.md)"
        printf '%s' "GEM5_BIN_NO_CONFIGURADO"
    else
        printf '%s' "$bin"
    fi
}

# gem5_run <directorio_salida> [args de gem5...]
# Construye: [docker run ...] [GEM5_PREFIX] GEM5_BIN GEM5_CONFIG -d <dir> args...
# GEM5_LOG_FILE (opcional) redirige stdout+stderr de la corrida a ese archivo.
gem5_run() {
    (( $# >= 1 )) || { log_error "gem5_run requiere directorio de salida"; return 1; }
    local out_dir="$1"; shift
    gem5_resolve_runtime || return $?
    local -a cmd=("${GEM5_CMD_PREFIX[@]}") prefix=()
    if [[ -n "${GEM5_PREFIX:-}" ]]; then
        read -r -a prefix <<< "$GEM5_PREFIX"
        cmd+=("${prefix[@]}")
    fi
    # En gem5 v26, -d DIR es opción del ejecutable y debe ir ANTES de se.py.
    cmd+=("$(resolve_gem5_bin)" -d "$out_dir" "${GEM5_ACTIVE_CONFIG:-$GEM5_CONFIG}" "$@")
    if (( ${E1_TIMEOUT:-0} > 0 )); then
        cmd=(timeout --signal=TERM "$E1_TIMEOUT" "${cmd[@]}")
    fi
    if [[ -n "${GEM5_LOG_FILE:-}" ]]; then
        run_cmd_to_log "$GEM5_LOG_FILE" "${cmd[@]}"
    else
        run_cmd "${cmd[@]}"
    fi
}
