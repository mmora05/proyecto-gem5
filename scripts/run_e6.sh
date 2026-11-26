#!/usr/bin/env bash
# E6: barrido GEMM SVE paralelo con O3 y Ruby.
set -euo pipefail
IFS=$'\t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"

readonly EXP_ID="e6"
readonly EXP_TITLE="Integración: GEMM SVE bajo presupuesto de costo"
readonly EXP_DESCRIPTION="Compara diez configuraciones con N=128 o N=1024 y presupuestos de 32 y 16."
readonly E6_IMAGE="${E6_IMAGE:-ghcr.io/gem5/ubuntu-22.04_all-dependencies:v26-0}"
readonly E6_GEM5_DIR="${E6_GEM5_DIR:-$HOME/gem5-e5}"
SIZES=128
readonly E6_ROB=192
readonly E6_SLOTS=16
readonly -a E6_WIDTHS=(fetchWidth decodeWidth renameWidth dispatchWidth issueWidth wbWidth commitWidth)
readonly -a E6_CASES=(
    mesi_c2_w2_vl512  moesi_c2_w2_vl512
    mesi_c4_w2_vl256  moesi_c4_w2_vl256
    mesi_c8_w2_vl128  mesi_c4_w4_vl256
    mesi_c2_w2_vl1024 mesi_c4_w2_vl512
    mesi_c8_w2_vl256  mesi_c8_w4_vl256
)

exp_validate() {
    if (( DRY_RUN == 0 )); then
        require_file "$BIN_DIR/gemm_sve" || return
        sudo -v || return
    fi
}

exp_prepare() { :; }
exp_configurations() { printf '%s\n' "${E6_CASES[@]}"; }
exp_plot() {
    if [[ -n "$ONLY_LABEL" ]]; then
        return 0
    fi
    run_cmd "$PYTHON_BIN" "$EXP_SCRIPT_DIR/plot_e5_e6.py" \
        e6 "$E6_RESULTS_DIR/e6.csv" "$E6_RESULTS_DIR/plots" \
        --format "$PLOT_FORMAT"
}

pipeline_clean() {
    (( CLEAN == 1 )) || return 0
    run_cmd rm -rf -- "$E6_RESULTS_DIR"
}
exp_cleanup() { :; }

exp_run_one() {
    local label="$1"
    local pattern='^(mesi|moesi)_c([248])_w([24])_vl(128|256|512|1024)$'
    [[ "$label" =~ $pattern ]] || return 2
    local short_protocol="${BASH_REMATCH[1]}" cores="${BASH_REMATCH[2]}"
    local width="${BASH_REMATCH[3]}" vl="${BASH_REMATCH[4]}"

    local protocol=MESI_Two_Level
    if [[ "$short_protocol" == moesi ]]; then
        protocol=MOESI_CMP_directory
    fi

    local sim="/gem5-e5/$protocol"
    local out="$E6_RESULTS_DIR/$label"
    local cpu field
    local -a params=()
    for ((cpu = 0; cpu < cores; cpu++)); do
        for field in "${E6_WIDTHS[@]}"; do
            params+=(-P "system.cpu[$cpu].$field=$width")
        done
        params+=(
            -P "system.cpu[$cpu].numROBEntries=$E6_ROB"
            -P "system.cpu[$cpu].forwardComSize=$E6_SLOTS"
            -P "system.cpu[$cpu].backComSize=$E6_SLOTS"
            -P "system.cpu[$cpu].isa[0].sve_vl_se=$((vl / 128))"
        )
    done

    if (( DRY_RUN == 0 )); then
        require_file "$E6_GEM5_DIR/$protocol/gem5.opt" || return
        require_file "$E6_GEM5_DIR/$protocol/configs/deprecated/example/se.py" || return
    fi

    log_info "[e6] Ejecutando $label"
    if ! run_cmd_to_log "$out/gem5.log" sudo docker run --rm \
        --user "$(id -u):$(id -g)" \
        -v "$REPO_ROOT:$REPO_ROOT" -v "$out:$out" \
        -v "$BIN_DIR:$BIN_DIR:ro" -v "$E6_GEM5_DIR:/gem5-e5:ro" \
        -w "$REPO_ROOT" "$E6_IMAGE" \
        "$sim/gem5.opt" -d "$out" "$sim/configs/deprecated/example/se.py" \
        --ruby --cpu-type=O3CPU --num-cpus="$cores" \
        --cpu-clock=1GHz --sys-clock=1GHz "${params[@]}" \
        -c "$BIN_DIR/gemm_sve" -o "$E6_N $cores"; then
        log_error "[e6] Falló $label. Revisá $out/gem5.log"
        tail -n 20 "$out/gem5.log" >&2
        return 1
    fi

    if (( DRY_RUN == 0 )); then
        if ! grep -Fxq "[gemm_sve] N=$E6_N resultado=CORRECTO" "$out/gem5.log" ||
           ! grep -Fxq "[gemm_sve] longitud vectorial SVE = $vl bits" "$out/gem5.log" ||
           ! grep -Fxq "[gemm_sve] hilos solicitados = $cores" "$out/gem5.log" ||
           [[ "$(grep -c 'End Simulation Statistics' "$out/stats.txt")" != 2 ]]; then
            log_error "[e6] Resultado o estadísticas incompletas para $label. Revisá $out"
            return 1
        fi
        log_info "[e6] Verificado $label"
    fi
}

