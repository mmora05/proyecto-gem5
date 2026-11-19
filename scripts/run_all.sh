#!/usr/bin/env bash
# run_all.sh - Script maestro: descubre y ejecuta experimentos en orden.
#
# Propósito: orquestar subprocesos (CLI común) y mostrar un resumen. No conoce
# detalles internos de los experimentos: los trata de forma intercambiable (LSP).
# El descubrimiento por glob hace que agregar run_e7.sh no requiera cambios (OCP).
#
# Uso: scripts/run_all.sh [selección] [opciones] [-- args extra para los experimentos]
# Ejemplo: scripts/run_all.sh -e 2,4 --dry-run -j 2
#          scripts/run_all.sh e1 e6 --verbose
#          scripts/run_all.sh --list
# Documentación: scripts/docu_scripts.md

set -euo pipefail
IFS=$' \t\n'

MASTER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$MASTER_DIR/lib/config.sh"
source "$MASTER_DIR/lib/logging.sh"
source "$MASTER_DIR/lib/checks.sh"

SHOW_HELP=0
LIST_ONLY=0
KEEP_GOING=0
SELECTION_GIVEN=0
declare -a SELECTION_TOKENS=() EXTRA_ARGS=() EXPERIMENTS=() CHOSEN=()
declare -a FORWARD_ARGS=() SUMMARY_ROWS=()
declare -A SEEN=()

print_usage() {
    cat <<EOF
Uso: scripts/run_all.sh [selección] [opciones] [-- args extra para los experimentos]

Selección (default: todos):
  all                    Todos los experimentos descubiertos (E1..E6)
  -e, --exp LISTA        Lista/rangos: -e 1,3,5   -e 2-4   -e 1,4-6
  e1 e4 ...              También se aceptan como argumentos posicionales
  -l, --list             Lista los experimentos disponibles con su título y sale

Opciones:
  -n, --dry-run          Reenviado a cada experimento
  -v, --verbose          Reenviado a cada experimento
  -j N                   Paralelismo máximo (default: $MAX_JOBS)
  -o DIR                 Raíz de resultados (default: $RESULTS_DIR)
      --plot             Genera gráficos después del CSV (default)
      --no-plot          Omite el hook exp_plot en los experimentos
      --strict           Los hooks no implementados fallan (código 3)
      --clean            Borra results/eN antes de correr
      --keep-going       No detenerse al primer fallo (default: detenerse)
  -h, --help             Muestra esta ayuda

Ejemplo: scripts/run_all.sh -e 2-4 --dry-run -j 2
EOF
}

# read_exp_field <script> <EXP_ID|EXP_TITLE|EXP_DESCRIPTION>
read_exp_field() {
    local file="$1" key="$2"
    sed -n "s/^readonly[[:space:]]\+${key}=\"\(.*\)\"$/\1/p" "$file"
}

