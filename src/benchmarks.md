## Reproducción de resultados (Semana 1)

### Requisitos
- Ubuntu/Debian con Docker y acceso a la imagen `mmora05/gem5-env:latest`.
- Ejecutar todo desde la raíz del repositorio.

### 1. Instalar dependencias (una vez)
```bash
sudo apt install gcc-aarch64-linux-gnu g++-aarch64-linux-gnu \
                 libc6-dev-arm64-cross qemu-user scons
sudo docker pull mmora05/gem5-env:latest
chmod +x scripts/*.sh
```

### 2. Obtener m5ops.h y compilar libm5.a (una vez)
```bash
scripts/setup_m5.sh
```

### 3. Cargar el entorno (en cada terminal nueva)
```bash
source scripts/env.sh
```

### 4. Compilar y validar los 4 programas
```bash
scripts/build.sh native   # x86 con ASan/UBSan, N=16
scripts/build.sh qemu     # AArch64 bajo QEMU, N=16, SVE con varios VL
scripts/build.sh cross    # AArch64 con m5ops para gem5 (genera bin/)
```

### 5. Prueba rápida en gem5
```bash
g5 -d /work/results/test $SE --cpu-type=AtomicSimpleCPU -c /work/bin/gemm_scalar -o 16
grep -c "Begin Simulation Statistics" results/test/stats.txt   # debe dar 2
```

### 6. Regenerar las evidencias (issues #12, #13, #14)
```bash
scripts/evidencias.sh all     # o: 12 | 13 | 14
# Salida en docs/evidencias/issue-12.txt, issue-13.txt, issue-14.txt
```

### Notas
- Los binarios (`bin/`, `bin-native/`, `bin-qemu/`) y `third_party/` no se versionan: se regeneran con los pasos anteriores.
- Si `results/` o `m5out/` quedan con dueño root: `sudo chown -R $USER:$USER results m5out`.
- Con `source scripts/env.sh` y `DOCKER=docker` se puede evitar `sudo` si el usuario está en el grupo `docker`.