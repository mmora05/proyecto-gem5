# Directorio de Resultados y Métricas (`results/`)

Este directorio contiene las salidas generadas por cada simulación ejecutada en gem5, organizadas por experimento, así como los CSV consolidados, los análisis y los gráficos producidos por los scripts de automatización. Los scripts pasan `-d` a la carpeta de la corrida, por lo que **no escriben en `m5out/`**: esa carpeta en la raíz la genera únicamente la prueba manual del "Hola Mundo".

---

## Estructura de Subdirectorios

```text
results/
├── docu_results.md     # este archivo
├── e1/                 # 6 corridas de línea base (timing/minor/o3 × N=64/128)
├── e2/                 # 24 corridas de ancho/ROB, e2.csv (24 filas) y análisis
├── e3/                 # 10 corridas escalar/SVE, e3.csv (10 filas) y análisis
├── e4/                 # 8 corridas multiprocesador, e4.csv (8 filas) y análisis
├── e5/                 # 18 corridas MESI/MOESI, e5.csv (18 filas) y gráfico
├── e6/                 # 10 corridas de costo, e6.csv (10 filas) y gráfico
├── ev12/               # corridas iniciales: gemm_scalar, gemm_omp y false_sharing
├── ev14/               # corridas de contadores con pad y sin pad
├── prueba-e5/          # corrida individual de prueba del flujo de E5
└── test/               # corrida suelta de verificación de gem5
```

Cada `eN/` contiene las carpetas de corrida `<etiqueta>/`, el CSV `eN.csv`, los gráficos en `plots/` y, en E1–E4, `environment.txt` y `E*_analisis.md`. Los recuentos de filas se verificaron con `wc -l`: 7, 25, 11, 9, 19 y 11 líneas respectivamente, contando el encabezado.

<!-- TODO: confirmar si `e5/corridas.cfX99U`, `e5/smoke_*`, `e6/smoke_*` y `e6/smoke_${protocolo}_c2_w2_vl512_n16` deben conservarse como evidencia o son restos temporales; no se listan individualmente. -->

---

## Archivos Clave generados por gem5 en cada carpeta:

* **`stats.txt`**: contiene todas las métricas recolectadas por gem5 durante la simulación (ciclos, IPC, ocupación de colas, estadísticas de caché y contadores Ruby cuando aplica). Hay dos bloques: el índice 0 es la región de interés y el último es el volcado final.
* **`config.ini`**: registro completo de la configuración exacta del hardware simulado para fines de auditoría y reproducibilidad.
* **`config.json`**: configuración efectiva en formato JSON; los scripts de E2, E3, E4 y E6 la leen para verificar anchos, ROB, timebuffers y longitud vectorial.
* **`gem5.log`**: stdout y stderr del simulador y del benchmark; permite comprobar `resultado=CORRECTO` y los marcadores de hilos/VL.
* **`duration.txt`**: tiempo de pared de cada corrida en E1–E4; E5 y E6 no guardan duración.
* **`eN.csv`**: resumen consolidado de la ROI; `ruta_stats` (en E5) permite rastrear cada fila hasta su `stats.txt`.
* **`plots/`**: gráficos generados por `scripts/parse_stats.py` (E1–E4) o `scripts/plot_e5_e6.py` (E5 y E6).
* **`environment.txt`**: fecha, host, versión/commit de gem5, modo de ejecución y dependencias de Python en E1–E4.
* **`E1_analisis.md`, `E2_analisis.md`, `E3_analisis.md`, `E4_analisis.md`**: análisis de resultados; los dos primeros están marcados como borradores a verificar contra los `stats.txt`.
