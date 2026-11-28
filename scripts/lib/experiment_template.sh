#!/usr/bin/env bash
# experiment_template.sh - Pipeline común (Template Method) de los experimentos.
#
# Propósito: contener TODO el flujo repetitivo para que run_eN.sh sólo describa
# SU experimento mediante hooks. El pipeline es cerrado; los hooks son el punto
# de extensión (Open/Closed).
#
# Contrato de hooks (todos con default no-op + WARN):
#   exp_validate        -> valida dependencias del experimento.
#   exp_prepare         -> prepara datos/configuración antes de correr.
#   exp_configurations  -> escribe por stdout una etiqueta por configuración.
#   exp_run_one ETIQUETA-> lanza una corrida (usar gem5_run / run_cmd).
#   exp_collect         -> consolida CSV (llama a collect_csv).
#   exp_plot            -> genera gráficos (llama a parse_stats.py --plot).
#   exp_cleanup         -> limpieza posterior.
#
# Documentación de uso: scripts/docu_scripts.md
#
# Uso: source experiment_template.sh desde run_eN.sh, tras fijar EXP_ID,
#      EXP_TITLE y EXP_DESCRIPTION.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    printf 'Error: experiment_template.sh debe sourcearse, no ejecutarse.\n' >&2
    exit 2
fi
if [[ -n "${__PG5_TEMPLATE_SH:-}" ]]; then return 0; fi
readonly __PG5_TEMPLATE_SH=1

_TPL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$_TPL_DIR/config.sh"
source "$_TPL_DIR/logging.sh"
source "$_TPL_DIR/checks.sh"
source "$_TPL_DIR/runner.sh"
unset _TPL_DIR

# not_implemented <nombre_hook> -> 0 (modo normal) o 3 (STRICT=1).
not_implemented() {
    local hook="$1"
    log_warn "[${EXP_ID^^}] ${hook}: no implementado aún"
    if (( STRICT == 1 )); then return 3; fi
    return 0
}

# --- Implementaciones por defecto: no-op visible -----------------------------
exp_validate() {
    not_implemented "exp_validate" || return $?
    # checks.sh delega en parse_stats.py --check-deps; en modo normal sólo avisa.
    check_python_plot_deps "$PYTHON_BIN" "$PARSER"
    return 0
}

exp_prepare() {
    not_implemented "exp_prepare"
}

exp_configurations() {
    not_implemented "exp_configurations" || return $?
    # TODO: sustituir por las etiquetas reales del barrido de cada experimento.
    printf '%s\n' "placeholder"
}

exp_run_one() {
    local label="${1:-}"
    not_implemented "exp_run_one"
}

exp_collect() {
    not_implemented "exp_collect" || return $?
    collect_csv
}

exp_plot() {
    not_implemented "exp_plot" || return $?
    # El hook es no-op mientras no se implemente. En dry-run se muestra la orden
    # que se ejecutaría al implementarlo (así se ve el paso de gráficos).
    if (( DRY_RUN == 1 )); then
        local exp_dir="$RESULTS_DIR/$EXP_ID"
        run_cmd_to_file /dev/null "$PYTHON_BIN" "$PARSER" "$exp_dir" \
            --plot --plot-dir "$exp_dir/plots" --plot-format "$PLOT_FORMAT"
    fi
    return 0
}

exp_cleanup() {
    not_implemented "exp_cleanup"
}

# compute_cost <cores> <issue_width> <vl_bits> - Utilidad reutilizable (E6).
# TODO: validar enteros y decidir el redondeo de la división. Fórmula:
#       costo = cores * (issue_width / 2 + vl_bits / 128), con costo <= 32.
compute_cost() {
    local cores="$1" issue_width="$2" vl_bits="$3"
    log_debug "compute_cost (stub): cores=$cores width=$issue_width vl=$vl_bits"
    # TODO: printf del valor calculado cuando se implemente E6.
    :
}

# collect_csv - Invoca al parser sobre results/eN y escribe results/eN/eN.csv.
collect_csv() {
    local exp_dir="$RESULTS_DIR/$EXP_ID"
    local csv="$exp_dir/$EXP_ID.csv"
    local tmp="$csv.tmp.$$" rc=0
    if [[ ! -f "$PARSER" ]]; then
        log_error "parser no encontrado: $PARSER"
        return 4
    fi
    if (( DRY_RUN == 1 )); then
        run_cmd_to_file "$csv" "$PYTHON_BIN" "$PARSER" "$exp_dir" \
            --roi-block "$ROI_BLOCK_INDEX" "${PARSER_EXTRA_ARGS[@]}" --plot-format "$PLOT_FORMAT"
        return 0
    fi
    # El maestro ya imprimió el bloque completo: no repetirlo desde cada hijo.
    if deps_message_already_printed; then
        if (( STRICT == 1 )); then return 4; fi
        deps_short_warning   # se conserva el CSV previo; no repetir el aviso
        return 0
    fi
    # Escritura atómica: un parser que falla no debe truncar el CSV anterior.
    if run_cmd_to_file "$tmp" "$PYTHON_BIN" "$PARSER" "$exp_dir" \
        --roi-block "$ROI_BLOCK_INDEX" "${PARSER_EXTRA_ARGS[@]}" --plot-format "$PLOT_FORMAT"; then
        mv -f -- "$tmp" "$csv"
        return 0
    else
        rc=$?
    fi
    rm -f -- "$tmp"
    if (( rc == 4 && STRICT == 0 )); then
        log_warn "[$EXP_ID] collect_csv: dependencia faltante (código 4); se conserva el CSV previo"
        return 0
    fi
    return "$rc"
}

# pipeline_clean - Borra sólo el directorio del experimento cuando se pidió --clean.
pipeline_clean() {
    local exp_dir="$RESULTS_DIR/$EXP_ID"
    (( CLEAN == 1 )) || return 0
    run_cmd rm -rf -- "$exp_dir"
}

# run_experiment_pipeline - Orden fijo: validate -> prepare -> runs -> collect -> cleanup.
run_experiment_pipeline() {
    local configs_output="" rc=0 cfg="" label=""
    local -a configs=() filtered=()

    reset_jobs
    log_info "[$EXP_ID] iniciando pipeline: $EXP_TITLE"
    pipeline_clean || return $?

    if (( SKIP_RUN == 0 )); then
        exp_validate || return $?
        exp_prepare || return $?

        if configs_output="$(exp_configurations)"; then :; else rc=$?; return "$rc"; fi
        if [[ -n "$configs_output" ]]; then
            mapfile -t configs <<< "$configs_output"
        fi

        if [[ -n "$ONLY_LABEL" ]]; then
            for label in "${configs[@]}"; do
                if [[ "$label" == "$ONLY_LABEL" ]]; then filtered+=("$label"); fi
            done
            configs=("${filtered[@]}")
            if (( ${#configs[@]} == 0 )); then
                log_warn "[$EXP_ID] --only '$ONLY_LABEL' no coincide con ninguna configuración"
            fi
        fi

        for cfg in "${configs[@]}"; do
            launch_job "$cfg" exp_run_one "$cfg" || return $?
        done
        if wait_jobs; then :; else rc=$?; return "$rc"; fi
    else
        log_info "[$EXP_ID] --skip-run: se omite la simulación, sólo se recolecta"
    fi

    exp_collect || return $?
    if (( PLOT_ENABLED == 1 )); then
        exp_plot || return $?
    else
        log_info "[$EXP_ID] --no-plot: se omite el hook exp_plot"
    fi
    exp_cleanup || return $?
    log_info "[$EXP_ID] pipeline terminado correctamente"
    return 0
}
