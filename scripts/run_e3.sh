#!/usr/bin/env bash
# run_e3.sh - Experimento 3: extensiones vectoriales SVE (escalar vs. SVE).
#
# Propósito: describir SÓLO este experimento; el flujo común vive en lib/.
# Barrido: {scalar} ∪ {sve × VL ∈ E3_VLS} × N ∈ SIZES
#          = (1 + 4) × 2 = 10 corridas con los valores por defecto.
# Etiquetas: scalar_n<N>, sve_vl<VL>_n<N>   (p.ej. scalar_n64, sve_vl512_n128).
# Uso:       scripts/run_e3.sh [opciones]      (ver --help)
# Ejemplos:
#   scripts/run_e3.sh --sizes 16                    # humo: 5 corridas cortas
#   scripts/run_e3.sh --sizes 16 --only sve_vl1024_n16
#   E3_VLS="128 256 512 768 1024" scripts/run_e3.sh  # incluye VL no potencia de 2
#   scripts/run_e3.sh --skip-run                    # reparsea sin simular
#
# Variables propias: E3_VLS, E3_WIDTH, E3_ROB, E3_TIMEOUT.
#
# Núcleo: el MISMO O3 para la variante escalar y la SVE (ancho E3_WIDTH=2,
# ROB E3_ROB=192), igual que E4 y que la corrida w2_rob192 de E2. Así el único
# factor que cambia entre corridas es el código (escalar/SVE) y la VL, y el
# escalar de E3 debe reproducir los ciclos de E2 w2_rob192 (el parser lo avisa).
#
# VL: gem5 v26 la fija con system.cpu[0].isa[0].sve_vl_se en múltiplos de
# 128 bits (1 = 128 ... 8 = 1024). Nombre verificado en config.json de E2
# (valor por defecto 1) y FEAT_SVE presente en isa.release_se. Cada corrida
# confirma además que gemm_sve imprimió la VL pedida.

set -euo pipefail
IFS=$' \t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
E3_METRICS_FILE_ENV="${METRICS_FILE:-}"   # respeta sobreescritura del usuario
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"  # carga logging, checks y runner

readonly EXP_ID="e3"
readonly EXP_TITLE="Vectorial: escalar vs. SVE con VL de 128 a 1024 bits (N=64,128)"
readonly EXP_DESCRIPTION="Compara instrucciones, ciclos y speedup del GEMM escalar frente a gemm_sve para varias longitudes vectoriales, en el mismo núcleo O3."

# --- Definición ÚNICA del barrido ---------------------------------------------
readonly E3_VL_PARAM="sve_vl_se"                  # en system.cpu[0].isa[0]
# Mismos parámetros de ancho que E2 (ver run_e2.sh) y mismo arreglo del
# timebuffer: con W=2 y ROB 192 el default (5 slots) hace panic en gem5 v26.
readonly -a E3_WIDTH_PARAMS=(
    fetchWidth decodeWidth renameWidth dispatchWidth
    issueWidth wbWidth commitWidth
)
readonly E3_ROB_PARAM="numROBEntries"
readonly -a E3_FIXED_O3_PARAMS=(forwardComSize backComSize)
readonly E3_TIME_BUFFER_SLOTS=16

E3_VLS="${E3_VLS:-128 256 512 1024}"
E3_WIDTH="${E3_WIDTH:-2}"
E3_ROB="${E3_ROB:-192}"
E3_TIMEOUT="${E3_TIMEOUT:-900}"           # segundos por corrida; 0 desactiva timeout

METRICS_FILE="${E3_METRICS_FILE_ENV:-$METRICS_DIR/e3.metrics}"
export METRICS_FILE

E3_PARSER_ARGS=(--metrics "$METRICS_FILE" --metadata-mode e3)
PARSER_EXTRA_ARGS=("${E3_PARSER_ARGS[@]}")

