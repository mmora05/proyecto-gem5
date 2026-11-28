# Proyecto Arquitectura de Computadoras: Multiplicación de Matrices (GEMM) en gem5

Este repositorio contiene la infraestructura de simulación, scripts de ejecución, códigos fuente y análisis cuantitativo para evaluar la aceleración de multiplicación de matrices ($C = A \times B$) sobre procesadores ARMv8/AArch64 utilizando el simulador de eventos discretos **gem5**.

---

## Estrategia de Trabajo y Bitácoras

* **Desarrollo Técnico (Grupal):** Coordinación mediante el tablero de tareas y los scripts integrados en este repositorio.
* **Aprendizaje Continuo (Individual):** Cada integrante del grupo mantiene su propia bitácora individual dentro de la carpeta `docs/` (evaluación AC1–AC4).

---

## Estructura del Repositorio

```text
proyecto-gem5/
├── .gitignore                               # Reglas para ignorar m5out, builds y binarios generados
├── Dockerfile                               # Definición del entorno Ubuntu 22.04 + gem5 + AArch64 GCC
├── README.md                                # Documentación general y guía de reproducción
├── gem5-MESI_Two_Level.zip                  # Artefacto de gem5 con Ruby MESI para E5/E6
├── gem5-MOESI_CMP_directory.zip             # Artefacto de gem5 con Ruby MOESI para E5/E6
├── bin/                                     # Binarios AArch64 con m5ops usados por los experimentos
│   ├── false_sharing                        # Microbenchmark de falso compartido para E5
│   ├── gemm_omp                             # GEMM paralelo (OpenMP/pthreads) para E4
│   ├── gemm_scalar                          # GEMM escalar de línea base para E1-E3
│   └── gemm_sve                             # GEMM vectorizado con SVE para E3
├── bin-native/                              # Binarios de validación x86 con ASan/UBSan (sin SVE)
│   ├── false_sharing                        # Validación nativa de falso compartido
│   ├── gemm_omp                             # Validación nativa de GEMM paralelo
│   └── gemm_scalar                          # Validación nativa de GEMM escalar
├── bin-qemu/                                # Binarios AArch64 sin m5ops para validación con QEMU
│   ├── false_sharing                        # Validación QEMU de falso compartido
│   ├── gemm_omp                             # Validación QEMU de GEMM paralelo
│   ├── gemm_scalar                          # Validación QEMU de GEMM escalar
│   └── gemm_sve                             # Validación QEMU de GEMM vectorizado
├── configs/                                 # Documentación de configuraciones; se.py se toma de la imagen
│   └── docu_configs.md                      # Guía de parámetros de se.py y topologías gem5
├── docs/                                    # Bitácoras, planes, reflexiones y documentación interna
│   ├── bitacora_Ana_Fallas.md               # Bitácora AC3 de Ana
│   ├── bitacora_Brayan_Pan.md               # Bitácora AC3 de Brayan
│   ├── bitacora_Gustavo_Padilla.md          # Bitácora AC3 de Gustavo
│   ├── bitacora_Mariano_Mora.md             # Bitácora AC3 de Mariano
│   ├── docu_docs.md                         # Descripción del directorio de documentación
│   ├── git_workflow.md                      # Estrategia de ramas y convenciones de commits
│   ├── guion_video.md                       # Guion del video final de conclusiones
│   ├── plan_aprendizaje_Ana_Fallas.md       # Plan AC1/AC2 de Ana
│   ├── plan_aprendizaje_Brayan_Pan.md       # Plan AC1/AC2 de Brayan
│   ├── plan_aprendizaje_Gustavo_Padilla.md  # Plan AC1/AC2 de Gustavo
│   ├── plan_aprendizaje_Mariano_Mora.md     # Plan AC1/AC2 de Mariano
│   ├── reflexion_critica_AC4_Ana.md         # Reflexión final AC4 de Ana
│   ├── reflexion_critica_AC4_Mariano.md     # Reflexión final AC4 de Mariano
│   └── evidencias/                          # Logs de evidencia de los issues del repositorio
│       ├── issue-12.txt                     # Evidencias de ejecución nativa y gem5
│       ├── issue-13.txt                     # Evidencias de libm5.a AArch64
│       └── issue-14.txt                     # Evidencias de alineación y falso compartido
├── report/                                  # Documentación del informe IEEE; fuentes no versionadas
│   └── docu_report.md                       # Descripción del informe técnico y sus entregables
├── results/                                 # CSV, análisis y salidas crudas de gem5 por experimento
│   ├── docu_results.md                      # Descripción del directorio de resultados
│   ├── e1/                                  # 6 corridas de línea base, e1.csv y análisis
│   ├── e2/                                  # 24 corridas de ancho/ROB, e2.csv y análisis
│   ├── e3/                                  # 10 corridas escalar/SVE, e3.csv y análisis
│   ├── e4/                                  # 8 corridas multiprocesador, e4.csv y análisis
│   ├── e5/                                  # 18 corridas MESI/MOESI, e5.csv y gráficos
│   ├── e6/                                  # 10 corridas de costo, e6.csv y gráficos
│   ├── ev12/                                # Corridas iniciales de gemm_scalar/omp y false_sharing
│   ├── ev14/                                # Corridas de contadores con pad y sin pad
│   ├── prueba-e5/                           # Corrida de prueba del flujo de E5
│   └── test/                                # Corrida suelta de verificación de gem5
├── scripts/                                 # Automatización de E1-E6, parsing de métricas y gráficos
│   ├── build.sh                             # Compila y valida los benchmarks en native/qemu/cross
│   ├── docu_scripts.md                      # Documentación del arnés de scripts
│   ├── env.sh                               # Entorno común y atajo g5 para gem5 en Docker
│   ├── evidencias.sh                        # Genera los logs de evidencia de los issues
│   ├── guia_e2.md                           # Guía de ejecución del experimento E2
│   ├── guia_e5.md                           # Guía de ejecución del experimento E5
│   ├── parse_e5.py                          # Consolida las 18 corridas de E5 en e5.csv
│   ├── parse_stats.py                       # Parsea bloques ROI y genera CSV y gráficos
│   ├── plot_e5_e6.py                        # Grafica los CSV de E5 y E6 sin simulaciones
│   ├── requirements.txt                     # Dependencias Python: pandas y matplotlib
│   ├── run_all.sh                           # Orquestador de E1-E6 con selección y resumen
│   ├── run_e1.sh                            # Experimento 1: línea base de un núcleo
│   ├── run_e2.sh                            # Experimento 2: ancho de emisión y ROB
│   ├── run_e3.sh                            # Experimento 3: SVE y longitud vectorial
│   ├── run_e4.sh                            # Experimento 4: multiprocesador OpenMP
│   ├── run_e5.sh                            # Experimento 5: coherencia MESI/MOESI
│   ├── run_e6.sh                            # Experimento 6: exploración bajo presupuesto
│   ├── setup_m5.sh                          # Copia m5ops.h y compila libm5.a para AArch64
│   ├── lib/                                 # Librerías Bash compartidas por los experimentos
│   │   ├── checks.sh                        # Verificación de dependencias y archivos
│   │   ├── cli.sh                           # Parser de opciones comunes de run_eN.sh
│   │   ├── config.sh                        # Rutas y valores por defecto del arnés
│   │   ├── experiment_template.sh           # Pipeline común: validar, correr, collect, plot
│   │   ├── logging.sh                       # Registro de mensajes en stderr
│   │   └── runner.sh                        # Ejecución local/Docker y pool de trabajos
│   └── metrics/                             # Definiciones de columnas CSV por experimento
│       ├── common.metrics                   # Esqueleto de columnas comunes (sin activar)
│       ├── e1.metrics                       # Columnas verificadas para E1
│       ├── e2.metrics                       # Columnas verificadas para E2
│       ├── e3.metrics                       # Columnas verificadas para E3
│       └── e4.metrics                       # Columnas verificadas para E4
└── src/                                     # Fuentes C y common/; ejecutables generados en bin*/
    ├── benchmarks.md                        # Instrucciones de reproducción de la Semana 1
    ├── false_sharing.c                      # Microbenchmark de falso compartido para E5
    ├── gemm_omp.c                           # GEMM escalar paralelo por filas para E4
    ├── gemm_scalar.c                        # GEMM escalar con ROI para E1, E2 y base de E3
    ├── gemm_sve.c                           # GEMM vectorizado con intrínsecos ACLE para E3
    ├── hola                                 # Binario ARM de prueba (se regenera desde hola.c)
    ├── hola.c                               # Prueba de "Hola mundo" en ARM
    └── common/                              # Utilidades compartidas por todos los benchmarks
        ├── args.c                           # Lectura segura de argumentos de línea de comandos
        ├── args.h                           # Declaración del parser de argumentos
        ├── bench.c                          # Banco de pruebas GEMM: init, ROI y verificación
        ├── bench.h                          # Interfaz del banco de pruebas GEMM
        ├── gemm.h                           # Contrato común de los kernels GEMM
        ├── matrix.c                         # Creación y liberación de matrices alineadas
        ├── matrix.h                         # Matriz densa float en orden por filas
        ├── mem.c                            # Asignación alineada y comprobación de desbordamiento
        ├── mem.h                            # Interfaz de asignación alineada
        ├── roi.h                            # Marcadores ROI basados en m5ops cuando está activado
        ├── status.h                         # Códigos de resultado compartidos
        ├── threads.c                        # Lanzador de hilos POSIX y reparto de trabajo
        ├── threads.h                        # Interfaz del lanzador de hilos
        ├── verify.c                         # Comparación del resultado contra referencia double
        └── verify.h                         # Interfaz de verificación numérica
```

