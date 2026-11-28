#!/usr/bin/env bash
set -euo pipefail
IFS=$'\t\n'

EXP_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$EXP_SCRIPT_DIR/lib/config.sh"
source "$EXP_SCRIPT_DIR/lib/cli.sh"
source "$EXP_SCRIPT_DIR/lib/experiment_template.sh"

readonly EXP_ID="e5"
readonly EXP_TITLE="Coherencia: MESI_Two_Level vs. MOESI_CMP_directory"
readonly EXP_DESCRIPTION="Compara falso compartido y GEMM paralelo con Ruby."
readonly E5_IMAGE="${E5_IMAGE:-ghcr.io/gem5/ubuntu-22.04_all-dependencies:v26-0}"
readonly E5_GEM5_DIR="${E5_GEM5_DIR:-$HOME/gem5-e5}"
readonly -a E5_PROTOCOLS=(MESI_Two_Level MOESI_CMP_directory)
readonly -a E5_CORES=(2 4 8)

exp_validate() {
    if (( DRY_RUN == 0 )); then
        require_docker_access || return
    fi
}

exp_prepare() { :; }

exp_configurations() {
    local protocolo nucleos caso
    for protocolo in "${E5_PROTOCOLS[@]}"; do
        for nucleos in "${E5_CORES[@]}"; do
            for caso in nopad pad gemm_n128; do
                printf '%s_%s_c%s\n' "$protocolo" "$caso" "$nucleos"
            done
        done
    done
}

exp_run_one() {
    local etiqueta="$1"
    local patron='^(MESI_Two_Level|MOESI_CMP_directory)_(nopad|pad|gemm_n128)_c([248])$'
    [[ "$etiqueta" =~ $patron ]] || return 2

    local protocolo="${BASH_REMATCH[1]}" caso="${BASH_REMATCH[2]}" nucleos="${BASH_REMATCH[3]}"
    local salida="$RESULTS_DIR/e5/$etiqueta"
    local gem5="/gem5-e5/$protocolo"
    local programa="false_sharing" argumentos="$nucleos $caso 100000"

    if [[ "$caso" == gemm_n128 ]]; then
        programa="gemm_omp"
        argumentos="128 $nucleos"
    fi

    if (( DRY_RUN == 0 )); then
        require_file "$BIN_DIR/$programa" || return
        require_file "$E5_GEM5_DIR/$protocolo/gem5.opt" || return
        require_file "$E5_GEM5_DIR/$protocolo/configs/deprecated/example/se.py" || return
    fi

    run_cmd_to_log "$salida/gem5.log" "${DOCKER_CMD[@]}" run --rm \
        --user "$(id -u):$(id -g)" \
        -v "$REPO_ROOT:$REPO_ROOT" -v "$RESULTS_DIR:$RESULTS_DIR" \
        -v "$BIN_DIR:$BIN_DIR:ro" -v "$E5_GEM5_DIR:/gem5-e5:ro" \
        -w "$REPO_ROOT" "$E5_IMAGE" \
        "$gem5/gem5.opt" -d "$salida" \
        "$gem5/configs/deprecated/example/se.py" \
        -n "$nucleos" --ruby --cpu-type=TimingSimpleCPU \
        -c "$BIN_DIR/$programa" -o "$argumentos" || {
            log_error "Falló $etiqueta. Revisá $salida/gem5.log"
            return 1
        }

    if (( DRY_RUN == 0 )); then
        if ! grep -Fq 'resultado=CORRECTO' "$salida/gem5.log" ||
           ! grep -Fq 'End Simulation Statistics' "$salida/stats.txt"; then
            log_error "Salida incompleta para $etiqueta. Revisá $salida"
            return 1
        fi
    fi
}

exp_collect() {
    if [[ -n "$ONLY_LABEL" ]]; then
        log_info "[e5] Corrida individual verificada. El CSV se genera con las 18 corridas."
        return 0
    fi

    local exp_dir="$RESULTS_DIR/e5"
    local corridas="${E5_RUNS_DIR:-$exp_dir}"
    local csv="$exp_dir/e5.csv"
    local tmp

    if (( DRY_RUN == 1 )); then
        run_cmd_to_file "$csv" "$PYTHON_BIN" "$EXP_SCRIPT_DIR/parse_e5.py" "$corridas"
        return
    fi

    mkdir -p "$exp_dir" || return
    tmp="$(mktemp "$exp_dir/.e5.csv.XXXXXX")" || return
    if run_cmd_to_file "$tmp" "$PYTHON_BIN" "$EXP_SCRIPT_DIR/parse_e5.py" "$corridas" &&
       mv -f -- "$tmp" "$csv"; then
        log_info "[e5] CSV generado en $csv"
    else
        rm -f -- "$tmp"
        return 1
    fi
}
exp_plot() {
    if [[ -n "$ONLY_LABEL" ]]; then
        return 0
    fi

    local exp_dir="$RESULTS_DIR/$EXP_ID"
    run_cmd "$PYTHON_BIN" "$EXP_SCRIPT_DIR/plot_e5_e6.py" \
        "$EXP_ID" "$exp_dir/$EXP_ID.csv" "$exp_dir/plots" \
        --format "$PLOT_FORMAT"
}
exp_cleanup() { :; }

main() {
    parse_common_cli "$@" || return $?
    if (( CLI_HELP == 1 )); then
        print_experiment_usage "$EXP_ID" "$EXP_TITLE" "$EXP_DESCRIPTION"
        return 0
    fi
    # if (( SKIP_RUN == 1 )); then
    #     log_error "[e5] --skip-run requiere que se integre el generador de CSV."
    #     return 2
    # fi
    if (( SKIP_RUN == 1 && CLEAN == 1 )); then
        log_error "[e5] --skip-run y --clean no se pueden combinar."
        return 2
    fi
    if [[ -n "$ONLY_LABEL" ]] && ! exp_configurations | grep -Fx -- "$ONLY_LABEL" >/dev/null; then
        log_error "Configuración E5 desconocida: $ONLY_LABEL"
        return 2
    fi
    RESULTS_DIR="$(realpath -m -- "$RESULTS_DIR")"
    run_experiment_pipeline
}

main "$@"