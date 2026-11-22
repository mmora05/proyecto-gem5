# Guía de ejecución de E5 en gem5

E5 compara `MESI_Two_Level` y `MOESI_CMP_directory` con Ruby en modo SE (emulación de llamadas al sistema) y el modelo `TimingSimpleCPU`. La matriz incluye 12 corridas de falso compartido (`pad` y `nopad`, con 2, 4 y 8 núcleos para cada protocolo) y 6 corridas de GEMM paralelo (`N=128`, con esos mismos números de núcleos y protocolos). El benchmark de falso compartido usa 100.000 iteraciones por hilo.

Todos los comandos de esta guía se ejecutan en una terminal de Ubuntu, desde la raíz del repositorio. El punto de entrada del proyecto es `scripts/run_all.sh`.

## 1. Preparar el entorno

| Requisito | Para qué sirve |
| --- | --- |
| Ubuntu x86-64 con Bash, Docker y acceso a `sudo docker` | Ejecutar los simuladores empaquetados. Los programas que simula gem5 son AArch64. |
| Python 3 y utilidades de terminal como `realpath`, `grep`, `mktemp`, `unzip` y `tar` | Ejecutar el lanzador, extraer los paquetes y procesar las estadísticas. |
| Los dos artefactos de la corrida exitosa **Compilar gem5 para E5** en GitHub Actions | Cada paquete contiene `gem5.opt`, sus configuraciones y `gem5-commit.txt`. |
| `bin/false_sharing` y `bin/gemm_omp` | Benchmarks AArch64 estáticos, compilados con `m5ops` para marcar la región de interés. |

El generador `parse_e5.py` usa la biblioteca estándar de Python. El lanzador general también comprueba las dependencias compartidas del proyecto. Si indica que faltan `pandas` o `matplotlib`, pueden instalarse en un entorno virtual local:

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r scripts/requirements.txt
```

Si Ubuntu no tiene el módulo `venv`, el paquete correspondiente es `python3-venv`. La instalación de Docker está en [la guía de configuración del README](../README.md#guía-de-configuración-del-entorno-de-gem5-con-docker).

### Instalar los dos simuladores

Desde **Actions → Compilar gem5 para E5 → corrida exitosa → Artifacts**, descarguen `gem5-MESI_Two_Level.zip` y `gem5-MOESI_CMP_directory.zip`. Guárdenlos temporalmente en la raíz del repo y extraigan cada paquete en su carpeta:

```bash
(
    set -euo pipefail
    for protocolo in MESI_Two_Level MOESI_CMP_directory; do
        destino="$HOME/gem5-e5/$protocolo"
        mkdir -p "$destino"
        unzip -p "gem5-$protocolo.zip" "gem5-$protocolo.tar.gz" |
            tar -xzf - -C "$destino"
        test -x "$destino/gem5.opt"
        test -f "$destino/configs/deprecated/example/se.py"
        test -s "$destino/gem5-commit.txt"
    done
    cmp "$HOME/gem5-e5/MESI_Two_Level/gem5-commit.txt" \
        "$HOME/gem5-e5/MOESI_CMP_directory/gem5-commit.txt"
)
```

Por defecto, E5 usa la imagen `ghcr.io/gem5/ubuntu-22.04_all-dependencies:v26-0`. Docker la descarga en la primera ejecución si hace falta. Si los artefactos ya están extraídos con esta estructura, se pueden reutilizar en las siguientes corridas.

### Verificar los benchmarks

```bash
file bin/false_sharing bin/gemm_omp
```

Ambos deben aparecer como ejecutables ELF para AArch64. Si faltan o si se compilaron sin `m5ops`, sigan el modo `cross` del proyecto. Este modo usa SCons y el compilador cruzado AArch64. `scripts/setup_m5.sh` prepara la cabecera y la biblioteca en `third_party/gem5` a partir de la imagen base configurada por el equipo.

```bash
sudo apt install scons gcc-aarch64-linux-gnu g++-aarch64-linux-gnu
bash scripts/setup_m5.sh
M5_INCLUDE_DIR="$PWD/third_party/gem5/include" \
M5_LIB_DIR="$PWD/third_party/gem5/util/m5/build/arm64/out" \
    bash scripts/build.sh cross
```

## 2. Ejecutar

Ejecutar todos los experimentos disponibles:

```bash
bash scripts/run_all.sh
```

Ejecutar E5 completo y generar su CSV:

```bash
bash scripts/run_all.sh e5
```

Probar una sola configuración. Los resultados de esta prueba quedan en `results/prueba-e5/e5/`:

```bash
bash scripts/run_all.sh e5 -j 1 --no-plot -o results/prueba-e5 -- \
    --only MESI_Two_Level_nopad_c2
```

En esa carpeta debe aparecer el subdirectorio `MESI_Two_Level_nopad_c2`, con un `gem5.log` que indique `resultado=CORRECTO` y un `stats.txt` completo. El primer `--` separa las opciones del lanzador de las que recibe `run_e5.sh`. `-j 1` es opcional y limita la ejecución a una simulación simultánea.

Para reconstruir el CSV a partir de las corridas que dejó el lanzador en `results/e5/`:

```bash
bash scripts/run_all.sh e5 --no-plot -- --skip-run
```

Si las 18 corridas están en una carpeta de evidencia separada, indiquen su ruta. Este comando usa el lote archivado del equipo:

```bash
E5_RUNS_DIR=results/e5/corridas.cfX99U \
    bash scripts/run_all.sh e5 --no-plot -- --skip-run
