# Plan de Aprendizaje y Diagnóstico de Competencias (AC1 & AC2)

**Nombre del Integrante:** Ana Cristina Fallas Quirós  
**Rol Principal en el Equipo:** Responsable de Integración y Líder del Experimento E5  
**Fecha de Entrega:**  Semana 1

---

## 1. Autoevaluación de Competencias (AC1)

| # | Competencia / Área de Dominio | Nivel (0-3) | Justificación y Evidencia del Nivel |
| :---: | :--- | :---: | :--- |
| **1** | **Uso de Linux y entornos de contenedores (Docker)** | 1 | Conozco comandos básicos de Linux, pero antes de la semana 1 no entendía la diferencia entre imagen y contenedor, ni cómo montar volúmenes para gem5. |
| **2** | **Compilación cruzada para arquitecturas ARM (AArch64)** | 1 | He compilado programas en C nativos, pero desconocía cómo instalar y usar el toolchain `aarch64-linux-gnu-gcc` para generar binarios estáticos para gem5. |
| **3** | **Fundamentos de gem5 (Modo SE, objetos y comandos)** | 1 | Comprendo el propósito del simulador, pero no conocía cómo funcionaba el modo SE, ni la ruta de `se.py`, ni cómo funcionaban las instrucciones mágicas (`m5ops`). |
| **4** | **Arquitectura de procesadores en orden (Minor) y fuera de orden (O3)** | 2 | Entiendo la teoría de pipelines y ejecución fuera de orden (visto en clase), pero no he configurado ni analizado estos modelos en gem5. |
| **5** | **Parámetros microarquitectónicos (ILP, anchos de emisión, ROB, IQ)** | 2 | Comprendo conceptualmente cómo el ROB y la cola de instrucciones limitan el ILP (estudiado para el examen), pero no sé cómo variar estos parámetros en los scripts de configuración. |
| **6** | **Extensiones Vectoriales (ARM SVE / SIMD y longitud vectorial VL)** | 2 | Conozco la teoría de SIMD y vectores, pero nunca he escrito código C con intrínsecos ACLE ni he variado el parámetro `sve_vl_se` en gem5. |
| **7** | **Programación paralela de memoria compartida (OpenMP / pthreads)** | 2 | Sé implementar paralelización básica de bucles con `#pragma omp` o hilos en C, lo cual será útil para el experimento E4 y E6. |
| **8** | **Protocolos de coherencia de caché (MESI, MOESI) y jerarquía Ruby** | 1 | Conozco los estados básicos de MESI, pero no sé cómo compilar gem5 con los protocolos Ruby ni cómo interpretar sus métricas en `stats.txt`. |
| **9** | **Automatización y scripting en Bash para ejecuciones masivas** | 1 | Sé ejecutar scripts, pero no tengo experiencia creando bucles en bash para automatizar barridos de parámetros (como los que requiere E2 o E5). |
| **10** | **Procesamiento de datos y métricas en Python (`stats.txt` a CSV)** | 2 | Sé programar en Python y usar librerías básicas, pero no conozco la estructura de bloques de la ROI en `stats.txt` para extraer las métricas. |
| **11** | **Control de versiones con Git (flujo de ramas, commits, PRs)** | 2 | Sé lo básico de Git, ya tenía experiencia manejando ramas, y resolviendo conflictos, ya había manejado la revición de Pull Requests en un trabajo colaborativo. |

---

## 2. Priorización de Brechas de Aprendizaje (AC1)

Basado en mi rol (Integración y E5) y en las competencias con nivel 1, priorizo las siguientes tres brechas:

### Brecha Prioritaria 1
* **Área / Competencia:** Gestión de entorno (Docker) y flujo de trabajo en Git.
* **Diagnóstico actual:** No domino la creación de imágenes de Docker ni la resolución de conflictos al cambiar de rama, lo cual es crítico para la integración del repositorio.
* **Meta específica y medible:** Lograr configurar el contenedor con gem5 y los benchmarks compilados, y crear la rama `Docu_Ana` con un PR exitoso en la Semana 1.
* **Estrategia preliminar:** Leer la documentación de Docker sobre volúmenes; usar guías y asistentes de IA para resolver conflictos de Git (`git stash`) y consultar con el autor del código base.
* **Fecha límite de cumplimiento:** Fin de la Semana 1.