# discover_experiments - Glob run_e[0-9]*.sh ordenado numéricamente.
discover_experiments() {
    local f
    local -a found=()
    for f in "$MASTER_DIR"/run_e[0-9]*.sh; do
        [[ -e "$f" ]] || continue
        found+=("$f")
    done
    if (( ${#found[@]} == 0 )); then
        log_error "no se encontraron scripts run_e*.sh en $MASTER_DIR"
        return 1
    fi
    mapfile -t EXPERIMENTS < <(printf '%s\n' "${found[@]}" | LC_ALL=C sort -V)
    return 0
}

add_experiment_number() {
    local n="$1" f exp_id
    if [[ -n "${SEEN[$n]:-}" ]]; then return 0; fi
    for f in "${EXPERIMENTS[@]}"; do
        exp_id="$(read_exp_field "$f" EXP_ID)"
        if [[ "$exp_id" == "e$n" ]]; then
            SEEN["$n"]=1
            CHOSEN+=("$f")
            return 0
        fi
    done
    log_error "experimento e$n no encontrado (use --list para ver los disponibles)"
    return 2
}

add_all_experiments() {
    local f
    for f in "${EXPERIMENTS[@]}"; do
        add_experiment_number "$(read_exp_field "$f" EXP_ID | sed 's/^e//')" || return $?
    done
}

# expand_selection - Convierte listas, rangos y "all" en CHOSEN (sin duplicados).
expand_selection() {
    local token part a b i
    local -a parts=()
    for token in "${SELECTION_TOKENS[@]}"; do
        if [[ "$token" == "all" ]]; then
            add_all_experiments || return $?
            continue
        fi
        IFS=',' read -r -a parts <<< "$token"
        for part in "${parts[@]}"; do
            if [[ "$part" =~ ^([0-9]+)-([0-9]+)$ ]]; then
                a="${BASH_REMATCH[1]}"
                b="${BASH_REMATCH[2]}"
                if (( a > b )); then
                    log_error "rango inválido: $part"
                    return 2
                fi
                for ((i = a; i <= b; i++)); do add_experiment_number "$i" || return 2; done
            elif [[ "$part" =~ ^[0-9]+$ ]]; then
                add_experiment_number "$part" || return 2
            else
                log_error "selección inválida: $part"
                return 2
            fi
        done
    done
    return 0
}

parse_master_args() {
    while (( $# > 0 )); do
        case "$1" in
            -h|--help)
                SHOW_HELP=1; shift ;;
            -l|--list)
                LIST_ONLY=1; shift ;;
            -e|--exp)
                (( $# >= 2 )) || { log_error "--exp requiere una lista"; return 2; }
                SELECTION_GIVEN=1; SELECTION_TOKENS+=("$2"); shift 2 ;;
            -e*)
                SELECTION_GIVEN=1; SELECTION_TOKENS+=("${1#-e}"); shift ;;
            all)
                SELECTION_GIVEN=1; SELECTION_TOKENS+=("all"); shift ;;
            e[0-9]*)
                SELECTION_GIVEN=1; SELECTION_TOKENS+=("${1#e}"); shift ;;
            [0-9]*)
                SELECTION_GIVEN=1; SELECTION_TOKENS+=("$1"); shift ;;
            -n|--dry-run)
                DRY_RUN=1; shift ;;
            -v|--verbose)
                VERBOSE=1; shift ;;
            -j|--jobs)
                (( $# >= 2 )) || { log_error "-j requiere un valor"; return 2; }
                MAX_JOBS="$2"; shift 2 ;;
            -o|--output-dir)
                (( $# >= 2 )) || { log_error "-o requiere un directorio"; return 2; }
                RESULTS_DIR="$2"; shift 2 ;;
            --plot)
                PLOT_ENABLED=1; shift ;;
            --no-plot)
                PLOT_ENABLED=0; shift ;;
            --strict)
                STRICT=1; shift ;;
            --clean)
                CLEAN=1; shift ;;
            --keep-going)
                KEEP_GOING=1; shift ;;
            --)
                shift
                EXTRA_ARGS+=("$@")
                break ;;
            *)
                log_error "argumento desconocido: $1"
                return 2 ;;
        esac
    done
    if [[ ! "$MAX_JOBS" =~ ^[1-9][0-9]*$ ]]; then
        log_error "MAX_JOBS debe ser un entero positivo: $MAX_JOBS"
        return 2
    fi
    return 0
}

