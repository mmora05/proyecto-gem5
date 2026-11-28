#!/usr/bin/env bash
# run_e1.sh - Experimento 1: línea base (TimingSimple, Minor, O3; 1 núcleo).
#
# Propósito: describir SÓLO este experimento; el flujo común vive en lib/.
# Uso:       scripts/run_e1.sh [opciones]      (ver --help)
# Ejemplo:   scripts/run_e1.sh --dry-run -j 2
#            scripts/run_e1.sh --only o3_n128 --verbose
#            scripts/run_e1.sh --sizes 16 --only o3_n16   (prueba de humo)

set -euo pipefail
IFS=$' \t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
E1_METRICS_FILE_ENV="${METRICS_FILE:-}"   # respeta sobreescritura del usuario
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"  # carga logging.sh, checks.sh y runner.sh

readonly EXP_ID="e1"
readonly EXP_TITLE="Línea base: TimingSimple, Minor y O3 (1 núcleo, escalar)"
readonly EXP_DESCRIPTION="Compara los tres modelos de CPU con N=64 y N=128; mide ciclos, IPC/CPI y fallos L1D/L2 dentro de la ROI."

# --- Definición única del barrido y del mapeo etiqueta -> tipo de CPU ---------
readonly -a E1_CPUS=(timing minor o3)
declare -Ar E1_CPU_TYPES=(
    [timing]=TimingSimpleCPU
    [minor]=MinorCPU
    [o3]=O3CPU
)

# E1 usa su propio archivo de métricas (alias por CPU) salvo que se fije METRICS_FILE.
METRICS_FILE="${E1_METRICS_FILE_ENV:-$METRICS_DIR/e1.metrics}"
export METRICS_FILE

# Argumentos que distinguen a E1 de los demás experimentos (patrón de etiqueta,
# esquema de columnas y archivo de métricas). Los consume collect_csv y exp_plot.
E1_PARSER_ARGS=(--metrics "$METRICS_FILE" --label-pattern '{cpu}_n{N}' --metadata-mode e1)
PARSER_EXTRA_ARGS=("${E1_PARSER_ARGS[@]}")

usage() { print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"; }

# --- Hooks del pipeline ------------------------------------------------------

exp_validate() {
    gem5_check_available || return $?
    require_file "$BIN_DIR/gemm_scalar" || return $?
    local key
    for key in "${E1_CPUS[@]}"; do
        gem5_check_cpu_type "${E1_CPU_TYPES[$key]}" || return $?
    done
    if [[ ${E1_TIMEOUT:-0} != 0 ]] && ! command -v timeout >/dev/null 2>&1; then
        log_warn "'timeout' no disponible: E1_TIMEOUT no se aplicará"
    fi
    check_python_plot_deps "$PYTHON_BIN" "$PARSER"
    return 0
}

exp_prepare() {
    local dir="$RESULTS_DIR/e1" pyvers pyinfo
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run] mkdir -p $dir; escribir $dir/environment.txt"
        return 0
    fi
    mkdir -p "$dir"
    pyvers="$("$PYTHON_BIN" -c 'import sys; print(".".join(map(str, sys.version_info[:3])))' 2>/dev/null || printf 'desconocida')"
    pyinfo="$("$PYTHON_BIN" -c 'import pandas, matplotlib; print("pandas=%s matplotlib=%s" % (pandas.__version__, matplotlib.__version__))' 2>/dev/null || printf 'pandas/matplotlib no disponibles')"
    {
        printf '# Entorno de ejecución de E1 (generado automáticamente)\n'
        printf 'fecha=%s\n' "$(date -Is)"
        printf 'host=%s\n' "$(hostname)"
        printf 'gem5_version=%s\n' "$(gem5_version_info)"
        printf 'gem5_mode=%s\n' "${GEM5_ACTIVE_MODE:-${GEM5_MODE}}"
        printf 'gem5_image=%s\n' "${GEM5_DOCKER_IMAGE}"
        printf 'gem5_bin=%s\n' "${GEM5_ACTIVE_BIN:-${GEM5_BIN}}"
        printf 'se_py=%s\n' "${GEM5_ACTIVE_CONFIG:-${GEM5_CONFIG}}"
        printf 'binario=%s\n' "$BIN_DIR/gemm_scalar"
        printf 'caches=l1i=%s l1d=%s l2=%s\n' "$GEM5_L1I_SIZE" "$GEM5_L1D_SIZE" "$GEM5_L2_SIZE"
        printf 'clocks=cpu=%s sys=%s\n' "$GEM5_CPU_CLOCK" "$GEM5_SYS_CLOCK"
        printf 'memoria=%s\n' "$GEM5_MEM_SIZE"
        printf 'timeout_por_corrida=%ss\n' "$E1_TIMEOUT"
        printf 'roi_block_index=%s\n' "$ROI_BLOCK_INDEX"
        printf 'python=%s\n' "$pyvers"
        printf 'librerias=%s\n' "$pyinfo"
    } > "$dir/environment.txt"
    return 0
}

