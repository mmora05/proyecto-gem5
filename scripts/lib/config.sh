#!/usr/bin/env bash
# config.sh - Rutas del repositorio y valores por defecto del framework de experimentos.
#
# Propósito: único lugar donde se definen rutas y defaults. Todo es sobreescribible
# por variable de entorno antes de invocar cualquier script.
#
# Uso:  source scripts/lib/config.sh
# Ejemplo:
#   RESULTS_DIR=/tmp/resultados MAX_JOBS=2 scripts/run_e1.sh --dry-run
#
# Documentación: scripts/docu_scripts.md
# Nota: este módulo NO prescribe una ruta a gem5 porque en este repositorio no
# existe gem5.opt: README.md y scripts/env.sh lo ubican en /opt/gem5 dentro de
# la imagen Docker mmora05/gem5-env:latest. Ver los TODO de abajo.

# Guard: este archivo se sourcea, nunca se ejecuta directamente.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    printf 'Error: config.sh debe sourcearse, no ejecutarse.\n' >&2
    exit 2
fi
if [[ -n "${__PG5_CONFIG_SH:-}" ]]; then return 0; fi
readonly __PG5_CONFIG_SH=1

# --- Rutas derivadas (readonly: nadie las cambia en tiempo de ejecución) ------
LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly LIB_DIR
SCRIPTS_DIR="$(cd "$LIB_DIR/.." && pwd)"
readonly SCRIPTS_DIR
REPO_ROOT="$(cd "$SCRIPTS_DIR/.." && pwd)"
readonly REPO_ROOT
METRICS_DIR="$SCRIPTS_DIR/metrics"
readonly METRICS_DIR
PARSER="$SCRIPTS_DIR/parse_stats.py"
readonly PARSER

# --- Rutas de datos: sobreescribibles por entorno ----------------------------
# RESULTS_DIR: raíz de salidas; cada experimento escribe en $RESULTS_DIR/eN/.
RESULTS_DIR="${RESULTS_DIR:-$REPO_ROOT/results}"

# BIN_DIR existe en el repo: binarios AArch64 estáticos con m5ops.
BIN_DIR="${BIN_DIR:-$REPO_ROOT/bin}"

# SRC_DIR y CONFIG_DIR existen; CONFIG_DIR hoy sólo contiene documentación.
SRC_DIR="${SRC_DIR:-$REPO_ROOT/src}"
CONFIG_DIR="${CONFIG_DIR:-$REPO_ROOT/configs}"

# --- gem5: TODO: rutas no verificadas en este entorno ------------------------
# No hay gem5.opt dentro del repo (find . -name 'gem5.opt' -> vacío).
# El README indica /opt/gem5/build/ARM/gem5.opt DENTRO del contenedor Docker.
# GEM5_PREFIX permite anteponer un wrapper, p.ej.:
#   GEM5_PREFIX='sudo docker run --rm --user 1000:1000 -v /ruta/repo:/work IMAGE'
# TODO: al integrar la simulación real, decidir si se usa ese wrapper o un
# gem5.opt nativo, y documentar el comando exacto en scripts/docu_scripts.md.
GEM5_ROOT="${GEM5_ROOT:-}"            # TODO: confirmar ruta real de gem5.
GEM5_BIN="${GEM5_BIN:-}"              # TODO: confirmar ejecutable (gem5.opt/gem5.fast).
GEM5_BIN_MESI="${GEM5_BIN_MESI:-}"    # TODO: E5 requiere build con PROTOCOL=MESI_Two_Level.
GEM5_BIN_MOESI="${GEM5_BIN_MOESI:-}"  # TODO: E5 requiere build con PROTOCOL=MOESI_CMP_directory.
GEM5_CONFIG="${GEM5_CONFIG:-}"        # TODO: se.py de la imagen o configs/custom_se.py.
GEM5_PREFIX="${GEM5_PREFIX:-}"        # TODO: wrapper Docker (ver scripts/env.sh:g5).
GEM5_PROTOCOL="${GEM5_PROTOCOL:-}"    # mesi|moesi, vacío = GEM5_BIN genérico.

# --- Defaults de ejecución ---------------------------------------------------
MAX_JOBS="${MAX_JOBS:-4}"
SIZES="${SIZES:-64 128}"

# Índice (0-based) del bloque de estadísticas de la ROI dentro de stats.txt.
# En los stats.txt ya generados en este repo hay dos bloques: el primero
# (índice 0) corresponde a m5_reset_stats/m5_dump_stats y el segundo al volcado
# final. TODO: verificar con un stats.txt real de la versión v26.0.0.0-2-ge97d8fbfbe.
ROI_BLOCK_INDEX="${ROI_BLOCK_INDEX:-0}"
METRICS_FILE="${METRICS_FILE:-$METRICS_DIR/common.metrics}"

# Python y graficado (parse_stats.py + matplotlib, backend Agg).
PYTHON_BIN="${PYTHON_BIN:-python3}"
PLOT_FORMAT="${PLOT_FORMAT:-png}"
PLOT_ENABLED="${PLOT_ENABLED:-1}"   # 1 = --plot (default), 0 = --no-plot

# Estado global compartido (los CLI de los experimentos lo sobreescriben).
DRY_RUN="${DRY_RUN:-0}"
VERBOSE="${VERBOSE:-0}"
STRICT="${STRICT:-0}"
SKIP_RUN="${SKIP_RUN:-0}"
CLEAN="${CLEAN:-0}"
ONLY_LABEL="${ONLY_LABEL:-}"
CLI_HELP="${CLI_HELP:-0}"
NO_COLOR="${NO_COLOR:-}"