build_forward_args() {
    FORWARD_ARGS=(-j "$MAX_JOBS" -o "$RESULTS_DIR")
    (( DRY_RUN == 1 )) && FORWARD_ARGS+=(--dry-run)
    (( VERBOSE == 1 )) && FORWARD_ARGS+=(--verbose)
    (( STRICT == 1 )) && FORWARD_ARGS+=(--strict)
    (( CLEAN == 1 )) && FORWARD_ARGS+=(--clean)
    if (( PLOT_ENABLED == 1 )); then
        FORWARD_ARGS+=(--plot)
    else
        FORWARD_ARGS+=(--no-plot)
    fi
    if (( ${#EXTRA_ARGS[@]} > 0 )); then FORWARD_ARGS+=("${EXTRA_ARGS[@]}"); fi
}

print_list() {
    local f id title
    printf 'Experimentos disponibles (%d):\n' "${#EXPERIMENTS[@]}"
    for f in "${EXPERIMENTS[@]}"; do
        id="$(read_exp_field "$f" EXP_ID)"
        title="$(read_exp_field "$f" EXP_TITLE)"
        printf '  %-5s %s\n' "$id" "$title"
    done
}

# preflight_dependencies - Una sola verificación antes de los experimentos.
# Se omite en --dry-run (basta el WARN corto de cada hijo) y cuando el parser no
# se usa porque se combinan --skip-run y --no-plot (opción extra tras "--").
preflight_dependencies() {
    if (( DRY_RUN == 1 )); then
        log_warn "dependencias no verificadas en --dry-run (ver docu_scripts.md)"
        return 0
    fi
    local arg skip_run=0 no_plot=$((1 - PLOT_ENABLED))
    for arg in "${EXTRA_ARGS[@]}"; do
        if [[ "$arg" == "--skip-run" ]]; then skip_run=1; fi
        if [[ "$arg" == "--no-plot" ]]; then no_plot=1; fi
        if [[ "$arg" == "--plot" ]]; then no_plot=0; fi
    done
    if (( skip_run == 1 && no_plot == 1 )); then
        log_debug "preflight de dependencias omitido: --skip-run con --no-plot"
        return 0
    fi
    check_python_plot_deps "$PYTHON_BIN" "$PARSER"
}

print_summary() {
    local row
    printf '\n=================== Resumen ===================\n'
    printf '%-12s %-10s %-8s %-10s\n' "Experimento" "Estado" "Código" "Duración"
    printf '%-12s %-10s %-8s %-10s\n' "-----------" "------" "------" "--------"
    for row in "${SUMMARY_ROWS[@]}"; do printf '%s\n' "$row"; done
    printf '===============================================\n'
}

main() {
    parse_master_args "$@" || return $?
    if (( SHOW_HELP == 1 )); then print_usage; return 0; fi

    discover_experiments || return 1
    if (( LIST_ONLY == 1 )); then print_list; return 0; fi

    if (( SELECTION_GIVEN == 0 )); then
        add_all_experiments || return $?
    else
        expand_selection || return $?
    fi

    build_forward_args
    preflight_dependencies

    local idx f id title start dur rc=0 status="" failures=0 stop=0
    SUMMARY_ROWS=()
    for ((idx = 0; idx < ${#CHOSEN[@]}; idx++)); do
        f="${CHOSEN[$idx]}"
        id="$(read_exp_field "$f" EXP_ID)"
        title="$(read_exp_field "$f" EXP_TITLE)"
        if (( stop == 1 )); then
            SUMMARY_ROWS+=("$(printf '%-12s %-10s %-8s %-10s' "$id" "OMITIDO" "-" "-")")
            continue
        fi
        start="$SECONDS"
        log_info "==> $id: $title"
        if bash "$f" "${FORWARD_ARGS[@]}"; then rc=0; else rc=$?; fi
        dur=$((SECONDS - start))
        if (( rc == 0 )); then
            status="OK"
        else
            status="FALLÓ"
            failures=$((failures + 1))
        fi
        SUMMARY_ROWS+=("$(printf '%-12s %-10s %-8s %-10s' "$id" "$status" "$rc" "${dur}s")")
        if (( rc != 0 && KEEP_GOING == 0 )); then stop=1; fi
    done

    print_summary
    log_info "fallos: $failures de ${#CHOSEN[@]} experimentos seleccionados"
    if (( failures == 0 )); then return 0; fi
    return 1
}

main "$@"