# exp_configurations -> una etiqueta <cpu>_n<N> por línea.
exp_configurations() {
    local cpu n
    local -a sizes=()
    read -r -a sizes <<< "$SIZES"
    for cpu in "${E1_CPUS[@]}"; do
        for n in "${sizes[@]}"; do
            printf '%s_n%s\n' "$cpu" "$n"
        done
    done
}

exp_run_one() {
    local label="${1:-}" cpu="" n="" cpu_type="" out="" started=$SECONDS rc=0 elapsed=0
    if [[ "$label" =~ ^([a-z0-9]+)_n([0-9]+)$ ]]; then
        cpu="${BASH_REMATCH[1]}"
        n="${BASH_REMATCH[2]}"
    else
        log_error "etiqueta E1 inválida: '$label' (esperado <cpu>_n<N>)"
        return 2
    fi
    cpu_type="${E1_CPU_TYPES[$cpu]:-}"
    if [[ -z "$cpu_type" ]]; then
        log_error "CPU desconocida en '$label' (válidas: ${E1_CPUS[*]})"
        return 2
    fi
    out="$RESULTS_DIR/e1/$label"
    GEM5_LOG_FILE="$out/gem5.log" \
    gem5_run "$out" \
        --cpu-type="$cpu_type" \
        --num-cpus=1 \
        --caches --l2cache \
        --l1i_size="$GEM5_L1I_SIZE" --l1d_size="$GEM5_L1D_SIZE" \
        --l2_size="$GEM5_L2_SIZE" \
        --cpu-clock="$GEM5_CPU_CLOCK" --sys-clock="$GEM5_SYS_CLOCK" \
        --mem-size="$GEM5_MEM_SIZE" \
        -c "$BIN_DIR/gemm_scalar" -o "$n" || rc=$?
    elapsed=$((SECONDS - started))
    if (( DRY_RUN == 0 )); then
        mkdir -p "$out"
        printf 'wall_seconds=%s\n' "$elapsed" > "$out/duration.txt"
    fi
    if (( rc != 0 )); then
        log_error "corrida '$label' falló (código $rc) tras ${elapsed}s; ver $out/gem5.log"
        return "$rc"
    fi
    log_info "corrida '$label' completada en ${elapsed}s"
}

# exp_collect - E1 usa collect_csv con sus argumentos de esquema (sin WARN de stub).
exp_collect() {
    collect_csv
}

# exp_plot - E1 SÍ genera gráficos (el default de la plantilla es no-op).
exp_plot() {
    local exp_dir="$RESULTS_DIR/e1" plot_dir
    plot_dir="$exp_dir/plots"
    if deps_message_already_printed; then
        deps_short_warning
        return 0
    fi
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run]$(format_cmd "$PYTHON_BIN" "$PARSER" "$exp_dir" --roi-block "$ROI_BLOCK_INDEX" "${E1_PARSER_ARGS[@]}" --plot --plot-dir "$plot_dir" --plot-format "$PLOT_FORMAT") > /dev/null"
        return 0
    fi
    "$PYTHON_BIN" "$PARSER" "$exp_dir" \
        --roi-block "$ROI_BLOCK_INDEX" "${E1_PARSER_ARGS[@]}" \
        --plot --plot-dir "$plot_dir" --plot-format "$PLOT_FORMAT" > /dev/null
}

# exp_cleanup - E1 no requiere limpieza posterior (sin WARN de stub).
exp_cleanup() {
    return 0
}

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then usage; return 0; fi
    run_experiment_pipeline
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then main "$@"; fi
