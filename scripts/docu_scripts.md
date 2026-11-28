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
* **`metrics/common.metrics`**: Definiciones `columna_csv=stat.de.gem5` (ejemplos comentados).
* **`metrics/e1.metrics`**: Columnas reales de E1 con alternativas por CPU, `@zero` y derivaciones.
* **`metrics/e2.metrics`**: Columnas reales de E2 (ancho/ROB, predicción de saltos, eventos de ROB/IQ/LQ llenos y proxies `_proxy`).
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

> **Nota:** E1 (6 corridas), E2 (24 corridas), E3 (10 corridas), E4 (8 corridas)
> y E5 ya simulan de verdad; E6 sigue siendo esqueleto y sus hooks avisan con un WARN.
> Si faltan `pandas` o `matplotlib`,
> el parser falla con mensaje claro y código 4; la instalación recomendada en
> Ubuntu 24.04 es `sudo apt install python3-pandas python3-matplotlib` (ver
> **Requisitos e instalación de dependencias**).

---

# Automatización de experimentos (Paso 05)

Flujo ejecutable de extremo a extremo para los seis experimentos GEMM en gem5.
**E1, E2, E3 y E4 ya simulan de verdad** (ver secciones propias); E5 también tiene su
generador de CSV. En E6 los hooks todavía avisan con un WARN y el
pipeline sigue.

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
│  ├─ runner.sh                  # run_cmd, launch_job/wait_jobs, gem5_run (native/docker/auto)
│  └─ experiment_template.sh     # pipeline (Template Method) + hooks + compute_cost
├─ metrics/
│  ├─ common.metrics             # "columna_csv=stat.de.gem5" (ejemplos comentados)
│  ├─ e1.metrics                 # métricas reales de E1 (alias |, @zero, @expresión)
│  ├─ e2.metrics                 # métricas reales de E2 (alias |, @cuenta, @expresión)
│  ├─ e3.metrics                 # métricas de E3 (ciclos, instrucciones, mezcla por clase)
│  ├─ e4.metrics                 # métricas de E4 (tiempo de la ROI, L2, reparto por núcleo)
│  └─ e5.metrics                 # métricas reales de E5 (alias |, @zero, @expresión)
└─ guia_e2.md                    # guía reproducible de E2 (instalación, ejecución, verificación)
```

Salidas: `results/eN/<etiqueta>/` (se pasa a gem5 con `-d`),
`results/eN/eN.csv` (CSV consolidado) y `results/eN/plots/` (gráficos).
**`m5out/` no se toca.**

## Experimento E1 (implementado)

Mide la línea base de un núcleo: GEMM escalar con `TimingSimpleCPU`, `MinorCPU` y
`O3CPU` para N=64 y N=128 (6 corridas), usando **sólo el bloque ROI** de cada
`stats.txt`. Extrae ciclos, instrucciones, IPC/CPI y fallos L1D/L2, y genera
`ipc_by_cpu.png` (obligatorio), `cycles_by_cpu.png` y `miss_rates_by_cpu.png`.

```bash
# Barrido completo (6 corridas, CSV y gráficos)
scripts/run_e1.sh

# Equivalente a través del maestro
scripts/run_all.sh -e 1

# Humo: una corrida con N=16 y re-parte del CSV
scripts/run_e1.sh --sizes 16 --only o3_n16

