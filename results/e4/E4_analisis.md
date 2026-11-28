# E4 — Análisis de resultados (multiprocesador)

## 1. Diseño del experimento

| Dimensión | Valores | Observación |
| --- | --- | --- |
| Programa | `bin/gemm_omp <N> <hilos>` | GEMM escalar paralelo por filas con OpenMP (`-O2 -fno-tree-vectorize`); cada hilo calcula un bloque contiguo de filas de `C`. |
| Núcleos (`k`) | `1, 2, 4, 8` | Hilos = núcleos en todas las corridas; verificado en `gem5.log` (`hilos solicitados = k`) y en `config.json` (k CPUs). |
| Tamaño GEMM (`N`) | `64, 128` | Verificación `resultado=CORRECTO` en las 8 corridas. |
| Núcleo | O3, ancho 2 en las 7 etapas, ROB 192, en **cada** núcleo | Igual que E3 y que `w2_rob192` de E2. Timebuffers `forwardComSize=backComSize=16`. |
| Memoria | L1I 32 KiB y L1D 64 KiB **privadas**, L2 2 MiB **compartida**, 1 GHz | Caché clásica de `se.py`. |
| Instancias | 8 = 4 núcleos × 2 `N` | Modo SE, ARMv8. |

**Medición del tiempo.** Se usa `cpu0.numCycles`: el hilo principal está activo durante toda la ROI. El `numCycles` de los demás núcleos no sirve, porque los núcleos suspendidos antes de `m5_reset_stats()` no reinician bien ese contador (en E5, con 4 núcleos, marcan 13.66 M ciclos para una ROI de 11.73 M). El parser verifica que `simTicks / cycles = 1000` en las 8 corridas, es decir, que `cycles` cubre exactamente la ROI.

**OpenMP en modo SE.** Funciona sin cambios; no hizo falta la variante con pthreads. En todas las corridas trabajaron los k núcleos simulados (`active_cores = cores`: cada núcleo confirma más del 1 % de las instrucciones de la ROI).

**Sobrecosto de OpenMP con 1 hilo** frente al escalar de E2 `w2_rob192` (mismo núcleo, mismo kernel): `+12 541` ciclos (`+0.77 %`) con `N=64` y `+14 095` ciclos (`+0.11 %`) con `N=128`.

## 2. Resultados completos

`speedup = ciclos(1 núcleo) / ciclos(k)`; `eficiencia = speedup / k`; `KF` = fracción serial de Karp–Flatt, `(1/S − 1/k) / (1 − 1/k)`.

| Config. | N | k | Ciclos ROI | Speedup | Eficiencia | KF | Instr. totales | Δ instr. | Fallos L2 | Fallos L1D | Desbalance |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| c1_n64 | 64 | 1 | 1 646 491 | 1.000 | 100.0 % | — | 2 134 993 | — | 149 | 181 | 1.000 |
| c2_n64 | 64 | 2 | 846 007 | 1.946 | 97.3 % | 2.76 % | 2 143 889 | +0.42 % | 379 | 1 112 | 1.003 |
| c4_n64 | 64 | 4 | 440 671 | 3.736 | 93.4 % | 2.35 % | 2 153 959 | +0.89 % | 516 | 2 315 | 1.006 |
| c8_n64 | 64 | 8 | 244 377 | 6.738 | 84.2 % | 2.68 % | 2 214 692 | +3.73 % | 744 | 5 046 | 1.017 |
| c1_n128 | 128 | 1 | 12 834 069 | 1.000 | 100.0 % | — | 16 917 841 | — | 154 | 22 787 | 1.000 |
| c2_n128 | 128 | 2 | 6 439 846 | 1.993 | 99.6 % | 0.36 % | 16 926 742 | +0.05 % | 383 | 18 220 | 1.000 |
| c4_n128 | 128 | 4 | 3 238 108 | 3.963 | 99.1 % | 0.31 % | 16 937 433 | +0.12 % | 530 | 23 968 | 1.001 |
| c8_n128 | 128 | 8 | 1 643 126 | **7.811** | **97.6 %** | 0.35 % | 16 999 415 | +0.48 % | 746 | 28 236 | 1.002 |

**Ajuste de Amdahl** (mínimos cuadrados con k = 2, 4, 8): fracción serial **0.334 %** con `N=128` y **2.58 %** con `N=64`.

`Desbalance` = máximo / media de instrucciones confirmadas entre los núcleos activos.

## 3. Gráficos

| Archivo | Qué muestra |
| --- | --- |
| [`plots/speedup_vs_cores.png`](plots/speedup_vs_cores.png) | Speedup medido frente a núcleos, con la ideal lineal y la curva de Amdahl ajustada para cada `N`. Es el gráfico que pide el instructivo. |
| [`plots/efficiency_serial_fraction.png`](plots/efficiency_serial_fraction.png) | Eficiencia por núcleos (izquierda) y fracción serial de Karp–Flatt (derecha). |
| [`plots/l2_misses.png`](plots/l2_misses.png) | Fallos absolutos de la L2 compartida, un panel por `N`. |

## 4. Interpretación

### 4.1 El GEMM escala casi linealmente con N=128

