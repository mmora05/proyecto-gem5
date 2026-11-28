# Plan de Aprendizaje y Diagnóstico de Competencias (AC1 & AC2)

**Nombre del Integrante:** Brayan Roberto Pan Valenciano  
**Rol Principal en el Equipo:** Líder de los Experimentos E3 (vectorial SVE) y E4 (multiprocesador)  
**Fecha de Entrega:** Semana 1
---

## 1. Autoevaluación de Competencias (AC1)

Complete la matriz de autoevaluación calificando su nivel actual en cada competencia según la escala:
* **0 - Nulo:** No posee conocimientos ni experiencia previa en la herramienta o concepto.
* **1 - Básico:** Posee nociones teóricas generales o conocimientos elementales.
* **2 - Intermedio:** Capaz de operar la herramienta o aplicar el concepto con soporte o guías.
* **3 - Avanzado:** Dominio autónomo y capacidad para resolver problemas complejos sin asistencia.


| # | Competencia / Área de Dominio | Nivel (0-3) | Justificación y Evidencia del Nivel |
| :---: | :--- | :---: | :--- |
| **1** | **Uso de Linux y entornos de contenedores (Docker)** | 1 | Uso la terminal de Ubuntu y comandos básicos, pero no había trabajado con contenedores ni sabía cómo un script lanza gem5 dentro de Docker. |
| **2** | **Compilación cruzada para arquitecturas ARM (AArch64)** | 1 | Compilo programas en C nativos con `gcc`, pero nunca había usado `aarch64-linux-gnu-gcc` ni inspeccionado un binario AArch64 con `objdump`. |
| **3** | **Fundamentos de gem5 (Modo SE, objetos y comandos)** | 1 | Conozco el propósito del simulador, pero no sé leer `stats.txt` ni `config.json`, ni cómo se cambia un parámetro con `--param`. |
| **4** | **Arquitectura de procesadores en orden (MinorCPU) y fuera de orden (O3CPU)** | 2 | Entiendo la teoría de *pipelines* y de ejecución fuera de orden vista en clase, pero no he configurado estos modelos en gem5. |
| **5** | **Parámetros microarquitectónicos (ILP, anchos de emisión, ROB, IQ)** | 2 | Conozco el papel del ROB y del ancho de emisión en el ILP, pero no los nombres de esos parámetros en O3CPU. |
| **6** | **Extensiones Vectoriales (ARM SVE / SIMD y longitud vectorial VL)** | 1 | Conozco la idea de SIMD, pero nunca he leído código con intrínsecos ACLE ni sé comprobar que un programa usa SVE o cambiar la VL en gem5. |
| **7** | **Programación paralela de memoria compartida (OpenMP / pthreads)** | 1 | Conozco `#pragma omp parallel for`, pero no sé medir *speedup* en un sistema simulado ni si OpenMP funciona en el modo SE de gem5. |
| **8** | **Protocolos de coherencia de caché (MESI, MOESI) y jerarquía Ruby** | 1 | Conozco los estados de MESI por la teoría, pero no sé cómo gem5 elige el protocolo ni por qué requiere compilaciones distintas. |
| **9** | **Automatización y scripting en Bash para ejecuciones masivas** | 1 | Ejecuto scripts existentes, pero no he escrito barridos de parámetros que verifiquen cada corrida automáticamente. |
| **10** | **Procesamiento de datos y métricas en Python (`stats.txt` a CSV)** | 1 | Programo en Python, pero no conozco la estructura de bloques de la ROI en `stats.txt` ni he generado gráficos para un informe. |
| **11** | **Control de versiones con Git (flujo de ramas, commits, PRs)** | 1 | Uso `add`, `commit` y `push`, pero no he trabajado con parches ni he preparado un *pull request* para revisión. |

---

## 2. Priorización de Brechas de Aprendizaje (AC1)

A partir del diagnóstico de la matriz anterior, identifique las **3 brechas prioritarias** que requiere cerrar con mayor urgencia para el desarrollo exitoso de sus responsabilidades en el proyecto.

### Brecha Prioritaria 1
* **Área / Competencia:** Extensiones vectoriales SVE en gem5 (competencias 3 y 6).
* **Diagnóstico actual:** No sé verificar que `gemm_sve` use instrucciones SVE, ni cuál es el parámetro de gem5 que fija la longitud vectorial, ni cómo medir el *speedup* frente al código escalar.
* **Meta específica y medible:** Ejecutar el barrido completo de E3 (escalar y SVE con VL de 128 a 1024 bits, N = 64 y 128) con `resultado=CORRECTO` en todas las corridas, confirmar la vectorización por desensamblado y producir el gráfico de *speedup* frente a VL.
* **Estrategia preliminar:** Revisar el desensamblado con `aarch64-linux-gnu-objdump`, leer la guía ACLE de Arm y el artículo de Stephens et al. (2017), confirmar el nombre del parámetro en `config.json` y hacer una prueba con N = 16 antes del barrido.
* **Fecha límite de cumplimiento:** Fin de la Semana 2 (avance con gráficos de E1–E3).

