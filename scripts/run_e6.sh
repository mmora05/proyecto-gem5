#!/usr/bin/env bash
# run_e6.sh - Experimento 6: integración bajo restricción de costo (<= 32).
#
# Propósito: describir SÓLO este experimento; el flujo común vive en lib/.
# Uso:       scripts/run_e6.sh [opciones]      (ver --help)
# Ejemplo:   scripts/run_e6.sh --dry-run -j 2

set -euo pipefail
IFS=$' \t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"

readonly EXP_ID="e6"
readonly EXP_TITLE="Integración: exploración de diseño con costo <= 32"
readonly EXP_DESCRIPTION="Evalúa al menos 6 configuraciones combinando núcleos, ancho y VL; reporta tiempo de GEMM N=128, costo y rendimiento/costo."

# Barrido planificado (filtrado por costo):
#   cores {1,2,4,8} × ancho {1,2,4} × VL {128,256,512} bits -> candidate configs;
#   conservar sólo las que cumplan compute_cost(cores, ancho, VL) <= 32.
#   Métricas: tiempo GEMM N=128, costo, rendimiento/costo.
# TODO: este experimento depende de los CSV de E2–E5. exp_validate debe
#       advertir (y en modo estricto fallar) si faltan:
#       "$RESULTS_DIR/e2/e2.csv", e3/e3.csv, e4/e4.csv, e5/e5.csv.
# TODO: compute_cost está definido como stub reutilizable en
#       lib/experiment_template.sh; implementarlo allí antes de filtrar.
# TODO: exp_configurations debe generar >= 6 etiquetas válidas usando compute_cost.
#
# Hooks a rellenar más adelante:
# exp_validate()        { local f; for f in e2 e3 e4 e5; do
#                            [[ -f "$RESULTS_DIR/$f/$f.csv" ]] || log_warn "..."; done; }
# exp_prepare()         { :; }
# exp_configurations()  { printf '%s\n' c2w2vl128 c4w2vl256 ...; }
# exp_run_one()         { local label="$1"; gem5_run "$RESULTS_DIR/e6/$label" ...; }
# exp_collect()         { collect_csv; }
# exp_plot()            { :; }   # hook nuevo: parse_stats.py --plot -> results/e6/plots
# exp_cleanup()         { :; }

usage() { print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"; }

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then usage; return 0; fi
    run_experiment_pipeline
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then main "$@"; fi