---

## Guía de Configuración del Entorno de gem5 con Docker

Esta guía detalla los pasos para clonar el repositorio del proyecto, levantar el entorno estandarizado en Docker y ejecutar la prueba "Hola Mundo" en arquitectura ARM para verificar el funcionamiento correcto del sistema.

### 1. Clonar el repositorio del proyecto
Abre una terminal y clona el repositorio en tu computadora:
```bash
git clone https://github.com/mmora05/proyecto-gem5.git
cd proyecto-gem5
```

### 2. Instalacion de Docker
*(Nota: Si tu usuario no cuenta con permisos directos para usar Docker, anteponga `sudo` a los comandos).*

Realizar la instalacion de Docker: 

```bash
sudo apt install docker.io
```

Crear la cuenta de Docker si no se cuenta con ella, al ingresar el comando se ingresan las credenciales en el sitio web dado por el comando:

```bash
sudo docker login
```

### 3. Ejecutar el contenedor interactivo
Monta la carpeta local de trabajo dentro del contenedor ejecutando:
```bash
sudo docker pull mmora05/gem5-env:latest
```
Este proceso de descarga tarda un tiempo considerable, pero es mas rapido que la compilacion local de GEM5, por lo que al ejecutar el comando se debe esperar hasta que termine la descarga del contenedor de Docker.

