# E3 — Análisis de resultados (extensiones vectoriales SVE)

## 1. Diseño del experimento

| Dimensión | Valores | Observación |
| --- | --- | --- |
| Código | `scalar`, `sve` | `bin/gemm_scalar` (`-O2 -fno-tree-vectorize -std=c11`) frente a `bin/gemm_sve` (intrínsecos ACLE, `-O3 -march=armv8-a+sve`, un solo binario agnóstico a la VL). |
| Longitud vectorial (VL) | `128, 256, 512, 1024` bits | Se fija con `-P system.cpu[0].isa[0].sve_vl_se=VL/128`. Se verifica en `config.json` **y** en la salida del programa (`longitud vectorial SVE = <VL> bits`, leída con `svcntb()`). |
| Tamaño GEMM (`N`) | `64, 128` | Matrices cuadradas `float`, verificación `resultado=CORRECTO` en las 10 corridas. |
| Núcleo | O3, ancho 2 en las 7 etapas, ROB 192 | El **mismo** para escalar y SVE; es la configuración `w2_rob192` de E2 y la que usa E4. |
| *Timebuffers* | `forwardComSize=16`, `backComSize=16` | Mismo parche de estabilidad de gem5 v26 que en E2. |
| Memoria | L1I 32 KiB, L1D 64 KiB, L2 2 MiB, 1 GHz | Igual que E1/E2. |
| Instancias | 10 = (1 escalar + 4 VL) × 2 `N` | Modo SE, ARMv8, una hebra. |

**Verificación cruzada:** el escalar de E3 reproduce E2 `w2_rob192` con Δciclos = 0.000 % en ambos `N` (`1 633 950` y `12 819 963` ciclos), así que los dos experimentos son comparables.

**Vectorización confirmada por desensamblado** (punto de la lista del instructivo). El bucle interno de `gemm_sve_kernel` es:

```
whilelo p0.s, x0, x19            ; predicado para la cola de la fila
ld1w    {z0.s}, p0/z, [B + j]    ; VL/32 floats de B
ld1w    {z1.s}, p0/z, [C + j]    ; VL/32 floats de C
fmad    z0.s, p0/m, z2.s, z1.s   ; C += a_ik · B  (multiplica-suma fusionada)
st1w    {z0.s}, p0, [C + j]
add / cmp / b.hi                 ; j += cntw
```

El escalar equivalente es `ldr / ldr / fmul / fadd / str / add / cmp / b.ne`. Ambos tienen **8 instrucciones por vuelta**, pero el escalar procesa 1 float y el SVE procesa `VL/32`. `-fopt-info-vec` no reporta nada en `gemm_sve.c` porque la vectorización es manual (ACLE), no automática del compilador.

## 2. Resultados completos

`speedup = ciclos(escalar, N) / ciclos(config)` (mismo reloj, así que es también speedup en tiempo). `red. instr. = instrucciones(escalar) / instrucciones(config)`. `eficiencia = speedup / carriles`, con carriles = VL/32.

| Config. | N | Carriles | Ciclos | Instrucciones | IPC | Speedup | Red. instr. | Eficiencia | Accesos L1D |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| escalar | 64 | 1 | 1 633 950 | 2 133 114 | 1.305 | 1.00 | 1.00 | — | 795 552 |
| SVE VL 128 | 64 | 4 | 335 871 | 564 858 | 1.682 | 4.86 | 3.78 | 1.22 | 201 824 |
| SVE VL 256 | 64 | 8 | 164 148 | 302 714 | 1.844 | 9.95 | 7.05 | 1.24 | 103 522 |
| SVE VL 512 | 64 | 16 | 98 537 | 171 642 | 1.742 | 16.58 | 12.43 | 1.04 | 54 372 |
| SVE VL 1024 | 64 | 32 | 65 715 | 106 106 | 1.615 | **24.86** | 20.10 | **0.78** | 54 373 |
| escalar | 128 | 1 | 12 819 963 | 16 916 154 | 1.320 | 1.00 | 1.00 | — | 6 326 437 |
| SVE VL 128 | 128 | 4 | 2 398 590 | 4 350 650 | 1.814 | 5.34 | 3.89 | 1.34 | 1 591 853 |
| SVE VL 256 | 128 | 8 | 1 346 702 | 2 253 498 | 1.673 | 9.52 | 7.51 | 1.19 | 805 421 |
| SVE VL 512 | 128 | 16 | 740 021 | 1 204 922 | 1.628 | 17.32 | 14.04 | 1.08 | 412 207 |
| SVE VL 1024 | 128 | 32 | 439 093 | 680 634 | 1.550 | **29.20** | 24.85 | **0.91** | 412 210 |

