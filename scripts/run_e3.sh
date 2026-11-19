#!/usr/bin/env bash
# run_e3.sh - Experimento 3: extensiones vectoriales SVE (escalar vs. SVE).
#
# Propósito: describir SÓLO este experimento; el flujo común vive en lib/.
# Uso:       scripts/run_e3.sh [opciones]      (ver --help)
# Ejemplo:   cd /tmp && /ruta/absolute/scripts/run_e3.sh --dry-run

set -euo pipefail
IFS=$' \t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"

readonly EXP_ID="e3"
readonly EXP_TITLE="Vectorial: escalar vs. SVE con VL de 128 a 1024 bits"
readonly EXP_DESCRIPTION="Compara instrucciones, ciclos y speedup del GEMM escalar frente a gemm_sve para varias longitudes vectoriales."

# Barrido planificado:
#   variante {scalar, sve} × VL {128,256,512,768,1024} bits × N {64,128}.
#   Etiquetas sugeridas: scalar_n64, sve_vl128_n64, sve_vl1024_n128, ...
# TODO: confirmar la vectorización del compilador con -fopt-info-vec al
#       recompilar gemm_sve (scripts/build.sh cross ya usa -O3 -march=armv8-a+sve).
# TODO: verificar el nombre exacto del parámetro de VL en la versión instalada:
#       se sospecha 'sve_vl_se' (ver configs/docu_configs.md), confirmar con
#       gem5.opt --help antes de usarlo en exp_run_one.
# TODO: exp_configurations debe generar las etiquetas de variante/VL/N.
#
# Hooks a rellenar más adelante:
# exp_validate()        { require_file "$BIN_DIR/gemm_scalar"; require_file "$BIN_DIR/gemm_sve"; }
# exp_prepare()         { :; }
# exp_configurations()  { printf '%s\n' scalar_n64 sve_vl128_n64 ...; }
# exp_run_one()         { local label="$1"; gem5_run "$RESULTS_DIR/e3/$label" ...; }
# exp_collect()         { collect_csv; }
# exp_plot()            { :; }   # hook nuevo: parse_stats.py --plot -> results/e3/plots
# exp_cleanup()         { :; }

usage() { print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"; }

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then usage; return 0; fi
    run_experiment_pipeline
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then main "$@"; fi
