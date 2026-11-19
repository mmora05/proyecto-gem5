# Directorio de Scripts de Automatización (`scripts/`)

Este directorio contiene la infraestructura de scripts en Bash y Python responsable de automatizar la ejecución de barridos paramétricos y la extracción de datos cuantitativos.

---

## Contenido del Directorio

* **`parse_stats.py`**: Script en Python (pandas + matplotlib, backend `Agg`) que procesa los archivos `stats.txt` generados en la ROI por gem5 y consolida las métricas clave (ciclos, IPC, instrucciones, fallos de caché, mensajes de coherencia) en formato CSV. Único punto de entrada del parser; STDOUT = CSV puro.
* **`run_all.sh`**: Script maestro que descubre los experimentos por glob y los ejecuta en orden, mostrando una tabla resumen.
* **`run_e1.sh`**: Ejecución automatizada de la línea base (TimingSimple, Minor, O3) para matrices $N=64$ y $N=128$.
* **`run_e2.sh`**: Barrido de parámetros superescalares (ancho de emisión y tamaño del ROB).
* **`run_e3.sh`**: Barrido de longitudes vectoriales SVE (128 a 1024 bits).
* **`run_e4.sh`**: Evaluación de escalabilidad multinúcleo y aceleración (*speedup*).
* **`run_e5.sh`**: Evaluación de protocolos de coherencia (MESI vs. MOESI) y falso compartido.
* **`run_e6.sh`**: Exploración del espacio de diseño bajo la restricción de costo $\le 32$.
* **`lib/`**: Librería Bash compartida (`config`, `logging`, `checks`, `cli`, `runner`, `experiment_template`).
* **`metrics/common.metrics`**: Definiciones `columna_csv=stat.de.gem5` (por ahora ejemplos comentados).
* **`requirements.txt`**: Dependencias Python del parser (`pandas`, `matplotlib`).

---

## Uso Básico

Para ejecutar una batería de simulaciones y extraer sus métricas a un archivo CSV:

```bash
# Otorgar permisos de ejecución (si hiciera falta)
chmod +x scripts/*.sh scripts/parse_stats.py

# Correr el experimento deseado (regenera CSV y, por defecto, gráficos)
./scripts/run_e1.sh

# Procesar estadísticas hacia un archivo CSV consolidado (parser manual)
python3 scripts/parse_stats.py results/e1 > results/e1/e1.csv
```

> **Nota:** este es un esqueleto. Todavía no hay simulación real: los hooks
> avisan con un WARN y el pipeline continúa. Si faltan `pandas` o `matplotlib`,
> el parser falla con mensaje claro y código 4; la instalación recomendada en
> Ubuntu 24.04 es `sudo apt install python3-pandas python3-matplotlib` (ver
> **Requisitos e instalación de dependencias**).

---

# Automatización de experimentos (Paso 05)

Esqueleto ejecutable de extremo a extremo para los seis experimentos GEMM en gem5.
**Todavía no simula nada**: los hooks avisan con un WARN y el pipeline sigue. El
objetivo de esta etapa es verificar que cada pieza se invoca correctamente.

## Árbol

```text
scripts/
├─ run_all.sh                    # maestro: descubre, ordena y orquesta experimentos
├─ run_e1.sh … run_e6.sh         # un script por experimento (mismo CLI y códigos)
├─ parse_stats.py                # stats.txt (SOLO ROI) -> CSV + gráficos (pandas/matplotlib)
├─ requirements.txt              # pandas, matplotlib
├─ docu_scripts.md               # este archivo
├─ lib/
│  ├─ logging.sh                 # log_info/warn/error/debug (STDERR, color sólo TTY)
│  ├─ config.sh                  # rutas y defaults, todo sobreescribible por entorno
│  ├─ checks.sh                  # require_command / require_file / require_dir / check_python_plot_deps
│  ├─ cli.sh                     # parser de los flags comunes de los run_eN.sh
│  ├─ runner.sh                  # run_cmd, launch_job/wait_jobs, gem5_run
│  └─ experiment_template.sh     # pipeline (Template Method) + hooks + compute_cost
└─ metrics/
   └─ common.metrics             # "columna_csv=stat.de.gem5" (ejemplos comentados)
```

Salidas: `results/eN/<etiqueta>/` (se pasa a gem5 con `-d`),
`results/eN/eN.csv` (CSV consolidado) y `results/eN/plots/` (gráficos).
**`m5out/` no se toca.**

## Requisitos e instalación de dependencias

### Primeros pasos