```bash
sudo docker run -it --rm -v $(pwd):/workspace mmora05/gem5-env:latest /bin/bash
```
Una vez dentro del contenedor, la consola se ubicará automáticamente en `/workspace`.

---

## Verificación: Ejecutar el "Hola Mundo" en ARM (Modo SE)

El código de prueba `hola.c` ya se encuentra incluido en la carpeta `src/`. Para verificar que el compilador cruzado y gem5 responden adecuadamente, ejecute los siguientes comandos dentro del contenedor:

### Paso A: Compilar de forma cruzada para ARM (AArch64)
Utilice el compilador cruzado preinstalado para generar el binario ejecutable ARM a partir del fuente que está en `src/`:
```bash
aarch64-linux-gnu-gcc -O2 -static src/hola.c -o src/hola
```

### Paso B: Ejecutar la simulación en gem5
Ejecute la simulación utilizando el binario optimizado de gem5 y el script de emulación por software (`se.py`):
```bash
/opt/gem5/build/ARM/gem5.opt /opt/gem5/configs/deprecated/example/se.py -c src/hola
```

### Resultado esperado
La consola debe imprimir la salida del programa y finalizar la sesión de simulación:
```text
¡Hola mundo desde ARM en gem5!
Exiting @ tick 3470000 because_exiting with last active thread context
```
Al finalizar, se generará de manera automática la carpeta `m5out/` conteniendo el archivo `stats.txt` con las métricas de ejecución.

---

## Versión de gem5

Se utiliza el siguiente comando desde la raiz del proyecto para consultar la version de gem5 disponible como imagen dentro del contenedor de Docker: 

```bash 
sudo docker run --rm mmora05/gem5-env:latest git -C /opt/gem5 describe --tags --always
```

Se obtiene la versión disponible para la realización del proyecto: 

```bash 
v26.0.0.0-2-ge97d8fbfbe
```


## Visualización de Tipos de CPU Disponibles en gem5

Para verificar el listado completo de modelos y clases de CPU soportados por la compilación de gem5 instalada dentro del entorno Docker, se puede ejecutar el script `se.py` utilizando la bandera `--list-cpu-types`.

### 1. Ejecución desde la máquina host (Terminal externa)
Fuera del contenedor,usando la imagen `mmora05/gem5-env:latest`:

```bash
sudo docker run --rm mmora05/gem5-env:latest /opt/gem5/build/ARM/gem5.opt /opt/gem5/configs/deprecated/example/se.py --list-cpu-types
```
### 2.Ejecución dentro del contenedor 
Estando dentro del workspace del contenedor de Docker: 

```bash
/opt/gem5/build/ARM/gem5.opt /opt/gem5/configs/deprecated/example/se.py --list-cpu-types
```

### CPU's disponibles
Utilizando los comandos anteriores, se verifican los tipos de cpu disponibles para la versión de gem5 existente en el Docker: 


#### CPUs simples (SimpleCPU)

