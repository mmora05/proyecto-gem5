# Directorio de Scripts de Automatización (`scripts/`)

Este directorio contiene la infraestructura de scripts en Bash y Python responsable de automatizar la ejecución de barridos paramétricos y la extracción de datos cuantitativos.

---

## Contenido del Directorio

* **`parse_stats.py`**: Script en Python que procesa los archivos `stats.txt` generados en la ROI por gem5 y consolida las métricas clave (ciclos, IPC, instrucciones, fallos de caché, mensajes de coherencia) en formato CSV.
* **`run_e1.sh`**: Ejecución automatizada de la línea base (TimingSimple, Minor, O3) para matrices $N=64$ y $N=128$.
* **`run_e2.sh`**: Barrido de parámetros superescalares (ancho de emisión y tamaño del ROB).
* **`run_e3.sh`**: Barrido de longitudes vectoriales SVE (128 a 1024 bits).
* **`run_e4.sh`**: Evaluación de escalabilidad multinúcleo y aceleración (*speedup*).
* **`run_e5.sh`**: Evaluación de protocolos de coherencia (MESI vs. MOESI) y falso compartido.
* **`run_e6.sh`**: Exploración del espacio de diseño bajo la restricción de costo $\le 32$.

---

## Uso Básico

Para ejecutar una batería de simulaciones y extraer sus métricas a un archivo CSV:

```bash
# Otorgar permisos de ejecución
chmod +x scripts/*.sh

# Correr el experimento deseado
./scripts/run_e1.sh

# Procesar estadísticas hacia un archivo CSV consolidado
python3 scripts/parse_stats.py results/e1 > results/e1_summary.csv
```