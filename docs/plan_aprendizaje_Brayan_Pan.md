# Reflexión Crítica Individual (AC4)

**Nombre del Integrante:** Brayan Roberto Pan Valenciano  
**Rol:** Líder de los Experimentos E3 (vectorial SVE) y E4 (multiprocesador)

## 1. Diagnóstico inicial frente al final


| Competencia | Inicio | Final | Evidencia del cambio |
| :--- | :---: | :---: | :--- |
| Docker | 1 | 2 | Validé y reproduje desde cero la guía del README; los scripts de E3 y E4 corrieron sobre la imagen. |
| Fundamentos de gem5 | 1 | 2 | Leo `stats.txt` (bloque ROI) y `config.json`; cambio parámetros con `--param`. |
| SVE / longitud vectorial | 1 | 2 | Confirmé la vectorización con `objdump`, el parámetro `sve_vl_se`, y expliqué el límite de VL 1024. |
| OpenMP y medición multinúcleo | 1 | 2 | Medí speedup y fracción serial (Karp–Flatt y Amdahl) y detecté que `numCycles` de los núcleos dormidos no sirve como tiempo. |
| Bash / Python (automatización) | 1 | 2 | Leo, ejecuto y ajusto los scripts de E3 y E4.
| Git | 1 | 2 | Entiendo los parches, preparé PR y encontré el enlace de un commit; resolví el permiso de ejecución perdido. |
| Coherencia / Ruby | 1 | 1 | Solo entendí por qué E5 necesita un gem5 por protocolo; no analicé sus resultados. |

## 2. Estado de las brechas prioritarias

1. **SVE en gem5 (E3): cerrada, pero tarde.** La meta era la semana 2; por el examen se completó en la semana 3.
2. **Medición multinúcleo (E4): cerrada a tiempo** (semana 3), con un hallazgo propio: la fracción serial es un costo fijo de OpenMP de unos 42 000 ciclos, igual para N = 64 y N = 128.
3. **Automatización e integración: parcialmente cerrada.** Los scripts funcionan con un comando y están integrados por PR. Gané la capacidad de verificar y usar los scripts.

## 3. Eficacia de cada estrategia

| Estrategia | Juicio | Evidencia (bitácora) |
| :--- | :---: | :--- |
| Trabajo colaborativo (Docker con Mariano) | Eficaz | El README funcionó para todo el grupo (semana 1). |
| Reproducción desde cero / prueba y error | Eficaz | Garantizó que la guía sirviera sin ayuda (semana 1). |
| Priorizar el examen y estudiar los experimentos | Parcial | Entendí qué medir, pero E3 se atrasó una semana (semana 2). |
| Consulta a un asistente de IA | Parcial | Terminé E3 y E4 gracias al apoyo que me dió la IA para entender lo que se me pedía, sin embargo hubo ocaciones donde tuve problemas con ella.(semana 3). |
| Inspección directa (desensamblado, `config.json`, `stats.txt`) | Muy eficaz | De aquí salieron los hallazgos que expliqué: speedup > carriles, puerto de 64 B de la L1D, `numCycles` (semana 3). |
| Prueba pequeña antes del barrido | Eficaz | La prueba con N = 16 reveló el límite de la VL; en E5 evitó dañar resultados ajenos (semanas 3 y 4). |
| Validación cruzada con E2 | Eficaz | El escalar reprodujo E2 con 0.000 % de diferencia: confirmó que E2, E3 y E4 son comparables (semana 3). |

## 4. Análisis y qué haría distinto

La estrategia más eficaz no fue la que más tiempo ahorró, sino la que me obligó a mirar los datos crudos. Aprendí más intentando explicar los resultados que no esperaba que ejecutando los scripts. En general el proyecto me pareció una experiencia interesante donde aprendí acerca de herramientas como GEM5 y de docker, cosas que de otro no hubiera usado y no hubiera notado lo beneficiosas que pueden ser al realizar trabajos y a entender el funcionamiento de un procesador.

Ante la próxima tecnología nueva:

* **Probar el entorno de inmediato.** Probaría con un caso pequeño apenas empiece, en vez de dejarlo para cuando toca el experimento: el atraso de E3 y el problema de E5 vinieron de probar tarde.
* **Usar la IA de otra forma.** Sería más cuidadoso al preguntar ciertas cosas, pues, muchas veces me dió respuestas incorrectas o confusas
* **Poner metas intermedias.** Pondría hitos por semana, por ejemplo "prueba de humo de E3 hecha", y no solo la meta final del experimento. Así un atraso se detecta antes.