Modelos funcionales sin pipeline detallado. Son rápidos y sirven para pruebas de corrección y exploración inicial.

| CPU | Descripción |
|---|---|
| `AtomicSimpleCPU` | Ejecuta un número configurable de instrucciones por ciclo usando el modo de memoria **atomic** (simplificado, sin temporización detallada de memoria). Es el más rápido. Útil para *fast-forward*, arranque de SO y creación de checkpoints. |
| `ArmAtomicSimpleCPU` | Variante de `AtomicSimpleCPU` específica para ARM. Mismas características: modo de memoria atomic y N instrucciones por ciclo. |
| `BaseAtomicSimpleCPU` | Clase base de `AtomicSimpleCPU`. Define los parámetros comunes; normalmente no se usa directamente. |
| `TimingSimpleCPU` | CPU simple en modo de memoria **timing**: modela latencias de acceso a memoria y caché, pero no tiene pipeline (una instrucción a la vez, espera cada acceso). Más preciso que Atomic, más lento. |
| `ArmTimingSimpleCPU` | Variante ARM de `TimingSimpleCPU`. |
| `BaseTimingSimpleCPU` | Clase base de `TimingSimpleCPU`. |
| `NonCachingSimpleCPU` | Basado en la CPU atomic, pero hace que el sistema de memoria **evite las cachés**. Es algo más rápido en algunos casos. Su propósito principal es sustituir a las CPUs virtualizadas por hardware (KVM) para hacer *stress-testing* del sistema de memoria. |
| `ArmNonCachingSimpleCPU` | Variante ARM de `NonCachingSimpleCPU`. |
| `BaseNonCachingSimpleCPU` | Clase base de `NonCachingSimpleCPU`. |

#### CPUs en orden (In-Order)

| CPU | Descripción |
|---|---|
| `MinorCPU` | Modelo **in-order** con pipeline de cuatro etapas (fetch, decode, execute, commit) y temporización detallada. Adecuado para modelar núcleos pequeños y eficientes. |
| `ArmMinorCPU` | Variante ARM de `MinorCPU`. |
| `BaseMinorCPU` | Clase base de `MinorCPU`. |
| `HPI` | *High-Performance In-order*. Modelo basado en Minor, ajustado para representar una implementación **in-order moderna ARMv8-A**. Forma parte del *ARM Research Starter Kit on System Modeling*, con scripts propios `starter_se.py` y `starter_fs.py` (en `/configs/example/arm/`). |
| `ex5_LITTLE` | Modelo in-order calibrado para representar un núcleo ARM de bajo consumo, tipo **Cortex-A7** (el núcleo "LITTLE" de big.LITTLE). |

#### CPUs fuera de orden (Out-of-Order)

| CPU | Descripción |
|---|---|
| `O3CPU` | Modelo out-of-order detallado y de alto rendimiento. Incluye ejecución especulativa, renombrado de registros, ROB, colas de instrucciones y predicción de saltos. Es el más preciso y el más lento. |
| `ArmO3CPU` | Variante ARM de `O3CPU`. |
| `BaseO3CPU` | Clase base de `O3CPU`. |
| `DerivO3CPU` | Versión derivada de `O3CPU`, que es la implementación concreta sobre la que se construyen las demás configuraciones O3. |
| `O3_ARM_v7a_3` | Configuración O3 calibrada para un núcleo ARMv7-A de 3 vías (*3-wide*), con parámetros representativos de un Cortex-A15. |
| `O3_ARM_v7a_3_Etrace` | Igual que `O3_ARM_v7a_3`, pero con soporte para **Etrace** (trazas de ejecución de instrucciones). Útil para depuración y análisis. |
| `ex5_big` | Modelo out-of-order calibrado para un núcleo ARM de alto rendimiento tipo **Cortex-A15** (el núcleo "big" de big.LITTLE). |
| `NeoverseV2` | Modelo out-of-order que representa un núcleo **ARM Neoverse V2** (orientado a servidores/HPC, ARMv9). |


## Descripción de Módulos y Carpetas

* **`src/`**: Almacena los códigos fuente en C/C++ y binarios estáticos compilados para AArch64.
* **`configs/`**: Contiene scripts Python de emulación y configuración de topologías de CPU/memoria.
* **`scripts/`**: Automatización de simulaciones masivas y parsing de métricas desde `stats.txt` hacia CSV.
* **`results/`**: Almacena las salidas puras de gem5 (`m5out`) y los archivos resumen en CSV por experimento.
* **`docs/`**: Contiene las plantillas de aprendizaje continuo (AC1–AC4) y las bitácoras individuales.
* **`report/`**: Fuente LaTeX/IEEE e imágenes del informe técnico final.

---

## Resumen de Experimentos

