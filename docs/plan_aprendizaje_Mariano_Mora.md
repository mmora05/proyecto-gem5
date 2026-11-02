# Plan de Aprendizaje y Diagnóstico de Competencias (AC1 & AC2)

**Nombre del Integrante:** Mariano Andres Mora LEon  
**Rol Principal en el Equipo:** [Ej. Líder de E2 / Responsable de Integración]  
**Fecha de Entrega:** Domingo 1 / 11 / 26  

> **Instrucciones de Entrega:** Este documento debe completarse de forma individual y posteriormente exportarse a formato PDF, manteniendo una extensión rigurosa de **1 a 2 páginas** por miembro como requisito de entrega para la Semana 1.

---

## 1. Autoevaluación de Competencias (AC1)

Complete la matriz de autoevaluación calificando su nivel actual en cada competencia según la escala:
* **0 - Nulo:** No posee conocimientos ni experiencia previa en la herramienta o concepto.
* **1 - Básico:** Posee nociones teóricas generales o conocimientos elementales.
* **2 - Intermedio:** Capaz de operar la herramienta o aplicar el concepto con soporte o guías.
* **3 - Avanzado:** Dominio autónomo y capacidad para resolver problemas complejos sin asistencia.

> **Requisito:** Cada nivel asignado debe ser justificado con un ejemplo, evidencia previa o antecedente concreto.

| # | Competencia / Área de Dominio | Nivel (0-3) | Justificación y Evidencia del Nivel |
| :---: | :--- | :---: | :--- |
| **1** | **Uso de Linux y entornos de contenedores (Docker)** | [2] | Uso de Linux en otros curso (Aprendizaje Automático / Taller de diseño digital), conocimiento nulo de Docker |
| **2** | **Compilación cruzada para arquitecturas ARM (AArch64)** | [0] | Desconocimiento de ARM, al tener una computadora con arquitectura x86_64 y nunca haber utilizando ARM previamente |
| **3** | **Fundamentos de gem5 (Modo SE, objetos y comandos)** | [1] | De la realización del laboratorio de gem5 enviado por el docente en la semana 6 del curso |
| **4** | **Arquitectura de procesadores en orden (MinorCPU) y fuera de orden (O3CPU)** | [1] | Conocimiento teórico del curso de la ejecución de instrucciones en orden y fuera de orden|
| **5** | **Parámetros microarquitectónicos (ILP, anchos de emisión, ROB, IQ)** | [2] | Conocimiento teórico del curso sobre ILP|
| **6** | **Extensiones Vectoriales (ARM SVE / SIMD y longitud vectorial VL)** | [3] | Primer proyecto del curso sobre SIMD, y proyecto de procesamiento de audio del curso de procesamiento digital de señales DSP, que involucraba procesamiento vectorial de audio|
| **7** | **Programación paralela de memoria compartida (OpenMP / pthreads)** | [1] | Conocimiento teórico de los fundamentos de multiprocesadores con un laboratorio asigando por el docente del curso|
| **8** | **Protocolos de coherencia de caché (MESI, MOESI) y jerarquía Ruby** | [1] | Conocimiento teórico del curso sobre los protocolos en multiprocesadore, y conocimiento nulo del lenguaje Ruby |
| **9** | **Automatización y scripting en Bash para ejecuciones masivas** | [2] | Del primer proyecto del curso, scripts auxiliares de testing y debugging |
| **10** | **Procesamiento de datos y métricas en Python (`stats.txt` a CSV)** | [2] | Conocimiento de multiples cursos, de manejo y análisis de datos via bibliotecas de Python (matplotlib, pandas, etc) |
| **11** | **Control de versiones con Git (flujo de ramas, commits, PRs)** | [3] | De cursos con bases de código extensas: Aprendizaje automático, taller de diseño digital, procesamiento digital de señales y el primer proyecto del curso  |


## 2. Priorización de Brechas de Aprendizaje (AC1)

A partir del diagnóstico de la matriz anterior, identifique las **3 brechas prioritarias** que requiere cerrar con mayor urgencia para el desarrollo exitoso de sus responsabilidades en el proyecto.

