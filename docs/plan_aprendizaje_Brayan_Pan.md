# Plan de Aprendizaje y Diagnóstico de Competencias (AC1 & AC2)

**Nombre del Integrante:** Brayan Roberto Pan Valenciano  
**Rol Principal en el Equipo:** [Ej. Líder de E2 / Responsable de Integración]  
**Fecha de Entrega:** [Fecha de la Semana 1]  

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
| **1** | **Uso de Linux y entornos de contenedores (Docker)** | [ ] | *[Ejemplo o experiencia previa que justifica la nota]* |
| **2** | **Compilación cruzada para arquitecturas ARM (AArch64)** | [ ] | *[Ejemplo o experiencia previa]* |
| **3** | **Fundamentos de gem5 (Modo SE, objetos y comandos)** | [ ] | *[Ejemplo o experiencia previa]* |
| **4** | **Arquitectura de procesadores en orden (MinorCPU) y fuera de orden (O3CPU)** | [ ] | *[Ejemplo o experiencia previa]* |
| **5** | **Parámetros microarquitectónicos (ILP, anchos de emisión, ROB, IQ)** | [ ] | *[Ejemplo o experiencia previa]* |
| **6** | **Extensiones Vectoriales (ARM SVE / SIMD y longitud vectorial VL)** | [ ] | *[Ejemplo o experiencia previa]* |
| **7** | **Programación paralela de memoria compartida (OpenMP / pthreads)** | [ ] | *[Ejemplo o experiencia previa]* |
| **8** | **Protocolos de coherencia de caché (MESI, MOESI) y jerarquía Ruby** | [ ] | *[Ejemplo o experiencia previa]* |
| **9** | **Automatización y scripting en Bash para ejecuciones masivas** | [ ] | *[Ejemplo o experiencia previa]* |
| **10** | **Procesamiento de datos y métricas en Python (`stats.txt` a CSV)** | [ ] | *[Ejemplo o experiencia previa]* |
| **11** | **Control de versiones con Git (flujo de ramas, commits, PRs)** | [ ] | *[Ejemplo o experiencia previa]* |

---

## 2. Priorización de Brechas de Aprendizaje (AC1)

A partir del diagnóstico de la matriz anterior, identifique las **3 brechas prioritarias** que requiere cerrar con mayor urgencia para el desarrollo exitoso de sus responsabilidades en el proyecto.

### Brecha Prioritaria 1
* **Área / Competencia:** *[Ejemplo: Parsing y extracción de métricas de gem5 con Python]*
* **Diagnóstico actual:** *[Ejemplo: Sé programar en Python, pero desconozco la estructura de bloques de la ROI en stats.txt]*
* **Meta específica y medible:** *[Ejemplo: Construir el script parse_stats.py capaz de generar e1.csv en la Semana 1]*
* **Estrategia preliminar:** *[Ejemplo: Estudiar la documentación de gem5 stats y hacer pruebas de caja negra con expresiones regulares]*
* **Fecha límite de cumplimiento:** *[Fecha]*

### Brecha Prioritaria 2
* **Área / Competencia:** *[Ejemplo: Configuración y análisis del núcleo superescalar O3CPU]*
* **Diagnóstico actual:** *[Ejemplo: Conozco la teoría de ROB e IQ, pero no los nombres exactos de los parámetros en gem5]*
* **Meta específica y medible:** *[Ejemplo: Ejecutar el barrido completo de E2 variando anchos y ROB para la Semana 2]*
* **Estrategia preliminar:** *[Ejemplo: Revisar la fuente de O3CPU en el repositorio de gem5 y probar parámetros vía --param]*
* **Fecha límite de cumplimiento:** *[Fecha]*

### Brecha Prioritaria 3
* **Área / Competencia:** *[Ejemplo: Compilación y autovectorización con ARM SVE]*
* **Diagnóstico actual:** *[Ejemplo: Nunca he generado código assembly con flag -march=armv8-a+sve]*
* **Meta específica y medible:** *[Ejemplo: Lograr que GCC autovectorice el bucle GEMM y validar su ejecución para la Semana 2]*
* **Estrategia preliminar:** *[Ejemplo: Revisar las guías de optimización de Arm C Language Extensions (ACLE) y usar -fopt-info-vec]*
* **Fecha límite de cumplimiento:** *[Fecha]*

---

## 3. Ficha de Vigilancia Tecnológica (AC2)

Investigue e identifique al menos **dos tecnologías emergentes, extensiones o herramientas de vanguardia** relacionadas con los temas de arquitectura del proyecto y documente su impacto esperado en su aprendizaje.

### Tecnología Emergente 1: [Nombre de la Tecnología / Extensión]
* **Descripción técnica:** *(¿Qué es y cuáles son sus características principales? Ej. ARM SVE2 / SME, RISC-V Vector Extension (RVV), etc.)*
* **Relevancia e importancia:** *(¿Por qué representa el estado del arte o una innovación en la industria?)*
* **Contribución a mi aprendizaje y al proyecto:** *(¿Cómo comprender este concepto mejora mi capacidad para resolver los experimentos del curso?)*
* **Fuentes consultadas:**
  1. *[Cita o enlace bibliográfico/técnico 1]*
  2. *[Cita o enlace bibliográfico/técnico 2]*

### Tecnología Emergente 2: [Nombre de la Tecnología / Herramienta]
* **Descripción técnica:** *(¿Qué es y cuáles son sus características principales? Ej. Uso de Agentes de IA en co-diseño de Hardware/Software, simuladores alternativos como FireSim, etc.)*
* **Relevancia e importancia:** *(¿Por qué representa el estado del arte o una innovación en la industria?)*
* **Contribución a mi aprendizaje y al proyecto:** *(¿Cómo comprender este concepto mejora mi capacidad para resolver los experimentos del curso?)*
* **Fuentes consultadas:**
  1. *[Cita o enlace bibliográfico/técnico 1]*
  2. *[Cita o enlace bibliográfico/técnico 2]*