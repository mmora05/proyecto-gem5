# Directorio de Resultados y Métricas (`results/`)

Este directorio contiene las salidas generadas por cada simulación ejecutada en gem5, organizadas por experimentos, así como los archivos resumidos en CSV procesados por los scripts de automatización.

---

## Estructura de Subdirectorios

```text
results/
├── e1/                 # Corridas del Experimento 1 (Línea Base)
│   ├── timing_n64/     # m5out completo (stats.txt, config.ini)
│   ├── minor_n64/
│   └── o3_n64/
├── e2/                 # Experimento 2 (Ancho y ROB)
├── e3/                 # Experimento 3 (Vectorial SVE)
├── e4/                 # Experimento 4 (Multiprocesador)
├── e5/                 # Experimento 5 (Coherencia Ruby)
├── e6/                 # Experimento 6 (Matriz de costo)
└── *.csv               # Archivos CSV consolidados listos para graficar
```

---

## Archivos Clave generados por gem5 en cada carpeta:

* **`stats.txt`**: Contiene todas las métricas recolectadas por gem5 durante la simulación (ciclos, IPC, ocupación de colas, estadísticas de caché).
* **`config.ini`**: Registro completo de la configuración exacta del hardware simulado para fines de auditoría y reproducibilidad.