| Exp. | Descripción | Liderado por | Estado | Script de Ejecución |
| :--- | :--- | :--- | :--- | :--- |
| **E1** | Línea Base (TimingSimple, Minor, O3) | Todo el grupo | Pendiente | `./scripts/run_e1.sh` |
| **E2** | Núcleo Superescalar (Ancho y ROB) | Integrante 1 | Pendiente | `./scripts/run_e2.sh` |
| **E3** | Extensiones Vectoriales (SVE + VL) | Integrante 2 | Pendiente | `./scripts/run_e3.sh` |
| **E4** | Multiprocesador (Speedup y Amdahl) | Integrante 3 | Pendiente | `./scripts/run_e4.sh` |
| **E5** | Coherencia de Caché (MESI vs MOESI) | Integrante 4 | Pendiente | `./scripts/run_e5.sh` [Guía de E5](scripts/guia_e5.md)|
| **E6** | Exploración bajo Presupuesto (Costo $\le 32$) | Todo el grupo | Pendiente | `./scripts/run_e6.sh` |

### 1. Requisitos previos

El entorno probado es Ubuntu 22.04 (es la base del `Dockerfile` y de la imagen `mmora05/gem5-env:latest`; las guías de E2/E5 también registran ejecución en Ubuntu 24.04). Todos los comandos se ejecutan desde la raíz del repositorio.

```bash
sudo apt update
sudo apt install docker.io
sudo apt install gcc-aarch64-linux-gnu g++-aarch64-linux-gnu libc6-dev-arm64-cross qemu-user scons
sudo apt install python3-pandas python3-matplotlib
sudo docker pull mmora05/gem5-env:latest
python3 scripts/parse_stats.py --check-deps
```

Si no se quiere instalar `pandas`/`matplotlib` con `apt`, el repo prevé un entorno virtual (no usar `pip` directo sobre el Python del sistema por PEP 668):

```bash
sudo apt install python3-venv
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r scripts/requirements.txt
```

gem5 debe quedar disponible de dos maneras:

* **E1–E4:** con la imagen `mmora05/gem5-env:latest`, que contiene `/opt/gem5/build/ARM/gem5.opt`, `/opt/gem5/configs/deprecated/example/se.py` y soporte ARM/SVE (el repo registra la versión `v26.0.0.0-2-ge97d8fbfbe`). `scripts/lib/runner.sh` intenta primero un `gem5.opt` del host (`GEM5_ROOT`, `third_party/gem5` o `/opt/gem5`) y, si no lo encuentra, usa Docker.
* **E5 y E6:** requieren además los dos builds con Ruby (`MESI_Two_Level` y `MOESI_CMP_directory`). El procedimiento documentado es extraer los ZIP que están en la raíz del repo (`gem5-MESI_Two_Level.zip` y `gem5-MOESI_CMP_directory.zip`) en `$HOME/gem5-e5/<protocolo>/`:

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

E5 y E6 ejecutan esos binarios dentro de la imagen `ghcr.io/gem5/ubuntu-22.04_all-dependencies:v26-0` (Docker la descarga en la primera corrida). El `Dockerfile` de la raíz describe la construcción de la imagen base: instala las dependencias del sistema, clona gem5 en `/opt/gem5` y compila `build/ARM_MESI/gem5.opt` y `build/ARM_MOESI/gem5.opt` con `scons defconfig`/`scons setconfig`; los scripts de E5/E6, sin embargo, leen los artefactos extraídos en `$HOME/gem5-e5/` y no esos binarios. <!-- TODO: confirmar el comando y el tag exactos para construir localmente la imagen desde el Dockerfile; el repo sólo documenta `sudo docker pull mmora05/gem5-env:latest`. -->

El directorio `configs/` del repositorio contiene documentación, no scripts propios de gem5: el script usado por los seis experimentos es `configs/deprecated/example/se.py` de la imagen o de los artefactos. Recibe, entre otros, `--cpu-type`, `-n`, `--caches`, `--l2cache`, `--ruby`, `-c` y `-o`; los parámetros avanzados se pasan con `-P system.cpu[i].<parámetro>=<valor>`.

### 2. Preparación del entorno

Los valores por defecto de `scripts/lib/config.sh` son los correctos para reproducir los resultados; pueden sobreescribirse antes de invocar cualquier script:

```bash
chmod +x scripts/*.sh scripts/parse_stats.py

export RESULTS_DIR="$PWD/results"
export BIN_DIR="$PWD/bin"
export SIZES="64 128"
export MAX_JOBS=4
export GEM5_MODE=auto
export GEM5_DOCKER_IMAGE=mmora05/gem5-env:latest
export E5_GEM5_DIR="$HOME/gem5-e5"
export E6_GEM5_DIR="$HOME/gem5-e5"
export E5_IMAGE=ghcr.io/gem5/ubuntu-22.04_all-dependencies:v26-0
export E6_IMAGE=ghcr.io/gem5/ubuntu-22.04_all-dependencies:v26-0

python3 scripts/parse_stats.py --check-deps
scripts/run_all.sh --list
```