exp_collect() {
    if [[ -n "$ONLY_LABEL" ]]; then
        log_info "[e6] Prueba individual guardada. El CSV se genera con el lote completo."
        return 0
    fi
    if (( DRY_RUN == 1 )); then
        log_info "[e6] Se consolidarían las corridas en $E6_RESULTS_DIR/e6.csv"
        return 0
    fi

    "$PYTHON_BIN" - "$E6_RESULTS_DIR" "$E6_N" "$E6_ROB" "$E6_SLOTS" \
        "${E6_WIDTHS[*]}" "${E6_CASES[@]}" <<'PY'
import configparser
import csv
import re
import sys
from pathlib import Path
from tempfile import NamedTemporaryFile

directory = Path(sys.argv[1])
n, rob, slots = map(int, sys.argv[2:5])
width_fields = sys.argv[5].split()
labels = sys.argv[6:]
protocols = {"mesi": "MESI_Two_Level", "moesi": "MOESI_CMP_directory"}


def read_measurement(label):
    short_protocol, core_text, width_text, vl_text = label.split("_")
    cores, width, vl = map(int, (core_text[1:], width_text[1:], vl_text[2:]))
    protocol = protocols[short_protocol]
    cost = cores * (width / 2 + vl / 128)
    if cost > 32:
        raise ValueError(f"{label} supera el presupuesto de 32")

    run = directory / label
    log = (run / "gem5.log").read_text(encoding="utf-8")
    markers = (
        f"[gemm_sve] N={n} resultado=CORRECTO",
        f"[gemm_sve] longitud vectorial SVE = {vl} bits",
        f"[gemm_sve] hilos solicitados = {cores}",
    )
    if not set(markers).issubset(log.splitlines()):
        raise ValueError(f"benchmark sin validar en {run / 'gem5.log'}")

    ini = configparser.ConfigParser(interpolation=None)
    with (run / "config.ini").open(encoding="utf-8") as source:
        ini.read_file(source)
    cpus = [section for section in ini.sections() if re.fullmatch(r"system\.cpu\d+", section)]
    if len(cpus) != cores:
        raise ValueError(f"{label}: se esperaban {cores} CPU en config.ini")
    expected = {name: width for name in width_fields}
    expected.update(numROBEntries=rob, forwardComSize=slots, backComSize=slots)
    for cpu in cpus:
        if not ini[cpu]["type"].endswith("O3CPU"):
            raise ValueError(f"{label}: {cpu} no es O3")
        for parameter, value in expected.items():
            if ini[cpu].getint(parameter) != value:
                raise ValueError(f"{label}: {cpu}.{parameter} no vale {value}")
        if ini[f"{cpu}.isa"].getint("sve_vl_se") != vl // 128:
            raise ValueError(f"{label}: VL incorrecta en {cpu}")

    ruby_l1 = f"{protocol}_L1Cache_Controller"
    if not any(ini[section].get("type") == ruby_l1 for section in ini.sections()):
        raise ValueError(f"{label}: falta el controlador Ruby {ruby_l1}")

    stats = (run / "stats.txt").read_text(encoding="utf-8")
    blocks = re.findall(
        r"Begin Simulation Statistics[^\n]*\n(.*?)End Simulation Statistics",
        stats, re.S,
    )
    if len(blocks) != 2:
        raise ValueError(f"{label}: se esperaban los bloques de ROI y de cierre")
    roi = dict(re.findall(r"^(simTicks|simFreq)\s+(\d+)\b", blocks[0], re.M))
    seconds = int(roi["simTicks"]) / int(roi["simFreq"])
    gflops = 2 * n**3 / seconds / 1e9
    return label, protocol, cores, width, vl, n, cost, seconds * 1e3, gflops, gflops / cost


try:
    rows = [read_measurement(label) for label in labels]
except (OSError, ValueError, KeyError, ZeroDivisionError, configparser.Error) as error:
    sys.exit(f"Error E6: {error}")

header = (
    "configuracion", "protocolo", "nucleos", "ancho", "vl_bits", "n", "costo",
    "tiempo_simulado_ms", "gflops", "gflops_por_costo",
)
destination = directory / "e6.csv"
with NamedTemporaryFile(mode="w", newline="", encoding="utf-8", dir=directory,
                        prefix=".e6.", delete=False) as stream:
    temporary = Path(stream.name)
    try:
        writer = csv.writer(stream)
        writer.writerow(header)
        for row in rows:
            writer.writerow((*row[:7], *(f"{value:.9f}" for value in row[7:])))
        stream.flush()
        temporary.replace(destination)
    finally:
        if temporary.exists():
            temporary.unlink()

print(f"CSV: {destination}")
for budget in (32, 16):
    eligible = [row for row in rows if row[6] <= budget]
    fastest = min(eligible, key=lambda row: row[7])
    efficient = max(eligible, key=lambda row: row[9])
    print(f"Presupuesto {budget} ({len(eligible)} configuraciones)")
    print(f"  Menor tiempo: {fastest[0]} ({fastest[7]:.6f} ms, costo {fastest[6]:g})")
    print(f"  Mayor rendimiento/costo: {efficient[0]} ({efficient[9]:.6f} GFLOP/s por unidad, costo {efficient[6]:g})")
PY
}

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then
        print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"
        printf '\nE6 acepta --sizes 128 o --sizes 1024 (default: 128).\n'
        return 0
    fi
    if (( SKIP_RUN == 1 )) && { (( CLEAN == 1 )) || [[ -n "$ONLY_LABEL" ]]; }; then
        log_error "[e6] Usá --skip-run sin --clean ni --only para regenerar el CSV."
        return 2
    fi
    if [[ -n "$ONLY_LABEL" ]] && ! exp_configurations | grep -Fx -- "$ONLY_LABEL" >/dev/null; then
        log_error "[e6] Configuración desconocida: $ONLY_LABEL"
        return 2
    fi
    case "$SIZES" in
        128|1024) readonly E6_N="$SIZES" ;;
        *)
            log_error "[e6] Elegí un tamaño por ejecución con --sizes 128 o --sizes 1024."
            return 2
            ;;
    esac
    RESULTS_DIR="$(realpath -m -- "$RESULTS_DIR")"
    if [[ "$E6_N" == 1024 ]]; then
        readonly E6_RESULTS_DIR="$RESULTS_DIR/e6_n1024"
    else
        readonly E6_RESULTS_DIR="$RESULTS_DIR/e6"
    fi
    run_experiment_pipeline
}

main "$@"
