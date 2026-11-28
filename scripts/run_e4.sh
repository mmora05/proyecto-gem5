#!/usr/bin/env bash
# run_e4.sh - Experimento 4: multiprocesador (1, 2, 4 y 8 núcleos O3).
#
# Propósito: describir SÓLO este experimento; el flujo común vive en lib/.
# Barrido: núcleos ∈ E4_CORES × N ∈ SIZES = 4 × 2 = 8 corridas por defecto.
# Etiquetas: c<k>_n<N>   (p.ej. c1_n64, c8_n128).
# Uso:       scripts/run_e4.sh [opciones]      (ver --help)
# Ejemplos:
#   scripts/run_e4.sh --sizes 16              # humo: 4 corridas cortas
#   scripts/run_e4.sh --only c8_n128
#   scripts/run_e4.sh --skip-run              # reparsea sin simular
#
# Variables propias: E4_CORES, E4_WIDTH, E4_ROB, E4_TIMEOUT.
#
# Programa: bin/gemm_omp <N> <hilos> con hilos = núcleos (OpenMP, filas en
# bloques contiguos). OpenMP funciona en modo SE: E5 ya lo corrió con 2-8
# núcleos y el trabajo quedó repartido por igual. Si fallara, recompilar con
# -DGEMM_USE_PTHREADS (el kernel no cambia).
#
# Núcleo: O3 de ancho E4_WIDTH=2 y ROB E4_ROB=192 en TODOS los núcleos, con
# caché clásica de se.py (L1 privadas, L2 compartida). Igual que E3 y que la
# corrida w2_rob192 de E2.
#
# Tiempo: cpu0.numCycles (hilo principal, activo toda la ROI). Los demás
# núcleos no sirven para medir tiempo: si estaban suspendidos antes de
# m5_reset_stats() su numCycles no se reinicia bien (ver metrics/e4.metrics).

set -euo pipefail
IFS=$' \t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
E4_METRICS_FILE_ENV="${METRICS_FILE:-}"   # respeta sobreescritura del usuario
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"  # carga logging, checks y runner

readonly EXP_ID="e4"
readonly EXP_TITLE="Multiprocesador: escalabilidad con 1, 2, 4 y 8 núcleos"
readonly EXP_DESCRIPTION="Mide speedup, eficiencia, fracción serial (Amdahl) y fallos L2 del GEMM paralelo con núcleos O3 de ancho 2, para N=64 y N=128."

# --- Definición ÚNICA del barrido ---------------------------------------------
readonly -a E4_WIDTH_PARAMS=(
    fetchWidth decodeWidth renameWidth dispatchWidth
    issueWidth wbWidth commitWidth
)
readonly E4_ROB_PARAM="numROBEntries"
readonly -a E4_FIXED_O3_PARAMS=(forwardComSize backComSize)
readonly E4_TIME_BUFFER_SLOTS=16
readonly E4_MAX_CORES=8

E4_CORES="${E4_CORES:-1 2 4 8}"
E4_WIDTH="${E4_WIDTH:-2}"
E4_ROB="${E4_ROB:-192}"
E4_TIMEOUT="${E4_TIMEOUT:-1800}"          # segundos por corrida; 0 desactiva timeout

METRICS_FILE="${E4_METRICS_FILE_ENV:-$METRICS_DIR/e4.metrics}"
export METRICS_FILE

E4_PARSER_ARGS=(--metrics "$METRICS_FILE" --metadata-mode e4)
PARSER_EXTRA_ARGS=("${E4_PARSER_ARGS[@]}")

usage() {
    print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"
    cat <<EOF

Variables de entorno propias de E4:
  E4_CORES    Núcleos a barrer, 1..$E4_MAX_CORES; debe incluir 1 (default: "$E4_CORES")
  E4_WIDTH    Ancho del O3 en todos los núcleos (default: $E4_WIDTH)
  E4_ROB      Entradas del ROB (default: $E4_ROB)
  E4_TIMEOUT  Segundos por corrida, 0 = sin límite (default: $E4_TIMEOUT)
EOF
}

# --- Utilidades del experimento ----------------------------------------------

# e4_split_label <etiqueta> -> fija E4_LABEL_CORES y E4_LABEL_N.
e4_split_label() {
    local label="${1:-}"
    if [[ "$label" =~ ^c([0-9]+)_n([0-9]+)$ ]]; then
        E4_LABEL_CORES="${BASH_REMATCH[1]}"; E4_LABEL_N="${BASH_REMATCH[2]}"
        return 0
    fi
    log_error "etiqueta E4 inválida: '$label' (esperado c<núcleos>_n<N>)"
    return 2
}