1. Instalar dependencias (Opción A u Opción B, más abajo).
2. Verificar con `python3 scripts/parse_stats.py --check-deps`.
3. Listar los experimentos disponibles con `scripts/run_all.sh --list`.

Se necesita **bash**, **Python 3.8+** y los módulos Python **pandas** y
**matplotlib** (con backend `Agg`, sin pantalla). El mapeo módulo → paquete apt
está definido en un único lugar, la constante `APT_PACKAGES` de
`scripts/parse_stats.py`; los scripts Bash no lo duplican.

En Ubuntu 24.04 (Noble), `apt-cache policy python3-pandas python3-matplotlib`
reporta `python3-pandas 2.1.4+dfsg-7` y `python3-matplotlib 3.6.3-1ubuntu5`.
`scripts/requirements.txt` no fija versiones estrictas.

### Instalación de dependencias

**Opción A (recomendada en Ubuntu/Debian): instalar con apt**

```bash
sudo apt update
sudo apt install python3-pandas python3-matplotlib
```

**Opción B: entorno virtual (si no tienes sudo o quieres versiones fijas)**

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r scripts/requirements.txt
# Luego ejecuta los scripts con el entorno activado, o bien:
PYTHON_BIN="$PWD/.venv/bin/python" scripts/run_all.sh -e 2
```

**Si aparece `error: externally-managed-environment`**

Significa que usaste `pip install -r scripts/requirements.txt` con el Python del
sistema: Ubuntu 24.04 aplica PEP 668 y bloquea esa instalación. No lo soluciones
con `--break-system-packages` (puede dañar el sistema). Usa la Opción A (apt) o
la Opción B (venv). Los scripts **nunca ejecutan `sudo` ni instalan nada**: sólo
muestran los comandos exactos para que los copies y los ejecutes tú.

**Dentro del contenedor Docker**

Usa el mismo `apt` (Opción A) dentro del contenedor, o instala los paquetes al
construir la imagen añadiéndolos al `Dockerfile`. Esta guía no modifica el
`Dockerfile`: la instalación es responsabilidad de quien construye la imagen.

**Verificación**

```bash
python3 scripts/parse_stats.py --check-deps
```

Sólo intenta importar los módulos (no lee `stats.txt`): imprime `[INFO]
dependencias de Python OK (pandas, matplotlib)` por STDERR y devuelve `0` si
están todas; si falta alguna, devuelve `4` con el diagnóstico completo por
STDERR y nada por STDOUT. `run_all.sh` hace esta comprobación una sola vez al
inicio (salvo en `--dry-run` o con `--skip-run` + `--no-plot`): muestra el
mensaje completo una vez, exporta `DEPS_PREFLIGHT_DONE=1` y sigue con WARN
cortos en los experimentos; sin ese preflight, un `run_eN.sh` autónomo muestra
el mensaje completo.

## Referencia rápida de flags

### (a) `run_all.sh`

| Corta | Larga | Argumento | Descripción | Default | ¿Se reenvía? |
|---|---|---|---|---|---|
| `-h` | `--help` | — | Muestra la ayuda y sale | — | No |
| `-l` | `--list` | — | Lista experimentos descubiertos con su título | — | No |
| `-e` | `--exp` | `LISTA` | Selección: `1,3,5`, `2-4`, `1,4-6` | todos | No (selecciona) |
| — | `all` / `eN` | — | Selección posicional | todos | No (selecciona) |
| `-n` | `--dry-run` | — | No ejecuta comandos, los imprime | desactivado | **Sí** |
| `-v` | `--verbose` | — | Logs de depuración | desactivado | **Sí** |
| `-j` | `--jobs` | `N` | Máximo de corridas en paralelo | `MAX_JOBS=4` | **Sí** |
| `-o` | `--output-dir` | `DIR` | Raíz de resultados | `<repo>/results` | **Sí** |
| — | `--plot` | — | Generar gráficos tras el CSV | **activado** | **Sí** |
| — | `--no-plot` | — | Omitir el hook `exp_plot` | — | **Sí** |
| — | `--strict` | — | Los hooks no implementados fallan (código 3) | desactivado | **Sí** |
| — | `--clean` | — | Borrar `results/eN` antes de correr | desactivado | **Sí** |
| — | `--keep-going` | — | No detenerse al primer fallo | detenerse | No |
| — | `--` | args extra | Se reenvian tal cual a cada experimento | — | **Sí** |

### (b) `run_eN.sh` (idénticos en los 6)

| Corta | Larga | Argumento | Descripción | Default |
|---|---|---|---|---|
| `-h` | `--help` | — | Ayuda generada desde `usage()` | — |
| `-n` | `--dry-run` | — | Imprime comandos sin ejecutar | desactivado |
| `-v` | `--verbose` | — | Logs de depuración | desactivado |
| `-j` | `--jobs` | `N` | Paralelismo máximo | `MAX_JOBS=4` |
| `-o` | `--output-dir` | `DIR` | Raíz de resultados | `<repo>/results` |
| `-s` | `--sizes` | `"64 128"` | Tamaños de matriz | `"64 128"` |
| — | `--only` | `ETIQUETA` | Corre sólo una configuración | todas |
| — | `--skip-run` | — | Salta simulación; sólo re-parsea (`collect`) | desactivado |
| — | `--plot` | — | Genera gráficos después del CSV | **activado** |
| — | `--no-plot` | — | Omite `exp_plot` | — |
| — | `--clean` | — | Borra `results/eN` antes de correr | desactivado |
| — | `--strict` | — | Hooks no implementados fallan (código 3) | desactivado |

### (c) `parse_stats.py`

| Corta | Larga | Argumento | Descripción | Default |
|---|---|---|---|---|
| — | `results_dir` | `DIR` | Directorio de resultados (posicional; obligatorio salvo con `--check-deps`) | — |
| `-h` | `--help` | — | Muestra la ayuda (funciona sin pandas) | — |
| — | `--check-deps` | — | Sólo importa dependencias; `0` si están, `4` si falta algo (no lee stats) | desactivado |
| — | `--metrics` | `ARCHIVO` | `columna_csv=stat.gem5`, inyectado por parámetro | `<scripts>/metrics/common.metrics` |
| — | `--roi-block` | `N` | Índice 0-based del bloque ROI | `ROI_BLOCK_INDEX=0` |
| — | `--no-header` | — | No escribe cabecera CSV | cabecera sí |
| — | `--plot` | — | Genera gráficos además del CSV | desactivado en el parser (activado por los `run_eN.sh`) |
| — | `--plot-dir` | `DIR` | Directorio de gráficos | `<dir>/plots` |
| — | `--plot-format` | `{png,pdf,svg}` | Formato de gráfico | `PLOT_FORMAT=png` |

Ejemplo de contrato: `python3 scripts/parse_stats.py <dir> [--metrics ARCHIVO] [--roi-block N] [--no-header] > e2.csv`.
STDOUT contiene únicamente el CSV; todos los mensajes van a STDERR.

### (d) Variables de entorno

| Variable | Default | Uso |
|---|---|---|
| `RESULTS_DIR` | `<repo>/results` | Raíz de salidas (`-o` la reemplaza) |
| `BIN_DIR` | `<repo>/bin` | Binarios AArch64 con m5ops |
| `SRC_DIR` / `CONFIG_DIR` | `<repo>/src`, `<repo>/configs` | Fuentes y configs |
| `MAX_JOBS` | `4` | Paralelismo de `launch_job` (`-j` lo reemplaza) |
| `SIZES` | `"64 128"` | Tamaños de matriz (`-s` lo reemplaza) |
| `ROI_BLOCK_INDEX` | `0` | Índice 0-based del bloque ROI en `stats.txt` |
| `METRICS_FILE` | `<scripts>/metrics/common.metrics` | Columnas del CSV (si no se pasa `--metrics`) |
| `PYTHON_BIN` | `python3` | Intérprete para `parse_stats.py` |
| `PLOT_FORMAT` | `png` | Formato de gráfico (`--plot-format` lo reemplaza) |
| `PLOT_ENABLED` | `1` | `1` = `--plot`, `0` = `--no-plot` |
| `DEPS_PREFLIGHT_DONE` | `0` | Lo exporta el maestro tras imprimir el diagnóstico completo; los hijos muestran sólo un WARN corto |
| `GEM5_ROOT`, `GEM5_BIN` | vacíos (**TODO**) | No hay `gem5.opt` en el repo |
| `GEM5_BIN_MESI`, `GEM5_BIN_MOESI` | vacíos (**TODO**) | Dos builds para E5 |
| `GEM5_CONFIG`, `GEM5_PREFIX` | vacíos (**TODO**) | `se.py`/`custom_se.py` y wrapper Docker |
| `GEM5_PROTOCOL` | vacío | `mesi`/`moesi`: selecciona binario en `gem5_run` |
| `STRICT`, `DRY_RUN`, `VERBOSE`, `CLEAN`, `SKIP_RUN`, `ONLY_LABEL` | `0`/vacío | Igual que los flags |

### (e) Códigos de salida

| Código | Significado |
|---|---|
| `0` | OK |
| `1` | Error genérico |
| `2` | Uso incorrecto (flags/rangos inválidos) |
| `3` | No implementado (sólo con `--strict`) |
| `4` | Dependencia/archivo/directorio faltante (incluye pandas/matplotlib o `stats.txt` inexistente) |

### (f) Ejemplos listos para copiar

```bash
# Todos los experimentos
scripts/run_all.sh