Si el usuario no está en el grupo `docker`, exportar `DOCKER_USE_SUDO=1` para `run_all.sh`/`run_eN.sh`; `setup_m5.sh` usa su propia variable `DOCKER` (por defecto `sudo docker`, o `DOCKER=docker` si ya se tiene acceso sin contraseña). En Docker el repositorio se monta en la misma ruta absoluta y los archivos quedan a nombre del usuario.

### 3. Compilación de los binarios (`src/`)

No hay `Makefile` en `src/`: la compilación está centralizada en `scripts/build.sh`. El modo `cross` genera los cuatro ejecutables estáticos AArch64 con `m5ops` en `bin/`: `gemm_scalar` (`-O2 -fno-tree-vectorize`), `gemm_omp` (`-O2 -fno-tree-vectorize -fopenmp`), `false_sharing` (`-O2`) y `gemm_sve` (`-O3 -march=armv8-a+sve`), con `-static -DUSE_M5OPS`, `-lm5` y las rutas de `libm5.a`/`m5ops.h`. Los tamaños `N = 64` y `N = 128` se eligen en la ejecución (`SIZES`), no en la compilación.

```bash
scripts/setup_m5.sh
source scripts/env.sh
M5_INCLUDE_DIR="$PWD/third_party/gem5/include" \
M5_LIB_DIR="$PWD/third_party/gem5/util/m5/build/arm64/out" \
    bash scripts/build.sh cross
file bin/*
```

`setup_m5.sh` copia `include/` y `util/m5` desde la imagen, compila `libm5.a` para arm64 y deja `third_party/gem5/include/gem5/m5ops.h` y `third_party/gem5/util/m5/build/arm64/out/libm5.a`. `file bin/*` debe mostrar `ELF 64-bit LSB executable, ARM aarch64, ... statically linked`. Opcionalmente, antes de pasar a gem5 se pueden validar los programas con:

```bash
scripts/build.sh native
scripts/build.sh qemu
```

### 4. Ejecución de todo el proyecto con `run_all.sh`

```bash
bash scripts/run_all.sh --list
bash scripts/run_all.sh --dry-run
bash scripts/run_all.sh
```

`run_all.sh` descubre los scripts `scripts/run_e[0-9]*.sh`, los ordena con `sort -V` y los ejecuta en este orden real: **E1 → E2 → E3 → E4 → E5 → E6**. No duplica la lógica: verifica dependencias una sola vez con `parse_stats.py --check-deps` (salvo en `--dry-run` o con `--skip-run --no-plot`), reenvía a cada hijo `-j`, `-o`, `--dry-run`, `--verbose`, `--strict`, `--clean`, `--plot/--no-plot` y los argumentos que aparezcan después de `--`, invoca `bash <script> ...` y muestra un resumen con estado, código y duración. Por defecto se detiene ante el primer fallo; `--keep-going` cambia ese comportamiento. Cada experimento sigue el pipeline validar → preparar → configuraciones → ejecución de las corridas (hasta `MAX_JOBS` en paralelo) → collect → plot → cleanup.

Selección y opciones:

```bash
bash scripts/run_all.sh -e 2-4 -j 2
bash scripts/run_all.sh -e 1,3,5 --no-plot
bash scripts/run_all.sh e5
bash scripts/run_all.sh --keep-going
bash scripts/run_all.sh -e 2 -- --skip-run --no-plot
```

Además de `-e/--exp` (listas y rangos como `1,3,5`, `2-4` o `1,4-6`), acepta posicionales `all`/`eN`, `-l/--list`, `-n/--dry-run`, `-v/--verbose`, `-j N` (default `4`), `-o DIR` (default `results`), `--plot`, `--no-plot`, `--strict`, `--clean`, `--keep-going`, `-h/--help` y `--` para reenviar opciones propias de cada experimento.

Los scripts no fijan un tiempo total: sí imponen `E1_TIMEOUT=900`, `E2_TIMEOUT=900`, `E3_TIMEOUT=900` y `E4_TIMEOUT=1800` segundos por corrida; E5 y E6 no definen timeout. Como referencia, los `duration.txt` conservados en el repo suman 193 s en E1 (6 corridas), 1422 s en E2 (24), 421 s en E3 (10) y 812 s en E4 (8); `scripts/docu_scripts.md` registra 680 s para el barrido de E2 con `-j 4`. <!-- TODO: confirmar el tiempo aproximado de E5 y E6; sus scripts no guardan duraciones ni definen timeout. -->

