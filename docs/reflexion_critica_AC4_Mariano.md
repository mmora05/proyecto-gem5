# Reflexión Crítica Individual (AC4)

**Nombre:** Mariano Mora León  **Rol:** Líder y responsable de integración E1 y E2  **Fecha:** 28/11/26
**Bitácora (enlace o ruta en el repo):** [Bitácora Mariano](bitacora_Mariano_Mora.md)  **Plan inicial (AC1/AC2):** [Plan de aprendizaje Mariano](plan_aprendizaje_Mariano_Mora.md)

<!--
INSTRUCCIONES (borrar este bloque antes de exportar a PDF):
- Máximo 1 página por persona. Sugerencia: fuente 10 pt, márgenes de 1.5 cm. Meta: 450-550 palabras en total.
- Todo juicio debe apoyarse en evidencia: entrada de bitácora (semana), commit, archivo del repo, o salida de gem5 (config.ini, stats.txt).
- Rúbrica AC4 (Excelente): contrasta inicio y fin con evidencia + juzga CADA estrategia + propone mejoras transferibles.
  "Descriptiva, sin juicio crítico" = nivel 2. Evite narrar lo que hizo; evalúe si funcionó y por qué.
- Los niveles iniciales, las estrategias y las tecnologías emergentes son los de SU propio plan de aprendizaje (AC1/AC2) y su bitácora (AC3).
- Reemplace cada [corchete].
-->

## 1. Diagnóstico inicial vs. final

Escala: 0 Nulo · 1 Básico · 2 Intermedio · 3 Avanzado.

| # | Competencia | Inicial | Final | Δ | Evidencia del nivel final |
| :-: | :-- | :-: | :-: | :-: | :-- |
| 1 | Linux y contenedores (Docker) | [2] | [3] | [+1] | Me encargué de hacer el setup de la imagen de gem5 en el contenedor de  Docker para el grupo y lograr que todos tuvieran acceso a la mismoa, para evitar compilar gem5 desde cero localmente, y que los experimentos se ejecutaran en la imagen dentro de Docker |
| 2 | Compilación cruzada AArch64 | [0] | [3] | [+3] | Cree los archivos de benchmark (en C) y los scripts para automatizar su compilación en AARch64  |
| 3 | Fundamentos de gem5 (modo SE) | [1] | [3] | [+2] | Realizando el E1 y E2 y ejecutando todos los experimentos del proyecto comprendí a mayor profundidad el funcionamiento de gem5 como simulador de arquitecturas |
| 4 | MinorCPU y O3CPU | [1] | [3] | [+2] | Al realizar el experimento E1 sobre la línea base de los núcleos, comprendí los diferentes tipos de cpu presentes en gem5 y la diferencia entre los que permiten ejecutar solo en orden o fuera de orden y las implicaciones para aplicaciones computacionalmente intensivas como GEMM |
| 5 | Parámetros microarquitectónicos (ILP, ancho, ROB, IQ) | [2] | [3] | [+1] | Adquirí mayor entendimiento sobre el efecto de variar estos parámetros mediante la implementación del Experimento 2 sobre el tema de superescalar y el barrido de parámetros realizado en el experimento |
| 6 | Extensiones vectoriales (SVE/SIMD, VL) | [3] | [3] | [0] | Tenía conocimiento previo del tema de proyectos anteriores, y el experimento E3 sobre SVE lo implementó otro compañero |
| 7 | Programación paralela (OpenMP/pthreads) | [1] | [1] | [0] | El experimento E4 sobre multiprocesador lo implementó otro compañero, retengo el conocimiento básico que tengo sobre el tema |
| 8 | Coherencia de caché (MESI/MOESI) y Ruby | [1] | [1] | [0] | El experimento E5 lo ejecutó otra compañera, únicamente auxilié en corregir la forma en que corría el experimento pero no tuve oportunidad de estudiar a profundidad el uso de Ruby para implementar protocolos de coherencia de caché |
| 9 | Automatización en Bash | [2] | [3] | [+1] | [Diseñé la arquitectura del script maestro run_all.sh, en la forma en la que ejecuta los scripts individuales run_eX.sh de cada uno de los experimentos, de forma tal que se puedan ejecutar todos los experimentos seguidos o solo algunos, y ayudé a debuggear pequeños errores en la ejecuación de E5 y E6] |
| 10 | Python: `stats.txt` a CSV | [2] | [3] | [+1] | A partir de generar los csv y plots de los experimentos E1 y E2 presentes en /results/e1 y /results/e2 respectivamente.  |
| 11 | Git (ramas, commits, PRs) | [3] | [3] | [0] | Aprendí a cómo orientar a los compañeros en el uso avanzado de Git y Github, mediante el trabajo del proyecto en feature branches, issue tracking en el project board, pull requests y revisiones cruzadas como forma de garantizar el funcionamiento de trabajo nuevo para integrar en el proyecto y las buenas prácticas del uso del repositorio |

**Lectura global:** en el área que mayor mejoría presenté fue en el entendimiento de la compilación en gem5 utilizando AArch64, ya que era la primera vez trabajando en la arquitectura ARM. Igualmente mejoré en el uso de gem5, ya que el conocimiento previo que tenía era de la guía de clase dada por el docente, que constaba en ejecutar trabajo preexistente, y ahora tuve la oportunidad de generar pruebas nuevas desde cero utilizando este simulador para el E1 y E2. 

## 2. Evaluación de cada estrategia