# Reparsear sin volver a simular (mismo CSV, sin tocar los stats.txt)
scripts/run_e1.sh --skip-run
```

Estructura generada:

```text
results/e1/
├─ environment.txt            # fecha, host, versión/commit de gem5, modo, imagen,
│                             # se.py, cachés/relojes/memoria, Python/pandas/matplotlib
├─ <cpu>_n<N>/                # timing|minor|o3 × N
│  ├─ gem5.log                # stdout+stderr del simulador
│  ├─ stats.txt               # dos bloques: índice 0 = ROI (m5_dump_stats)
│  ├─ config.ini / config.json
│  └─ duration.txt            # wall_seconds de la corrida
├─ e1.csv                     # 6 filas; columnas experiment,config,cpu_type,N,...
├─ plots/                     # ipc_by_cpu.png, cycles_by_cpu.png, miss_rates_by_cpu.png
└─ E1_analisis.md             # tabla + explicación (borrador, verificar en bitácora)
```

Parámetros comunes a las tres CPU (definidos en `lib/config.sh`, idénticos para
que la comparación sea justa): `--num-cpus=1 --caches --l2cache`, L1I 32 KiB,
L1D 64 KiB, L2 2 MiB, `--cpu-clock=1GHz --sys-clock=1GHz`, `--mem-size=2GiB` y
`E1_TIMEOUT=900` s por corrida. El binario es `bin/gemm_scalar` (AArch64 estático
con m5ops); el ROI se delimita en `src/common/bench.c` alrededor del kernel, por
lo que `m5_reset_stats()` y `m5_dump_stats()` producen el primer volcado.

Cambio de entorno de ejecución:

```bash
# Auto (default): usa gem5.opt del host si existe; si no, Docker
scripts/run_e1.sh

# Forzar Docker / otra imagen / modo nativo
GEM5_MODE=docker GEM5_DOCKER_IMAGE=mmora05/gem5-env:latest scripts/run_e1.sh
GEM5_MODE=native GEM5_ROOT=/ruta/a/gem5 scripts/run_e1.sh
```

En Docker el repo se monta en **la misma ruta absoluta** dentro del contenedor y
se usa `--user "$(id -u):$(id -g)"` para que `results/` no quede como root.
`gem5_run` coloca `-d DIR` **antes** de `se.py` (obligatorio en gem5 v26) y el
comando completo se ve con `--dry-run`.

## Experimento E2 (implementado)

Barrido superescalar de un núcleo O3CPU: ancho 1/2/4/8 × ROB 32/64/192 ×
N=64/128 → **24 corridas** (12 configuraciones por N). Responde *¿dónde se
satura el IPC y por qué?* usando **sólo el bloque ROI** (índice 0) de cada
`stats.txt`. Todo lo demás es idéntico a E1 (cachés, relojes, memoria, 1 núcleo),
salvo un timebuffer O3 fijo de 16 slots por una limitación de gem5 v26 (ver abajo).

```bash
# Barrido completo (24 corridas, CSV y 4 gráficos)
scripts/run_e2.sh

# Equivalente a través del maestro (mismo CSV)
scripts/run_all.sh -e 2

# Humo: una configuración con N=16
scripts/run_e2.sh --sizes 16 --only w2_rob64_n16

# Reparsear sin simular (regenera CSV y gráficos desde los stats.txt)
scripts/run_e2.sh --skip-run

# Sólo una configuración / un tamaño
scripts/run_e2.sh --only w8_rob192_n128
scripts/run_e2.sh --sizes 128

