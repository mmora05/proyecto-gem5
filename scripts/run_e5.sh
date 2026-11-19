#!/usr/bin/env bash
# run_e5.sh - Experimento 5: coherencia MESI vs. MOESI y falso compartido.
#
# Propósito: describir SÓLO este experimento; el flujo común vive en lib/.
# Uso:       scripts/run_e5.sh [opciones]      (ver --help)
# Ejemplo:   scripts/run_e5.sh --dry-run --only mesi_pad_c4

set -euo pipefail
IFS=$' \t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"

readonly EXP_ID="e5"
readonly EXP_TITLE="Coherencia: MESI_Two_Level vs. MOESI_CMP_directory"
readonly EXP_DESCRIPTION="Compara invalidaciones, mensajes de coherencia y latencia de fallo con/sin relleno, usando 2 a 8 núcleos."

# Barrido planificado:
#   protocolo {mesi, moesi} × relleno {nopad, pad} × cores {2,4,8}.
#   Etiquetas sugeridas: mesi_nopad_c2, mesi_pad_c4, moesi_pad_c8, ...
# TODO: este experimento REQUIERE --ruby y dos binarios de gem5 distintos:
#       $GEM5_BIN_MESI (PROTOCOL=MESI_Two_Level) y
#       $GEM5_BIN_MOESI (PROTOCOL=MOESI_CMP_directory), ver Dockerfile.
#       gem5_run ya selecciona el binario según GEM5_PROTOCOL=mesi|moesi.
# TODO: usar $BIN_DIR/false_sharing con el argumento de relleno (pad/nopad).
# TODO: si OpenMP falla en SE, usar pthreads estático (misma nota que E4).
#
# Hooks a rellenar más adelante:
# exp_validate()        { require_file "$BIN_DIR/false_sharing"; }
# exp_prepare()         { :; }
# exp_configurations()  { printf '%s\n' mesi_nopad_c2 mesi_pad_c2 ...; }
# exp_run_one()         { local label="$1"; GEM5_PROTOCOL=mesi gem5_run ... --ruby; }
# exp_collect()         { collect_csv; }
# exp_plot()            { :; }   # hook nuevo: parse_stats.py --plot -> results/e5/plots
# exp_cleanup()         { :; }

usage() { print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"; }

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then usage; return 0; fi
    run_experiment_pipeline
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then main "$@"; fi