En todas las filas se cumple `speedup = red. instr. × IPC(config) / IPC(escalar)` (p. ej., VL 128/N=128: `3.888 × 1.814 / 1.320 = 5.34`).

**Mezcla de instrucciones (N=128).** El escalar confirma `2 097 152` `FloatAdd` + `2 097 152` `FloatMult` (= 2·N³). Con SVE desaparecen y quedan `SimdFloatMultAcc` = N³/carriles: `524 288` (VL 128) → `65 536` (VL 1024).

## 3. Gráficos

| Archivo | Qué muestra |
| --- | --- |
| [`plots/speedup_vs_vl.png`](plots/speedup_vs_vl.png) | Speedup en ciclos y reducción de instrucciones frente a la VL, contra la ideal `VL/32` (ejes log₂). Es el gráfico que pide el instructivo. |
| [`plots/cycles_by_config.png`](plots/cycles_by_config.png) | Ciclos de la ROI por configuración, un panel por `N` (escala log). |
| [`plots/instruction_mix.png`](plots/instruction_mix.png) | Instrucciones confirmadas por clase: FP escalar, FMA vectorial, memoria y resto. |

## 4. Interpretación

### 4.1 La ganancia escala con la VL… y hasta 512 bits supera la ideal

El speedup crece de forma casi proporcional a la VL: `5.3× → 9.5× → 17.3× → 29.2×` en `N=128`. Entre 128 y 512 bits la eficiencia por carril es **mayor que 1** (`1.34`, `1.19`, `1.08`), algo que a primera vista parece imposible. Tiene dos causas:

1. **FMA fusionada.** Con `-std=c11`, GCC trabaja en modo ISO y no fusiona `a*b + c` (`-ffp-contract=off`). Por eso el escalar ejecuta `fmul` y `fadd` por separado: 2 operaciones FP por elemento. El código SVE usa `svmla` → `fmad`, que es una sola instrucción. En operaciones FP la reducción es `2 × carriles` (8× ya en VL 128), no solo `carriles`.
2. **Mayor IPC del código SVE** (`1.55–1.84` frente a `1.32`). *Hipótesis:* en el escalar, cada elemento recorre la cadena `ldr → fmul → fadd → str` con dos latencias FP encadenadas, mientras que en SVE la cadena tiene una sola latencia (`fmad`). La hipótesis se podría confirmar con las estadísticas de la IQ/IEW del O3; no se ha verificado.

Por lo tanto, parte del speedup **no** se debe a la anchura del vector sino a la FMA. Una comparación más estricta compilaría el escalar con `-ffp-contract=fast` para que también use `fmadd` (corrida opcional, no incluida).

### 4.2 Primer límite: el costo fijo por fila

Las instrucciones por par `(i, k)` siguen casi exactamente el modelo

```
instrucciones / N² ≈ 8 · N / carriles + c,    con c ≈ 9.9 (N=64) y 9.5 (N=128)
```

donde `c` es el trabajo de preparar cada fila (`ld1rw` de `a[i][k]`, cálculo de direcciones, arranque del bucle), que **no** se reduce con la VL. El escalar tiene un costo fijo parecido (`c ≈ 8.5–8.8`).

- `N=128`, VL 128: bucle útil `256` instrucciones por fila frente a `9.5` fijas → el costo fijo es despreciable.
- `N=64`, VL 1024: el bucle útil son solo **2 vueltas = 16 instrucciones** frente a `~10` fijas → casi el 40 % del trabajo ya no se vectoriza.