usage() {
    print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"
    cat <<EOF

Variables de entorno propias de E3:
  E3_VLS      Longitudes vectoriales en bits, múltiplos de 128 (default: "$E3_VLS")
  E3_WIDTH    Ancho del O3 para TODAS las corridas (default: $E3_WIDTH)
  E3_ROB      Entradas del ROB (default: $E3_ROB)
  E3_TIMEOUT  Segundos por corrida, 0 = sin límite (default: $E3_TIMEOUT)
EOF
}

# --- Utilidades del experimento ----------------------------------------------

# e3_split_label <etiqueta> -> fija E3_LABEL_VARIANT, E3_LABEL_VL (vacío en escalar), E3_LABEL_N.
e3_split_label() {
    local label="${1:-}"
    if [[ "$label" =~ ^scalar_n([0-9]+)$ ]]; then
        E3_LABEL_VARIANT="scalar"; E3_LABEL_VL=""; E3_LABEL_N="${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ "$label" =~ ^sve_vl([0-9]+)_n([0-9]+)$ ]]; then
        E3_LABEL_VARIANT="sve"; E3_LABEL_VL="${BASH_REMATCH[1]}"; E3_LABEL_N="${BASH_REMATCH[2]}"
        return 0
    fi
    log_error "etiqueta E3 inválida: '$label' (esperado scalar_n<N> o sve_vl<VL>_n<N>)"
    return 2
}

