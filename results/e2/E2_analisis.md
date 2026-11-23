# E2 — Análisis de resultados (superescalaridad)

> Borrador generado con asistencia de IA a partir de los datos reales de `results/e2/e2.csv`.
> Todas las cifras se extrajeron de esa CSV y de los `stats.txt` del bloque ROI (índice 0).

## 1. Diseño del experimento

| Dimensión | Valores | Observación |
| --- | --- | --- |
| Ancho del O3 (`fetch`/`decode`/`rename`/`dispatch`/`issue`/`wb`/`commit`) | `1, 2, 4, 8` | Se cambian las 7 etapas a la vez mediante `-P system.cpu[0].<param>=W`. `squashWidth` queda en su valor por defecto. |
| ROB (`numROBEntries`) | `32, 64, 192` | Se verifica en `config.json` de cada corrida. |
| Tamaño GEMM (`N`) | `64, 128` | Matriz cuadrada, benchmark AArch64 `bin/gemm_scalar`. |
| Cola de enteros (IQ) | `64` fija | Se fija con `-P system.cpu[0].instQueues[0].numEntries=64` para que no varíe entre corridas. |
| *Timebuffers* | `forwardComSize=16`, `backComSize=16` | Necesarios en gem5 v26: con el valor por defecto (5) gem5 entra en `panic: TimeBuffer out-of-bounds access` en varias configuraciones (principalmente `W=1`, también `W=2/ROB192/N128`). Se fijan en **todas** las corridas para que sólo cambien ancho × ROB × N. |
| Región de interés | Bloque 0 de `stats.txt` | Se ignoran calentamiento y descarga. |
| Instancias | 24 = 4 × 3 × 2 | Una CPU O3 (`--cpu o3`), una hebra, modo SE/ARMv8. |

El número de instrucciones committing en la región es idéntico para un mismo `N` en los 12 anchos/ROB: `2 132 858` para `N=64` y `16 915 642` para `N=128` (coinciden con E1). Por tanto, las diferencias de ciclos son atribuibles a la microarquitectura y no a distinta cantidad de trabajo.

## 2. Resultados completos

`IPC = instrucciones / ciclos`. `rename_block_%` y `decode_block_%` son ciclos con el estado `Blocked` partido por `numCycles`; `icache_%` es `fetch.status::icacheWaitResponse / numCycles`. `commit_eligible_%` es `commit.commitEligibleSamples / numCycles` (véase la advertencia de la sección 4).

