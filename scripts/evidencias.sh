#!/usr/bin/env bash
#
# evidencias.sh - Genera los logs de evidencia de los issues #12, #13 y #14
# en docs/evidencias/.
#
# Uso: scripts/evidencias.sh {12|13|14|all}
#
# Requiere haber ejecutado antes setup_m5.sh y `scripts/build.sh cross`.

set -uo pipefail
# shellcheck source=env.sh
source "$(dirname "${BASH_SOURCE[0]}")/env.sh"

OUT="$REPO_ROOT/docs/evidencias"
mkdir -p "$OUT"
cd "$REPO_ROOT"

# Issue #12: resultados correctos con N=16 en nativo y en gem5
ev12() {
    {
        echo "### Nativo (x86, ASan + UBSan), N=16"
        scripts/build.sh native 2>&1 | grep -E "CORRECTO|error"

        echo; echo "### gem5 (AtomicSimpleCPU), N=16"
        /opt/gem5/build/ARM/gem5.opt -d /workspace/results/ev12/gemm_scalar "$SE" --cpu-type=AtomicSimpleCPU \
           -c /workspace/bin/gemm_scalar -o 16 2>&1 | grep -E "CORRECTO|Exiting"
        # hilos = nucleos: en modo SE hace falta un nucleo por hilo
        /opt/gem5/build/ARM/gem5.opt -d /workspace/results/ev12/gemm_omp "$SE" -n 4 --cpu-type=AtomicSimpleCPU \
           -c /workspace/bin/gemm_omp -o "16 4" 2>&1 | grep -E "CORRECTO|Exiting"
        /opt/gem5/build/ARM/gem5.opt -d /workspace/results/ev12/false_sharing "$SE" -n 4 --cpu-type=AtomicSimpleCPU \
           -c /workspace/bin/false_sharing -o "4 pad 1000" 2>&1 | grep -E "CORRECTO|Exiting"
    } 2>&1 | tee "$OUT/issue-12.txt"
}

# Issue #13: enlazado con libm5.a para AArch64
ev13() {
    [[ -f results/ev12/gemm_scalar/stats.txt ]] || ev12 >/dev/null
    local stats=results/ev12/gemm_scalar/stats.txt
    {
        echo "### 1. libm5.a es de AArch64"
        aarch64-linux-gnu-objdump -f "$M5_LIB_DIR/libm5.a" | grep -E "file format|architecture" | sort -u

        echo; echo "### 2. Binarios AArch64 estaticos"
        file bin/*

        echo; echo "### 3. Simbolos m5 enlazados en el binario (T = definido)"
        aarch64-linux-gnu-nm bin/gemm_scalar | grep -E " m5_(reset|dump)_stats$"

        echo; echo "### 4. Instrucciones dentro de m5_reset_stats"
        aarch64-linux-gnu-objdump -d bin/gemm_scalar | grep -A6 "<m5_reset_stats>:"

        echo; echo "### 5. gem5: la ROI se marca (2 bloques; el 1o es la ROI)"
        grep -c "Begin Simulation Statistics" "$stats"
        grep -nE "Begin Simulation Statistics|simInsts|simTicks" "$stats"
    } 2>&1 | tee "$OUT/issue-13.txt"
}

# Issue #14: false_sharing.c con y sin relleno a 64 bytes
ev14() {
    {
        echo "### Nativo con AddressSanitizer/UBSan (memoria segura)"
        scripts/build.sh native >/dev/null 2>&1
        bin-native/false_sharing 4 nopad 100000
        echo
        bin-native/false_sharing 4 pad 100000

        echo; echo "### gem5 (AArch64): misma disposicion, 4 nucleos"
        /opt/gem5/build/ARM/gem5.opt -d /workspace/results/ev14/nopad "$SE" -n 4 --cpu-type=TimingSimpleCPU --caches \
           -c /workspace/bin/false_sharing -o "4 nopad 1000" 2>&1 | grep -E "false_sharing|hilo|lineas"
        echo
        /opt/gem5/build/ARM/gem5.opt -d /workspace/results/ev14/pad "$SE" -n 4 --cpu-type=TimingSimpleCPU --caches \
           -c /workspace/bin/false_sharing -o "4 pad 1000" 2>&1 | grep -E "false_sharing|hilo|lineas"
    } 2>&1 | tee "$OUT/issue-14.txt"
}

case "${1:-}" in
    12) ev12 ;;
    13) ev13 ;;
    14) ev14 ;;
    all) ev12; ev13; ev14 ;;
    *) echo "uso: $0 {12|13|14|all}" >&2; exit 1 ;;
esac