# e3_validate_grid - Rechaza VL/anchos/tamaños inválidos (código 2).
e3_validate_grid() {
    local -a vls=() sizes=() ; local vl n
    read -r -a vls <<< "$E3_VLS"
    read -r -a sizes <<< "$SIZES"
    (( ${#vls[@]} > 0 && ${#sizes[@]} > 0 )) || {
        log_error "E3_VLS y SIZES no pueden estar vacíos"
        return 2
    }
    for vl in "${vls[@]}"; do
        if ! [[ "$vl" =~ ^[1-9][0-9]*$ ]] || (( vl % 128 != 0 || vl > 2048 )); then
            log_error "E3_VLS contiene una VL inválida: '$vl' (múltiplo de 128, máximo 2048)"
            return 2
        fi
    done
    for n in "${sizes[@]}"; do
        [[ "$n" =~ ^[1-9][0-9]*$ ]] || { log_error "SIZES contiene un N inválido: '$n'"; return 2; }
    done
    [[ "$E3_WIDTH" =~ ^(1|2|4|8)$ ]] || { log_error "E3_WIDTH debe ser 1, 2, 4 u 8: '$E3_WIDTH'"; return 2; }
    [[ "$E3_ROB" =~ ^[1-9][0-9]*$ ]] || { log_error "E3_ROB debe ser un entero > 0: '$E3_ROB'"; return 2; }
    [[ "$E3_TIMEOUT" =~ ^[0-9]+$ ]] || { log_error "E3_TIMEOUT debe ser un entero >= 0: '$E3_TIMEOUT'"; return 2; }
    return 0
}

# e3_check_config <config.json> <mode> <vq|"">
#   mode=names  -> el parámetro de VL y los del O3 existen en esta versión.
#   mode=values -> además tienen el valor pedido (vq vacío = no se comprueba la VL).
# config.json es la fuente de verdad de los parámetros aplicados.
e3_check_config() {
    local config="$1" mode="$2" vq="${3:-}"
    if [[ ! -f "$config" ]]; then
        log_error "no se encontró $config (no se puede verificar la configuración)"
        return 4
    fi
    "$PYTHON_BIN" - "$config" "$mode" "$vq" "$E3_VL_PARAM" "$E3_WIDTH" "$E3_ROB" \
        "$E3_TIME_BUFFER_SLOTS" "${E3_WIDTH_PARAMS[@]}" <<'PY'
import json
import sys

path, mode, vq, vl_param, width, rob, slots = sys.argv[1:8]
width_params = sys.argv[8:]
try:
    with open(path, encoding="utf-8") as handle:
        cpu = json.load(handle)["system"]["cpu"][0]
    isa = cpu["isa"][0]
except (OSError, ValueError, KeyError, IndexError, TypeError) as exc:
    print(f"[ERROR] config.json ilegible o sin system.cpu[0].isa[0]: {path}: {exc}", file=sys.stderr)
    sys.exit(1)

missing = [n for n in width_params + ["numROBEntries", "forwardComSize", "backComSize"] if n not in cpu]
if vl_param not in isa:
    missing.append(f"isa[0].{vl_param}")
if missing:
    print(f"[ERROR] parámetros inexistentes en esta versión: {', '.join(missing)}", file=sys.stderr)
    sys.exit(1)

if mode == "values":
    expected = {n: int(width) for n in width_params}
    expected.update(numROBEntries=int(rob), forwardComSize=int(slots), backComSize=int(slots))
    wrong = [f"{n}: esperado={v}, obtenido={cpu[n]}" for n, v in expected.items() if cpu[n] != v]
    if vq and int(isa[vl_param]) != int(vq):
        wrong.append(f"isa[0].{vl_param}: esperado={vq}, obtenido={isa[vl_param]}")
    if wrong:
        print("[ERROR] parámetros NO aplicados: " + "; ".join(wrong), file=sys.stderr)
        sys.exit(1)
PY
}

# e3_param_args <vq|""> -> un argumento -P por parámetro (núcleo + VL si aplica).
e3_param_args() {
    local vq="${1:-}" param
    for param in "${E3_WIDTH_PARAMS[@]}"; do
        printf -- '-P\nsystem.cpu[0].%s=%s\n' "$param" "$E3_WIDTH"
    done
    printf -- '-P\nsystem.cpu[0].%s=%s\n' "$E3_ROB_PARAM" "$E3_ROB"
    for param in "${E3_FIXED_O3_PARAMS[@]}"; do
        printf -- '-P\nsystem.cpu[0].%s=%s\n' "$param" "$E3_TIME_BUFFER_SLOTS"
    done
    if [[ -n "$vq" ]]; then
        printf -- '-P\nsystem.cpu[0].isa[0].%s=%s\n' "$E3_VL_PARAM" "$vq"
    fi
}

# --- Hooks del pipeline ------------------------------------------------------

exp_validate() {
    gem5_check_available || return $?
    require_file "$BIN_DIR/gemm_scalar" || return $?
    require_file "$BIN_DIR/gemm_sve" || return $?
    gem5_check_cpu_type O3CPU || return $?
    e3_validate_grid || return $?
    if [[ "$E3_TIMEOUT" != 0 ]] && ! command -v timeout >/dev/null 2>&1; then
        log_warn "'timeout' no disponible: E3_TIMEOUT no se aplicará"
    fi

    # Sondeo --initialize-only con VL=256: confirma que sve_vl_se existe y se
    # aplica en esta versión antes de lanzar el barrido completo.
    if (( DRY_RUN == 0 )); then
        local probe="$RESULTS_DIR/e3/.param_probe_$$"
        local -a params=()
        mkdir -p "$probe"
        mapfile -t params < <(e3_param_args 2)
        E1_TIMEOUT="$E3_TIMEOUT" GEM5_LOG_FILE="$probe/gem5.log" \
            gem5_run "$probe" \
                --cpu-type=O3CPU --num-cpus=1 --caches --l2cache \
                "${params[@]}" \
                -c "$BIN_DIR/gemm_sve" -o 16 --initialize-only >/dev/null 2>&1 || {
            log_error "no se pudo inicializar O3CPU con sve_vl_se=2 (ver $probe/gem5.log)"
            return 4
        }
        if ! e3_check_config "$probe/config.json" values 2; then
            log_error "el sondeo no aplicó los parámetros pedidos (ver $probe/config.json)"
            return 4
        fi
        rm -rf -- "$probe"
    else
        log_info "[dry-run] sondeo --initialize-only con system.cpu[0].isa[0].$E3_VL_PARAM=2"
    fi

    check_python_plot_deps "$PYTHON_BIN" "$PARSER"
    return 0
}

exp_prepare() {
    local dir="$RESULTS_DIR/e3" pyvers pyinfo
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run] mkdir -p $dir; escribir $dir/environment.txt"
        return 0
    fi
    mkdir -p "$dir"
    pyvers="$("$PYTHON_BIN" -c 'import sys; print(".".join(map(str, sys.version_info[:3])))' 2>/dev/null || printf 'desconocida')"
    pyinfo="$("$PYTHON_BIN" -c 'import pandas, matplotlib; print("pandas=%s matplotlib=%s" % (pandas.__version__, matplotlib.__version__))' 2>/dev/null || printf 'pandas/matplotlib no disponibles')"
    {
        printf '# Entorno de ejecución de E3 (generado automáticamente)\n'
        printf 'fecha=%s\n' "$(date -Is)"
        printf 'host=%s\n' "$(hostname)"
        printf 'gem5_version=%s\n' "$(gem5_version_info)"
        printf 'gem5_mode=%s\n' "${GEM5_ACTIVE_MODE:-${GEM5_MODE}}"
        printf 'gem5_image=%s\n' "${GEM5_DOCKER_IMAGE}"
        printf 'gem5_bin=%s\n' "${GEM5_ACTIVE_BIN:-${GEM5_BIN}}"
        printf 'se_py=%s\n' "${GEM5_ACTIVE_CONFIG:-${GEM5_CONFIG}}"
        printf 'binario_escalar=%s (-O2 -fno-tree-vectorize)\n' "$BIN_DIR/gemm_scalar"
        printf 'binario_sve=%s (-O3 -march=armv8-a+sve, intrínsecos ACLE, VLA)\n' "$BIN_DIR/gemm_sve"
        printf 'barrido_vl_bits=%s\n' "$E3_VLS"
        printf 'barrido_sizes=%s\n' "$SIZES"
        printf 'parametro_vl=system.cpu[0].isa[0].%s (= VL/128)\n' "$E3_VL_PARAM"
        printf 'nucleo=O3CPU ancho=%s (%s) rob=%s timebuffer=%s\n' \
            "$E3_WIDTH" "${E3_WIDTH_PARAMS[*]}" "$E3_ROB" "$E3_TIME_BUFFER_SLOTS"
        printf 'fijos_igual_que_e1=num-cpus=1 caches l2cache l1i=%s l1d=%s l2=%s cpu-clock=%s sys-clock=%s mem-size=%s\n' \
            "$GEM5_L1I_SIZE" "$GEM5_L1D_SIZE" "$GEM5_L2_SIZE" \
            "$GEM5_CPU_CLOCK" "$GEM5_SYS_CLOCK" "$GEM5_MEM_SIZE"
        printf 'timeout_por_corrida=%ss (E3_TIMEOUT)\n' "$E3_TIMEOUT"
        printf 'roi_block_index=%s\n' "$ROI_BLOCK_INDEX"
        printf 'python=%s\n' "$pyvers"
        printf 'librerias=%s\n' "$pyinfo"
    } > "$dir/environment.txt"
}

# exp_configurations -> scalar_n<N> y sve_vl<VL>_n<N> (o la filtrada por --only).
exp_configurations() {
    local vl n
    local -a vls=() sizes=()
    read -r -a vls <<< "$E3_VLS"
    read -r -a sizes <<< "$SIZES"
    for n in "${sizes[@]}"; do
        printf 'scalar_n%s\n' "$n"
        for vl in "${vls[@]}"; do
            printf 'sve_vl%s_n%s\n' "$vl" "$n"
        done
    done
}

exp_run_one() {
    local label="${1:-}" variant vl n vq="" bin out started=$SECONDS rc=0 elapsed=0
    local -a params=()
    e3_split_label "$label" || return $?
    variant="$E3_LABEL_VARIANT"; vl="$E3_LABEL_VL"; n="$E3_LABEL_N"
    e3_validate_grid || return $?
    if [[ "$variant" == "sve" ]]; then
        (( vl % 128 == 0 && vl >= 128 && vl <= 2048 )) || {
            log_error "VL '$vl' en '$label' no es múltiplo de 128 en 128..2048"
            return 2
        }
        vq=$(( vl / 128 ))
        bin="$BIN_DIR/gemm_sve"
    else
        bin="$BIN_DIR/gemm_scalar"
    fi
    out="$RESULTS_DIR/e3/$label"
    mapfile -t params < <(e3_param_args "$vq")

    E1_TIMEOUT="$E3_TIMEOUT" GEM5_LOG_FILE="$out/gem5.log" \
        gem5_run "$out" \
            --cpu-type=O3CPU \
            --num-cpus=1 \
            --caches --l2cache \
            --l1i_size="$GEM5_L1I_SIZE" --l1d_size="$GEM5_L1D_SIZE" \
            --l2_size="$GEM5_L2_SIZE" \
            --cpu-clock="$GEM5_CPU_CLOCK" --sys-clock="$GEM5_SYS_CLOCK" \
            --mem-size="$GEM5_MEM_SIZE" \
            "${params[@]}" \
            -c "$bin" -o "$n" || rc=$?
    elapsed=$((SECONDS - started))
    if (( DRY_RUN == 0 )); then
        mkdir -p "$out"
        printf 'wall_seconds=%s\n' "$elapsed" > "$out/duration.txt"
    fi
    if (( rc != 0 )); then
        log_error "corrida '$label' falló (código $rc) tras ${elapsed}s; ver $out/gem5.log"
        return "$rc"
    fi
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run] corrida '$label' ($variant VL=${vl:--} N=$n; verificación real al ejecutar)"
        return 0
    fi
    if ! grep -Fq 'resultado=CORRECTO' "$out/gem5.log"; then
        log_error "corrida '$label': GEMM no verificó resultado=CORRECTO; ver $out/gem5.log"
        return 1
    fi
    if (( $(grep -c 'Begin Simulation Statistics' "$out/stats.txt") < 2 )); then
        log_error "corrida '$label': stats.txt sin bloque ROI + volcado final; ver $out/stats.txt"
        return 1
    fi
    if ! e3_check_config "$out/config.json" values "$vq"; then
        log_error "corrida '$label': los parámetros pedidos NO se aplicaron; ver $out/config.json"
        return 1
    fi
    # Prueba definitiva de la VL: la que el propio programa leyó con svcntb().
    if [[ "$variant" == "sve" ]] && \
        ! grep -Fq "longitud vectorial SVE = $vl bits" "$out/gem5.log"; then
        log_error "corrida '$label': gemm_sve no reporta VL=$vl bits ($(grep -o 'longitud vectorial SVE = [0-9]* bits' "$out/gem5.log" || printf 'sin línea de VL')); ver $out/gem5.log"
        return 1
    fi
    log_info "corrida '$label' completada en ${elapsed}s ($variant VL=${vl:--} N=$n, parámetros y VL verificados)"
}