| W | ROB | N | Ciclos | IPC | ROB-full | LQ-full | Rename bloq. % | Decode bloq. % | Icache espera % | Branch mp. % | Commit elegible % |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 32 | 64 | 2 696 675 | 0.791 | 0 | 0 | 0.00 | 0.00 | 19.93 | 1.54 | 79.12 |
| 1 | 64 | 64 | 2 696 675 | 0.791 | 0 | 0 | 0.00 | 0.00 | 19.93 | 1.54 | 79.12 |
| 1 | 192 | 64 | 2 696 675 | 0.791 | 0 | 0 | 0.00 | 0.00 | 19.93 | 1.54 | 79.12 |
| 1 | 32 | 128 | 21 264 022 | 0.796 | 2 | 0 | 0.02 | 0.04 | 19.96 | 0.78 | 79.56 |
| 1 | 64 | 128 | 21 264 022 | 0.796 | 0 | 0 | 0.00 | 0.00 | 19.96 | 0.78 | 79.56 |
| 1 | 192 | 128 | 21 264 022 | 0.796 | 0 | 0 | 0.00 | 0.00 | 19.96 | 0.78 | 79.56 |
| 2 | 32 | 64 | 1 633 950 | 1.305 | 0 | 0 | 0.00 | 0.00 | 33.40 | 1.52 | 48.74 |
| 2 | 64 | 64 | 1 633 950 | 1.305 | 0 | 0 | 0.00 | 0.00 | 33.40 | 1.52 | 48.74 |
| 2 | 192 | 64 | 1 633 950 | 1.305 | 0 | 0 | 0.00 | 0.00 | 33.40 | 1.52 | 48.74 |
| 2 | 32 | 128 | 12 894 557 | 1.312 | 86 819 | 0 | 1.40 | 3.00 | 33.23 | 0.77 | 49.12 |
| 2 | 64 | 128 | 12 830 396 | 1.318 | 23 718 | 0 | 0.27 | 0.69 | 33.36 | 0.77 | 49.43 |
| 2 | 192 | 128 | 12 819 974 | 1.320 | 0 | 40 | 0.00 | 0.00 | 33.37 | 0.77 | 49.49 |
| 4 | 32 | 64 | 1 588 239 | 1.343 | 233 442 | 0 | 27.34 | 42.56 | 36.44 | 1.43 | 17.05 |
| 4 | 64 | 64 | 1 574 685 | 1.355 | 228 173 | 0 | 27.14 | 42.15 | 36.75 | 1.43 | 17.22 |
| 4 | 192 | 64 | 1 365 431 | **1.562** | 0 | 7 529 | 0.00 | 0.58 | 40.01 | 1.52 | 23.69 |
| 4 | 32 | 128 | 12 722 953 | 1.330 | 1 884 849 | 0 | 31.84 | 47.81 | 34.66 | 0.75 | 16.75 |
| 4 | 64 | 128 | 12 596 491 | 1.343 | 2 019 802 | 0 | 29.91 | 46.32 | 35.00 | 0.75 | 16.93 |
| 4 | 192 | 128 | 12 589 394 | 1.344 | 0 | 5 766 988 | 0.00 | 46.71 | 35.02 | 0.75 | 16.94 |
| 8 | 32 | 64 | 1 575 513 | 1.354 | 347 935 | 0 | 52.52 | 74.61 | 36.99 | 1.41 | 0.26 |
| 8 | 64 | 64 | 1 532 735 | 1.392 | 315 272 | 0 | 50.12 | 71.08 | 38.29 | 1.41 | 0.80 |
| 8 | 192 | 64 | 1 570 095 | 1.359 | 61 | 1 122 936 | 0.00 | 71.76 | 37.37 | 1.41 | 0.34 |
| 8 | 32 | 128 | 12 673 914 | 1.335 | 2 784 088 | 0 | 54.05 | 76.09 | 34.88 | 0.74 | 0.13 |
| 8 | 64 | 128 | 12 586 732 | 1.344 | 2 763 486 | 0 | 54.61 | 76.69 | 35.17 | 0.74 | 0.16 |
| 8 | 192 | 128 | 12 590 973 | 1.344 | 513 | 9 414 851 | 0.02 | 74.95 | 35.28 | 0.74 | 0.14 |

## 3. Gráficos

| Archivo | Qué muestra |
| --- | --- |
| [`plots/ipc_vs_width.png`](plots/ipc_vs_width.png) | IPC frente al ancho, separado por ROB y con un panel por `N`. |
| [`plots/ipc_heatmap.png`](plots/ipc_heatmap.png) | Mapa de calor IPC(ancho, ROB) para cada `N`. |
| [`plots/resource_stalls.png`](plots/resource_stalls.png) | Eventos de ROB/LQ llenos y porcentaje de ciclos bloqueados en rename/decode. |
| [`plots/branch_mispredicts.png`](plots/branch_mispredicts.png) | Tasa de desperdicios por predicción (`commit.branchMispredicts / lookups`). |

## 4. Interpretación

### 4.1 El ancho 1 está limitado por el commit

Con `W=1`, el IPC es `0.791–0.796` y es **idéntico** para ROB 32, 64 y 192. `commitWidth=1` impone un techo de 1 instrucción/ciclo y el commit ya tiene una muestra elegible en el 79 % de los ciclos. No aparece presión apreciable en ROB/IQ/LQ/SQ: ensanchar el ROB no cambia ningún ciclo. Aquí el ancho, no el ROB, es el limitante.

### 4.2 El salto grande ocurre de 1 a 2, no de 4 a 8

- `W=1 → W=2`: IPC `0.79 → 1.30–1.32` (**+65 %** en `N=64`, **+65 %** en `N=128`).
- `W=2 → W=4`: IPC `1.31 → 1.34` en `N=128` (**+2 %**); en `N=64` depende mucho del ROB (`1.305 → 1.343–1.562`).
- `W=4 → W=8`: IPC prácticamente plano o peor (`1.3437 → 1.3435` en el mejor ROB de `N=128`; `1.562 → 1.359` en `N=64/ROB192`).

