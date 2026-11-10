# Bitácora de Aprendizaje Continuo (AC3)

**Nombre del Integrante:** Ana Cristina Fallas Quirós  
**Rol Principal en el Grupo:** Responsable de Integración y Líder del Experimento E5  

> **Instrucciones:** Completa la sección correspondiente al final de cada semana. Recuerda que la bitácora es individual y evalúa tu capacidad para identificar brechas de conocimiento, aplicar estrategias para cerrarlas y reflexionar sobre la eficacia de dichas estrategias.

---

## Semana 1: Arranque y Línea Base

### 1. Registro de Actividades y Brechas
* **Acción realizada:** Configuré el entorno de simulación utilizando Docker (descarga de imagen y montaje de volúmenes). Revisé el *Pull Request* (PR #43) del compañero Mariano, encargado de los benchmarks iniciales (E1). Compilé los 4 programas base (scalar, omp, sve, false_sharing) usando el compilador cruzado en mi máquina local y generé las evidencias dentro del contenedor.
* **Necesidad / Brecha detectada:** No tenía experiencia previa con Docker (no entendía la diferencia entre imagen y contenedor) ni con el manejo de ramas (*branches*) en Git para trabajo colaborativo. Además, no sabía cómo instalar el compilador cruzado de ARM (AArch64) para compilar programas que luego serían simulados por gem5.
* **Estrategia de cierre aplicada:** 
    * **Aprendizaje por prueba y error:** Identifiqué que el script `setup_m5.sh` fallaba dentro de Docker por el comando `sudo` (ya que en el contenedor se es `root`). 
    * **Consulta y comunicación:** Al enfrentar un error de "Permiso denegado" en la carpeta `third_party`, consulté con el autor del código, quien me explicó que el *setup* debía hacerse en el sistema operativo local y no dentro del contenedor.
    * **Búsqueda de documentación:** Utilicé guías y asistentes de IA para entender cómo solucionar conflictos de Git al cambiar de rama con archivos sin seguimiento.
* **Tiempo invertido:** 7 horas.

### 2. Resultados y Evidencia
* **Resultado obtenido:** Logré configurar un flujo de trabajo reproducible. Compilé exitosamente los benchmarks en mi entorno local (usando `scripts/build.sh cross`) y ejecuté las simulaciones en Docker (`scripts/evidencias.sh all`), validando el PR de mi compañero.
* **Evidencia verificable:**  Creación de la rama personal `Docu_Ana` para la documentación.

### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** Parcialmente. Logré el objetivo, pero perdí tiempo valioso intentando arreglar el script de mi compañero dentro de Docker, cuando la solución era ejecutarlo fuera.
* **Ajustes para la próxima semana:** Antes de ejecutar comandos a ciegas, leeré con detenimiento el archivo de instrucciones (`benchmarks.md`) y me aseguraré de entender **en qué entorno** (local vs. contenedor) debe correrse cada script. Además, aplicaré el uso de `git stash` para manejar archivos temporales al cambiar de rama.

---

## Semana 2: Paralelismo dentro del núcleo (Superescalar y Vectorial)

### 1. Registro de Actividades y Brechas
* **Acción realizada:** *(Ej: barridos de parámetros O3CPU, escritura de código SVE para E2 y E3)*
* **Necesidad / Brecha detectada:** *(Ej: dificultad entendiendo intrínsecos de C para SVE o identificando la saturación del ROB)*
* **Estrategia de cierre aplicada:** *(Ej: lectura de artículos de investigación, pruebas guiadas)*
* **Tiempo invertido:** [X] horas.

### 2. Resultados y Evidencia
* **Resultado obtenido:** *[Completa aquí]*
* **Evidencia verificable:** *(Ej: Gráficos de IPC vs Ancho en el avance de 10 minutos)*

### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** *[Completa aquí]*
* **Ajustes para la próxima semana:** *[Completa aquí]*

---

## Semana 3: Paralelismo entre núcleos e integración (E4, E5 y E6)

### 1. Registro de Actividades y Brechas
* **Acción realizada:** *(Ej: pruebas con multiprocesador y OpenMP, análisis de protocolos de coherencia Ruby)*
* **Necesidad / Brecha detectada:** *(Ej: problemas con el falso compartido o configurando la jerarquía MESI/MOESI)*
* **Estrategia de cierre aplicada:** *[Completa aquí]*
* **Tiempo invertido:** [X] horas.

### 2. Resultados y Evidencia
* **Resultado obtenido:** *[Completa aquí]*
* **Evidencia verificable:** *[Completa aquí]*

### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** *[Completa aquí]*
* **Ajustes para la próxima semana:** *[Completa aquí]*

---

## Semana 4: Cierre, Informe y Reflexión Final

### 1. Registro de Actividades y Brechas
* **Acción realizada:** *(Ej: análisis cruzado de resultados para E6, grabación del video, redacción del informe IEEE)*
* **Necesidad / Brecha detectada:** *(Ej: dificultad justificando el rendimiento/costo de la arquitectura elegida)*
* **Estrategia de cierre aplicada:** *[Completa aquí]*
* **Tiempo invertido:** [X] horas.

### 2. Resultados y Evidencia
* **Resultado obtenido:** *[Completa aquí]*
* **Evidencia verificable:** *(Ej: Tabla comparativa de E6, enlace al video de YouTube)*

### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** *[Completa aquí]*
* **Ajustes para futuros proyectos:** *(Qué lecciones te llevas de la experiencia completa y cómo abordarás nuevas tecnologías en el futuro)*