# Solo E2
scripts/run_all.sh -e 2

# E2 y E4
scripts/run_all.sh -e 2,4

# Rango E3–E5
scripts/run_all.sh -e 3-5

# Dry-run de todo (muestra también el paso de gráficos)
scripts/run_all.sh --dry-run

# E2 con 4 jobs
scripts/run_all.sh -e 2 -j 4

# Reparsear sin volver a simular
scripts/run_e2.sh --skip-run

# Una sola configuración
scripts/run_e2.sh --only w2_rob64_n64

# Sin gráficos
scripts/run_e2.sh --no-plot
scripts/run_all.sh --no-plot -e 2

# Experimento autónomo (funciona desde cualquier cwd)
scripts/run_e3.sh --dry-run
cd /tmp && /ruta/absoluta/proyecto-gem5/scripts/run_e3.sh --dry-run

# Verificación de dependencias (primer paso)
python3 scripts/parse_stats.py --check-deps

# Parser manual, con y sin gráficos
python3 scripts/parse_stats.py results/e2 > /tmp/e2.csv
python3 scripts/parse_stats.py results/e2 --plot --plot-dir results/e2/plots > /tmp/e2.csv

# Sobreescribir una variable de entorno
GEM5_ROOT=/otra/ruta scripts/run_all.sh -e 1
```

---

## Principios SOLID aplicados

| Principio | Cómo se aplica aquí |
|---|---|
| **S — Responsabilidad única** | Cada archivo de `lib/` hace una cosa: `config` = rutas, `logging` = formato, `checks` = verificaciones, `cli` = argumentos, `runner` = ejecución/paralelismo, `template` = flujo. En Python, `parse_stats.py` separa la **extracción** (`parse_args`, `load_metrics_config`, `find_stats_files`, `extract_roi_block`, `extract_metric`) de la **construcción de datos** (`build_dataframe`, `write_csv`, ambos con pandas) y del **graficado** (`plot_results` + una función por tipo de gráfico con matplotlib). `write_csv` es la única función que escribe en STDOUT. |
| **O — Abierto/cerrado** | `run_all.sh` descubre `run_e[0-9]*.sh` con glob y `sort -V`: agregar `run_e7.sh` no requiere editar maestro ni librería. El pipeline Bash es cerrado y se extiende por hooks. En Python, `register_plotter` / `register_default_plotter` permiten añadir gráficos sin modificar `plot_results`: se registra una función nueva en el diccionario. |
| **L — Sustitución de Liskov** | Los seis experimentos comparten `usage`, `parse_common_cli`, flags, códigos de salida y estructura `results/eN/`. El maestro los invoca como `bash "$script" "${args[@]}"` sin conocer su contenido; `--plot/--no-plot` se reenvían de modo idéntico. |
| **I — Segregación de interfaces** | Contrato de hooks pequeño y granular, cada uno con default no-op + WARN (ahora también `exp_plot`). Cada script `source`a sólo lo que usa. Las dependencias externas están aisladas: pandas sólo en las funciones de DataFrame, matplotlib sólo en las de graficado; `--help` no las importa. |
| **D — Inversión de dependencias** | Los experimentos dependen de `gem5_run`, `run_cmd`, `log_*` y `config.sh`, nunca de binarios hardcodeados. El parser recibe `--metrics` por parámetro (no fija nombres de stats en el código) y elige el intérprete con `PYTHON_BIN`. Todo se inyecta por entorno o flags. |

---

## Cómo implementar un experimento

1. Copiar la estructura de `run_e1.sh` (o editar el `run_eN.sh` correspondiente).
2. Mantener `EXP_ID`, `EXP_TITLE`, `EXP_DESCRIPTION`, el `usage()` de una línea,
   `main()` y el guard `BASH_SOURCE == $0`. No tocar el pipeline.
3. Rellenar los hooks necesarios; los que no se rellenen siguen avisando:

```bash
# Devuelve una etiqueta por línea (el pipeline lanza una corrida por etiqueta).
exp_configurations() {
    printf '%s\n' o3_n64 o3_n128 minor_n64 minor_n128
}