### Brecha Prioritaria 1
* **Área / Competencia:** Entorno gem5 sobre ARM: Docker, compilación cruzada AArch64 estática, `m5ops` y región de interés (ROI), incluyendo la compilación de gem5 con los protocolos Ruby (MESI_Two_Level y MOESI_CMP_directory)
* **Diagnóstico actual:** Mi equipo es x86_64, nunca he usado ARM y mi conocimiento de Docker es nulo; solo realicé el laboratorio guiado de gem5. No sé enlazar `libm5.a` para AArch64 ni delimitar la ROI con `m5_reset_stats()` y `m5_dump_stats()`, y la imagen del grupo solo incluye `build/ARM/gem5.opt`, sin los binarios Ruby que opcupan los experimentos E4 y E5.
* **Meta específica y medible:** Compilar `gemm_scalar.c` con `aarch64-linux-gnu-gcc -O2 -static` enlazado con `libm5.a`, obtener el resultado correcto con N = 16 en nativo y en gem5, y generar un `stats.txt` del que se pueda aislar el bloque de la ROI. Dejar un `run_e1.sh` que ejecute TimingSimple, Minor y O3 con N = 64 y 128 con un solo comando, y los binarios `ARM_MESI` y `ARM_MOESI` compilados.
* **Estrategia preliminar:** Seguir el tutorial Learning gem5 (parte I) y gem5 bootcamp; validar el binario con `file` y `qemu-aarch64` antes de pasarlo a gem5; montar el repositorio en el contenedor con `docker run -v $(pwd):/work`; lanzar  la compilación de los binarios Ruby y registrar en la bitácora.
* **Fecha límite de cumplimiento:** Semana 2 (hasta el 8 de noviembre), con prioridad al inicio de la semana porque bloquea E1; binarios Ruby compilados también en la Semana 2 para no frenar E4 y E5 de la Semana 3.

### Brecha Prioritaria 2
* **Área / Competencia:** Configuración coherente de los parámetros del núcleo superescalar O3CPU en gem5 y automatización de barridos (E1 y E2)
* **Diagnóstico actual:** Conozco la teoría de ILP, ROB e IQ, pero no los nombres exactos de los parámetros en gem5  ni cómo modificarlos de forma consistente en esta versión, donde `se.py` está deprecado.
* **Meta específica y medible:** Ejecutar el barrido completo de E2 (ancho 1, 2, 4, 8 × ROB 32, 64, 192; 12 configuraciones) con N = 64 y 128 mediante un único `run_e2.sh` que regenere el CSV, y demostrar con `m5out/config.ini` que cada corrida aplicó los valores esperados en todas las etapas del pipeline.
* **Estrategia preliminar:** Revisar `BaseO3CPU.py` y la documentación del modelo O3 en el repositorio de gem5, confirmar los nombres reales de parámetros en el `config.ini` de una corrida de prueba y escribir `parse_stats.py` (Python) que extraiga solo el bloque de la ROI de `stats.txt`.
* **Fecha límite de cumplimiento:** Semana 2 (hasta el 8 de noviembre), con E2 listo para el avance de 10 minutos de fin de semana.

### Brecha Prioritaria 3
* **Área / Competencia:** Diagnóstico de cuellos de botella de un núcleo superescalar a partir de las estadísticas de gem5 
* **Diagnóstico actual:** Sé explicar en teoría qué limita el ILP, pero nunca lo he demostrado con datos. Desconozco qué contadores de `stats.txt` indican ROB lleno, IQ lleno, fallos de predicción o espera por memoria, y cómo distinguir cuál recurso satura el IPC.
* **Meta específica y medible:** Producir para E2 un gráfico de IPC vs. ancho de emisión para cada tamaño de ROB y una tabla que asocie cada punto de saturación con el contador que lo evidencia, y redactar una explicación de 5 a 8 oraciones que responda "¿dónde se satura el IPC y por qué?" con datos de las corridas.
* **Estrategia preliminar:** Consultar Smith y Sohi (1995) y el capítulo 3 de Hennessy y Patterson, buscar con `grep` los contadores de ROB, IQ, predicción de saltos y stalls en el `stats.txt` de una corrida y construir un glosario propio de métricas, y contrastar mis hipótesis con el comportamiento de GEMM, repitiendo la corrida cuando la evidencia no coincida.
* **Fecha límite de cumplimiento:** Semana 2 (hasta el 8 de noviembre) para el primer análisis de E2; Semana 3 (hasta el 15 de noviembre) para refinar la explicación y conectarla con la propuesta de E6.

