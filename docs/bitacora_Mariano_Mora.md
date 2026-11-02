# Bitácora de Aprendizaje Continuo (AC3)
**Nombre del Integrante:** Mariano Andres Mora Leon   
**Rol Principal en el Grupo:**  Líder de E2 / Responsable de Integración Semana 1   

> **Instrucciones:** Completa la sección correspondiente al final de cada semana. Recuerda que la bitácora es individual y evalúa tu capacidad para identificar brechas de conocimiento, aplicar estrategias para cerrarlas y reflexionar sobre la eficacia de dichas estrategias[cite: 8].

---

## Semana 1: Arranque y Línea Base

### 1. Registro de Actividades y Brechas
* **Acción realizada:** Configurar el repositorio (issue tracking y project board en Github), setup del docker, compilar gem5 y subirlo al docker, 
* **Necesidad / Brecha detectada:** Dificultades en el setup del docker, para saber como subir la imagen de gme5 y que los compañeros de trabajo tengan acceso fácil a la imagen para no tener que compilar gem5 localmente, y que no se subiera accidentalmente nada de gem5 a github
* **Estrategia de cierre aplicada:** Consultar diferentes videos sobre Docker, consultar con diferentes LLMS (Gemini/Claude) sobre la configuracion del Dockerfile  y .gitignore para que el contenedor no subiera nada de gem5 accidentalmente al repositorio. Verificar con el compañero Bryan Pan que la imagen de gem5 se subió correctamente, dondo el pudo descargarla adecuamente y correr el hola mundo de prueba. 
* **Tiempo invertido:** 4 horas en el setup de Docker, 2 horas en el setup del repositorio (issues, projecto board, milestone, branching strategy). 

### 2. Resultados y Evidencia
* **Resultado obtenido:** Se superó la brecha exitosamente, el Docker contiene adecuadamente la imagen del gem5 y con los comandos del readme principal el compañero Bryan pudo verificar que se descarga adecuadamente y se pueden correr códigos dentro del workspace de Docker con gem5. 
* **Evidencia verificable:** La branch Docker_setup contiene el trabajo de configurar el contenedor, los commits de [DOCS] reflejan la estructura dada al repo y los comandos necesarios para instanciar el contenedor para los demas compañeros. 
 ### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** Si, funciono adecuamente. 
* **Ajustes para la próxima semana:** Consultar antes la opinion de un segundo compañero, que me ayude a verificar si algo está corriendo adecuademente en otra máquina, como se hizo con el setup de Docker, para verificar que funciona en cualquier hardware y que los resultados son reproducibles. 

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