# Prepara/valida dependencias (checks.sh devuelve 4 si falta algo).
exp_validate() {
    require_file "$BIN_DIR/gemm_scalar" || return $?
}

exp_prepare() { :; }

# Una corrida: todo pasa por gem5_run, que respeta --dry-run.
exp_run_one() {
    local label="$1" n="${1##*_n}" config_script="$GEM5_CONFIG"
    local out="$RESULTS_DIR/$EXP_ID/$label"
    GEM5_PROTOCOL="${GEM5_PROTOCOL:-}" \
        gem5_run "$out" --cpu-type O3CPU --caches --l2cache \
            -c "$BIN_DIR/gemm_scalar" "$n" || return $?
}

# El default ya llama a collect_csv; si se sobreescribe, hay que llamarla.
exp_collect() { collect_csv; }

# El default es no-op: avisa con WARN en real y muestra la orden en dry-run.
# Al implementarlo, invocar: "$PYTHON_BIN" "$PARSER" "$RESULTS_DIR/$EXP_ID" \
#   --plot --plot-dir "$RESULTS_DIR/$EXP_ID/plots" --plot-format "$PLOT_FORMAT"
exp_plot() { :; }
exp_cleanup() { :; }
```

4. Activar las columnas reales en `metrics/common.metrics` **después** de
   verificar los nombres de estadísticas de la versión de gem5 instalada.
5. Añadir gráficos específicos registrando funciones con
   `@register_plotter("eN")` o `@register_default_plotter` en `parse_stats.py`
   (o en un módulo auxiliar que se importe allí). No hace falta tocar
   `plot_results`.
6. Verificar: `bash -n scripts/*.sh scripts/lib/*.sh`,
   `python3 -m py_compile scripts/parse_stats.py` y
   `scripts/run_eN.sh --dry-run`. Un comando regenera CSV y gráficos:
   `scripts/run_eN.sh --clean` (default `--plot`).

---

## Notas sobre la ROI y el parser

- La región de interés va entre `m5_reset_stats()` y `m5_dump_stats()`
  (`src/common/roi.h`). Sólo se parsea ese bloque; nunca el de inicialización ni
  el volcado final. `ROI_BLOCK_INDEX`/`--roi-block` es 0-based y hay que
  contrastarlo con un `stats.txt` real de la versión `v26.0.0.0-2-ge97d8fbfbe`.
- En los `stats.txt` ya presentes en `results/ev12/` hay dos bloques; el
  índice `0` parece ser la ROI. Es una observación, no una confirmación.
- Directorio vacío o sin `stats.txt`: cabecera (o nada con `--no-header`), WARN
  por STDERR y código `0`. Directorio inexistente: código `4`.
- Si el parser devuelve `4` por dependencias faltantes, `collect_csv` avisa y
  conserva el CSV previo en modo normal (coherente con "sólo WARN" de
  `exp_validate`); con `--strict` el código `4` se propaga y falla. Cuando el
  maestro ya imprimió el diagnóstico (`DEPS_PREFLIGHT_DONE=1`), el hijo sólo
  muestra la línea corta y ni siquiera reintenta el parser.
- `__main__` de `parse_stats.py` llama a `main()`; `sys.exit(main())` propaga el
  código. Los errores de dependencia se convierten en
  `MissingDependencies(4)` (subclase de `ParserError`) para evitar tracebacks y
  duplicar el prefijo `[ERROR]`.
- `matplotlib.use("Agg")` se fija antes de importar `pyplot`: funciona en
  contenedor y terminal, sin pantalla. Los gráficos llevan ejes rotulados,
  unidades y leyenda.
- `E5` requiere `--ruby` y binarios MESI/MOESI distintos. `E4`/`E5` pueden
  necesitar pthreads estático si OpenMP falla en modo SE. `E3` debe confirmar
  `-fopt-info-vec` y el nombre del parámetro de VL (`sve_vl_se` sospechado).
- `E6` usa `compute_cost` (stub en `lib/experiment_template.sh`):
  `costo = cores × (Wissue/2 + VL/128) ≤ 32`, y depende de los CSV de E2–E5.

### Dependencias Python

Verificar con `python3 scripts/parse_stats.py --check-deps` (STDERR; `0`/`4`).
Si falta alguna (en este entorno falta `pandas`; `matplotlib 3.6.3` sí está),
seguir la **Instalación de dependencias** de arriba: Opción A con
`sudo apt install python3-pandas python3-matplotlib` u Opción B con venv y
`pip install -r scripts/requirements.txt`. No uses `pip` directo con el Python
del sistema (PEP 668). Los scripts no instalan nada: el parser falla con código
4 y el mensaje completo si las dependencias no están disponibles.