exp_collect() {
    collect_csv
}

exp_plot() {
    local exp_dir="$RESULTS_DIR/e3" plot_dir
    plot_dir="$exp_dir/plots"
    if deps_message_already_printed; then
        deps_short_warning
        return 0
    fi
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run]$(format_cmd "$PYTHON_BIN" "$PARSER" "$exp_dir" --roi-block "$ROI_BLOCK_INDEX" "${E3_PARSER_ARGS[@]}" --plot --plot-dir "$plot_dir" --plot-format "$PLOT_FORMAT") > /dev/null"
        return 0
    fi
    "$PYTHON_BIN" "$PARSER" "$exp_dir" \
        --roi-block "$ROI_BLOCK_INDEX" "${E3_PARSER_ARGS[@]}" \
        --plot --plot-dir "$plot_dir" --plot-format "$PLOT_FORMAT" > /dev/null
}

exp_cleanup() {
    return 0
}

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then usage; return 0; fi
    e3_validate_grid || return $?
    if [[ -n "$ONLY_LABEL" ]] && ! exp_configurations | grep -Fxq -- "$ONLY_LABEL"; then
        log_error "configuración E3 desconocida: '$ONLY_LABEL' (use scalar_n<N> o sve_vl<VL>_n<N>)"
        return 2
    fi
    RESULTS_DIR="$(realpath -m -- "$RESULTS_DIR")"
    run_experiment_pipeline
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then main "$@"; fi