Es una ley de Amdahl dentro del núcleo, y explica por qué `N=64` se frena antes (eficiencia `0.78`) que `N=128` (`0.91`). En el extremo, cuando `VL/32 ≥ N` la fila completa cabe en un registro y subir la VL ya no reduce instrucciones (se observó con `N=16` en la prueba de humo: `5 034` instrucciones tanto en VL 512 como en VL 1024).

### 4.3 Segundo límite: el puerto de la L1D es de 64 bytes

Los accesos a la L1D son **idénticos** con VL 512 y VL 1024 (`412 207` frente a `412 210` en `N=128`; `54 372` frente a `54 373` en `N=64`), aunque con VL 1024 hay la mitad de instrucciones de memoria. Por cada instrucción de memoria hay `1.00` accesos hasta VL 512 y `1.83–1.91` en VL 1024.

Una carga de 1024 bits son 128 B, es decir, dos líneas de caché de 64 B, y gem5 la divide en dos accesos. A partir de 512 bits el vector se ensancha pero el camino a memoria no: cada `ld1w`/`st1w` cuesta el doble de accesos y el IPC cae (`1.63 → 1.55` en `N=128`). Este es el límite físico más claro de la VL en este sistema.

### 4.4 Respuesta a la pregunta guía y lectura para E6

**¿La ganancia escala con la VL?** Sí, casi linealmente hasta 512 bits (incluso por encima de la ideal gracias a la FMA). En 1024 bits la eficiencia cae a `0.78–0.91` por dos motivos: el costo fijo por fila (Amdahl) y el puerto de 64 B de la L1D.

Para E6: con el modelo de costo `núcleos × (W/2 + VL/128)`, pasar de VL 512 a VL 1024 sube el costo de un núcleo de ancho 2 de `5` a `9` unidades (×1.8), pero el tiempo de GEMM solo mejora `1.69×` (`740 021 → 439 093` ciclos, `N=128`). VL 512 es el último punto donde la VL "paga" su costo casi por completo; más allá conviene invertir el presupuesto en núcleos (E4).

### 4.5 Mensaje final (listo para video)

> SVE acelera el GEMM 29 veces con vectores de 1024 bits, y hasta 512 bits gana incluso más que el número de carriles, porque además fusiona la multiplicación y la suma en una sola instrucción. Pero el escalado se frena al final: con filas cortas pesa el trabajo fijo de cada fila, y por encima de 512 bits cada carga ocupa dos líneas de caché, así que el vector se ensancha y la memoria no. Por eso VL 512 es el punto de mejor rendimiento por costo.

## 5. Advertencias y decisiones

1. **La línea base escalar no usa FMA** (`-std=c11` → sin contracción). Es una decisión del grupo, no un error, pero infla el speedup de SVE por encima de los carriles; hay que declararlo en el informe.
2. **Núcleo de ancho 2.** Se eligió para que E3 sea comparable con E2 (`w2_rob192`), E4 y el modelo de costo de E6. Con un núcleo más ancho el escalar tendría más IPC y el speedup sería menor. Se puede repetir con `E3_WIDTH=4 scripts/run_e3.sh`.
3. **La tasa de fallos de L1D sube con la VL** (`0.34 % → 2.40 %` en `N=128`), pero los fallos absolutos **bajan** (`≈21 750 → ≈9 900`). La tasa sube porque el denominador, los accesos, cae 15×. No debe leerse como «SVE empeora la caché».
4. **`l2_miss_rate` de `N=64` no es fiable** (`0.45` sobre unas decenas de fallos obligatorios; la matriz cabe entera). Para la jerarquía se usan los valores de `N=128`.
5. **VL no potencias de 2 (768) no se midieron.** La arquitectura SVE original las permite; se pueden agregar con `E3_VLS="128 256 512 768 1024"`.
6. **Bloque ROI 0**: cada `stats.txt` tiene dos bloques; se usa el delimitado por `m5_reset_stats()` / `m5_dump_stats()`.
7. **Uso de IA**: el script `run_e3.sh`, el modo `e3` del parser y este borrador se hicieron con asistencia de IA. Las cifras provienen de simulaciones propias del grupo y deben declararse en la bitácora (AC3).