# e4_validate_grid - Rechaza núcleos/anchos/tamaños inválidos (código 2).
e4_validate_grid() {
    local -a cores=() sizes=() ; local k n has_one=0
    read -r -a cores <<< "$E4_CORES"
    read -r -a sizes <<< "$SIZES"
    (( ${#cores[@]} > 0 && ${#sizes[@]} > 0 )) || {
        log_error "E4_CORES y SIZES no pueden estar vacíos"
        return 2
    }
    for k in "${cores[@]}"; do
        if ! [[ "$k" =~ ^[1-9][0-9]*$ ]] || (( k > E4_MAX_CORES )); then
            log_error "E4_CORES contiene un valor inválido: '$k' (1..$E4_MAX_CORES)"
            return 2
        fi
        (( k == 1 )) && has_one=1
    done
    (( has_one )) || log_warn "E4_CORES no incluye 1: no se podrá calcular el speedup"
    for n in "${sizes[@]}"; do
        [[ "$n" =~ ^[1-9][0-9]*$ ]] || { log_error "SIZES contiene un N inválido: '$n'"; return 2; }
    done
    [[ "$E4_WIDTH" =~ ^(1|2|4|8)$ ]] || { log_error "E4_WIDTH debe ser 1, 2, 4 u 8: '$E4_WIDTH'"; return 2; }
    [[ "$E4_ROB" =~ ^[1-9][0-9]*$ ]] || { log_error "E4_ROB debe ser un entero > 0: '$E4_ROB'"; return 2; }
    [[ "$E4_TIMEOUT" =~ ^[0-9]+$ ]] || { log_error "E4_TIMEOUT debe ser un entero >= 0: '$E4_TIMEOUT'"; return 2; }
    return 0
}

# e4_check_config <config.json> <núcleos>
#   Verifica que gem5 creó exactamente <núcleos> CPUs O3 y que TODAS tienen el
#   ancho, ROB y timebuffers pedidos. config.json es la fuente de verdad.
e4_check_config() {
    local config="$1" cores="$2"
    if [[ ! -f "$config" ]]; then
        log_error "no se encontró $config (no se puede verificar la configuración)"
        return 4
    fi
    "$PYTHON_BIN" - "$config" "$cores" "$E4_WIDTH" "$E4_ROB" "$E4_TIME_BUFFER_SLOTS" \
        "${E4_WIDTH_PARAMS[@]}" <<'PY'
import json
import sys

path, cores, width, rob, slots = sys.argv[1:6]
width_params = sys.argv[6:]
try:
    with open(path, encoding="utf-8") as handle:
        cpus = json.load(handle)["system"]["cpu"]
except (OSError, ValueError, KeyError, TypeError) as exc:
    print(f"[ERROR] config.json ilegible o sin system.cpu: {path}: {exc}", file=sys.stderr)
    sys.exit(1)

if len(cpus) != int(cores):
    print(f"[ERROR] gem5 creó {len(cpus)} CPU(s), se pidieron {cores}", file=sys.stderr)
    sys.exit(1)

expected = {n: int(width) for n in width_params}
expected.update(numROBEntries=int(rob), forwardComSize=int(slots), backComSize=int(slots))
wrong = []
for index, cpu in enumerate(cpus):
    if "O3" not in str(cpu.get("type", "")):
        wrong.append(f"cpu{index}: tipo {cpu.get('type')} (se esperaba O3)")
    for name, value in expected.items():
        if name not in cpu:
            wrong.append(f"cpu{index}: parámetro inexistente {name}")
        elif cpu[name] != value:
            wrong.append(f"cpu{index}.{name}: esperado={value}, obtenido={cpu[name]}")
if wrong:
    print("[ERROR] configuración NO aplicada: " + "; ".join(wrong[:8]), file=sys.stderr)
    sys.exit(1)
PY
}

# e4_param_args <núcleos> -> un -P por parámetro y por núcleo.
e4_param_args() {
    local cores="$1" i param
    for (( i = 0; i < cores; i++ )); do
        for param in "${E4_WIDTH_PARAMS[@]}"; do
            printf -- '-P\nsystem.cpu[%d].%s=%s\n' "$i" "$param" "$E4_WIDTH"
        done
        printf -- '-P\nsystem.cpu[%d].%s=%s\n' "$i" "$E4_ROB_PARAM" "$E4_ROB"
        for param in "${E4_FIXED_O3_PARAMS[@]}"; do
            printf -- '-P\nsystem.cpu[%d].%s=%s\n' "$i" "$param" "$E4_TIME_BUFFER_SLOTS"
        done
    done
}

# --- Hooks del pipeline ------------------------------------------------------

exp_validate() {
    gem5_check_available || return $?
    require_file "$BIN_DIR/gemm_omp" || return $?
    gem5_check_cpu_type O3CPU || return $?
    e4_validate_grid || return $?
    if [[ "$E4_TIMEOUT" != 0 ]] && ! command -v timeout >/dev/null 2>&1; then
        log_warn "'timeout' no disponible: E4_TIMEOUT no se aplicará"
    fi

    # Sondeo --initialize-only con 2 núcleos: confirma que los parámetros por
    # núcleo existen y se aplican antes de lanzar el barrido.
    if (( DRY_RUN == 0 )); then
        local probe="$RESULTS_DIR/e4/.param_probe_$$"
        local -a params=()
        mkdir -p "$probe"
        mapfile -t params < <(e4_param_args 2)
        E1_TIMEOUT="$E4_TIMEOUT" GEM5_LOG_FILE="$probe/gem5.log" \
            gem5_run "$probe" \
                --cpu-type=O3CPU --num-cpus=2 --caches --l2cache \
                "${params[@]}" \
                -c "$BIN_DIR/gemm_omp" -o "16 2" --initialize-only >/dev/null 2>&1 || {
            log_error "no se pudo inicializar 2 núcleos O3 (ver $probe/gem5.log)"
            return 4
        }
        if ! e4_check_config "$probe/config.json" 2; then
            log_error "el sondeo no aplicó los parámetros pedidos (ver $probe/config.json)"
            return 4
        fi
        rm -rf -- "$probe"
    else
        log_info "[dry-run] sondeo --initialize-only con 2 núcleos O3"
    fi

    check_python_plot_deps "$PYTHON_BIN" "$PARSER"
    return 0
}

exp_prepare() {
    local dir="$RESULTS_DIR/e4" pyvers pyinfo
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run] mkdir -p $dir; escribir $dir/environment.txt"
        return 0
    fi
    mkdir -p "$dir"
    pyvers="$("$PYTHON_BIN" -c 'import sys; print(".".join(map(str, sys.version_info[:3])))' 2>/dev/null || printf 'desconocida')"
    pyinfo="$("$PYTHON_BIN" -c 'import pandas, matplotlib; print("pandas=%s matplotlib=%s" % (pandas.__version__, matplotlib.__version__))' 2>/dev/null || printf 'pandas/matplotlib no disponibles')"
    {
        printf '# Entorno de ejecución de E4 (generado automáticamente)\n'
        printf 'fecha=%s\n' "$(date -Is)"
        printf 'host=%s\n' "$(hostname)"
        printf 'gem5_version=%s\n' "$(gem5_version_info)"
        printf 'gem5_mode=%s\n' "${GEM5_ACTIVE_MODE:-${GEM5_MODE}}"
        printf 'gem5_image=%s\n' "${GEM5_DOCKER_IMAGE}"
        printf 'gem5_bin=%s\n' "${GEM5_ACTIVE_BIN:-${GEM5_BIN}}"
        printf 'se_py=%s\n' "${GEM5_ACTIVE_CONFIG:-${GEM5_CONFIG}}"
        printf 'binario=%s (OpenMP, -O2 -fno-tree-vectorize, hilos = núcleos)\n' "$BIN_DIR/gemm_omp"
        printf 'barrido_nucleos=%s\n' "$E4_CORES"
        printf 'barrido_sizes=%s\n' "$SIZES"
        printf 'nucleo=O3CPU ancho=%s (%s) rob=%s timebuffer=%s, en cada núcleo\n' \
            "$E4_WIDTH" "${E4_WIDTH_PARAMS[*]}" "$E4_ROB" "$E4_TIME_BUFFER_SLOTS"
        printf 'caches=clásicas de se.py: L1I=%s L1D=%s privadas, L2=%s compartida\n' \
            "$GEM5_L1I_SIZE" "$GEM5_L1D_SIZE" "$GEM5_L2_SIZE"
        printf 'reloj=cpu %s sys %s, mem-size=%s\n' "$GEM5_CPU_CLOCK" "$GEM5_SYS_CLOCK" "$GEM5_MEM_SIZE"
        printf 'tiempo_roi=system.cpu0.numCycles (validado contra simTicks)\n'
        printf 'timeout_por_corrida=%ss (E4_TIMEOUT)\n' "$E4_TIMEOUT"
        printf 'roi_block_index=%s\n' "$ROI_BLOCK_INDEX"
        printf 'python=%s\n' "$pyvers"
        printf 'librerias=%s\n' "$pyinfo"
    } > "$dir/environment.txt"
}

# exp_configurations -> c<k>_n<N> (o la filtrada por --only).
exp_configurations() {
    local k n
    local -a cores=() sizes=()
    read -r -a cores <<< "$E4_CORES"
    read -r -a sizes <<< "$SIZES"
    for n in "${sizes[@]}"; do
        for k in "${cores[@]}"; do
            printf 'c%s_n%s\n' "$k" "$n"
        done
    done
}

exp_run_one() {
    local label="${1:-}" k n out started=$SECONDS rc=0 elapsed=0
    local -a params=()
    e4_split_label "$label" || return $?
    k="$E4_LABEL_CORES"; n="$E4_LABEL_N"
    e4_validate_grid || return $?
    (( k >= 1 && k <= E4_MAX_CORES )) || {
        log_error "núcleos '$k' en '$label' fuera de 1..$E4_MAX_CORES"
        return 2
    }
    out="$RESULTS_DIR/e4/$label"
    mapfile -t params < <(e4_param_args "$k")

    E1_TIMEOUT="$E4_TIMEOUT" GEM5_LOG_FILE="$out/gem5.log" \
        gem5_run "$out" \
            --cpu-type=O3CPU \
            --num-cpus="$k" \
            --caches --l2cache \
            --l1i_size="$GEM5_L1I_SIZE" --l1d_size="$GEM5_L1D_SIZE" \
            --l2_size="$GEM5_L2_SIZE" \
            --cpu-clock="$GEM5_CPU_CLOCK" --sys-clock="$GEM5_SYS_CLOCK" \
            --mem-size="$GEM5_MEM_SIZE" \
            "${params[@]}" \
            -c "$BIN_DIR/gemm_omp" -o "$n $k" || rc=$?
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
        log_info "[dry-run] corrida '$label' ($k núcleos, N=$n; verificación real al ejecutar)"
        return 0
    fi
    if ! grep -Fq 'resultado=CORRECTO' "$out/gem5.log"; then
        log_error "corrida '$label': GEMM no verificó resultado=CORRECTO; ver $out/gem5.log"
        return 1
    fi
    if ! grep -Fq "hilos solicitados = $k" "$out/gem5.log"; then
        log_error "corrida '$label': gemm_omp no recibió $k hilos; ver $out/gem5.log"
        return 1
    fi
    if (( $(grep -c 'Begin Simulation Statistics' "$out/stats.txt") < 2 )); then
        log_error "corrida '$label': stats.txt sin bloque ROI + volcado final; ver $out/stats.txt"
        return 1
    fi
    if ! e4_check_config "$out/config.json" "$k"; then
        log_error "corrida '$label': la configuración pedida NO se aplicó; ver $out/config.json"
        return 1
    fi
    # Que los k núcleos hayan trabajado de verdad lo valida el parser
    # (active_cores == cores, a partir de las instrucciones de la ROI por núcleo).
    log_info "corrida '$label' completada en ${elapsed}s ($k núcleos, N=$n, configuración verificada)"
}

exp_collect() {
    collect_csv
}

exp_plot() {
    local exp_dir="$RESULTS_DIR/e4" plot_dir
    plot_dir="$exp_dir/plots"
    if deps_message_already_printed; then
        deps_short_warning
        return 0
    fi
    if (( DRY_RUN == 1 )); then
        log_info "[dry-run]$(format_cmd "$PYTHON_BIN" "$PARSER" "$exp_dir" --roi-block "$ROI_BLOCK_INDEX" "${E4_PARSER_ARGS[@]}" --plot --plot-dir "$plot_dir" --plot-format "$PLOT_FORMAT") > /dev/null"
        return 0
    fi
    "$PYTHON_BIN" "$PARSER" "$exp_dir" \
        --roi-block "$ROI_BLOCK_INDEX" "${E4_PARSER_ARGS[@]}" \
        --plot --plot-dir "$plot_dir" --plot-format "$PLOT_FORMAT" > /dev/null
}

exp_cleanup() {
    return 0
}

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then usage; return 0; fi
    e4_validate_grid || return $?
    if [[ -n "$ONLY_LABEL" ]] && ! exp_configurations | grep -Fxq -- "$ONLY_LABEL"; then
        log_error "configuración E4 desconocida: '$ONLY_LABEL' (use c<núcleos>_n<N>)"
        return 2
    fi
    RESULTS_DIR="$(realpath -m -- "$RESULTS_DIR")"
    run_experiment_pipeline
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then main "$@"; fi