**Respuesta a la pregunta central:** no, el O3 no escala linealmente con el ancho. Pasar de 4 a 8 no mejora el IPC; duplicar de 2 a 4 sólo ayuda en `N=64` si además se agranda el ROB. La saturación aparece a partir de `W≈2` en `N=128` y de `W≈4` en `N=64` con ROB suficiente.

### 4.3 El ROB ayuda… hasta que aparece la cola de memoria

- En `W=1` el ROB es irrelevante (cero eventos `ROBFullEvents`).
- En `W=2/N=128`, subir ROB `32 → 192` elimina 86 819 eventos de ROB lleno y gana `+0.6 %` de IPC.
- En `W=4/N=64`, ROB `64 → 192` elimina ~228 k `ROBFullEvents` y sube el IPC de `1.355` a `1.562` (**+15.3 %**): es la mejor configuración de toda la matriz.
- En `W=8/N=128`, ROB `64 → 192` elimina ~2.76 M `ROBFullEvents`, pero aparecen **9 414 851** `LQFullEvents`; el rename sigue bloqueado el 75 % de los ciclos y el IPC se queda en `1.344` (prácticamente igual). Es decir: se cambia una limitante (ROB) por otra (LQ), no se libera el frente.

`decode_blocked_proxy_pct` llega al 76 % en `W=8/N=128`: el frente se pasa esperando a que rename drene, no a decodificar más instrucciones. A la vez, `fetch` espera icache el 33–38 % de los ciclos en `W≥2`, otra señal de que el ancho nominal no se puede alimentar.

### 4.4 Errores de predicción y efecto de `N`

La tasa de branch-mispredict es baja y no explica la saturación: `0.74–0.78 %` en `N=128` y `1.41–1.54 %` en `N=64` (el `N=128` tiene menos branches relativos por instrucción). En cambio, `N=128` tiene mayor `l1d_miss_rate` (~0.35 % frente a ~0.001 % en `N=64`) y menor IPC para `W≥2`, consistente con más presión sobre la jerarquía de memoria. Con `N=64`, la mayoría de las configuraciones con `W≥4` acaban con el frente bloqueado antes que con fallos de caché.

### 4.5 Mensaje final (listo para video)

> Duplicar el ancho de 1 a 2 casi duplica el IPC; duplicarlo de 4 a 8 no lo mueve. Con un ROB grande desaparecen los bloqueos por ROB, pero aparecen los de la cola de memoria: el cuello no es el ancho declarado del O3, sino cuánto puede alimentar y retirar el frente. El mejor punto de esta matriz es ancho 4 con ROB 192 para `N=64` (IPC 1.562); para `N=128`, cualquier configuración con ancho ≥4 ronda 1.34.

## 5. Advertencias y decisiones

1. **Columnas `*_proxy_pct`**: son derivadas de contadores de ciclos, **no** medidas de ocupación media. `rename_block_cycles_proxy_pct` y `decode_blocked_proxy_pct` cuentan ciclos en estado `Blocked`; `icache_stall_proxy_pct` cuenta ciclos esperando icache; `commit_bw_limited_proxy_pct` es `commit.commitEligibleSamples / ciclos`, es decir, ciclos con al menos una instrucción elegible para commit, **no** ciclos confirmadamente perdidos por ancho de commit. Por eso en `W=1` da ~79 % y en `W=2` ~49 %: úsese como indicador de presión, no como pérdida exacta.
2. **`l2_miss_rate` de `N=64` no es fiable**: se calcula sobre muy pocos accesos (p. ej., `0.714286` = 5/7). Se prefieren los valores de `N=128` para comparar jerarquía.
3. **`fu_busy_float_mult` es ~0**: el benchmark es GEMM escalar con operaciones de punto flotante que gem5 contabiliza en otras unidades; no debe interpretarse como «sin trabajo aritmético».
4. **`squashWidth` queda por defecto**: se cambiaron las 7 etapas delante del commit; no se tocó el ancho de squash para no introducir una octava variable.
5. **Timebuffers agrandados**: son un parche de estabilidad de gem5 v26, no una variable del experimento; están fijos en las 24 corridas.
6. **Bloque ROI 0**: cada `stats.txt` tiene dos bloques; se descarta el primero (calentamiento) y se analiza el segundo (índice 0 tras el `m5_reset_stats`).