### Brecha Prioritaria 2
* **Área / Competencia:** Protocolos de coherencia de caché (Ruby) y análisis de estados (M, I, MM_W).
* **Diagnóstico actual:** No sé cómo compilar gem5 con `MESI_Two_Level` y `MOESI_CMP_directory`, ni cómo interpretar las métricas de invalidaciones y tráfico extra en `stats.txt`.
* **Meta específica y medible:** Ejecutar exitosamente las 18 simulaciones de E5 con ambos protocolos y explicar el costo del falso compartido a partir de los datos del `stats.txt`.
* **Estrategia preliminar:** Usar GitHub Actions para automatizar la compilación de gem5 (para evitar bloqueos locales) y leer el *Primer on Memory Consistency and Cache Coherence*.
* **Fecha límite de cumplimiento:** Fin de la Semana 3.

### Brecha Prioritaria 3
* **Área / Competencia:** Automatización de métricas (Python) y scripting masivo (Bash).
* **Diagnóstico actual:** Me cuesta extraer los datos de la Región de Interés (ROI) de `stats.txt` a un archivo CSV, y automatizar las corridas.
* **Meta específica y medible:** Ejecutar `parse_e5.py` para generar `e5.csv` y `e6.csv`, y graficar los resultados para el informe final.
* **Estrategia preliminar:** Estudiar la documentación de las estadísticas de gem5 y adaptar los scripts compartidos por el equipo para el parseo automatizado.
* **Fecha límite de cumplimiento:** Fin de la Semana 3.

---

## 3. Ficha de Vigilancia Tecnológica (AC2)

### Tecnología Emergente 1: Arm SME (Scalable Matrix Extension)
* **Descripción técnica:** Es la evolución de SVE (Scalable Vector Extension). Introduce nuevas instrucciones y un modo de "matriz" (2D) que permite operar directamente sobre bloques de datos en lugar de solo vectores 1D, además de introducir un nuevo estado arquitectónico (ZA).
* **Relevancia e importancia:** Representa el estado del arte para cargas de trabajo de Inteligencia Artificial y Machine Learning (como GEMM) en el borde (Edge Computing), que es exactamente el problema del proyecto.
* **Contribución a mi aprendizaje y al proyecto:** Aunque el proyecto usa SVE, entender SME me ayuda a comprender el límite teórico de la optimización vectorial actual. Me permite argumentar en el informe por qué la longitud vectorial (VL) en SVE impacta el rendimiento de GEMM y cómo las arquitecturas futuras están optimizando este cuello de botella.
* **Fuentes consultadas:**
  1. Arm Developer. (2024, 23 de mayo). Part 1: Arm Scalable Matrix Extension (SME) Introduction. https://developer.arm.com/community/arm-community-blogs/b/architectures-and-processors-blog/posts/arm-scalable-matrix-extension-introduction
  2. Stephens, N. et al. (2017). *The ARM Scalable Vector Extension*. IEEE Micro.

### Tecnología Emergente 2: CI/CD para Arquitectura (GitHub Actions aplicado a gem5)
* **Descripción técnica:** Es el uso de herramientas de Integración Continua (CI) y Despliegue Continuo (CD) en el desarrollo de software de sistemas. En el contexto del proyecto, implica usar servidores en la nube (GitHub Actions) para compilar gem5 con diferentes protocolos Ruby y compilar el código C, liberando la carga de las máquinas locales.
* **Relevancia e importancia:** La simulación arquitectónica es extremadamente pesada (compilar gem5 puede tomar más de una hora). Automatizar esto es una práctica de vanguardia en la industria del hardware (EDA) para acelerar la investigación.
* **Contribución a mi aprendizaje y al proyecto:** Al implementar esto (como estrategia para cerrar mi brecha de Docker/compilación), ahorré tiempo valioso y comprendí cómo los flujos modernos de DevOps se aplican al diseño de hardware, facilitando la reproducibilidad exigida en el repositorio.
* **Fuentes consultadas:**
  1. GitHub Docs. (2024). *Understanding GitHub Actions*.
  2. Lowe, D. (2023). *Automating Hardware Design and Verification with CI/CD*.