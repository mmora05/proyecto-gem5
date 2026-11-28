# Guía de ejecución de E2 en gem5 (superescalar)

E2 mide cómo responde el modelo O3CPU de gem5 al ancho superscalar y al tamaño del ROB sobre el benchmark GEMM escalar AArch64 (`bin/gemm_scalar`). La matriz completa son **24 corridas**: anchos `1, 2, 4, 8` × ROB `32, 64, 192` × `N = 64, 128`. Todo se ejecuta en modo SE, con la imagen Docker `mmora05/gem5-env:latest` y gem5 `v26.0.0.0`.

Los comandos se ejecutan desde la raíz del repositorio (salvo el que se indica explícitamente desde `/tmp`). El punto de entrada es `scripts/run_all.sh`; el script del experimento es `scripts/run_e2.sh`. La documentación general del arnés está en [`docu_scripts.md`](docu_scripts.md) y el análisis de datos en [`../results/e2/E2_analisis.md`](../results/e2/E2_analisis.md).

## Índice

1. [Alcance y requisitos](#1-alcance-y-requisitos)
2. [Preparación del entorno](#2-preparación-del-entorno)
3. [Archivos del experimento y contrato compartido](#3-archivos-del-experimento-y-contrato-compartido)
4. [Matriz, etiquetas y parámetros aplicados](#4-matriz-etiquetas-y-parámetros-aplicados)
5. [Comandos de ejecución](#5-comandos-de-ejecución)
6. [Verificación de la corrida](#6-verificación-de-la-corrida)
7. [Salidas, gráficos y análisis](#7-salidas-gráficos-y-análisis)
8. [Problemas conocidos y límites](#8-problemas-conocidos-y-límites)
9. [Evidencia literal de ejecución](#9-evidencia-literal-de-ejecución)

## 1. Alcance y requisitos

| Requisito | Uso en E2 |
| --- | --- |
| Bash, Python 3, Docker y `timeout` | Lanzar gem5 dentro del contenedor y procesar estadísticas. |
| `pandas` y `matplotlib` | Generar el CSV y los cuatro gráficos desde `parse_stats.py`. |
| Imagen Docker `mmora05/gem5-env:latest` | Contiene `/opt/gem5/build/ARM/gem5.opt` y `se.py` (compilado el 30-oct-2026). |
| `bin/gemm_scalar` | Binario AArch64 estático con marcadores `m5` que delimitan la ROI. |
| Al menos ~5 GiB libres | Cada corrida escribe `config.json`, `config.dot*`, `stats.txt` y `gem5.log`. |

En el entorno donde se validó esta guía hay 16 núcleos, 31 GiB de RAM y un contenedor ya descargado. La barrida completa tardó **680 s** con `-j 4`: `N=64` entre 11 y 22 s por corrida y `N=128` entre 66 y 147 s.

**No se modifican** `run_all.sh`, `run_e1.sh`, `run_e5.sh`, los experimentos E3/E4/E6 ni los resultados de E1/E5. E2 no añade banderas al CLI común: toda su configuración se hace con variables `E2_*` o con las opciones ya existentes del arnés.

## 2. Preparación del entorno

Comprobar dependencias e imagen:

```bash
python3 scripts/parse_stats.py --check-deps
docker image inspect mmora05/gem5-env:latest --format '{{.Id}} {{.RepoTags}}'
ls -l bin/gemm_scalar
```

Salida esperada (idéntica a la registrada en la sección 9): dependencias OK, id `sha256:1a915bd…` y binario ejecutable de 789 008 bytes.

Si el entorno estuviera limpio, estos son los comandos de instalación **reproducidos de la guía pero NO ejecutados** en esta validación (las dependencias y el contenedor ya estaban instalados y no se cuenta con `sudo`/instalación de paquetes):

```bash
# NO EJECUTADO en la validación: sólo referencia para un entorno nuevo.
sudo apt update && sudo apt install -y python3-venv docker.io
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r scripts/requirements.txt
docker pull mmora05/gem5-env:latest
```

## 3. Archivos del experimento y contrato compartido

| Archivo | Función |
| --- | --- |
| `scripts/run_e2.sh` | Genera la matriz, pasa los `-P`, verifica `config.json`, llama a `gem5_run` y al parseador. |
| `scripts/metrics/e2.metrics` | Alias de los contadores reales de la ROI y columnas derivadas. |
| `scripts/parse_stats.py` | Registro de metadatos `e2`, validación del CSV y cuatro gráficadores. |
| `scripts/docu_scripts.md` | Documentación del arnés y de las variables `E2_*`. |
| `scripts/guia_e2.md` | Esta guía. |
| `results/e2/e2.csv` | CSV final de 24 filas. |
| `results/e2/<etiqueta>/` | Salida cruda de cada corrida (`stats.txt`, `config.json`, `gem5.log`, `duration.txt`). |
| `results/e2/plots/` | `ipc_vs_width.png`, `ipc_heatmap.png`, `resource_stalls.png`, `branch_mispredicts.png`. |
| `results/e2/E2_analisis.md` | Interpretación de resultados. |

El parseo usa `--roi-block 0`, `--metrics scripts/metrics/e2.metrics` y `--metadata-mode e2`. La validación incorporada comprueba columnas obligatorias, valores finitos, `IPC ≤ ancho`, `IPC × CPI ≈ 1`, instrucciones constantes por `N` (tolerancia 0.1 %) y coherencia con `results/e1/e1.csv` cuando está presente.

## 4. Matriz, etiquetas y parámetros aplicados

Cada etiqueta sigue el patrón `w<W>_rob<R>_n<N>`. Los siete parámetros de ancho se cambian juntos:

```text
system.cpu[0].fetchWidth=W     system.cpu[0].decodeWidth=W    system.cpu[0].renameWidth=W
system.cpu[0].dispatchWidth=W  system.cpu[0].issueWidth=W     system.cpu[0].wbWidth=W
system.cpu[0].commitWidth=W    system.cpu[0].numROBEntries=R
```

Además, en **todas** las corridas se fijan:

```text
system.cpu[0].instQueues[0].numEntries=64
system.cpu[0].forwardComSize=16
system.cpu[0].backComSize=16
```

Los timebuffers de 16 son necesarios porque gem5 v26 entra en `panic: TimeBuffer out-of-bounds access!` con el valor por defecto (5) en algunas combinaciones (se observó en varias corridas de `W=1` y en `W=2/ROB192/N128`). Se fijan en las 24 corridas para que la única variación sea ancho × ROB × N. `squashWidth` permanece en su valor por defecto.

Variables propias de E2 (el resto son compartidas; véase `docu_scripts.md`):

| Variable | Valor por defecto | Uso |
| --- | --- | --- |
| `E2_WIDTHS` | `1 2 4 8` | Anchos, separados por espacios; sólo `1 2 4 8`. |
| `E2_ROBS` | `32 64 192` | Tamaños del ROB (sólo `32 64 192`). |
| `E2_TIMEOUT` | `900` | Segundos por corrida (se aplica internamente vía `E1_TIMEOUT`). |
| `SIZES` | `64 128` | Valores de `N` (compartida; `-s/--sizes` la reemplaza). |
| `MAX_JOBS` | `4` | Paralelismo (compartida; `-j/--jobs` la reemplaza). |
| `GEM5_DOCKER_IMAGE` | `mmora05/gem5-env:latest` | Imagen Docker (compartida). |

## 5. Comandos de ejecución

Barrida completa a través del maestro (recomendado):

```bash
bash scripts/run_all.sh -e 2
```

Barrida completa directa, limpiando resultados anteriores:

```bash
bash scripts/run_e2.sh --clean -j 4
```

Sólo imprimir los comandos, sin simulación:

```bash
bash scripts/run_e2.sh --dry-run
bash scripts/run_all.sh -e 2 -- --dry-run
```

Una sola configuración (útil como prueba de humo):

```bash
bash scripts/run_e2.sh --only w1_rob32_n64
```

Republicar el CSV y los gráficos a partir de los `stats.txt` ya generados:

```bash
bash scripts/run_e2.sh --skip-run          # simulación + gráficos
bash scripts/run_e2.sh --skip-run --no-plot  # sólo CSV
```

La opción `--strict` falla con código 3 si algún hook no está implementado; `-v` añade logs de depuración:

```bash
bash scripts/run_e2.sh --dry-run --strict
bash scripts/run_e2.sh --dry-run -v
```

El script funciona invocado por ruta absoluta desde cualquier directorio:

```bash
cd /tmp && bash /home/mariano-m/Desktop/proyecto-gem5/scripts/run_e2.sh --dry-run | head -3
```

El maestro acepta varias experiencias a la vez y el formato `--` para pasar banderas al sub-script:

```bash
bash scripts/run_all.sh -e 1,2,5 --dry-run
bash scripts/run_all.sh --dry-run
bash scripts/run_all.sh -e 2 -- --skip-run --no-plot
```

**Ojo:** el maestro no acepta `--skip-run` suelto; debe ir detrás de `--`.

## 6. Verificación de la corrida

Cada corrida imprime `corrida '<label>' completada en Ns (W=… ROB=… N=…, parámetros verificados)`. Esa verificación se hace leyendo `results/e2/<label>/config.json`, no asumiendo los valores solicitados. Se puede comprobar a mano:

```bash
grep -o '"fetchWidth":[^,}]*' results/e2/w8_rob192_n128/config.json | head -1
grep -o '"numROBEntries":[^,}]*' results/e2/w8_rob192_n128/config.json | head -1
head -2 results/e2/w8_rob192_n128/duration.txt
```

El CSV debe tener 24 filas + cabecera y el mismo hash que se registró tras la corrida completa:

```bash
wc -l results/e2/e2.csv
sha256sum results/e2/e2.csv
```

Resultados esperados: 25 líneas y `f1db80068403574077a1b4323814edb69aa057bc936dcf2f6572c28c374ae1e3`.

## 7. Salidas, gráficos y análisis

| Salida | Contenido |
| --- | --- |
| `results/e2/e2.csv` | Columnas: `experiment, config, width, rob, N, cycles, instructions, ipc, cpi, branch_*`, eventos de ROB/IQ/LQ/SQ/registros, ciclos bloqueados, stalls de icache, tasas de fallo y `rob_reads/rob_writes`. |
| `plots/ipc_vs_width.png` | IPC vs. ancho por ROB y `N`. |
| `plots/ipc_heatmap.png` | Mapa de calor ancho × ROB. |
| `plots/resource_stalls.png` | Presión sobre ROB/LQ y bloqueos de rename/decode. |
| `plots/branch_mispredicts.png` | Tasa de predicción errónea. |
| `E2_analisis.md` | Tabla completa, conclusiones y advertencias sobre los proxies. |

Conclusión resumida: el salto de IPC ocurre de ancho 1 (≈0.79) a 2 (≈1.31); de 4 a 8 el IPC es plano (~1.34 en `N=128`). Con ROB grande desaparecen los `ROBFullEvents`, pero surgen `LQFullEvents` y el frente sigue bloqueado. El mejor punto de la matriz es `w4_rob192_n64` (IPC 1.562). Véase el análisis completo para los detalles y las cautelas sobre `*_proxy_pct` y `l2_miss_rate`.

## 8. Problemas conocidos y límites

| Síntoma | Causa | Acción |
| --- | --- | --- |
| `E2_WIDTHS contiene un ancho no permitido` | Se usó coma en vez de espacio, o un valor fuera de `1 2 4 8`. | `E2_WIDTHS="1 2 4 8"` (separado por espacios). El script termina con código 2. |
| `TimeBuffer out-of-bounds access!` en algunas corridas | gem5 v26 con timebuffers de 5. | E2 ya fija `forwardComSize=16 backComSize=16`; no quitar esos `-P`. |
| `timeout ... rc=4` en `--dry-run` con `E2_TIMEOUT=1` | El sondeo `--initialize-only` no alcanza a inicializar gem5. | Subir `E2_TIMEOUT` (por defecto 900 s). |
| `bash scripts/run_all.sh --skip-run` falla | El maestro requiere `--` antes de las banderas del experimento. | `bash scripts/run_all.sh -e 2 -- --skip-run --no-plot`. |
| `l2_miss_rate` de `N=64` parece absurdo (p. ej. 0.714286) | Muy pocos accesos a L2 en esa ROI. | Comparar sólo `N=128`; el valor se conserva por fidelidad al contador. |
| Columnas `*_proxy_pct` altas | Cuentan ciclos en un estado, no ocupación media. | Usarlas como indicador cualitativo; `commit_bw_limited_proxy_pct` es en realidad `commitEligibleSamples/ciclos`. |

## 9. Evidencia literal de ejecución

Los comandos de esta guía se ejecutaron literalmente; la salida completa quedó en
`/tmp/opencode/e2_guide_evidence_readonly.txt`, `/tmp/opencode/e2_guide_evidence_write.txt`
y `/tmp/opencode/e2_guide_evidence_fix.txt`. Aquí se reproducen los bloques principales
(STDOUT y STDERR tal como aparecieron).

```text
$ python3 scripts/parse_stats.py --check-deps
[INFO] dependencias de Python OK (pandas, matplotlib)
[rc=0]

$ docker image inspect mmora05/gem5-env:latest --format '{{.Id}} {{.RepoTags}}'
sha256:1a915bd11dfed94be339fcbdaf9c7677a02aa59501a8c3d02898a9334c8660e2 [gem5-env:latest mmora05/gem5-env:latest tu_usuario/gem5-env:latest]
[rc=0]

$ ls -l bin/gemm_scalar
-rwxrwxr-x 1 mariano-m mariano-m 789008 Nov 22 08:14 bin/gemm_scalar
[rc=0]

$ bash scripts/run_all.sh --list
Experimentos disponibles (6):
  e1    Línea base: TimingSimple, Minor y O3 (1 núcleo, escalar)
  e2    Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
  e3    Vectorial: escalar vs. SVE con VL de 128 a 1024 bits
  e4    Multiprocesador: escalabilidad con 1, 2, 4 y 8 núcleos
  e5    Coherencia: MESI_Two_Level vs. MOESI_CMP_directory
  e6    Integración: exploración de diseño con costo <= 32
[rc=0]

$ bash scripts/run_e2.sh --help
Uso: scripts/run_e2.sh [opciones]

  Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
  Barrido de 12 configuraciones O3 para medir IPC, indicadores de ocupación de IQ/ROB y fallos de predicción en la ROI.

  -h, --help           Muestra esta ayuda.
  -n, --dry-run        Imprime los comandos sin ejecutarlos.
  -v, --verbose        Habilita logs de depuración.
  -j, --jobs N         Máximo de corridas en paralelo (default: 4).
  -o, --output-dir D   Raíz de resultados (default: /home/mariano-m/Desktop/proyecto-gem5/results).
  -s, --sizes "64 128" Tamaños de matriz (default: "64 128").
      --only ETIQUETA  Corre sólo una configuración del barrido.
      --skip-run       Salta la simulación y sólo re-parsea stats (collect).
      --plot           Genera gráficos después del CSV (default).
      --no-plot        Omite el hook exp_plot.
      --clean          Borra /home/mariano-m/Desktop/proyecto-gem5/results/eN antes de correr.
      --strict         Los hooks no implementados fallan con código 3.

Códigos de salida: 0 OK · 1 error genérico · 2 uso incorrecto ·
                   3 no implementado (sólo strict) · 4 dependencia faltante.
[rc=0]

$ python3 scripts/parse_stats.py --help   (extracto; salida completa en el registro)
usage: parse_stats.py [-h] [--check-deps] [--metrics METRICS]
                      [--roi-block ROI_BLOCK] [--label-pattern LABEL_PATTERN]
                      [--metadata-mode {legacy,e1,e2}] [--no-header] [--plot]
                      [--plot-dir PLOT_DIR] [--plot-format {png,pdf,svg}]
                      [results_dir]
  ...
  --metadata-mode {legacy,e1,e2}
                        esquema de columnas de metadatos (legacy|e1|e2;
                        default: legacy)
[rc=0]

$ E2_WIDTHS="1 2" bash scripts/run_e2.sh --dry-run   (extracto)
[INFO] [e2] iniciando pipeline: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] gem5 native no disponible; usando Docker (mmora05/gem5-env:latest)
[INFO] [dry-run] sondeo --initialize-only para verificar nombres de parámetros O3
  ... (12 configuraciones, cada una con sus 7 parámetros de ancho + ROB + timebuffers) ...
[INFO] [e2] pipeline terminado correctamente
[rc=0]

$ E2_WIDTHS=3 bash scripts/run_e2.sh --dry-run
[ERROR] E2_WIDTHS contiene un ancho no permitido: '3' (válidos: 1 2 4 8)
[rc=2]

$ bash scripts/run_e2.sh --dry-run --strict   (extracto)
[INFO] [e2] iniciando pipeline: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] gem5 native no disponible; usando Docker (mmora05/gem5-env:latest)
[INFO] [dry-run] sondeo --initialize-only para verificar nombres de parámetros O3
[rc=0]

$ bash scripts/run_e2.sh --dry-run -v   (extracto)
[INFO] [e2] iniciando pipeline: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] gem5 native no disponible; usando Docker (mmora05/gem5-env:latest)
[DEBUG] gem5: mode=docker bin=/opt/gem5/build/ARM/gem5.opt config=/opt/gem5/configs/deprecated/example/se.py
[INFO] [dry-run] sondeo --initialize-only para verificar nombres de parámetros O3
[rc=0]

$ cd /tmp && bash /home/mariano-m/Desktop/proyecto-gem5/scripts/run_e2.sh --dry-run | head -3
[INFO] [e2] iniciando pipeline: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] gem5 native no disponible; usando Docker (mmora05/gem5-env:latest)
[INFO] [dry-run] sondeo --initialize-only para verificar nombres de parámetros O3
[rc=0]

$ bash scripts/run_all.sh -e 1,2,5 --dry-run | grep "^\[INFO\] ==" | head -3
[INFO] ==> e1: Línea base: TimingSimple, Minor y O3 (1 núcleo, escalar)
[INFO] ==> e2: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] ==> e5: Coherencia: MESI_Two_Level vs. MOESI_CMP_directory
[rc=0]

$ bash scripts/run_all.sh --dry-run | grep "^\[INFO\] ==" | head -6
[INFO] ==> e1: Línea base: TimingSimple, Minor y O3 (1 núcleo, escalar)
[INFO] ==> e2: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] ==> e3: Vectorial: escalar vs. SVE con VL de 128 a 1024 bits
[INFO] ==> e4: Multiprocesador: escalabilidad con 1, 2, 4 y 8 núcleos
[INFO] ==> e5: Coherencia: MESI_Two_Level vs. MOESI_CMP_directory
[INFO] ==> e6: Integración: exploración de diseño con costo <= 32
[rc=0]

$ bash scripts/run_e2.sh -o "$PWD/results/e2_smoke_tmp" --clean --sizes 16 --only w2_rob64_n16
[INFO] [e2] iniciando pipeline: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] gem5 native no disponible; usando Docker (mmora05/gem5-env:latest)
[INFO] corrida 'w2_rob64_n16' completada en 1s (W=2 ROB=64 N=16, parámetros verificados)
[INFO] graficando e2: 4 graficador(es) -> /home/mariano-m/Desktop/proyecto-gem5/results/e2_smoke_tmp/e2/plots
[INFO] [e2] pipeline terminado correctamente
[rc=0]

$ bash scripts/run_e2.sh --only w1_rob32_n64
[INFO] [e2] iniciando pipeline: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] gem5 native no disponible; usando Docker (mmora05/gem5-env:latest)
[INFO] corrida 'w1_rob32_n64' completada en 11s (W=1 ROB=32 N=64, parámetros verificados)
[INFO] graficando e2: 4 graficador(es) -> /home/mariano-m/Desktop/proyecto-gem5/results/e2/plots
[INFO] [e2] pipeline terminado correctamente
[rc=0]

$ bash scripts/run_e2.sh --skip-run
[INFO] [e2] iniciando pipeline: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] [e2] --skip-run: se omite la simulación, sólo se recolecta
[INFO] graficando e2: 4 graficador(es) -> /home/mariano-m/Desktop/proyecto-gem5/results/e2/plots
[INFO] [e2] pipeline terminado correctamente
[rc=0]

$ bash scripts/run_e2.sh --skip-run --no-plot
[INFO] [e2] iniciando pipeline: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] [e2] --skip-run: se omite la simulación, sólo se recolecta
[INFO] [e2] --no-plot: se omite el hook exp_plot
[INFO] [e2] pipeline terminado correctamente
[rc=0]

$ bash scripts/run_all.sh -e 2 -- --skip-run --no-plot
[INFO] ==> e2: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] [e2] iniciando pipeline: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[INFO] [e2] --skip-run: se omite la simulación, sólo se recolecta
[INFO] [e2] --no-plot: se omite el hook exp_plot
[INFO] [e2] pipeline terminado correctamente

=================== Resumen ===================
Experimento  Estado     Código  Duración
-----------  ------     ------   --------
e2           OK         0        0s
===============================================
[INFO] fallos: 0 de 1 experimentos seleccionados
[rc=0]

$ bash -c E2_WIDTHS=3 bash scripts/run_all.sh -e 2 -- --dry-run
[INFO] ==> e2: Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[ERROR] E2_WIDTHS contiene un ancho no permitido: '3' (válidos: 1 2 4 8)

=================== Resumen ===================
Experimento  Estado     Código  Duración
-----------  ------     ------   --------
e2           FALLÓ     2        0s
===============================================
[INFO] fallos: 1 de 1 experimentos seleccionados
[rc=1]   # maestro: 1 fallo; el sub-script devolvió código 2

$ bash scripts/run_all.sh -e 1,5 -- --skip-run --no-plot
[INFO] ==> e1: Línea base: TimingSimple, Minor y O3 (1 núcleo, escalar)
[INFO] [e1] iniciando pipeline: Línea base: TimingSimple, Minor y O3 (1 núcleo, escalar)
[INFO] [e1] --skip-run: se omite la simulación, sólo se recolecta
[INFO] [e1] --no-plot: se omite el hook exp_plot
[INFO] [e1] pipeline terminado correctamente
[INFO] ==> e5: Coherencia: MESI_Two_Level vs. MOESI_CMP_directory
[INFO] [e5] iniciando pipeline: Coherencia: MESI_Two_Level vs. MOESI_CMP_directory
[INFO] [e5] --skip-run: se omite la simulación, sólo se recolecta
[INFO] [e5] CSV generado en /home/mariano-m/Desktop/proyecto-gem5/results/e5/e5.csv
[INFO] [e5] --no-plot: se omite el hook exp_plot
[INFO] [e5] pipeline terminado correctamente

=================== Resumen ===================
Experimento  Estado     Código  Duración
-----------  ------     ------   --------
e1           OK         0        0s
e5           OK         0        0s
===============================================
[INFO] fallos: 0 de 2 experimentos seleccionados
[rc=0]

$ diff /tmp/baseline/results_csv_sha256.txt <(sha256sum results/e1/e1.csv results/e5/e5.csv)
[rc=0]   # sin diferencias: hashes idénticos a los del inicio

$ diff /tmp/baseline/run_all_list.txt <(bash scripts/run_all.sh --list)
3c3
<   e2    Superescalar: ancho de emisión y tamaño del ROB
---
>   e2    Superescalar: ancho 1/2/4/8 × ROB 32/64/192 (N=64,128)
[rc=1]   # única diferencia: la línea de E2

$ diff /tmp/baseline/run_all_dryrun_15.txt <(bash scripts/run_all.sh -e 1,5 --dry-run)
47c47
< e1           OK         0        2s
---
> e1           OK         0        1s
[rc=1]   # única diferencia: tiempo de resumen (2s -> 1s), no comandos ni parámetros

$ wc -l results/e2/e2.csv
25 results/e2/e2.csv
[rc=0]

$ sha256sum results/e2/e2.csv
f1db80068403574077a1b4323814edb69aa057bc936dcf2f6572c28c374ae1e3  results/e2/e2.csv
[rc=0]

$ bash -n scripts/run_e2.sh && python3 -m py_compile scripts/parse_stats.py
[rc=0]
```

La corrida completa `bash scripts/run_all.sh -e 2` terminó con `rc=0` en 468 s
(`/tmp/opencode/e2_master_full.out` y `.rc`); el barrido directo previo con
`scripts/run_e2.sh --clean -j 4` terminó en 680 s con `rc=0`
(`/tmp/opencode/e2_full2.out`). Tras ambas, el CSV conservó el mismo hash.