### 5. Ejecución individual de cada experimento

#### E1 — Línea base

```bash
bash scripts/run_e1.sh
bash scripts/run_e1.sh --sizes 16 --only o3_n16
bash scripts/run_e1.sh --skip-run
```

Requiere gem5 resuelto, `bin/gemm_scalar` y las dependencias de Python. Corre 6 configuraciones (`timing`, `minor`, `o3` × `N=64,128`) y genera `results/e1/environment.txt`, `results/e1/<cpu>_n<N>/` (`gem5.log`, `stats.txt`, `config.ini`, `config.json`, `duration.txt`), `results/e1/e1.csv` y `results/e1/plots/`.

#### E2 — Núcleo superescalar

```bash
bash scripts/run_e2.sh
bash scripts/run_e2.sh --sizes 16 --only w2_rob64_n16
bash scripts/run_e2.sh --skip-run
```

Requiere `bin/gemm_scalar`, `O3CPU` y un sondeo `--initialize-only` previo que comprueba los nombres de parámetros. Corre 24 combinaciones (ancho `1/2/4/8` × ROB `32/64/192` × `N=64,128`) y genera `results/e2/environment.txt`, `results/e2/w<W>_rob<R>_n<N>/`, `results/e2/e2.csv` y `results/e2/plots/`. El parser compara sus instrucciones con `results/e1/e1.csv` si ese archivo existe; es una validación opcional, no un prerrequisito para simular.

#### E3 — Extensiones vectoriales SVE

```bash
bash scripts/run_e3.sh
E3_VLS="128 256 512 768 1024" bash scripts/run_e3.sh
bash scripts/run_e3.sh --skip-run
```

Requiere `bin/gemm_scalar`, `bin/gemm_sve`, `O3CPU` y que gem5 acepte `system.cpu[0].isa[0].sve_vl_se` (comprobado con un sondeo). Corre 10 configuraciones: `scalar_n<N>` y `sve_vl<VL>_n<N>` con VL `128/256/512/1024` × `N=64,128`. Genera `results/e3/environment.txt`, `results/e3/<etiqueta>/`, `results/e3/e3.csv` y `results/e3/plots/`. El parser avisa si el escalar no reproduce los ciclos de `results/e2/e2.csv` en `w2_rob192` (sólo lectura).

#### E4 — Multiprocesador

```bash
bash scripts/run_e4.sh
bash scripts/run_e4.sh --only c8_n128
bash scripts/run_e4.sh --skip-run
```

Requiere `bin/gemm_omp` y el sondeo de 2 núcleos O3. Corre 8 configuraciones (`c<k>_n<N>`, con `k = 1, 2, 4, 8` y `N=64,128`), invocando el binario como `gemm_omp <N> <hilos>` con hilos = núcleos. Genera `results/e4/environment.txt`, `results/e4/c<k>_n<N>/`, `results/e4/e4.csv` y `results/e4/plots/`. El parser informa el sobrecosto frente a `results/e2/e2.csv` (`w2_rob192`) si está disponible.

#### E5 — Coherencia de caché

```bash
bash scripts/run_e5.sh
bash scripts/run_all.sh e5 -j 1 --no-plot -o results/prueba-e5 -- --only MESI_Two_Level_nopad_c2
E5_RUNS_DIR=results/e5/corridas.cfX99U bash scripts/run_all.sh e5 --no-plot -- --skip-run
```

Requiere Docker accesible, `bin/false_sharing`, `bin/gemm_omp` y los dos builds en `$HOME/gem5-e5/<protocolo>/` (`gem5.opt` y `configs/deprecated/example/se.py`). Corre 18 simulaciones: 2 protocolos × 2/4/8 núcleos × `nopad`, `pad` y `gemm_n128` (esta última con `gemm_omp 128 <núcleos>`), bajo Ruby con `TimingSimpleCPU`. Genera `results/e5/<protocolo>_<caso>_c<k>/` y, sólo con el barrido completo, `results/e5/e5.csv` y `results/e5/plots/e5_falso_compartido.png`. Con `--only` se guarda la corrida individual pero no se consolida el CSV. `E5_GEM5_DIR` permite cambiar la raíz de los artefactos; `--skip-run` y `--clean` no se pueden combinar.

#### E6 — Exploración bajo presupuesto

```bash
bash scripts/run_e6.sh
bash scripts/run_e6.sh --only mesi_c2_w2_vl512
bash scripts/run_e6.sh --skip-run
```