# El maestro reenvía flags propios tras '--'
scripts/run_all.sh -e 2 -- --skip-run --no-plot
```

Estructura generada:

```text
results/e2/
├─ environment.txt            # fecha, gem5 (versión/commit), modo/imagen, se.py,
│                             # barridos, parámetros fijos, Python/pandas/matplotlib
├─ w<W>_rob<R>_n<N>/          # 24 carpetas; p.ej. w4_rob64_n128
│  ├─ gem5.log                # stdout+stderr del simulador
│  ├─ stats.txt               # bloque 0 = ROI, bloque 1 = volcado final
│  ├─ config.ini / config.json# se verifica contra los valores pedidos
│  └─ duration.txt            # wall_seconds de la corrida
├─ e2.csv                     # 24 filas: experiment,config,width,rob,N,cycles,...
├─ plots/                     # ipc_vs_width.png, ipc_heatmap.png,
│                             # resource_stalls.png, branch_mispredicts.png
└─ E2_analisis.md             # tabla + respuesta a la pregunta guía
```

**Parámetros ligados al ancho** (definidos una sola vez en `E2_WIDTH_PARAMS`
de `run_e2.sh`): `fetchWidth`, `decodeWidth`, `renameWidth`, `dispatchWidth`,
`issueWidth`, `wbWidth`, `commitWidth` = W; `numROBEntries` = R. Se pasan con
`-P/--param system.cpu[0].<param>=<valor>` (verificado en gem5 26.0.0.0).
`squashWidth` es `OptionalParam` sin valor (None) y **no se varía**. El IQ no se
llama `numIQEntries` en esta versión: es `system.cpu[0].instQueues[0].numEntries`
(fijo en 64, igual que en E1), al igual que LQ/SQ=32 y registros físicos 256/256.
`forwardComSize=backComSize=16` es **fijo para las 24 corridas**: con el default
de 5, gem5 v26 hace `panic: TimeBuffer out-of-bounds access!` para W=1 (y W=2
con ROB 192); fijarlo para todos evita introducir un segundo factor variable.

Tras cada corrida se comprueban `resultado=CORRECTO`, los dos bloques de
estadísticas y, leyendo `config.json`, que los 7 anchos, `numROBEntries` y los
dos timebuffers tengan exactamente el valor pedido; cualquier diferencia falla
la corrida con etiqueta, parámetro, esperado y obtenido. El parser valida además
que las instrucciones sean constantes por N (< 0.1 %) e iguales al O3 de E1
(`results/e1/e1.csv`, sólo lectura), que `IPC <= ancho` y que no haya `nan`/`inf`.

Columnas del CSV: básicas de la ROI (`cycles`, `instructions`, `ipc`, `cpi`),
predicción (`branch_lookups`, `branch_mispredicts`, `branch_mispredict_rate`) y
presión de recursos (`rob_full_events`, `iq_full_events`, `lq_full_events`,
`sq_full_events`, `full_registers_events`, `rename_block_cycles`,
`issued_per_cycle`, `commit_bw_limited_cycles`, `icache_stall_cycles`,
`l1d_miss_rate`, `l2_miss_rate`, `fu_busy_float_mult`, `rob_reads`, `rob_writes`).
Las columnas `*_proxy_pct` son **derivadas** (ciclos bloqueados / ciclos de la
ROI × 100): gem5 no expone ocupación media de ROB/IQ, así que son indicadores
de presión, no ocupación directa.

Tiempos medidos en esta sesión con `-j 4` en 16 núcleos / 31 GiB RAM:
11–22 s por corrida con N=64, 66–147 s con N=128; barrido completo 680 s
(11 min 20 s). El disco disponible era de 4.8 GiB; cada corrida genera ~0.7 MiB.

## Experimento E3 (implementado)

Compara el GEMM escalar (`bin/gemm_scalar`, `-O2 -fno-tree-vectorize`) contra la
versión SVE (`bin/gemm_sve`, intrínsecos ACLE, `-O3 -march=armv8-a+sve`) en el
**mismo núcleo O3** (ancho 2, ROB 192, timebuffer 16 como E2), variando sólo la
longitud vectorial. Barrido por defecto: `scalar` + `sve` × VL {128, 256, 512,
1024} × N {64, 128} = 10 corridas.

```bash
# Humo: N=16, 5 corridas cortas (confirma que gem5 aplica la VL)
scripts/run_e3.sh --sizes 16

# Barrido completo (10 corridas, CSV y gráficos)
scripts/run_e3.sh -j 4

# Una sola configuración / reparsear sin simular
scripts/run_e3.sh --only sve_vl1024_n128
scripts/run_e3.sh --skip-run

