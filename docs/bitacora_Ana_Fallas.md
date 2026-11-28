# Bitácora de Aprendizaje Continuo (AC3)

**Nombre del Integrante:** Ana Cristina Fallas Quirós  
**Rol Principal en el Grupo:** Responsable de Integración y Líder del Experimento E5  

---

## Semana 1: Arranque y Línea Base

### 1. Registro de Actividades y Brechas
* **Acción realizada:** Configuré el entorno de simulación utilizando Docker (descarga de imagen y montaje de volúmenes). Revisé el *Pull Request* (PR #43) del compañero Mariano, encargado de los benchmarks iniciales (E1). Compilé los 4 programas base (scalar, omp, sve, false_sharing) usando el compilador cruzado en mi máquina local y generé las evidencias dentro del contenedor.
* **Necesidad / Brecha detectada:** No tenía experiencia previa con Docker (no entendía la diferencia entre imagen y contenedor) ni con el manejo de ramas (*branches*) en Git para trabajo colaborativo. Además, no sabía cómo instalar el compilador cruzado de ARM (AArch64) para compilar programas que luego serían simulados por gem5.
* **Estrategia de cierre aplicada:**
    * **Aprendizaje por prueba y error:** Identifiqué que el script `setup_m5.sh` fallaba dentro de Docker por el comando `sudo` (ya que en el contenedor se es `root`).
    * **Consulta y comunicación:** Al enfrentar un error de "Permiso denegado" en la carpeta `third_party`, consulté con el autor del código, quien me explicó que el *setup* debía hacerse en el sistema operativo local y no dentro del contenedor.
    * **Búsqueda de documentación:** Utilicé guías y asistentes de IA para entender cómo solucionar conflictos de Git al cambiar de rama con archivos sin seguimiento.
* Nota sobre el uso de IA: Se utilizaron asistentes de IA para comprender conceptos teóricos (estados de coherencia, comandos de Git y Docker) y redactar borradores. Todos los resultados numéricos y las conclusiones fueron verificados de forma independiente mediante la ejecución de gem5 y la revisión de los archivos stats.txt y .csv generados en el repositorio.   
* **Tiempo invertido:** 7 horas.

### 2. Resultados y Evidencia
* **Resultado obtenido:** Logré configurar un flujo de trabajo reproducible. Compilé exitosamente los benchmarks en mi entorno local (usando `scripts/build.sh cross`) y ejecuté las simulaciones en Docker (`scripts/evidencias.sh all`), validando el PR de mi compañero.
* **Evidencia verificable:** Creación de la rama personal `Docu_Ana` para la documentación.

### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** Parcialmente. Logré el objetivo, pero perdí tiempo valioso intentando arreglar el script de mi compañero dentro de Docker, cuando la solución era ejecutarlo fuera.
* **Ajustes para la próxima semana:** Antes de ejecutar comandos a ciegas, leeré con detenimiento el archivo de instrucciones (`benchmarks.md`) y me aseguraré de entender **en qué entorno** (local vs. contenedor) debe correrse cada script. Además, aplicaré el uso de `git stash` para manejar archivos temporales al cambiar de rama.


---
 
## Semana 2: Paralelismo dentro del núcleo (Superescalar y Vectorial)
 
### 1. Registro de Actividades y Brechas
* **Acción realizada:** Esta semana tuvimos examen, por lo que prioricé el estudio y dediqué el tiempo del proyecto a entender qué pedía cada uno de los experimentos (E2 a E6): qué parámetros se varían, qué métricas se miden y qué pregunta responde cada uno. Para eso leí el instructivo del proyecto y las guías del repositorio. No corrí simulaciones propias esta semana.
* **Necesidad / Brecha detectada:** No tenía claro el objetivo de cada ejercicio ni cómo se conectaban entre sí (superescalar, vectorial SVE, multiprocesador, coherencia y la integración de E6 bajo el modelo de costo). Tampoco tenía clara la relación entre esos experimentos y los conceptos vistos para el examen (ILP, ROB, paralelismo de datos, coherencia).
* **Estrategia de cierre aplicada:**
    * **Planificación y priorización:** Decidí dar prioridad al examen y dejar el trabajo práctico para la semana siguiente, con la condición de entender primero qué se iba a hacer.
    * **Lectura dirigida y estudio autodirigido:** Relacioné cada experimento del instructivo con la teoría que estaba estudiando para el examen.
* **Tiempo invertido:** 5 horas dedicadas al proyecto (aparte del estudio para el examen).
### 2. Resultados y Evidencia
* **Resultado obtenido:** Entendí el alcance y la pregunta guía de cada experimento, lo que me permitió asumir el Experimento 5 (coherencia) con claridad en la semana 3.
* **Evidencia verificable:** No hay evidencia escrita
### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** Parcialmente. Priorizar el examen fue necesario, y entender los ejercicios antes de ejecutarlos evitó empezar a ciegas, que fue justo lo que me costó tiempo en la semana 1. Como contrapartida, el trabajo práctico (E4, E5 y E6) se concentró en la semana 3.
* **Ajustes para la próxima semana:** Reservar desde el inicio tiempo para preparar el entorno que necesita E5 (gem5 con los protocolos Ruby y los permisos de Docker) y probar un caso pequeño antes de lanzar el barrido completo.
---

## Semana 3: Paralelismo entre núcleos e integración (E5 y E6)

### 1. Registro de Actividades y Brechas
* **Acción realizada:** Lideré E5 (coherencia MESI vs. MOESI con Ruby) y participé en E6. Corrí 18 simulaciones de E5: 2 protocolos × 2/4/8 núcleos × (`false_sharing` con y sin relleno, y GEMM paralelo N=128). Para E6 corrí 10 configuraciones de GEMM-SVE con costo ≤ 32. Extraje las métricas con `parse_e5.py` y el script de E6, y las grafiqué.
* **Necesidad / Brecha detectada:**
  1. La imagen de Docker inicial solo traía gem5 sin los protocolos Ruby. Cada protocolo (`MESI_Two_Level` y `MOESI_CMP_directory`) exige compilar gem5 por separado, y no sabía cómo agregarlos a la imagen.
  2. Docker me pedía permisos de superusuario (`sudo`) para ejecutar los contenedores y escribir los resultados.
  3. No sabía interpretar los estados del protocolo (`M`, `I`, `MM_W`, `Use_Timeout`…) en `stats.txt` para explicar qué genera el tráfico extra del falso compartido.
* **Estrategia de cierre aplicada:**
  * **Automatización:** El grupo usó GitHub Actions para compilar gem5 con ambos protocolos. Descargué los artefactos `gem5-MESI_Two_Level.zip` y `gem5-MOESI_CMP_directory.zip`, los extraje en `~/gem5-e5/<protocolo>` y verifiqué `gem5.opt`, `se.py` y que `gem5-commit.txt` fuera idéntico en ambos.
  * **Prueba y error / configuración:** Resolví los permisos ejecutando Docker con `sudo` (o agregando mi usuario al grupo `docker`), y corrigiendo la propiedad de `results/` con `chown` cuando quedaba como root.
  * **Documentación y lectura:** Usé la guía de E5 del repositorio y el *Primer on Memory Consistency and Cache Coherence* (Nagarajan et al.) para entender los estados del protocolo.
* **Tiempo invertido:** 12 horas.

### 2. Resultados y Evidencia
* **Resultado obtenido:** Las 18 corridas de E5 y las 10 de E6 se completaron con `resultado=CORRECTO`. El falso compartido cuesta 2.0–2.2× con 2 núcleos, 4.0–4.3× con 4 y 7.9–8.6× con 8, y el relleno de 64 B lo elimina. MESI y MOESI rinden casi igual en GEMM (diferencia ≤ 0.3 %). En E6, la configuración de menor tiempo con costo ≤ 32 es 8 núcleos, ancho 4, VL 256, y la de mejor rendimiento/costo es 2 núcleos, ancho 2, VL 512.
* **Evidencia verificable:** `results/e5/e5.csv`, `results/e6/e6.csv`, gráficos en `results/e5/plots/` y `results/e6/plots/`, los dos paquetes de gem5 en la raíz del repositorio y 
1. Commit del E5: https://github.com/mmora05/proyecto-gem5/commit/24112e92f5c7f250e12dd960b1440aa965b388b7.
2. Commit del E6: https://github.com/mmora05/proyecto-gem5/commit/4694773ad7dbc65fd5ef985207f791bf43462cd1
### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** Al principio intenté corregir la Imagen de docker localmente, pero mi computadora no lo hizo lo suficientemente rápido (corrió por 3 horas y no funcionó), por lo que la primera estrategia no funcionó y busqué otra alternativa, la cual fue hacerlo como lo comente arriba.
* **Ajustes para la próxima semana:** Escribir el informe con cifras tomadas directamente de los CSV. 

---

## Semana 4: Cierre, Informe y Reflexión Final

### 1. Registro de Actividades y Brechas
* **Acción realizada:** Redacté las secciones E5 y E6 del informe IEEE, revisé que cada configuración de E6 estuviera justificada por un resultado previo, y preparé mi parte del video.
* **Necesidad / Brecha detectada:** Me costó justificar el rendimiento/costo de la arquitectura elegida y encajar E5 y E6 en el límite de 8 páginas.
* **Estrategia de cierre aplicada:** Priorización de tareas: primero construí la frontera de Pareto para justificar el rendimiento/costo en E6, recorté texto secundario para ajustarme al límite de 8 páginas y me enfoqué en grabar mi parte del video sin retrasar al equipo.
* **Tiempo invertido:** 3 horas.

### 2. Resultados y Evidencia
* **Resultado obtenido:** Reporte y Video
* **Evidencia verificable:** `report/`, tabla comparativa de E6.

### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** Apesar de no tener conocimiento sobre Docker pude adaptarme y desarrollar el proyecto con la estrategia planteada al inicio 
