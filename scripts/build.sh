#!/usr/bin/env bash
#
# build.sh - Compila y valida los 4 programas de src/.
#
# Uso: scripts/build.sh <modo>
#
#   native  Compila con el gcc del equipo (x86) usando AddressSanitizer y
#           UBSan, y ejecuta N=16. Valida logica y seguridad de memoria.
#           (gemm_sve se omite: SVE no existe en x86.)
#   qemu    Compila para AArch64 (estatico, sin m5ops) y ejecuta N=16 con
#           qemu-aarch64, incluido gemm_sve con varios VL. Valida los binarios
#           ARM antes de pasarlos a gem5.
#   cross   Compila para AArch64 (estatico) CON m5ops para correr en gem5.
#           Requiere M5_INCLUDE_DIR (carpeta que contiene gem5/m5ops.h) y
#           M5_LIB_DIR (carpeta que contiene libm5.a compilada para arm64).
#           Binarios en bin/.
#
# Variables opcionales: CROSS_PREFIX (def. aarch64-linux-gnu-), JOBS_N (def. 16).

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/src"
COMMON_SRC=("$SRC"/common/*.c)
CROSS_PREFIX="${CROSS_PREFIX:-aarch64-linux-gnu-}"
CHECK_N="${CHECK_N:-16}"

WARN_FLAGS=(-std=c11 -Wall -Wextra -Wpedantic -Wshadow -Wconversion)

# Librerias a enlazar. Deben ir DESPUES de los fuentes en la linea del
# compilador; en modo cross se rellena con -lm5.
LDLIBS=()

die() { echo "error: $*" >&2; exit 1; }

# build_one <compilador> <salida> <fuente> <flags especificos...>
build_one() {
    local cc="$1" out="$2" src="$3"; shift 3
    echo "  CC  $(basename "$out")"
    "$cc" "${WARN_FLAGS[@]}" -I"$SRC" "$@" "$src" "${COMMON_SRC[@]}" -o "$out" \
        ${LDLIBS[@]+"${LDLIBS[@]}"}
}

# Compila los 4 programas con la misma politica de optimizacion.
#   scalar/omp: sin autovectorizar (linea base escalar real).
#   sve:        -O3 con SVE.
build_all() {
    local cc="$1" outdir="$2"; shift 2
    local extra=("$@")           # flags comunes del modo (m5ops, -static, ...)
    mkdir -p "$outdir"

    build_one "$cc" "$outdir/gemm_scalar"   "$SRC/gemm_scalar.c" \
        -O2 -fno-tree-vectorize "${extra[@]}" -pthread
    build_one "$cc" "$outdir/gemm_omp"      "$SRC/gemm_omp.c" \
        -O2 -fno-tree-vectorize -fopenmp "${extra[@]}" -pthread
    build_one "$cc" "$outdir/false_sharing" "$SRC/false_sharing.c" \
        -O2 "${extra[@]}" -pthread
    if [[ "${WITH_SVE:-0}" == "1" ]]; then
        build_one "$cc" "$outdir/gemm_sve"  "$SRC/gemm_sve.c" \
            -O3 -march=armv8-a+sve "${extra[@]}" -pthread
    fi
}

mode_native() {
    local out="$ROOT/bin-native"
    echo "== native: gcc + ASan/UBSan =="
    build_all gcc "$out" -g -fsanitize=address,undefined -fno-omit-frame-pointer
    run_checks "$out" ""
}

mode_qemu() {
    command -v "${CROSS_PREFIX}gcc" >/dev/null || die "falta ${CROSS_PREFIX}gcc (gcc-aarch64-linux-gnu)"
    command -v qemu-aarch64 >/dev/null || die "falta qemu-aarch64 (qemu-user)"
    local out="$ROOT/bin-qemu"
    echo "== qemu: AArch64 estatico sin m5ops =="
    WITH_SVE=1 build_all "${CROSS_PREFIX}gcc" "$out" -static
    run_checks "$out" "qemu-aarch64 -cpu max,sve-max-vq=4"
    echo "-- gemm_sve con distintos VL (QEMU) --"
    # vq = VL/128 bits. QEMU en modo usuario no pasa de 512 bits por defecto;
    # los VL de 768/1024 se prueban directamente en gem5 (sve_vl_se).
    for vq in 1 2 4; do
        qemu-aarch64 -cpu "max,sve-max-vq=$vq" "$out/gemm_sve" "$CHECK_N"
    done
}

mode_cross() {
    command -v "${CROSS_PREFIX}gcc" >/dev/null || die "falta ${CROSS_PREFIX}gcc"
    [[ -n "${M5_INCLUDE_DIR:-}" && -f "$M5_INCLUDE_DIR/gem5/m5ops.h" ]] \
        || die "M5_INCLUDE_DIR debe contener gem5/m5ops.h"
    [[ -n "${M5_LIB_DIR:-}" && -f "$M5_LIB_DIR/libm5.a" ]] \
        || die "M5_LIB_DIR debe contener libm5.a (compilada para arm64)"
    local out="$ROOT/bin"
    echo "== cross: AArch64 estatico con m5ops (para gem5) =="
    LDLIBS=(-lm5)
    WITH_SVE=1 build_all "${CROSS_PREFIX}gcc" "$out" -static -DUSE_M5OPS \
        -I"$M5_INCLUDE_DIR" -L"$M5_LIB_DIR"
    echo "Binarios en $out. Compruebe con: file $out/*"
}

# run_checks <directorio> <prefijo de ejecucion>  (N = CHECK_N)
run_checks() {
    local dir="$1" runner="$2"
    echo "-- ejecucion de verificacion (N=$CHECK_N) --"
    # shellcheck disable=SC2086
    $runner "$dir/gemm_scalar" "$CHECK_N"
    $runner "$dir/gemm_omp" "$CHECK_N" 4
    $runner "$dir/false_sharing" 4 nopad 1000
    $runner "$dir/false_sharing" 4 pad 1000
    if [[ -x "$dir/gemm_sve" ]]; then $runner "$dir/gemm_sve" "$CHECK_N"; fi
}

case "${1:-}" in
    native) mode_native ;;
    qemu)   mode_qemu ;;
    cross)  mode_cross ;;
    *) die "uso: $0 {native|qemu|cross}" ;;
esac