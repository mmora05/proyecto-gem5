# Directorio de Configuraciones de gem5 (`configs/`)

Este directorio contiene la documentación del proyecto sobre la configuración del sistema simulado por **gem5** (núcleos, jerarquía de memoria, protocolos de coherencia y parámetros microarquitectónicos). No incluye scripts propios: el `se.py` que ejecutan los experimentos se toma de la imagen de Docker o de los artefactos de E5/E6.

---

## Estructura de Archivos

* **`docu_configs.md`**: este archivo; resume los parámetros de `configs/deprecated/example/se.py` que usan `scripts/run_e1.sh` … `scripts/run_e6.sh`.

> **Nota:** `deprecated/example/se.py` y `custom_se.py` no están versionados en este repositorio. El primero existe dentro de la imagen `mmora05/gem5-env:latest` y de los builds extraídos en `$HOME/gem5-e5/<protocolo>/`; el segundo no existe en el estado actual del repo.

---

## Parámetros Frecuentes en Comandos

| Parámetro | Descripción | Valores Típicos |
| :--- | :--- | :--- |
| `--cpu-type` | Tipo de modelo de CPU | `TimingSimpleCPU`, `MinorCPU`, `O3CPU` |
| `-n` | Número de núcleos simulados | `1`, `2`, `4`, `8` |
| `--caches` | Habilita caché L1 de Instrucciones y Datos | N/A |
| `--l2cache` | Habilita caché L2 unificada | N/A |
| `--ruby` | Activa el subsistema de memoria Ruby (E5 y E6) | N/A |
| `-c` | Binario AArch64 que ejecuta gem5 | `bin/gemm_scalar`, `bin/gemm_sve`, `bin/gemm_omp`, `bin/false_sharing` |
| `-o` | Argumentos pasados al binario | `"128 4"`, `"2 nopad 100000"` |
| `-P` | Sobrescribe un parámetro interno del sistema | `system.cpu[0].issueWidth=2`, `system.cpu[0].isa[0].sve_vl_se=2` |
