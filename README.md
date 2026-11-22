# Proyecto Arquitectura de Computadoras: Multiplicación de Matrices (GEMM) en gem5

Este repositorio contiene la infraestructura de simulación, scripts de ejecución, códigos fuente y análisis cuantitativo para evaluar la aceleración de multiplicación de matrices ($C = A \times B$) sobre procesadores ARMv8/AArch64 utilizando el simulador de eventos discretos **gem5**.

---

## Estrategia de Trabajo y Bitácoras

* **Desarrollo Técnico (Grupal):** Coordinación mediante el tablero de tareas y los scripts integrados en este repositorio.
* **Aprendizaje Continuo (Individual):** Cada integrante del grupo mantiene su propia bitácora individual dentro de la carpeta `docs/bitacoras/` (evaluación AC1–AC4).

---

## Estructura del Repositorio

```text
proyecto-gem5/
├── Dockerfile                  # Definición del entorno estandarizado Ubuntu 22.04 + gem5 + AArch64 GCC
├── README.md                   # Documentación general y guía de reproducción
├── configs/                    # Scripts de configuración Python para gem5
│   └── deprecated/             # Scripts estándar de emulación (se.py, etc.)
├── docs/                       # Documentación del proyecto y bitácoras de aprendizaje
│   ├── AC1_plan_aprendizaje.md # Entregable de diagnóstico individual (Semana 1)
│   ├── bitacora_plantilla.md   # Plantilla base para bitácoras individuales
│   └── bitacoras/              # Carpetas individuales (ej. bitacora_integrante1.md)
├── report/                     # Documento final en formato IEEE y gráficos
├── results/                    # Salidas de simulaciones (m5out) y archivos CSV extraídos
│   ├── e1/                     # Resultados del Experimento 1 (Línea Base)
│   ├── e2/                     # Resultados del Experimento 2 (Superescalar)
│   ├── e3/                     # Resultados del Experimento 3 (Vectorial SVE)
│   ├── e4/                     # Resultados del Experimento 4 (Multiprocesador)
│   ├── e5/                     # Resultados del Experimento 5 (Coherencia)
│   └── e6/                     # Resultados del Experimento 6 (Exploración de Costo)
├── scripts/                    # Scripts de automatización en Bash y Python
│   ├── parse_stats.py          # Extractor de métricas desde stats.txt hacia CSV
│   ├── run_e1.sh               # Ejecución automatizada del Experimento 1
│   └── run_e6.sh               # Ejecución de la matriz de exploración
└── src/                        # Códigos fuente C/C++ y ejecutables estáticos ARM
    ├── false_sharing.c         # Benchmark para análisis de falso compartido (E5)
    ├── gemm_omp.c              # GEMM paralelo para multiprocesadores (E4)
    ├── gemm_scalar.c           # GEMM escalar delimitado con ROI (E1, E2)
    ├── gemm_sve.c              # GEMM optimizado con intrucciones vectoriales SVE (E3)
    └── hola.c                  # Test de verificación del entorno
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

---

## Integrantes del Grupo
* **Estudiante 1** - *Líder de Experimento 2*
* **Estudiante 2** - *Líder de Experimento 3*
* **Estudiante 3** - *Líder de Experimento 4*
* **Estudiante 4** - *Líder de Experimento 5*