#!/usr/bin/env bash
# run_e2.sh - Experimento 2: núcleo superescalar (ancho de emisión y ROB).
#
# Propósito: describir SÓLO este experimento; el flujo común vive en lib/.
# Barrido: W ∈ {1,2,4,8} × ROB ∈ {32,64,192} × N ∈ SIZES (64,128) = 24 corridas.
# Uso:      scripts/run_e2.sh [opciones]      (ver --help)
# Variables propias: E2_WIDTHS, E2_ROBS, E2_TIMEOUT (ver scripts/docu_scripts.md).

set -euo pipefail
IFS=$' \t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
E2_METRICS_FILE_ENV="${METRICS_FILE:-}"   # respeta sobreescritura del usuario
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"  # carga logging.sh, checks.sh y runner.sh

readonly EXP_ID="e2"
readonly EXP_TITLE="Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)"
readonly EXP_DESCRIPTION="Barrido de 12 configuraciones O3 para medir IPC, indicadores de ocupación de IQ/ROB y fallos de predicción en la ROI."

# --- Definición ÚNICA del barrido y de los parámetros ligados al ancho --------
# Anchos y ROB permitidos por la guía; cualquier otro valor se rechaza con código 2.
readonly -a E2_ALLOWED_WIDTHS=(1 2 4 8)
readonly -a E2_ALLOWED_ROBS=(32 64 192)
# `squashWidth` NO se incluye: en esta versión es OptionalParam sin valor por
# defecto (None = squash instantáneo en un ciclo). Se deja fijo y se documenta.
readonly -a E2_WIDTH_PARAMS=(
    fetchWidth decodeWidth renameWidth dispatchWidth
    issueWidth wbWidth commitWidth
)
readonly E2_ROB_PARAM="numROBEntries"
# gem5 v26 con O3 estrecho (W=1, y W=2 con ROB 192) hace panic en el timebuffer
# por defecto (5 slots): "Wire index 6 is outside valid range [-5, +5]".
# Se fija 16 slots para TODAS las configuraciones (constante, no barrido), de modo
# que el único factor que varía sigue siendo ancho × ROB. Verificado con
# w1_rob32_n64 y w1_rob32_n128 (resultado=CORRECTO, sin panic).
readonly -a E2_FIXED_O3_PARAMS=(forwardComSize backComSize)
readonly E2_TIME_BUFFER_SLOTS=16

E2_WIDTHS="${E2_WIDTHS:-1 2 4 8}"
E2_ROBS="${E2_ROBS:-32 64 192}"
E2_TIMEOUT="${E2_TIMEOUT:-900}"           # segundos por corrida; 0 desactiva timeout

# E2 usa su propio archivo de métricas salvo que se fije METRICS_FILE.
METRICS_FILE="${E2_METRICS_FILE_ENV:-$METRICS_DIR/e2.metrics}"
export METRICS_FILE

# El parser tiene registrado el patrón de metadatos de E2; aquí sólo se pide el
# esquema de columnas y el archivo de métricas (mismo contrato que E1).
E2_PARSER_ARGS=(--metrics "$METRICS_FILE" --metadata-mode e2)
PARSER_EXTRA_ARGS=("${E2_PARSER_ARGS[@]}")