Requiere `bin/gemm_sve`, Docker accesible y los mismos builds de E5 (`E6_GEM5_DIR`, por defecto `$HOME/gem5-e5`). Corre las 10 configuraciones declaradas en `E6_CASES`, siempre con `N=128`, Ruby, `O3CPU`, ROB 192 y timebuffer 16; el costo es `núcleos × (ancho/2 + VL/128) ≤ 32`. Genera `results/e6/<etiqueta>/` y, con el lote completo, `results/e6/e6.csv` y `results/e6/plots/e6_costo_rendimiento.png`. El CSV se construye leyendo los `gem5.log`, `config.ini` y `stats.txt` de esas propias corridas, sin depender de los CSV de E2–E5; `--only` y `--clean` están prohibidos con `--skip-run`.

### 6. Resultados y verificación

Los datos crudos de los experimentos quedan en `results/eN/<etiqueta>/` (`stats.txt` con el bloque ROI en el índice 0 y el volcado final, `config.ini`/`config.json`, `gem5.log` y, en E1–E4, `duration.txt`). Los scripts pasan `-d` a esa carpeta, por lo que **no escriben en `m5out/`**: esa carpeta en la raíz la genera únicamente la prueba manual del "Hola Mundo" descrita más arriba.

Los resúmenes son `results/e1/e1.csv`, `results/e2/e2.csv`, `results/e3/e3.csv`, `results/e4/e4.csv`, `results/e5/e5.csv` y `results/e6/e6.csv` (6, 24, 10, 8, 18 y 10 filas más la cabecera, respectivamente), con gráficos en `results/eN/plots/` cuando no se usa `--no-plot`.

```bash
wc -l results/e1/e1.csv results/e2/e2.csv results/e3/e3.csv \
       results/e4/e4.csv results/e5/e5.csv results/e6/e6.csv
cat results/e1/environment.txt
grep -c "Begin Simulation Statistics" results/e2/w8_rob192_n128/stats.txt
grep -F "resultado=CORRECTO" results/e2/w8_rob192_n128/gem5.log
grep -F "End Simulation Statistics" results/e5/MESI_Two_Level_nopad_c2/stats.txt
```

Una corrida terminó bien si el script devuelve `0`, el `gem5.log` contiene `resultado=CORRECTO` (y la VL/hilos pedidos en E3, E4 y E6) y `stats.txt` tiene los dos bloques de estadísticas. El maestro imprime además un resumen por experimento con `OK`/`FALLÓ`, código y duración.

### 7. Solución de problemas

* `falta el archivo requerido: .../bin/gemm_scalar` (o `gemm_omp`, `gemm_sve`, `false_sharing`): ejecutar `scripts/setup_m5.sh` y `scripts/build.sh cross` como en la sección 3.
* `No se puede usar Docker sin contraseña (o el servicio no está activo).`: agregar el usuario al grupo con `sudo usermod -aG docker $USER` y reiniciar la sesión, o exportar `DOCKER_USE_SUDO=1`. Para `setup_m5.sh`, usar `DOCKER=docker` si ya se tiene acceso sin `sudo`.
* `no hay gem5 utilizable ni en el host ni en Docker (...)`: revisar `GEM5_MODE`, `GEM5_ROOT`/`GEM5_BIN`/`GEM5_CONFIG` y que la imagen `mmora05/gem5-env:latest` esté descargada.
* En E5/E6, `falta el archivo requerido: .../gem5.opt` o `.../configs/deprecated/example/se.py`: revisar la extracción de los ZIP en `$HOME/gem5-e5/<protocolo>/` y las variables `E5_GEM5_DIR`/`E6_GEM5_DIR`.
* `Faltan dependencias de Python: pandas, matplotlib`: usar `sudo apt install python3-pandas python3-matplotlib` o el entorno virtual de la sección 1. Sin `--strict`, el pipeline conserva el CSV anterior; con `--strict`, el código `4` se propaga.
* `stats.txt sin bloque ROI + volcado final`: el binario no tiene `m5ops`; recompilar con `scripts/build.sh cross` (la ROI se delimita en `src/common/bench.c` con `m5_reset_stats`/`m5_dump_stats`).
* `panic: TimeBuffer out-of-bounds access!` en E2/E3: los scripts ya fijan `forwardComSize` y `backComSize` en 16; mantener esos valores por defecto.
* `Error E6: ...` al regenerar el CSV: hace falta el lote completo de las 10 etiquetas de `E6_CASES`; `run_e6.sh` no consolida CSV cuando se usó `--only`.

---

## Integrantes del Grupo
* **Ana Cristina Fallas Quirós** - *Líder de Experimentos 5 y 6*
* **Mariano Andrés Mora León** - *Líder de Experimentos 1 y 2*
* **Brayan Roberto Pan Valenciano** - *Líder de Experimentos 3 y 4*