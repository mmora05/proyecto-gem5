# E1 — Línea base de un núcleo (borrador)

> **Borrador generado con ayuda de IA: verificar contra los `stats.txt` y declararlo en la bitácora.**

Todas las cifras de este documento salen de `results/e1/e1.csv`, generado a partir del
**primer bloque** `Begin/End Simulation Statistics` de cada `stats.txt` (bloque ROI,
índice 0). Ese bloque corresponde al kernel: `src/common/bench.c` llama a
`m5_reset_stats()` antes de `gemm_rows_scalar()` y a `m5_dump_stats()` justo después;
la inicialización y `verify_gemm()` quedan fuera. Comprobación de cordura: el bloque 0
tiene ~8.1·N³ instrucciones confirmadas (2.13 M en N=64, 16.92 M en N=128), frente a
~19 M instrucciones del volcado final en el humo de N=16.

## Resultados (copiado de `results/e1/e1.csv`)

| experiment | config | cpu_type | N | cycles | instructions | ipc | cpi | l1d_accesses | l1d_misses | l1d_miss_rate | l2_accesses | l2_misses | l2_miss_rate |
|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| e1 | minor_n128 | minor | 128 | 29804432 | 16916155 | 0.567572 | 1.761892 | 6342806 | 8091 | 0.001276 | 7071 | 4 | 0.000566 |
| e1 | minor_n64 | minor | 64 | 3749536 | 2133115 | 0.568901 | 1.757775 | 799638 | 4 | 0.000005 | 6 | 4 | 0.666667 |
| e1 | o3_n128 | o3 | 128 | 12591037 | 16915642 | 1.343508 | 0.744320 | 6325974 | 24769 | 0.003915 | 6549 | 8 | 0.001222 |
| e1 | o3_n64 | o3 | 64 | 1570173 | 2132858 | 1.358522 | 0.736094 | 794956 | 10 | 0.000013 | 8 | 7 | 0.875000 |
| e1 | timing_n128 | timing | 128 | 46622615 | 16916154 | 0.362832 | 2.756100 | 6309909 | 7076 | 0.001121 | 6571 | 7 | 0.001065 |
| e1 | timing_n64 | timing | 64 | 5849689 | 2133114 | 0.364654 | 2.742324 | 791381 | 2 | 0.000003 | 9 | 7 | 0.777778 |

Gráfico obligatorio: [`plots/ipc_by_cpu.png`](plots/ipc_by_cpu.png) (barras agrupadas
por CPU, una serie por N). Complementos:
[`plots/cycles_by_cpu.png`](plots/cycles_by_cpu.png) y
[`plots/miss_rates_by_cpu.png`](plots/miss_rates_by_cpu.png).

## ¿Cuánto gana un núcleo fuera de orden? (explicación en 5 oraciones)

Con la misma ROI y un número de instrucciones prácticamente idéntico (~2.13 M para N=64 y ~16.92 M para N=128), O3 termina en 1.57 M / 12.59 M de ciclos frente a 5.85 M / 46.62 M de TimingSimple y 3.75 M / 29.80 M de Minor. Es decir, O3 consigue un *speedup* de **3.73× / 3.70×** sobre TimingSimple y de **2.39× / 2.37×** sobre Minor (N=64 / N=128), y el mismo factor aparece en el IPC: 1.359 / 1.344 frente a 0.365 / 0.363 y 0.569 / 0.568. TimingSimple es estrictamente en orden y se detiene en cada acceso a memoria (CPI ≈ 2.74), mientras Minor segmenta y solapa etapas pero sigue comprometiendo en orden (CPI ≈ 1.76); en cambio, el ROB y la cola de instrucciones de O3 siguen emitiendo trabajo mientras esperan dependencias y latencias de L1/L2, reduciendo el CPI a ≈ 0.74 (IPC > 1). Las tasas de fallo no explican por sí solas la diferencia: en la ROI L1D falla entre 0.0003 % y 0.39 % según N y CPU, y en N=64 L2 solo registra 4–9 accesos (fallos de instrucciones en frío; porcentajes de 67–88 % sin significado estadístico), mientras que en N=128 hay ~6.5–7.1 mil accesos con solo 0.06–0.12 % de fallos. Por tanto, la ventaja del fuera de orden no viene de menos fallos de caché —que son similares o algo mayores en O3— sino de ocultar mejor esas latencias y las dependencias del kernel, sosteniendo IPC ≈ 1.35 incluso cuando el trabajo crece ×8 al pasar de N=64 a N=128.

## Comprobaciones y matices

- **IPC × CPI ≈ 1** en las seis corridas (0.999999–1.000001), como cabe esperar si ambas columnas son stats reales de gem5 (`system.cpu.ipc` / `system.cpu.cpi`).
- Las instrucciones confirmadas por CPU difieren < 0.02 % para un mismo N; la comparación es justa.
- Los ciclos crecen ×7.95–8.02 al duplicar N, coherente con la naturaleza cúbica del kernel.
- En N=64 los porcentajes de fallo L2 son engañosos por el denominador mínimo (6–9 accesos); conviene citar los valores absolutos.
- En N=128 O3 tiene más fallos L1D (24 769) que TimingSimple (7 076) para ~6.3 M accesos: probablemente por el mayor número de peticiones en vuelo y escrituras especulativas/orden de ejecución, no por un cambio en el algoritmo. Aun así su tasa es < 0.4 % y no compensa su ventaja de IPC.
- Para N=64, `l1d_misses` y `l2_misses` de algunas configuraciones no aparecen en el `stats.txt` porque gem5 omite contadores que nunca se incrementan; `e1.metrics` usa `@zero` respaldado por `overallHits == overallAccesses` en esos bloques.
- Parámetros compartidos: 1 núcleo, `--caches --l2cache`, L1I 32 KiB, L1D 64 KiB, L2 2 MiB, CPU/sys clock 1 GHz, memoria 2 GiB, binario AArch64 estático `bin/gemm_scalar`, verificación `resultado=CORRECTO` en las 6 corridas.
