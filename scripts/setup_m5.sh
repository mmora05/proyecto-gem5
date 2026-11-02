#!/usr/bin/env bash
#
# setup_m5.sh - Obtiene m5ops.h y compila libm5.a (AArch64) a partir de la
# imagen de Docker, para que coincidan con la version de gem5 que se usa.
#
# Resultado: third_party/gem5/include/gem5/m5ops.h
#            third_party/gem5/util/m5/build/arm64/out/libm5.a
#
# Se necesita la estructura gem5/include + gem5/util/m5 porque util/m5 busca
# las cabeceras en ../../include. Es idempotente (FORCE=1 para rehacerlo).
#
# Requisitos: docker, scons, aarch64-linux-gnu-gcc y aarch64-linux-gnu-g++.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMG="${GEM5_IMG:-mmora05/gem5-env:latest}"
DOCKER="${DOCKER:-sudo docker}"
DEST="$ROOT/third_party/gem5"
LIB="$DEST/util/m5/build/arm64/out/libm5.a"

die() { echo "error: $*" >&2; exit 1; }

for tool in scons aarch64-linux-gnu-gcc aarch64-linux-gnu-g++; do
    command -v "$tool" >/dev/null || die "falta '$tool' (sudo apt install scons gcc-aarch64-linux-gnu g++-aarch64-linux-gnu)"
done

if [[ -f "$LIB" && "${FORCE:-0}" != "1" ]]; then
    echo "libm5.a ya existe: $LIB (use FORCE=1 para rehacerlo)"
    exit 0
fi

echo "== Copiando include/ y util/m5 desde la imagen $IMG =="
rm -rf "$DEST"
mkdir -p "$DEST/util"
CID="$($DOCKER create "$IMG")"
trap '$DOCKER rm "$CID" >/dev/null' EXIT
$DOCKER cp "$CID:/opt/gem5/include"  "$DEST/include"
$DOCKER cp "$CID:/opt/gem5/util/m5"  "$DEST/util/m5"
sudo chown -R "$(id -u):$(id -g)" "$ROOT/third_party"

echo "== Compilando libm5.a para arm64 =="
( cd "$DEST/util/m5" && scons arm64.CROSS_COMPILE=aarch64-linux-gnu- build/arm64/out/m5 )

[[ -f "$LIB" ]] || die "no se genero $LIB"
aarch64-linux-gnu-objdump -f "$LIB" | grep -q "elf64-littleaarch64" \
    || die "libm5.a no es de AArch64"
echo "OK: $LIB"
