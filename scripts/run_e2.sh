#!/usr/bin/env bash
# run_e2.sh - Experimento 2: núcleo superescalar (ancho de emisión y ROB).
#
# Propósito: describir SÓLO este experimento; el flujo común vive en lib/.
# Uso:       scripts/run_e2.sh [opciones]      (ver --help)
# Ejemplo:   scripts/run_e2.sh --dry-run -j 3

set -euo pipefail
IFS=$' \t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"

readonly EXP_ID="e2"
readonly EXP_TITLE="Superescalar: ancho de emisión y tamaño del ROB"
readonly EXP_DESCRIPTION="Barrido de 12 configuraciones O3; mide IPC, ocupación de IQ/ROB y fallos de predicción en la ROI."

# Barrido: ancho {1,2,4,8} × ROB {32,64,192} -> 12 configs; ajustar coherentemente fetch/decode/rename/issue/commit width y numROBEntries.
#   Etiquetas sugeridas: w1_rob32_n64, w2_rob64_n128, ...
# TODO: exp_configurations debe generar las 12 etiquetas (y cruzarlas con N=64/128
#       si se decide duplicar el barrido para ambos tamaños).
# TODO: verificar en la versión v26.0.0.0-2-ge97d8fbfbe los nombres de las
#       estadísticas de ocupación y de predicción antes de fijar common.metrics.
# TODO: exp_run_one debe invocar gem5_run -d "$RESULTS_DIR/e2/<etiqueta>" ...
#
# Hooks a rellenar más adelante:
# exp_validate()        { require_file "$BIN_DIR/gemm_scalar"; }
# exp_prepare()         { :; }
# exp_configurations()  { printf '%s\n' w1_rob32_n64 w1_rob64_n64 ...; }
# exp_run_one()         { local label="$1"; gem5_run "$RESULTS_DIR/e2/$label" ...; }
# exp_collect()         { collect_csv; }
# exp_plot()            { :; }   # hook nuevo: parse_stats.py --plot -> results/e2/plots
# exp_cleanup()         { :; }

usage() { print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"; }

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then usage; return 0; fi
    run_experiment_pipeline
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then main "$@"; fi