# Incluir VL no potencia de 2 (la arquitectura SVE la permite; gem5 se verifica)
E3_VLS="128 256 512 768 1024" scripts/run_e3.sh
```

**Parámetro de VL.** `system.cpu[0].isa[0].sve_vl_se` en múltiplos de 128 bits
(1 = 128 … 8 = 1024). El nombre se confirmó en `results/e2/*/config.json`
(valor por defecto 1) y `FEAT_SVE` aparece en `isa.release_se` de gem5 v26.

**Verificaciones automáticas.**

* `exp_validate`: sondeo `--initialize-only` con `sve_vl_se=2`; falla si el
  parámetro no existe o no se aplica.
* `exp_run_one`, por corrida: `resultado=CORRECTO`; dos bloques de stats; anchos,
  ROB y `sve_vl_se` aplicados según `config.json`; y la VL **que el programa leyó**
  (`gemm_sve` imprime `longitud vectorial SVE = <VL> bits` con `svcntb()`).
* `parse_stats.py --metadata-mode e3`: IPC·CPI ≈ 1, VL válida, instrucciones del
  escalar idénticas a E2 (mismo binario, error si difiere > 0.1 %), aviso si las
  instrucciones no bajan al subir la VL y aviso si el escalar no reproduce los
  ciclos de E2 `w2_rob192` (sólo aplica con `E3_WIDTH=2`).

**Vectorización confirmada por desensamblado** (`aarch64-linux-gnu-objdump -d
bin/gemm_sve`): el bucle interno es `whilelo / ld1w / ld1w / fmad / st1w / add /
cmp / b.hi`, 8 instrucciones por cada VL/32 floats; el escalar equivalente es
`ldr / ldr / fmul / fadd / str / add / cmp / b.ne`, 8 instrucciones por float.
`-fopt-info-vec` no reporta nada en `gemm_sve.c` porque la vectorización es
manual (ACLE), no automática.

**Columnas del CSV** (`results/e3/e3.csv`): `experiment, config, variant,
vl_bits, lanes, N` + métricas de `metrics/e3.metrics` (ciclos, instrucciones,
IPC/CPI, mezcla por clase de instrucción, accesos y fallos L1D/L2) + derivadas
contra el escalar del mismo N: `speedup_cycles`, `inst_reduction` y
`vector_efficiency = speedup_cycles / lanes`.

**Gráficos** (`results/e3/plots/`): `speedup_vs_vl` (speedup en ciclos y
reducción de instrucciones contra la ideal VL/32, ejes log₂), `cycles_by_config`
e `instruction_mix`.

Variables: `E3_VLS`, `E3_WIDTH` (2), `E3_ROB` (192), `E3_TIMEOUT` (900 s).

## Experimento E4 (implementado)

GEMM paralelo por filas (`bin/gemm_omp <N> <hilos>`, OpenMP) con hilos = núcleos,
en 1, 2, 4 y 8 núcleos O3 de ancho 2 (ROB 192, timebuffer 16, igual que E3) con
la caché clásica de `se.py`: L1 privadas y L2 compartida. Barrido por defecto:
núcleos {1, 2, 4, 8} × N {64, 128} = 8 corridas.

```bash
scripts/run_e4.sh --sizes 16          # humo: 4 corridas cortas
scripts/run_e4.sh                     # barrido completo (8 corridas)
scripts/run_e4.sh --only c8_n128      # una sola configuración
scripts/run_e4.sh --skip-run          # reparsear sin simular
```

**Medición del tiempo.** Se usa `cpu0.numCycles` (hilo principal, activo en
toda la ROI). El `numCycles` de los demás núcleos **no** sirve: los que estaban
suspendidos antes de `m5_reset_stats()` no reinician bien ese contador (en E5,
con 4 núcleos, dan 13.66 M ciclos para una ROI de 11.73 M). El parser valida
que `simTicks / cycles` sea igual en todas las corridas.

**OpenMP en modo SE.** Funciona: E5 ya corrió `gemm_omp` con 2–8 núcleos y las
instrucciones quedaron repartidas por igual. Si fallara, recompilar con
`-DGEMM_USE_PTHREADS`.

**Verificaciones automáticas.**

* `exp_validate`: sondeo `--initialize-only` con 2 núcleos; falla si los
  parámetros por núcleo no existen o no se aplican.
* `exp_run_one`, por corrida: `resultado=CORRECTO`, `hilos solicitados = k`, dos
  bloques de stats y, en `config.json`, exactamente k CPUs O3 con ancho, ROB y
  timebuffers pedidos en **todas**.
* `parse_stats.py --metadata-mode e4`: núcleos con trabajo en la ROI (> 1 % de
  las instrucciones) = núcleos simulados (si OpenMP crea menos hilos, falla);
  `simTicks/cycles` constante; aviso si las instrucciones totales crecen > 5 %
  (espera activa de OpenMP); informa el sobrecosto de `gemm_omp` con 1 hilo
  frente al escalar de E2 `w2_rob192`.

**Columnas del CSV** (`results/e4/e4.csv`): `experiment, config, cores, N` +
`metrics/e4.metrics` (ciclos de la ROI, `sim_ticks`, instrucciones totales, L2
compartida, instrucciones y L1D por núcleo `*_cpu0..7`) + derivadas: `active_cores`,
`load_imbalance` (máx/media de instrucciones por núcleo), `speedup`,
`efficiency`, `serial_fraction_kf` (Karp–Flatt: `(1/S − 1/k)/(1 − 1/k)`) y
`serial_fraction_amdahl` (ajuste de mínimos cuadrados de Amdahl con todos los
k > 1 del mismo N).

**Gráficos** (`results/e4/plots/`): `speedup_vs_cores` (medido, ideal y curva de
Amdahl ajustada), `efficiency_serial_fraction` y `l2_misses`.

Variables: `E4_CORES` ("1 2 4 8"), `E4_WIDTH` (2), `E4_ROB` (192), `E4_TIMEOUT` (1800 s).

## Experimento E5 (implementado)

Compara `MESI_Two_Level` y `MOESI_CMP_directory` con Ruby en modo SE y `TimingSimpleCPU`, sobre `bin/false_sharing` y `bin/gemm_omp`. Barrido: 2 protocolos × núcleos {2, 4, 8} × caso {`nopad`, `pad`, `gemm_n128`} = **18 corridas**. Los casos `nopad`/`pad` usan 100.000 iteraciones por hilo; `gemm_n128` ejecuta `gemm_omp 128 <núcleos>`. A diferencia de E1–E4, los binarios `gem5.opt` y `se.py` se toman de los artefactos extraídos en `$HOME/gem5-e5/<protocolo>/` y se ejecutan en la imagen `ghcr.io/gem5/ubuntu-22.04_all-dependencies:v26-0`. La guía reproducible es [`guia_e5.md`](guia_e5.md).

```bash
# Barrido completo (18 corridas, CSV y gráfico)
scripts/run_e5.sh

# Equivalente a través del maestro
scripts/run_all.sh e5

# Humo: una sola configuración (guarda la corrida, pero no consolida CSV ni gráfico)
scripts/run_all.sh e5 -j 1 --no-plot -o results/prueba-e5 -- \
    --only MESI_Two_Level_nopad_c2

# Reparsear las 18 corridas sin volver a simular
scripts/run_all.sh e5 --no-plot -- --skip-run

# Reutilizar un lote archivado de corridas
E5_RUNS_DIR=results/e5/corridas.cfX99U \
    scripts/run_all.sh e5 --no-plot -- --skip-run
```

Estructura generada:

```text
results/e5/
├─ <protocolo>_<caso>_c<k>/       # 18 carpetas; p.ej. MESI_Two_Level_nopad_c2
│  ├─ gem5.log                    # stdout+stderr del simulador y del benchmark
│  ├─ stats.txt                   # bloque 0 = ROI, bloque 1 = volcado final
│  └─ config.ini / config.json    # configuración efectiva de Ruby y del núcleo
├─ e5.csv                         # 18 filas; protocolo,benchmark,nucleos,...
└─ plots/
   └─ e5_falso_compartido.png     # tráfico Ruby, invalidaciones y latencia
```

**Prerrequisitos.** Docker accesible (`DOCKER_USE_SUDO=1` si hace falta `sudo`), `bin/false_sharing` y `bin/gemm_omp` compilados en modo `cross` con `m5ops`, y `$HOME/gem5-e5/<protocolo>/gem5.opt` junto con `$HOME/gem5-e5/<protocolo>/configs/deprecated/example/se.py`. Los ZIP de la raíz (`gem5-MESI_Two_Level.zip` y `gem5-MOESI_CMP_directory.zip`) se extraen en esa ruta; `E5_GEM5_DIR` permite cambiarla. `parse_e5.py` usa sólo la biblioteca estándar de Python, pero `plot_e5_e6.py` necesita `matplotlib` (y el preflight del maestro también comprueba `pandas`).

**Verificaciones automáticas.**

* `exp_validate`: comprueba acceso a Docker antes de una ejecución real (en `--dry-run` se omite).
* `exp_run_one`, por corrida: valida la etiqueta contra `E5_PROTOCOLS`, `E5_CORES` y los tres casos; exige `resultado=CORRECTO` en `gem5.log` y `End Simulation Statistics` en `stats.txt`.
* `exp_collect`: con el barrido completo, ejecuta `parse_e5.py` sobre `E5_RUNS_DIR` (o `results/e5/`), escribe un CSV temporal y publica `results/e5/e5.csv` sólo si el parser termina bien. Con `--only` sólo valida la corrida individual y **no** genera el CSV.
* `exp_plot`: ejecuta `plot_e5_e6.py e5 ...` y escribe `results/e5/plots/e5_falso_compartido.png`, salvo con `--no-plot`.
* `main()`: `--skip-run` y `--clean` no se pueden combinar; una etiqueta `--only` desconocida devuelve el código `2`.

**Columnas del CSV** (`results/e5/e5.csv`, 18 filas + encabezado): `protocolo`, `benchmark`, `nucleos`, `relleno`, `n_matriz`, `iteraciones_por_hilo`, `ticks_roi`, `tiempo_roi_us`, `mensajes_contabilizados_red_ruby`, `latencia_media_fallo_ruby_ciclos`, `muestras_latencia_fallo_ruby`, `invalidaciones_l1_desde_estado_estable`, `invalidaciones_l1_por_inv`, `invalidaciones_l1_por_fwd_getx`, `invalidaciones_l1_por_fwd_gets` y `ruta_stats`. El parser lee el bloque ROI, calcula el tiempo como `simTicks / simFreq`, suma los contadores `system.ruby.network.msg_count.*` y separa las invalidaciones L1 según el protocolo. A diferencia de E1–E4, E5 **no usa `parse_stats.py`** y no hay `scripts/metrics/e5.metrics` versionado.

**Gráficos** (`results/e5/plots/`): `e5_falso_compartido.png`, una matriz 2×3 de barras por protocolo que compara `nopad` y `pad` para mensajes en la red Ruby, invalidaciones L1 desde estados estables y latencia media de fallo en ciclos.

Variables: `E5_IMAGE` (default `ghcr.io/gem5/ubuntu-22.04_all-dependencies:v26-0`), `E5_GEM5_DIR` (default `$HOME/gem5-e5`), `E5_RUNS_DIR` (default `results/e5`), `E5_PROTOCOLS`, `E5_CORES`, `DOCKER_USE_SUDO` y `PLOT_FORMAT`. E5 no define timeout por corrida.

## Experimento E6 (implementado)

Integración final: GEMM SVE paralelo con Ruby y `O3CPU` bajo la restricción de costo $\le 32$. Las 10 configuraciones de `E6_CASES` usan siempre `N=128`, ROB 192 y timebuffer 16, con núcleos {2, 4, 8}, anchos {2, 4} y VL {128, 256, 512, 1024} bits. El costo se calcula como `núcleos × (ancho/2 + VL/128)`. A diferencia de E1–E5, E6 **no usa `parse_stats.py` ni `compute_cost()`**: `exp_collect()` ejecuta un bloque Python embebido en `run_e6.sh` que lee los `gem5.log`, `config.ini` y `stats.txt` de sus propias corridas y escribe `e6.csv`; **no depende de los CSV de E2–E5**.

```bash
# Barrido completo (10 corridas, CSV y gráfico)
scripts/run_e6.sh

# Equivalente a través del maestro
scripts/run_all.sh e6

# Una sola configuración (guarda la corrida, pero no consolida CSV ni gráfico)
scripts/run_e6.sh --only mesi_c2_w2_vl512

# Reparsear el lote completo sin volver a simular
scripts/run_e6.sh --skip-run
```

Estructura generada:

```text
results/e6/
├─ <etiqueta>/                    # 10 carpetas; p.ej. mesi_c2_w2_vl512
│  ├─ gem5.log                    # resultado, VL y hilos solicitados
│  ├─ stats.txt                   # bloque 0 = ROI, bloque 1 = volcado final
│  └─ config.ini / config.json    # O3, ROB, timebuffers y sve_vl_se por núcleo
├─ e6.csv                         # 10 filas; configuracion,protocolo,...,gflops
└─ plots/
   └─ e6_costo_rendimiento.png
```

**Prerrequisitos.** `bin/gemm_sve` compilado en modo `cross` con `m5ops`, Docker accesible y los mismos dos builds de E5 en `$HOME/gem5-e5/<protocolo>/` (`gem5.opt` y `configs/deprecated/example/se.py`). La imagen por defecto es `E6_IMAGE=ghcr.io/gem5/ubuntu-22.04_all-dependencies:v26-0`; `E6_GEM5_DIR` permite cambiar la raíz de los artefactos. Para graficar se necesita `matplotlib`; el generador del CSV usa sólo biblioteca estándar.

**Verificaciones automáticas.**

* `exp_validate`: exige `bin/gemm_sve` y acceso a Docker antes de una ejecución real.
* `exp_run_one`, por corrida: valida la etiqueta contra el patrón `(mesi|moesi)_c[248]_w[24]_vl(128|256|512|1024)`, fija los siete campos de ancho, ROB 192, `forwardComSize=backComSize=16` y `sve_vl_se=VL/128` en **cada** CPU, y comprueba en `gem5.log` las líneas `resultado=CORRECTO`, `longitud vectorial SVE = <VL> bits` y `hilos solicitados = <cores>`, además de los dos bloques de `stats.txt`.
* `exp_collect`: valida en `config.ini` el número de CPU O3, los parámetros anteriores y el controlador Ruby de cada protocolo; calcula el costo y GFLOP/s desde el bloque ROI (`simTicks / simFreq`) y publica `results/e6/e6.csv` de forma atómica sólo con el lote completo. Con `--only` o con un lote incompleto no se consolida el CSV.
* `exp_plot`: ejecuta `plot_e5_e6.py e6 ...` y escribe `results/e6/plots/e6_costo_rendimiento.png`, salvo con `--no-plot`.
* `main()`: `--skip-run` no se puede combinar con `--clean` ni con `--only`; una etiqueta desconocida devuelve el código `2`.

**Columnas del CSV** (`results/e6/e6.csv`, 10 filas + encabezado): `configuracion`, `protocolo`, `nucleos`, `ancho`, `vl_bits`, `n`, `costo`, `tiempo_simulado_ms`, `gflops` y `gflops_por_costo`. Al terminar, el generador imprime la mejor configuración por menor tiempo y por mayor rendimiento/costo para los presupuestos 32 y 16. No hay `scripts/metrics/e6.metrics`: el esquema de columnas está escrito en `run_e6.sh`.

**Gráficos** (`results/e6/plots/`): `e6_costo_rendimiento.png`, dos nubes de puntos frente al costo (tiempo simulado en ms y GFLOP/s por unidad de costo) con MESI/MOESI diferenciados y marcadores para las mejores opciones con costo $\le 32$ y $\le 16$.

Variables: `E6_IMAGE`, `E6_GEM5_DIR` (default `$HOME/gem5-e5`), `E6_N` (128), `E6_ROB` (192), `E6_SLOTS` (16), `E6_WIDTHS`, `E6_CASES`, `DOCKER_USE_SUDO` y `PLOT_FORMAT`. E6 no define timeout por corrida.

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
| — | `--label-pattern` | `PATRÓN` | Patrón de carpeta con `{cpu}`/`{N}` (E1: `{cpu}_n{N}`) | `LABEL_PATTERN` (vacío) |
| — | `--metadata-mode` | `{legacy,e1,e2}` | Esquema de metadatos (`e1` → `experiment,config,cpu_type,N`; `e2` → `experiment,config,width,rob,N`) | `METADATA_MODE=legacy` |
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
| `GEM5_MODE` | `auto` | `native` (gem5.opt del host), `docker` o `auto` (host → fallback Docker) |
| `GEM5_DOCKER_IMAGE` | `mmora05/gem5-env:latest` | Imagen local usada por `gem5_run`; no se descarga nada |
| `GEM5_ROOT` | vacío | Raíz opcional de gem5 en el host (par binario/config preferido en modo nativo) |
| `GEM5_BIN` | `/opt/gem5/build/ARM/gem5.opt` | Ejecutable tal como se ve en el entorno elegido (ruta interna en Docker) |
| `GEM5_BIN_MESI`, `GEM5_BIN_MOESI` | `= GEM5_BIN` | Builds alternativos para E5 |
| `GEM5_CONFIG` | `/opt/gem5/configs/deprecated/example/se.py` | Script de configuración (también existe `configs/example/se.py` en la imagen) |
| `GEM5_PREFIX` | vacío | Prefijo opcional heredado (p.ej. un wrapper `sudo docker ...`) |
| `GEM5_PROTOCOL` | vacío | `mesi`/`moesi`: selecciona binario en `gem5_run` |
| `GEM5_L1I_SIZE`, `GEM5_L1D_SIZE`, `GEM5_L2_SIZE` | `32KiB`, `64KiB`, `2MiB` | Cachés compartidas por las 3 CPU de E1 |
| `GEM5_CPU_CLOCK`, `GEM5_SYS_CLOCK`, `GEM5_MEM_SIZE` | `1GHz`, `1GHz`, `2GiB` | Relojes y memoria simulada de E1 |
| `E1_TIMEOUT` | `900` | Segundos máximos por corrida (`0` desactiva `timeout`) |
| `E2_WIDTHS` | `1 2 4 8` | Anchos del barrido de E2 (sólo esos valores; otro → código 2) |
| `E2_ROBS` | `32 64 192` | Tamaños de ROB de E2 (sólo esos valores; otro → código 2) |
| `E2_TIMEOUT` | `900` | Segundos por corrida de E2; se aplica en el punto de llamada a `gem5_run` (que internamente lee `E1_TIMEOUT`), sin tocar `lib/runner.sh` |
| `LABEL_PATTERN`, `METADATA_MODE` | vacío, `legacy` | Equivalentes a `--label-pattern` y `--metadata-mode` del parser (E2 usa `e2`) |
| `PARSER_EXTRA_ARGS` | `()` | Array Bash con argumentos extra que el experimento pasa a `collect_csv` |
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
# E1 completo (6 corridas reales) y su análisis
scripts/run_e1.sh
cat results/e1/e1.csv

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

# Forzar un modo de ejecución de gem5
GEM5_MODE=docker scripts/run_e1.sh --dry-run
GEM5_MODE=native GEM5_ROOT=/otra/ruta scripts/run_e1.sh --dry-run

# Parser manual de E1 (mismo esquema que usa run_e1.sh)
python3 scripts/parse_stats.py results/e1 \
  --metrics scripts/metrics/e1.metrics --label-pattern '{cpu}_n{N}' \
  --metadata-mode e1 --roi-block 0 --plot --plot-dir results/e1/plots \
  > /tmp/e1.csv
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
  (`src/common/roi.h`, llamados desde `src/common/bench.c` alrededor del kernel).
  Sólo se parsea ese bloque; nunca el de inicialización ni el volcado final.
  `ROI_BLOCK_INDEX`/`--roi-block` es 0-based.
- **Índice 0 confirmado** con `stats.txt` reales de gem5
  `v26.0.0.0-2-ge97d8fbfbe` (6 corridas de E1): el primer volcado tiene ~8.1·N³
  instrucciones (sólo el kernel) y el segundo ~2× más (incluye init y
  verificación). El parser avisa si el factor sale de [1, 30]·N³ en modo `e1`.
- Los nombres de stats difieren entre CPU; `metrics/e1.metrics` centraliza las
  alternativas (`|`), el centinela `@zero` (gem5 omite contadores a cero en la
  ROI) y las derivaciones (`@instructions/cycles` para IPC, etc.). Agregar una
  métrica o una CPU no requiere tocar el parser.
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
En el entorno usado para E1 están disponibles `pandas 2.1.4` y
`matplotlib 3.6.3` en el host (Python 3.12.3); la imagen Docker tiene Python
3.10.12 pero no estas librerías, por lo que el parser se ejecuta siempre en el
host. Si falta alguna, seguir la **Instalación de dependencias** de arriba: Opción A con
`sudo apt install python3-pandas python3-matplotlib` u Opción B con venv y
`pip install -r scripts/requirements.txt`. No uses `pip` directo con el Python
del sistema (PEP 668). Los scripts no instalan nada: el parser falla con código
4 y el mensaje completo si las dependencias no están disponibles.