usage() { print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"; }

# --- Utilidades del experimento ----------------------------------------------

# e2_split_label <etiqueta> -> fija E2_LABEL_W, E2_LABEL_R, E2_LABEL_N.
e2_split_label() {
    local label="${1:-}"
    if [[ "$label" =~ ^w([0-9]+)_rob([0-9]+)_n([0-9]+)$ ]]; then
        E2_LABEL_W="${BASH_REMATCH[1]}"
        E2_LABEL_R="${BASH_REMATCH[2]}"
        E2_LABEL_N="${BASH_REMATCH[3]}"
        return 0
    fi
    log_error "etiqueta E2 inválida: '$label' (esperado w<W>_rob<R>_n<N>)"
    return 2
}

# e2_in_list <valor> <lista de valores...>
e2_in_list() {
    local wanted="$1" item
    shift
    for item in "$@"; do [[ "$item" == "$wanted" ]] && return 0; done
    return 1
}

# e2_validate_grid - Rechaza anchos/ROBs/tamaños fuera de la guía (código 2).
e2_validate_grid() {
    local -a widths=() robs=() sizes=() w r n
    read -r -a widths <<< "$E2_WIDTHS"
    read -r -a robs <<< "$E2_ROBS"
    read -r -a sizes <<< "$SIZES"
    (( ${#widths[@]} > 0 && ${#robs[@]} > 0 && ${#sizes[@]} > 0 )) || {
        log_error "E2_WIDTHS, E2_ROBS y SIZES no pueden estar vacíos"
        return 2
    }
    for w in "${widths[@]}"; do
        e2_in_list "$w" "${E2_ALLOWED_WIDTHS[@]}" || {
            log_error "E2_WIDTHS contiene un ancho no permitido: '$w' (válidos: ${E2_ALLOWED_WIDTHS[*]})"
            return 2
        }
    done
    for r in "${robs[@]}"; do
        e2_in_list "$r" "${E2_ALLOWED_ROBS[@]}" || {
            log_error "E2_ROBS contiene un ROB no permitido: '$r' (válidos: ${E2_ALLOWED_ROBS[*]})"
            return 2
        }
    done
    for n in "${sizes[@]}"; do
        [[ "$n" =~ ^[1-9][0-9]*$ ]] || {
            log_error "SIZES contiene un N inválido: '$n'"
            return 2
        }
    done
    [[ "$E2_TIMEOUT" =~ ^[0-9]+$ ]] || {
        log_error "E2_TIMEOUT debe ser un entero >= 0: '$E2_TIMEOUT'"
        return 2
    }
    return 0
}

# e2_check_config <config.json> <mode> <width> <rob>
#   mode=names  -> comprueba que TODOS los parámetros existan en esta versión.
#   mode=values -> comprueba, además, que tengan el valor pedido.
# La comprobación usa config.json (fuente de verdad de los parámetros aplicados).
e2_check_config() {
    local config="$1" mode="$2" width="$3" rob="$4"
    if [[ ! -f "$config" ]]; then
        log_error "no se encontró $config (no se puede verificar la configuración O3)"
        return 4
    fi
    if ! "$PYTHON_BIN" - "$config" "$mode" "$width" "$rob" "$E2_TIME_BUFFER_SLOTS" \
        "${E2_WIDTH_PARAMS[@]}" "$E2_ROB_PARAM" "${E2_FIXED_O3_PARAMS[@]}" <<'PY'
import json
import sys

path, mode, width, rob, slots = sys.argv[1:6]
params = sys.argv[6:]
fixed = ("forwardComSize", "backComSize")
try:
    with open(path, encoding="utf-8") as handle:
        cpu = json.load(handle)["system"]["cpu"][0]
except (OSError, ValueError, KeyError, IndexError) as exc:
    print(f"[ERROR] config.json ilegible o sin system.cpu[0]: {path}: {exc}", file=sys.stderr)
    sys.exit(1)

missing = [name for name in params if name not in cpu]
if missing:
    print(f"[ERROR] parámetros O3 inexistentes en esta versión: {', '.join(missing)}", file=sys.stderr)
    sys.exit(1)

if mode == "values":
    expected = {
        name: int(width) for name in params
        if name != "numROBEntries" and name not in fixed
    }
    expected["numROBEntries"] = int(rob)
    for name in fixed:
        expected[name] = int(slots)
    wrong = [
        f"{name}: esperado={value}, obtenido={cpu[name]}"
        for name, value in expected.items()
        if cpu[name] != value
    ]
    if wrong:
        print("[ERROR] parámetros NO aplicados: " + "; ".join(wrong), file=sys.stderr)
        sys.exit(1)
PY
    then
        return 1
    fi
    return 0
}

# --- Hooks del pipeline ------------------------------------------------------

exp_validate() {
    gem5_check_available || return $?
    require_file "$BIN_DIR/gemm_scalar" || return $?
    gem5_check_cpu_type O3CPU || return $?
    e2_validate_grid || return $?
    if [[ "$E2_TIMEOUT" != 0 ]] && ! command -v timeout >/dev/null 2>&1; then
        log_warn "'timeout' no disponible: E2_TIMEOUT no se aplicará"
    fi

    # Sondeo --initialize-only: confirma que los nombres de parámetros existen
    # en la versión de gem5 seleccionada, antes de lanzar las 24 corridas.
    if (( DRY_RUN == 0 )); then
        local probe="$RESULTS_DIR/e2/.param_probe_$$"
        mkdir -p "$probe"
        E1_TIMEOUT="$E2_TIMEOUT" GEM5_LOG_FILE="$probe/gem5.log" \
            gem5_run "$probe" \
                --cpu-type=O3CPU --num-cpus=1 --caches --l2cache \
                -c "$BIN_DIR/gemm_scalar" --initialize-only >/dev/null 2>&1 || {
            log_error "no se pudo inicializar O3CPU para verificar los nombres de parámetros (ver $probe/gem5.log)"
            rm -rf -- "$probe"
            return 4
        }
        if ! e2_check_config "$probe/config.json" names 1 32; then
            rm -rf -- "$probe"
            return 4
        fi
        rm -rf -- "$probe"
    else
        log_info "[dry-run] sondeo --initialize-only para verificar nombres de parámetros O3"
    fi

    check_python_plot_deps "$PYTHON_BIN" "$PARSER"
    return 0
}

exp_prepare() {
    local dir="$RESULTS_DIR/e2" pyvers pyinfo
    local -a widths=() robs=() sizes=()
    read -r -a widths <<< "$E2_WIDTHS"
    read -r -a robs <<< "$E2_ROBS"
    read -r -a sizes <<< "$SIZES"
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run] mkdir -p $dir; escribir $dir/environment.txt"
        return 0
    fi
    mkdir -p "$dir"
    pyvers="$("$PYTHON_BIN" -c 'import sys; print(".".join(map(str, sys.version_info[:3])))' 2>/dev/null || printf 'desconocida')"
    pyinfo="$("$PYTHON_BIN" -c 'import pandas, matplotlib; print("pandas=%s matplotlib=%s" % (pandas.__version__, matplotlib.__version__))' 2>/dev/null || printf 'pandas/matplotlib no disponibles')"
    {
        printf '# Entorno de ejecución de E2 (generado automáticamente)\n'
        printf 'fecha=%s\n' "$(date -Is)"
        printf 'host=%s\n' "$(hostname)"
        printf 'gem5_version=%s\n' "$(gem5_version_info)"
        printf 'gem5_mode=%s\n' "${GEM5_ACTIVE_MODE:-${GEM5_MODE}}"
        printf 'gem5_image=%s\n' "${GEM5_DOCKER_IMAGE}"
        printf 'gem5_bin=%s\n' "${GEM5_ACTIVE_BIN:-${GEM5_BIN}}"
        printf 'se_py=%s\n' "${GEM5_ACTIVE_CONFIG:-${GEM5_CONFIG}}"
        printf 'binario=%s\n' "$BIN_DIR/gemm_scalar"
        printf 'barrido_anchos=%s\n' "${widths[*]}"
        printf 'barrido_robs=%s\n' "${robs[*]}"
        printf 'barrido_sizes=%s\n' "${sizes[*]}"
        printf 'parametros_anchos=%s\n' "${E2_WIDTH_PARAMS[*]}"
        printf 'parametro_rob=%s\n' "$E2_ROB_PARAM"
        printf 'mecanismo_parametros=-P/--param system.cpu[0].<param>=<valor>\n'
        printf 'squashWidth=default(None, squash instantáneo; NO se varía)\n'
        printf 'fijos_igual_que_e1=num-cpus=1 caches l2cache l1i=%s l1d=%s l2=%s cpu-clock=%s sys-clock=%s mem-size=%s\n' \
            "$GEM5_L1I_SIZE" "$GEM5_L1D_SIZE" "$GEM5_L2_SIZE" \
            "$GEM5_CPU_CLOCK" "$GEM5_SYS_CLOCK" "$GEM5_MEM_SIZE"
        printf 'fijos_o3=instQueues[0].numEntries=64 LQEntries=32 SQEntries=32 numPhysIntRegs=256 numPhysFloatRegs=256\n'
        printf 'timebuffer_fijo=forwardComSize=%s backComSize=%s (default 5 provoca panic en W=1/2 con esta versión)\n' "$E2_TIME_BUFFER_SLOTS" "$E2_TIME_BUFFER_SLOTS"
        printf 'timeout_por_corrida=%ss (E2_TIMEOUT)\n' "$E2_TIMEOUT"
        printf 'roi_block_index=%s\n' "$ROI_BLOCK_INDEX"
        printf 'python=%s\n' "$pyvers"
        printf 'librerias=%s\n' "$pyinfo"
    } > "$dir/environment.txt"
    return 0
}

# exp_configurations -> 24 etiquetas w<W>_rob<R>_n<N> (o las filtradas por --only).
exp_configurations() {
    local w r n
    local -a widths=() robs=() sizes=()
    read -r -a widths <<< "$E2_WIDTHS"
    read -r -a robs <<< "$E2_ROBS"
    read -r -a sizes <<< "$SIZES"
    for w in "${widths[@]}"; do
        for r in "${robs[@]}"; do
            for n in "${sizes[@]}"; do
                printf 'w%s_rob%s_n%s\n' "$w" "$r" "$n"
            done
        done
    done
}

# e2_param_args <width> <rob> -> imprime un argumento -P por parámetro.
e2_param_args() {
    local width="$1" rob="$2" param
    for param in "${E2_WIDTH_PARAMS[@]}"; do
        printf -- '-P\n'
        printf 'system.cpu[0].%s=%s\n' "$param" "$width"
    done
    printf -- '-P\n'
    printf 'system.cpu[0].%s=%s\n' "$E2_ROB_PARAM" "$rob"
    for param in "${E2_FIXED_O3_PARAMS[@]}"; do
        printf -- '-P\n'
        printf 'system.cpu[0].%s=%s\n' "$param" "$E2_TIME_BUFFER_SLOTS"
    done
}

exp_run_one() {
    local label="${1:-}" w="" r="" n="" out="" started=$SECONDS rc=0 elapsed=0
    local -a params=() src=()
    e2_split_label "$label" || return $?
    w="$E2_LABEL_W"; r="$E2_LABEL_R"; n="$E2_LABEL_N"
    e2_validate_grid || return $?
    e2_in_list "$w" "${E2_ALLOWED_WIDTHS[@]}" || {
        log_error "ancho '$w' en '$label' no permitido (válidos: ${E2_ALLOWED_WIDTHS[*]})"
        return 2
    }
    e2_in_list "$r" "${E2_ALLOWED_ROBS[@]}" || {
        log_error "ROB '$r' en '$label' no permitido (válidos: ${E2_ALLOWED_ROBS[*]})"
        return 2
    }
    out="$RESULTS_DIR/e2/$label"
    mapfile -t src < <(e2_param_args "$w" "$r")
    params=("${src[@]}")

    # gem5_run aplica E1_TIMEOUT internamente: E2 fija su propio E2_TIMEOUT
    # en el punto de llamada, sin modificar la librería compartida.
    E1_TIMEOUT="$E2_TIMEOUT" GEM5_LOG_FILE="$out/gem5.log" \
        gem5_run "$out" \
            --cpu-type=O3CPU \
            --num-cpus=1 \
            --caches --l2cache \
            --l1i_size="$GEM5_L1I_SIZE" --l1d_size="$GEM5_L1D_SIZE" \
            --l2_size="$GEM5_L2_SIZE" \
            --cpu-clock="$GEM5_CPU_CLOCK" --sys-clock="$GEM5_SYS_CLOCK" \
            --mem-size="$GEM5_MEM_SIZE" \
            "${params[@]}" \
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
    if (( DRY_RUN == 0 )); then
        if ! grep -Fq 'resultado=CORRECTO' "$out/gem5.log"; then
            log_error "corrida '$label': GEMM no verificó resultado=CORRECTO; ver $out/gem5.log"
            return 1
        fi
        if (( $(grep -c 'Begin Simulation Statistics' "$out/stats.txt") < 2 )); then
            log_error "corrida '$label': stats.txt sin bloque ROI + volcado final; ver $out/stats.txt"
            return 1
        fi
        if ! e2_check_config "$out/config.json" values "$w" "$r"; then
            log_error "corrida '$label': los parámetros pedidos NO se aplicaron; ver $out/config.json"
            return 1
        fi
    fi
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run] corrida '$label' (W=$w ROB=$r N=$n; verificación real al ejecutar)"
    else
        log_info "corrida '$label' completada en ${elapsed}s (W=$w ROB=$r N=$n, parámetros verificados)"
    fi
}

exp_collect() {
    collect_csv
}

exp_plot() {
    local exp_dir="$RESULTS_DIR/e2" plot_dir
    plot_dir="$exp_dir/plots"
    if deps_message_already_printed; then
        deps_short_warning
        return 0
    fi
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run]$(format_cmd "$PYTHON_BIN" "$PARSER" "$exp_dir" --roi-block "$ROI_BLOCK_INDEX" "${E2_PARSER_ARGS[@]}" --plot --plot-dir "$plot_dir" --plot-format "$PLOT_FORMAT") > /dev/null"
        return 0
    fi
    "$PYTHON_BIN" "$PARSER" "$exp_dir" \
        --roi-block "$ROI_BLOCK_INDEX" "${E2_PARSER_ARGS[@]}" \
        --plot --plot-dir "$plot_dir" --plot-format "$PLOT_FORMAT" > /dev/null
}

exp_cleanup() {
    return 0
}

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then usage; return 0; fi
    e2_validate_grid || return $?
    if [[ -n "$ONLY_LABEL" ]] && ! exp_configurations | grep -Fxq -- "$ONLY_LABEL"; then
        log_error "configuración E2 desconocida: '$ONLY_LABEL' (use w<W>_rob<R>_n<N>)"
        return 2
    fi
    RESULTS_DIR="$(realpath -m -- "$RESULTS_DIR")"
    run_experiment_pipeline
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then main "$@"; fi
