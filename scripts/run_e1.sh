#!/usr/bin/env bash
# run_e1.sh - Experimento 1: línea base (TimingSimple, Minor, O3; 1 núcleo).
#
# Propósito: describir SÓLO este experimento; el flujo común vive en lib/.
# Uso:       scripts/run_e1.sh [opciones]      (ver --help)
# Ejemplo:   scripts/run_e1.sh --dry-run -j 2
#            scripts/run_e1.sh --only o3_n128 --verbose

set -euo pipefail
IFS=$' \t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"  # carga logging.sh y runner.sh

readonly EXP_ID="e1"
readonly EXP_TITLE="Línea base: TimingSimple, Minor y O3 (1 núcleo, escalar)"
readonly EXP_DESCRIPTION="Compara los tres modelos de CPU con N=64 y N=128; mide ciclos, IPC/CPI y fallos L1D/L2 dentro de la ROI."

# Barrido planificado:
#   CPU {TimingSimpleCPU, MinorCPU, O3CPU} × N {64, 128} -> 6 configuraciones.
#   Etiquetas sugeridas: timing_n64, timing_n128, minor_n64, minor_n128,
#   o3_n64, o3_n128.
# TODO: exp_configurations debe generar esas etiquetas (combinar CPU y N).
# TODO: exp_run_one debe usar gem5_run -d "$RESULTS_DIR/e1/<etiqueta>" con
#       $BIN_DIR/gemm_scalar, --caches --l2cache y el N extraído de la etiqueta.
# TODO: exp_validate debe verificar binario y configuración de gem5 con checks.sh.
#
# Hooks a rellenar más adelante (mientras tanto rigen los defaults de la plantilla):
# exp_validate()        { require_file "$BIN_DIR/gemm_scalar"; }
# exp_prepare()         { :; }
# exp_configurations()  { printf '%s\n' timing_n64 minor_n64 o3_n64 ...; }
# exp_run_one()         { local label="$1"; gem5_run "$RESULTS_DIR/e1/$label" ...; }
# exp_collect()         { collect_csv; }
# exp_plot()            { :; }   # hook nuevo: parse_stats.py --plot -> results/e1/plots
# exp_cleanup()         { :; }

usage() { print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"; }

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then usage; return 0; fi
    run_experiment_pipeline
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then main "$@"; fi
