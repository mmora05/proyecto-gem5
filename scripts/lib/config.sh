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
# gem5 puede ejecutarse de forma nativa o desde la imagen Docker del proyecto;
# la abstracción vive en lib/runner.sh (gem5_run). Las rutas de abajo son las que
# se ven DENTRO del entorno elegido (host o contenedor).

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

# --- gem5: abstracción de entorno (ver lib/runner.sh) ------------------------
# GEM5_MODE=auto usa el gem5.opt del host si existe; si no, Docker.
# Las rutas GEM5_BIN/GEM5_CONFIG se refieren al entorno elegido: en Docker son
# las rutas INTERNAS de la imagen; el repo se monta en la MISMA ruta absoluta.
GEM5_MODE="${GEM5_MODE:-auto}"                       # native|docker|auto
GEM5_DOCKER_IMAGE="${GEM5_DOCKER_IMAGE:-mmora05/gem5-env:latest}"
GEM5_ROOT="${GEM5_ROOT:-}"            # raíz de gem5 en el host (opcional).
GEM5_BIN="${GEM5_BIN:-/opt/gem5/build/ARM/gem5.opt}"
GEM5_BIN_MESI="${GEM5_BIN_MESI:-$GEM5_BIN}"    # E5: build PROTOCOL=MESI_Two_Level.
GEM5_BIN_MOESI="${GEM5_BIN_MOESI:-$GEM5_BIN}"  # E5: build PROTOCOL=MOESI_CMP_directory.
GEM5_CONFIG="${GEM5_CONFIG:-/opt/gem5/configs/deprecated/example/se.py}"
GEM5_PREFIX="${GEM5_PREFIX:-}"        # prefijo opcional heredado (e.g. "sudo docker ...").
GEM5_PROTOCOL="${GEM5_PROTOCOL:-}"    # mesi|moesi, vacío = GEM5_BIN genérico.

# Parámetros compartidos de la simulación (idénticos para las 3 CPU de E1).
GEM5_L1I_SIZE="${GEM5_L1I_SIZE:-32KiB}"
GEM5_L1D_SIZE="${GEM5_L1D_SIZE:-64KiB}"
GEM5_L2_SIZE="${GEM5_L2_SIZE:-2MiB}"
GEM5_CPU_CLOCK="${GEM5_CPU_CLOCK:-1GHz}"
GEM5_SYS_CLOCK="${GEM5_SYS_CLOCK:-1GHz}"
GEM5_MEM_SIZE="${GEM5_MEM_SIZE:-2GiB}"
E1_TIMEOUT="${E1_TIMEOUT:-900}"       # segundos por corrida; 0 desactiva timeout.

# Argumentos extra que un experimento puede pasar al parser (p.ej. E1 fija su
# patrón de etiquetas y su archivo de métricas). Por defecto, ninguno.
PARSER_EXTRA_ARGS=()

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

# Comando para invocar Docker. Por defecto sin sudo (usuario en el grupo docker).
# Si tu usuario no está en el grupo: DOCKER_USE_SUDO=1 scripts/run_all.sh
# Es un arreglo y no un texto porque IFS no incluye el espacio.
if [[ "${DOCKER_USE_SUDO:-0}" == 1 ]]; then
    DOCKER_CMD=(sudo docker)
else
    DOCKER_CMD=(docker)
fi