```

Cuando aparezca `[e5] CSV generado en ...`, el procesamiento terminó. `wc -l results/e5/e5.csv` debe mostrar **19 líneas** para el barrido completo, contando el encabezado. `run_e5.sh` llama a `parse_e5.py` automáticamente.

## 3. Qué hace cada función

### `scripts/run_all.sh`

| Función | Responsabilidad |
| --- | --- |
| `main()` | Resuelve la selección de experimentos, construye los argumentos, ejecuta los scripts correspondientes y muestra el resumen de ejecución. |
| `discover_experiments()` | Encuentra los scripts `run_eN.sh` dentro de `scripts/`. |
| `build_forward_args()` | Pasa a cada experimento las opciones comunes y las opciones que el usuario escribió después de `--`. |

El flujo común de `scripts/lib/experiment_template.sh` ejecuta las funciones del experimento en orden. El lanzador puede usar `--list` para mostrar qué experimentos encontró.

### `scripts/run_e5.sh`

| Función | Responsabilidad |
| --- | --- |
| `main()` | Lee las opciones comunes, atiende la ayuda, valida la etiqueta de `--only`, prepara la ruta de resultados y llama al flujo común. |
| `exp_validate()` | Renueva la autorización de `sudo` antes de una ejecución real. |
| `exp_prepare()` | Cumple el punto de extensión del flujo común. E5 puede arrancar con los archivos descritos en esta guía. |
| `exp_configurations()` | Enumera las 18 combinaciones de protocolo, núcleos y caso. Cada etiqueta determina el directorio de salida. |
| `exp_run_one(etiqueta)` | Elige el protocolo, el benchmark y sus argumentos. Ejecuta gem5 en Docker y comprueba el resultado funcional y el cierre de las estadísticas. |
| `exp_collect()` | Ejecuta el parser sobre las 18 corridas. Escribe primero en un archivo temporal y publica `e5.csv` cuando el parser termina correctamente. Una prueba con `--only` guarda sus datos crudos. |
| `exp_plot()` y `exp_cleanup()` | Son puntos de extensión disponibles. La salida de esta implementación de E5 es el CSV y la evidencia por corrida. |

### `scripts/parse_e5.py`

| Función | Responsabilidad |
| --- | --- |
| `main()` | Recibe la carpeta del lote, procesa las 18 etiquetas esperadas y escribe el encabezado y las filas del CSV por salida estándar. |
| `read_roi(path)` | Comprueba que existan los bloques de la región de interés y del cierre. Lee el primero y extrae sus contadores. |
| `make_row(runs_dir, protocol, cores, case)` | Calcula una fila con parámetros de la corrida, tiempo simulado, tráfico de Ruby, latencia media de fallo e invalidaciones L1 desde estados estables. |

El tiempo del CSV sale de `simTicks / simFreq` y se expresa en microsegundos. El tráfico suma las categorías `system.ruby.network.msg_count.*`. La latencia del secuenciador Ruby está en ciclos. El conteo de invalidaciones usa las transiciones hacia `I` desde estados estables seleccionados para cada protocolo. Incluye `Inv` y `Fwd_GETX` cuando invalidan una línea y, en MOESI, también `MM → I` por `Fwd_GETS`.

## 4. Resultados y revisión de fallos

| Ubicación o mensaje | Qué revisar |
| --- | --- |
| `results/e5/<etiqueta>/gem5.log` | Salida del simulador y del benchmark. Buscar `resultado=CORRECTO` o el primer error. |
| `results/e5/<etiqueta>/stats.txt` | Estadísticas de esa simulación. El primer bloque corresponde a la región de interés. |
| `results/e5/<etiqueta>/config.ini` | Configuración efectiva de la simulación, útil para revisar núcleos, caché y memoria. |
| `results/e5/e5.csv` | Matriz consolidada. La columna `ruta_stats` permite rastrear cada fila hasta su evidencia. |
| `gem5.opt` o `se.py` faltante | Revisar la estructura de los artefactos extraídos en `~/gem5-e5/<protocolo>/`. |
| Falta un bloque de estadísticas | Revisar `gem5.log` y confirmar que el benchmark se compiló en modo `cross` con `m5ops`. |
| El parser informa que falta una corrida | Revisar la carpeta seleccionada, la etiqueta indicada y si se completó el barrido. El último CSV válido se conserva. |

Si los artefactos están en otro directorio, se puede indicar `E5_GEM5_DIR` al ejecutar el lanzador. `E5_RUNS_DIR` selecciona el directorio de entrada cuando se recuperan corridas archivadas, como en el ejemplo con `--skip-run`.

## 5. Integración al repositorio

Guardar esta guía como `scripts/guia_e5.md`. En el `README.md` de la raíz, dentro de **Resumen de Experimentos**, agregar el enlace `[Guía de E5](scripts/guia_e5.md)` en la fila de E5. También se puede enlazar desde [la documentación general de scripts](docu_scripts.md).

Subir la guía en la rama de trabajo de E5 y llevarla a `develop` mediante el PR de E5, de acuerdo con [el flujo de Git del equipo](../docs/git_workflow.md). Para un commit solo de documentación, usar `[DOCS] Documentar la ejecución y los resultados de E5`. El repo debe conservar el código, el CSV y los archivos de evidencia seleccionados de las corridas. Los ZIP de GitHub Actions y los simuladores de `~/gem5-e5` se distribuyen como artefactos.