Incluya al menos 3 tipos distintos (p. ej., tutorial/práctica guiada, documentación oficial o código fuente, lectura de papers/libros, consulta a pares o docente, IA generativa verificada, prueba y error). Veredicto: **Eficaz / Parcial / No eficaz**.

| Estrategia (tipo) | Brecha | Qué hice (semana, horas) | Evidencia | Veredicto | Por qué / qué cambié |
| :-- | :-: | :-- | :-- | :-: | :-- |
|  Tutoriales para AArch64 y Docker| No conocer ARM ni el uso de contenedores de Docker | Ver tutoriales de Youtube y probar con el compañero Brayan que el Docker que creé estuviera funcionando correctamente | Setup de Docker en la rama Docker_setup y benchmarks compiladas en Aarch64 en feature/M4_benchmarks | Eficaz | No revisé los tutoriales de la guía pero si consulté videos externos de Youtube y otros recursos escritos en línea, también con apoyo de IA generativa para hacer debugging de la imagen del Docker, la cual se verificó con ayuda del compañero Brayan de que funcionara adecuadamente. Para el setup de los becnhmarks, igualmente se tuvo apoyo de la IA generativa para generar el código base en C y lograr que la compilación fuera correcta, analizando los resultados de compilación generados.|
| Revisar la documentación de gem5 | Núcleos en gem5 | Revisar la documentación del sitio web de gem5 dada en el instructivo del proyecto (1 hora) | E1 y E2 funcionales, realizados en la ramas M6_ex1_linea_base y M7_ex2_superescalar | Eficaz | Estudiar la teoría permitió comprender los núcleos disponibles y su funcionamiento para implementar E1 y E2 existosamente |
| Revisar la bibliografía sugerida y construir un glosario propio de métricas | Diagnosticar cuellos de botella de un núcleo superescalar de gem5 a partir de las métricas generadas| Apoyarme con IA generativa para entender qué implicaciones tiene cada parámetro en relación con permitir o limitar el ILP, y contrastrar el entendimiento teórico adquirido con los resultados generados en el E2 mediante las gráficas de IPC y el efecto del ROB en el ILP | Funcionamiento del Experimento E2 y trabajo en la rama M7_ex2_superescalar | Eficaz | No revisé la bibliografía sugerida pero me apoyé en la IA generativa para explicarme el efecto de variar cada uno de los parámetros para saturar el IPC (ROB, IQ, memoria) y cómo leer las gráficas producidas por el script del experimento E2 y logré mediante las gráficas verificar el comportamiento esperado al variar cada paŕámetro |

## 3. Reflexión crítica


- **Expectativa vs. realidad:** Esperaba que trabajar con gem5 fuera dificil, cuando realmente no lo fue. Realizar los experimentos E1 y E2 no supuso mayor reto. Al inicio fue muy díficil lograr el setup del Docker, me apoyé en recursos como video, y en utilizar el apoyo del compañero Brayan para verificar que la imagen se hubiera generado correctamente y que se pudieran correr los experimentos con la imagen ubicada en el contenedor.
- **Qué explica lo que funcionó y lo que no:** No tuve que abandonar ninguna estrategia realmente. Lo que más cambió fue un cambio generalizado en la actitud de trabajo del grupo tras el abandono del compañero. La necesidad de cubrir ese faltante de trabajo adicional nos motivó a realizar los pendientes con mayor intensidad, y apoyándonos entre nosotros constantemente durante el proceso de integrar el trabajo asigando a cada miembro, haciendo que el proyecto final tuviera cohesión y todos los miembros supieramos el estado general de progreso y estuvieramos en sintonía para lograr existosamente la ejecución del proyecto. 
- **Vigilancia tecnológica (AC2):** las tecnologías investigadas no tuvieron mayor efecto en el proyecto. Los dos que investigué teóricamente podían facilitar parte de los benchmarks y de la ejecución de varios experimentos, pero no se utilizaron, entonces su efectividad por encima de las exigidas por los requisitos del proyecto queda sin verificarse. 

## 4. Mejoras transferibles

1. Si me toca realizar otro contenedor de Docker, me apoyaría en algun otro compañero, para revisar que el contenedor funcione correctamente, antes de hacerle deploy general a todas las personas que vayan a tener acceso al contenedor. 
2. La metodología de trabajo para integración Pull Requests y revisión cruzada, aunque requiere tiempo para adaptarse, resulta útil para garantizar que el trabajo de los compañeros y el propio es correcto antes de ser integrado al resto del trabajo, reduciendo riesgos de romper un pipeline de trabajo o aplicación completa. Si tengo que trabajar con múltiples personas a la vez, sugeriré aplicar esta metodología de trabajo desde un inicio. 
3. El trabajo realizado en el simulador es fuertemente dependiente del hardware disponible para correr el simulador. Si tengo que realizar pruebas computacionamente intensivas en el simulador, procuraría utilizar hardware capaz de eficientizar al máximo el proceso de ejecución del simulador, para evitar pruebas que se extiendan de forma excesiva. 

## 5. Aporte a los 2 minutos del video

**Mensaje clave (1-2 oraciones):** Necesitábamos la imagen funcional del gem5 en el Docker, yo me encargué de hacer la compilación y subirla al contenedor, para que el grupo tuviera dónde ejecutar los experimentos sin compilar gem5 localmente. Tras la reorganización del grupo, el mayor aprendizaje fue la importancia de la buena comunicación el grupo para sobrellevar las dificultades que surgieron en el camino para cumplir con el proyecto, y que todos los miembros pudieramos completar exitosamente el trabajo que nos fue asignado. 