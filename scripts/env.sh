# env.sh - Entorno comun. Uso (desde cualquier carpeta):  source scripts/env.sh
#
# Define:
#   g5 <args de gem5>   ejecuta gem5.opt dentro de Docker con el repo montado en /work
#   IMG, SE             imagen de Docker y script de configuracion (se.py)
#   M5_INCLUDE_DIR, M5_LIB_DIR   rutas de m5ops.h y libm5.a (las crea setup_m5.sh)
#
# Variables opcionales: DOCKER (def. "sudo docker"), GEM5_IMG.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMG="${GEM5_IMG:-mmora05/gem5-env:latest}"
SE=/opt/gem5/configs/deprecated/example/se.py

export M5_INCLUDE_DIR="${M5_INCLUDE_DIR:-$REPO_ROOT/third_party/gem5/include}"
export M5_LIB_DIR="${M5_LIB_DIR:-$REPO_ROOT/third_party/gem5/util/m5/build/arm64/out}"

# --user: los archivos de results/ quedan a nombre de tu usuario (no de root).
# -v:     el repo se ve como /work dentro del contenedor.
g5() {
    # shellcheck disable=SC2086
    ${DOCKER:-sudo docker} run --rm --user "$(id -u):$(id -g)" \
        -v "$REPO_ROOT":/work "$IMG" /opt/gem5/build/ARM/gem5.opt "$@"
}