### Brecha Prioritaria 2
* **Área / Competencia:** Medición de rendimiento en multiprocesadores (competencias 3 y 7).
* **Diagnóstico actual:** No sé si OpenMP funciona en el modo SE de gem5, qué estadística representa el tiempo paralelo, ni cómo estimar la fracción serial con la ley de Amdahl.
* **Meta específica y medible:** Ejecutar E4 con 1, 2, 4 y 8 núcleos O3 de ancho 2 para N = 64 y 128, comprobar que todos los núcleos trabajan y calcular *speedup*, eficiencia y fracción serial para ambos tamaños.
* **Estrategia preliminar:** Leer Hill y Marty (2008) y el capítulo 5 de Hennessy y Patterson, y revisar las estadísticas por núcleo de corridas multinúcleo existentes antes de escribir el script.
* **Fecha límite de cumplimiento:** Fin de la Semana 3.

### Brecha Prioritaria 3
* **Área / Competencia:** Automatización de experimentos e integración en Git (competencias 9, 10 y 11).
* **Diagnóstico actual:** No he escrito scripts que lancen barridos y verifiquen cada corrida, ni he extendido un parser de métricas, ni he preparado un *pull request* para revisión.
* **Meta específica y medible:** Dejar `run_e3.sh` y `run_e4.sh` ejecutables con un solo comando, generando CSV y gráficos, e integrarlos a `develop` mediante *pull requests* revisados por el grupo.
* **Estrategia preliminar:** Tomar como modelo los scripts ya funcionales del grupo (E1 y E2), consultar dudas de Bash, Python y Git, y verificar cada cambio con una corrida de prueba.
* **Fecha límite de cumplimiento:** Fin de la Semana 3.

---

## 3. Ficha de Vigilancia Tecnológica (AC2)

Investigue e identifique al menos **dos tecnologías emergentes, extensiones o herramientas de vanguardia** relacionadas con los temas de arquitectura del proyecto y documente su impacto esperado en su aprendizaje.

### Tecnología Emergente 1: RISC-V Vector Extension (RVV 1.0)
* **Descripción técnica:** Es la extensión vectorial estándar de la ISA abierta RISC-V. Igual que SVE, es agnóstica a la longitud vectorial: cada implementación fija el tamaño de sus registros (VLEN) y el mismo binario corre en procesadores con distinta VLEN. Define 32 registros vectoriales y permite agruparlos para operar sobre vectores más largos.
* **Relevancia e importancia:** Es la principal alternativa abierta a SVE para cómputo vectorial. Ya existen procesadores de código abierto que la implementan, como Ara (ETH Zúrich), lo que permite estudiar y modificar diseños vectoriales completos sin licencias.
* **Contribución a mi aprendizaje y al proyecto:** El experimento E3 se basa en la misma idea: un solo binario `gemm_sve` que se ejecuta con VL de 128 a 1024 bits. Comparar RVV con SVE me ayuda a explicar por qué el diseño agnóstico a la VL permite barrer ese parámetro sin recompilar, y a ubicar los resultados de E3 frente a otras arquitecturas vectoriales.
* **Fuentes consultadas:**
  1. RISC-V International. *"V" Standard Extension for Vector Operations, Version 1.0*. https://docs.riscv.org/reference/isa/unpriv/v-st-ext.html
  2. Perotti, M., Cavalcante, M. et al. (2022). *A "New Ara" for Vector Computing: An Open Source Highly Efficient RISC-V V 1.0 Vector Processor Design*. arXiv:2210.08882.

### Tecnología Emergente 2: Modelos de lenguaje aplicados al diseño de hardware
* **Descripción técnica:** Son modelos de lenguaje que asisten en tareas del diseño de chips expresadas en lenguaje natural o en código: responder dudas de ingeniería, generar scripts para herramientas de diseño y analizar reportes de errores. NVIDIA, por ejemplo, adaptó modelos de propósito general con documentación y código internos de diseño de chips (proyecto ChipNeMo).
* **Relevancia e importancia:** La industria la está adoptando para reducir el tiempo de tareas repetitivas de ingeniería. Al mismo tiempo, los resultados de ChipNeMo muestran que todavía hay distancia entre lo que produce el modelo y el resultado ideal, por lo que la verificación humana sigue siendo necesaria.
* **Contribución a mi aprendizaje y al proyecto:** Generar y ajustar scripts para herramientas de simulación es justamente el tipo de tarea de E3 y E4. Conocer los límites de estas herramientas me prepara para verificar cualquier script o resultado con simulaciones propias, comprobaciones automáticas y comparación con resultados previos, como exige el instructivo.
* **Fuentes consultadas:**
  1. Liu, M. et al. (2023). *ChipNeMo: Domain-Adapted LLMs for Chip Design*. arXiv:2311.00176.
  2. NVIDIA Research. *ChipNeMo: Domain-Adapted LLMs for Chip Design*. https://research.nvidia.com/publication/2023-10_chipnemo-domain-adapted-llms-chip-design