Con `N=128`, 8 núcleos dan **7.81×** (97.6 % de eficiencia). Con `N=64` la escalabilidad es menor: 6.74× (84.2 %). El trabajo está bien repartido: el desbalance de instrucciones es como mucho 1.7 % (`c8_n64`) y 0.2 % con `N=128`. El reparto por bloques de filas no es lo que limita.

### 4.2 Respuesta a la pregunta guía: ¿qué fracción serial estima Amdahl?

**0.33 % con `N=128` y 2.6 % con `N=64`**, lo que limita el speedup máximo a unos 300× y 39×, respectivamente. La estimación de Karp–Flatt es prácticamente constante al subir los núcleos (`0.36 → 0.31 → 0.35 %` y `2.76 → 2.35 → 2.68 %`). Esa estabilidad indica que la ley de Amdahl describe bien los datos en este rango: no aparece una pérdida que crezca con los núcleos (por ejemplo, contención de memoria).

### 4.3 La "fracción serial" es en realidad un costo fijo de OpenMP

Convertida a ciclos, la parte serial ajustada es casi la misma en los dos tamaños: **42 399** ciclos (`N=64`) y **42 840** ciclos (`N=128`). El sobrecosto medido directamente, `T(k) − T(1)/k`, también coincide entre tamaños:

| | k = 2 | k = 4 | k = 8 |
| --- | ---: | ---: | ---: |
| N = 64 | 22 762 | 29 048 | 38 566 |
| N = 128 | 22 812 | 29 591 | 38 867 |

Ajustado a una recta, el sobrecosto vale **≈ 18 000 + 2 600·k ciclos** en ambos `N`. Como no depende de `N`, no proviene de la memoria ni de la coherencia, que crecerían con los datos: es el costo de **abrir y cerrar la región paralela** de OpenMP. Tres observaciones lo respaldan:

- **Costo base del runtime:** incluso con 1 hilo, `gemm_omp` tarda 12.5–14 mil ciclos más que el escalar de E2.
- **Creación secuencial de hilos (~2 600 ciclos por hilo):** el núcleo 0 confirma más instrucciones que el último (`2 129 385` frente a `2 117 515` en `c8_n128`). *Hipótesis:* los hilos se crean uno tras otro; el último arranca más tarde y espera menos en la barrera final. No se verificó con trazas.
- **Espera activa en la barrera final:** las instrucciones totales crecen con los núcleos (`+79 699`, `+3.7 %` en `c8_n64`) sin que crezca el trabajo útil; son vueltas de espera de los hilos que terminan antes.

Por eso la fracción serial "baja" cuando crece `N`: el costo fijo es el mismo y el trabajo crece como N³. En proporción, el costo fijo es 8 veces menor con `N=128` que con `N=64`, y con `N=1024` sería despreciable.

### 4.4 La L2 compartida no limita

Los fallos de L2 son muy pocos (149–746 en ROIs de millones de accesos) y crecen unos 85 por núcleo añadido, igual en ambos `N`. Las matrices ya están en la L2 desde la inicialización, que ocurre antes de la ROI. *Hipótesis:* los fallos adicionales vienen de las pilas y datos propios de cada hilo nuevo (memoria que nunca se había tocado). Los fallos de L1D por núcleo sí crecen con `k` (de 22 787 a 28 236 en `N=128`), porque cada núcleo debe traer a su L1D privada la matriz `B` completa. Aun así son como mucho el 0.44 % de los accesos con `N=128` y el 0.61 % con `N=64`.

### 4.5 Lectura para E6

En términos del modelo de costo, 8 núcleos de ancho 2 y VL 128 cuestan `8 × (1 + 1) = 16` unidades, la mitad del presupuesto, y dan 7.81× con `N=128`.

### 4.6 Mensaje final (listo para video)

> Con 8 núcleos el GEMM de 128×128 va 7.8 veces más rápido, casi lo ideal. Amdahl estima una fracción serial de apenas 0.3 %, pero al pasarla a ciclos descubrimos que es un costo fijo: unos 40 mil ciclos para crear los hilos y sincronizarlos al final, iguales para cualquier tamaño de matriz. Por eso la fracción serial es menor con matrices más grandes: el costo fijo no cambia y el trabajo crece como N al cubo.

## 5. Advertencias y decisiones

1. **Tiempo medido con `cpu0.numCycles`** (ver sección 1). El parser lo valida contra `simTicks` y falla si no coincide.
2. **Código escalar.** E4 mide paralelismo entre núcleos con el kernel escalar, como pide el instructivo. La combinación de núcleos y SVE corresponde a E6.
3. **`l2_miss_rate` no es representativa**, sobre todo con `N=64` (`0.38–0.63` sobre unos cientos de accesos). Se usan los fallos absolutos.
4. **La espera activa de OpenMP infla las instrucciones** con muchos núcleos. No se cambió `OMP_WAIT_POLICY` para no alterar el comportamiento por defecto del runtime.
5. **Caché clásica, no Ruby.** E4 usa la jerarquía clásica de `se.py`, con L1 privadas y L2 compartida. Los protocolos de coherencia se estudian en E5 con Ruby.
6. **Bloque ROI 0**: cada `stats.txt` tiene dos bloques; se usa el delimitado por `m5_reset_stats()` / `m5_dump_stats()`.