---

## 3. Ficha de Vigilancia Tecnológica (AC2)

Investigue e identifique al menos **dos tecnologías emergentes, extensiones o herramientas de vanguardia** relacionadas con los temas de arquitectura del proyecto y documente su impacto esperado en su aprendizaje.

### Tecnología Emergente 1: ARM SME / SME2 (Scalable Matrix Extension)
* **Descripción técnica:** Es una extensión de la arquitectura Armv9-A que se construye sobre SVE y sirve para acelerar operaciones con matrices. Agrega un modo llamado *Streaming SVE* y un arreglo de registros en dos dimensiones (ZA), donde se acumulan productos externos de vectores. SME2 añade instrucciones que trabajan con varios vectores a la vez y una tabla de búsqueda (ZT0). Ambas son opcionales, así que tener Armv9 no asegura que el chip las incluya.
* **Relevancia e importancia:** Es la propuesta de Arm para el cómputo de matrices que necesita la IA. En vez de usar solo vectores (como SVE), usa un acumulador en 2D que reduce el movimiento de datos en kernels como GEMM. Ya se usa en bibliotecas de IA a través de Arm KleidiAI, así que es algo que sí se está aplicando en la industria.
* **Contribución a mi aprendizaje y al proyecto:** GEMM es justo el problema que SME busca resolver, así que entenderla me ayuda a ubicar el experimento E3 (SVE y longitud vectorial) y a discutir en la propuesta de E6 hasta dónde llega el enfoque vectorial. No pienso simularla (primero habría que ver si nuestra versión de gem5 la soporta); la voy a usar como referencia para explicar las limitaciones de solo aumentar VL.
* **Fuentes consultadas:**
  1. Arm Learning Paths, "Arm Scalable Matrix Extension (SME): overview": https://learn.arm.com/insights/sme/
  2. Xiu, Z., "Part 1: Arm Scalable Matrix Extension (SME) Introduction", Arm Community Blog, 2024: https://developer.arm.com/community/arm-community-blogs/b/architectures-and-processors-blog/posts/arm-scalable-matrix-extension-introduction

### Tecnología Emergente 2: gem5 Standard Library (stdlib)
* **Descripción técnica:** Es una biblioteca de Python que viene con gem5 y permite armar un sistema simulado juntando componentes: tablero (*board*), procesador, memoria y jerarquía de caché (clásica, Ruby o CHI). Reemplaza a los scripts de configuración anteriores, como `se.py`. Para modo SE se usa `SimpleBoard`, y desde gem5 v24.1 la compilación `ALL` permite usar cualquier protocolo Ruby sin compilar un binario por protocolo.
* **Relevancia e importancia:** Es la forma actual y mantenida de configurar gem5, mientras que `se.py` está deprecado y se va a eliminar. Además hace que los experimentos sean más fáciles de repetir y de modificar.
* **Contribución a mi aprendizaje y al proyecto:** Me permite escribir un solo script en Python que varíe el ancho de emisión y el ROB para E2, y que se pueda correr con un comando (lo pide la rúbrica en reproducibilidad). También me quita la dependencia de `se.py`. Puede ayudar a E4 y E5, porque con la compilación `ALL` tal vez no haga falta compilar un binario por protocolo; lo voy a revisar en nuestra imagen de Docker.
* **Fuentes consultadas:**
  1. gem5 Documentation, "gem5.components package" (API de la Standard Library): https://gem5.org/documentation/general_docs/stdlib_api/gem5.components.html
  2. Lowe-Power, J. (modificado por S. Ghose), "gem5 stdlib: cache and component configuration", CS 433, UIUC: https://courses.grainger.illinois.edu/cs433/gem5/part1/cache_config