# Directorio de Configuraciones de gem5 (`configs/`)

Este directorio almacena los scripts de Python que definen la topología del sistema simulado por **gem5** (núcleos, jerarquía de memoria, buses, protocolos de coherencia y parámetros microarquitectónicos).

---

## Estructura de Scripts

* **`deprecated/example/se.py`**: Script estándar de gem5 para emulación a nivel de sistema (*System-Emulation*). Permite configurar de forma rápida parámetros como el tipo de CPU (`--cpu-type`), cantidad de núcleos (`-n`), cachés (`--caches`, `--l2cache`) y binario a ejecutar (`-c`).
* **`custom_se.py`** *(Opcional)*: Script personalizado del proyecto creado para sobreescribir fácilmente parámetros avanzados como el ancho de emisión (`issueWidth`), tamaño de ROB (`numROBEntries`) y la longitud vectorial SVE (`sve_vl_se`).

---

## Parámetros Frecuentes en Comandos

| Parámetro | Descripción | Valores Típicos |
| :--- | :--- | :--- |
| `--cpu-type` | Tipo de modelo de CPU | `TimingSimpleCPU`, `MinorCPU`, `O3CPU` |
| `-n` | Número de núcleos simulados | `1`, `2`, `4`, `8` |
| `--caches` | Habilita caché L1 de Instrucciones y Datos | N/A |
| `--l2cache` | Habilita caché L2 unificada | N/A |
| `--ruby` | Activa el subsistema de memoria Ruby (E5) | N/A |