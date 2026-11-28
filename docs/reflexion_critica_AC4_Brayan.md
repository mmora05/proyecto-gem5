# Reflexión Crítica Individual (AC4)

**Nombre:** Brayan Roberto Pan Valenciano  **Rol:** Líder de E3 (SVE) y E4 (multiprocesador)  **Fecha:** 27/11/26
**Bitácora (enlace o ruta en el repo):** [CONFIRMAR: ruta de bitacora_Brayan_Pan.md]  **Plan inicial (AC1/AC2):** plan_aprendizaje_Brayan_Pan

## 1. Diagnóstico inicial vs. final

Escala: 0 Nulo · 1 Básico · 2 Intermedio · 3 Avanzado.

| # | Competencia | Inicial | Final | Δ | Evidencia del nivel final |
| :-: | :-- | :-: | :-: | :-: | :-- |
| 1 | Linux y contenedores (Docker) | 1 | 2 | +1 | S1: reproduje la guía Docker del README |
| 2 | Compilación cruzada AArch64 | 1 | 1 | 0 | Solo inspeccioné binarios con `objdump` |
| 3 | Fundamentos de gem5 (modo SE) | 1 | 2 | +1 | S3: `stats.txt`, `config.json` y `--param` |
| 4 | MinorCPU y O3CPU | 2 | 2 | 0 | O3 de ancho 2 en E3 y E4 |
| 5 | Parámetros microarquitectónicos (ILP, ancho, ROB, IQ) | 2 | 2 | 0 | Justifiqué el ancho 2 con E2 |
| 6 | Extensiones vectoriales (SVE/SIMD, VL) | 1 | 2 | +1 | S3: desensamblado y límite de VL 1024 |
| 7 | Programación paralela (OpenMP/pthreads) | 1 | 2 | +1 | S3: Amdahl y Karp–Flatt en `E4_analisis.md` |
| 8 | Coherencia de caché (MESI/MOESI) y Ruby | 1 | 1 | 0 | S4: solo preparé el entorno de E5 |
| 9 | Automatización en Bash | 1 | 2 | +1 | Uso `run_e3.sh`; |
| 10 | Python: `stats.txt` a CSV | 1 | 2 | +1 | Explico el flujo de `parse_stats.py` |
| 11 | Git (ramas, commits, PRs) | 1 | 2 | +1 | S3–S4: parches, PR, commits dbc5657 y 3e74979 |

**Lectura global:** Avancé más en SVE, gem5 y medición multinúcleo, porque explicar cada resultado me obligó a revisar los datos crudos. Subestimé la dificultad de medir en gem5; el reto no fue programar, sino saber qué contador mide el tiempo.

## 2. Evaluación de cada estrategia

| Estrategia (tipo) | Brecha | Qué hice (semana, horas) | Evidencia | Veredicto | Por qué / qué cambié |
| :-- | :-: | :-- | :-- | :-: | :-- |
| Consulta a pares | Docker | Entorno con Mariano (S1, 5 h) | Guía Docker del README | Eficaz | Todo el grupo usó la imagen |
| Lectura dirigida | B1, B2 | Instructivo (S2, 5 h) | Sin evidencia escrita | Parcial | Entendí qué medir, pero E3 se atrasó |
| Asistente de IA, con verificación | B1–B3 | Consulté experimentos, comandos y código (S3, 14 h) | `run_e3.sh`, `run_e4.sh` | Eficaz | Me sirvió bastante para los códigos y entender los comandos|
| Código y archivos fuente | B1, B2 | Desensamblado y `stats.txt` (S3) | `E3_analisis.md` | Eficaz | Dio los hallazgos que sé explicar |
| Prueba con caso pequeño | B1 | N = 16; E5 aparte (S3–S4) | `results/prueba-e5` | Eficaz | Detectó el límite de VL |

## 3. Reflexión crítica

- **Expectativa vs. realidad:** Esperaba que lo difícil fuera programar SVE y OpenMP; lo difícil fue interpretar resultados que parecían errores, como un speedup mayor que los carriles.
- **Qué explica lo que funcionó y lo que no:** Las estrategias eficaces tenían en común contrastar con datos medidos. Tras el atraso de la Semana 2, empecé a correr una prueba corta antes de cada barrido.
- **Vigilancia tecnológica (AC2):** RVV me ayudó a entender por qué la VL se barre sin recompilar. ChipNeMo anticipaba que los scripts generados necesitan verificación, y se confirmó: las validaciones atraparon dos problemas reales. Quedó sin comprobar cómo rendiría GEMM con RVV.

## 4. Mejoras transferibles

1. Si una herramienta necesita un entorno especial, entonces el día 1 corro un caso mínimo de cada experimento.
2. Al escribir scripts me gustaría entender los comandos de fuentes e internet y no de IA, buscar por cuenta propia me ayudaría a profundizar aún más.
3. Si una meta tiene fecha, entonces fijo una prueba de humo a mitad de semana para detectar atrasos.

## 5. Aporte a los 2 minutos del video

**Mensaje clave:** Necesitaba aprender SVE, medición multinúcleo y automatización. Cerré las dos primeras verificando cada resultado contra los datos de gem5.