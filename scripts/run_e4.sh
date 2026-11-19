#!/usr/bin/env bash
# run_e4.sh - Experimento 4: multiprocesador (1, 2, 4 y 8 núcleos O3).
#
# Propósito: describir SÓLO este experimento; el flujo común vive en lib/.
# Uso:       scripts/run_e4.sh [opciones]      (ver --help)
# Ejemplo:   scripts/run_e4.sh --dry-run -j 4

set -euo pipefail
IFS=$' \t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"

readonly EXP_ID="e4"
readonly EXP_TITLE="Multiprocesador: escalabilidad con 1, 2, 4 y 8 núcleos"
readonly EXP_DESCRIPTION="Mide speedup y eficiencia del GEMM paralelo con O3 de ancho 2, además de fallos L2, para N=64 y N=128."

# Barrido planificado:
#   cores {1,2,4,8} × N {64,128}, O3 con ancho de emisión 2 -> 8 configuraciones.
#   Etiquetas sugeridas: c1_n64, c2_n64, c4_n128, c8_n128, ...
# TODO: usar $BIN_DIR/gemm_omp con -n <cores> y --caches --l2cache.
# TODO: si OpenMP falla en modo SE, usar la variante con pthreads estático
#       (scripts/build.sh cross ya enlaza -static -pthread).
# TODO: speedup = ciclos(1 núcleo) / ciclos(k núcleos); eficiencia = speedup/k.
#
# Hooks a rellenar más adelante:
# exp_validate()        { require_file "$BIN_DIR/gemm_omp"; }
# exp_prepare()         { :; }
# exp_configurations()  { printf '%s\n' c1_n64 c2_n64 c4_n64 c8_n64 ...; }
# exp_run_one()         { local label="$1"; gem5_run "$RESULTS_DIR/e4/$label" ...; }
# exp_collect()         { collect_csv; }
# exp_plot()            { :; }   # hook nuevo: parse_stats.py --plot -> results/e4/plots
# exp_cleanup()         { :; }

usage() { print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"; }

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then usage; return 0; fi
    run_experiment_pipeline
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then main "$@"; fi
