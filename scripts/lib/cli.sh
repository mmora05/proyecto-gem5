#!/usr/bin/env bash
# cli.sh - Parseo de los flags comunes de los seis scripts de experimento.
#
# Propósito: un único contrato de CLI para run_e1.sh .. run_e6.sh (Liskov).
# No ejecuta nada: sólo interpreta argumentos y fija variables globales.
#
# Uso:  source scripts/lib/config.sh; source scripts/lib/logging.sh
#       source scripts/lib/cli.sh
# Ejemplo:
#   parse_common_cli "$@" || exit $?
#   (( CLI_HELP )) && { usage; exit 0; }

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    printf 'Error: cli.sh debe sourcearse, no ejecutarse.\n' >&2
    exit 2
fi
if [[ -n "${__PG5_CLI_SH:-}" ]]; then return 0; fi
readonly __PG5_CLI_SH=1

CLI_EXTRA=()

# print_common_cli_options - Bloque de opciones compartido por todos los run_eN.sh.
print_common_cli_options() {
    cat <<EOF
  -h, --help           Muestra esta ayuda.
  -n, --dry-run        Imprime los comandos sin ejecutarlos.
  -v, --verbose        Habilita logs de depuración.
  -j, --jobs N         Máximo de corridas en paralelo (default: $MAX_JOBS).
  -o, --output-dir D   Raíz de resultados (default: $RESULTS_DIR).
  -s, --sizes "64 128" Tamaños de matriz (default: "$SIZES").
      --only ETIQUETA  Corre sólo una configuración del barrido.
      --skip-run       Salta la simulación y sólo re-parsea stats (collect).
      --plot           Genera gráficos después del CSV (default).
      --no-plot        Omite el hook exp_plot.
      --clean          Borra $RESULTS_DIR/eN antes de correr.
      --strict         Los hooks no implementados fallan con código 3.

Códigos de salida: 0 OK · 1 error genérico · 2 uso incorrecto ·
                   3 no implementado (sólo strict) · 4 dependencia faltante.
EOF
}

# print_experiment_usage <id> <título> <descripción>
print_experiment_usage() {
    local id="$1" title="$2" description="$3"
    printf 'Uso: scripts/run_%s.sh [opciones]\n\n' "$id"
    printf '  %s\n  %s\n\n' "$title" "$description"
    print_common_cli_options
}

# parse_common_cli [args...] -> 0 OK, 2 uso incorrecto.
# Efectos: fija DRY_RUN, VERBOSE, MAX_JOBS, RESULTS_DIR, SIZES, ONLY_LABEL,
# SKIP_RUN, CLEAN, STRICT, CLI_HELP y CLI_EXTRA (argumentos tras "--").
parse_common_cli() {
    CLI_HELP=0
    CLI_EXTRA=()
    while (( $# > 0 )); do
        case "$1" in
            -h|--help)
                CLI_HELP=1; shift ;;
            -n|--dry-run)
                DRY_RUN=1; shift ;;
            -v|--verbose)
                VERBOSE=1; shift ;;
            -j|--jobs)
                (( $# >= 2 )) || { log_error "--jobs requiere un valor"; return 2; }
                MAX_JOBS="$2"; shift 2 ;;
            -j*)
                MAX_JOBS="${1#-j}"; shift ;;
            -o|--output-dir)
                (( $# >= 2 )) || { log_error "--output-dir requiere un valor"; return 2; }
                RESULTS_DIR="$2"; shift 2 ;;
            -s|--sizes)
                (( $# >= 2 )) || { log_error "--sizes requiere un valor"; return 2; }
                SIZES="$2"; shift 2 ;;
            --only)
                (( $# >= 2 )) || { log_error "--only requiere una etiqueta"; return 2; }
                ONLY_LABEL="$2"; shift 2 ;;
            --skip-run)
                SKIP_RUN=1; shift ;;
            --plot)
                PLOT_ENABLED=1; shift ;;
            --no-plot)
                PLOT_ENABLED=0; shift ;;
            --clean)
                CLEAN=1; shift ;;
            --strict)
                STRICT=1; shift ;;
            --)
                shift
                CLI_EXTRA+=("$@")
                break ;;
            *)
                log_error "opción desconocida: $1"
                return 2 ;;
        esac
    done

    if [[ ! "$MAX_JOBS" =~ ^[1-9][0-9]*$ ]]; then
        log_error "MAX_JOBS debe ser un entero positivo: $MAX_JOBS"
        return 2
    fi
    if [[ ! "$ROI_BLOCK_INDEX" =~ ^[0-9]+$ ]]; then
        log_error "ROI_BLOCK_INDEX debe ser un entero >= 0: $ROI_BLOCK_INDEX"
        return 2
    fi
    return 0
}
