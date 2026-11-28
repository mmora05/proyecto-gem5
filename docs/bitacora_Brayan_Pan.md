 Bitácora de Aprendizaje Continuo (AC3)
 
**Nombre del Integrante:** Brayan Roberto Pan Valenciano  
**Rol Principal en el Grupo:** Líder de los Experimentos E3 (vectorial SVE) y E4 (multiprocesador)  
 
---
 
## Semana 1: Arranque y Línea Base

### 1. Registro de Actividades y Brechas
* **Acción realizada:**
    * **Entorno Docker:** Colaboré con Mariano en la creación del contenedor Docker con gem5 ya compilado para ARM (`mmora05/gem5-env`). Así cada integrante puede ejecutar gem5 sin compilarlo en su propia computadora, lo que puede tomar más de una hora.
    * **Validación del procedimiento:** Mariano propuso los comandos que hoy están en la sección «Guía de Configuración del Entorno de gem5 con Docker» del `README.md`. Yo los probé y los corroboré, y los errores que aparecieron los resolvimos entre los dos.
    * **Prueba desde cero:** Con el procedimiento corregido, repetí todos los pasos desde el inicio y comprobé que el contenedor ejecutaba los códigos de prueba del README.
    * **Plan de aprendizaje:** Completé la matriz de competencias y la ficha de vigilancia tecnológica.
* **Necesidad / Brecha detectada:**
    * **Brecha de esta semana:** No tenía experiencia con Docker (nivel 1 en mi matriz): no sabía descargar una imagen, montar el repositorio como volumen dentro del contenedor ni ejecutar gem5 desde ahí.
    * **Brechas prioritarias del proyecto:** Al completar la matriz de competencias (AC1) prioricé tres brechas, todas de nivel 1 y ligadas a mis experimentos:
        1. Verificar y medir código SVE en gem5 (E3).
        2. Medir rendimiento en un multiprocesador simulado y estimar la fracción serial con Amdahl (E4).
        3. Automatizar barridos con Bash/Python e integrarlos al repositorio mediante *pull requests*.
    
    El detalle, con metas y fechas, está en mi plan de aprendizaje.
* **Estrategia de cierre aplicada:**
    * **Trabajo colaborativo:** Resolví los errores junto con el autor del procedimiento, en lugar de intentarlo por separado.
    * **Prueba y error:** Ejecuté cada comando, revisé el error y lo corregí.
    * **Reproducción desde cero:** Al final repetí todo el procedimiento en limpio. Así confirmé que funcionaba siguiendo solo lo escrito en el README, como lo harían los demás integrantes.
* **Tiempo invertido:** 5 horas.

### 2. Resultados y Evidencia
* **Resultado obtenido:** El entorno quedó funcionando y documentado. Cualquier integrante puede descargar la imagen y ejecutar gem5 siguiendo el README, sin compilarlo. La brecha de Docker quedó cerrada a nivel operativo: sé descargar la imagen, montar el repositorio y correr simulaciones dentro del contenedor.
* **Evidencia verificable:**
    * Sección «Guía de Configuración del Entorno de gem5 con Docker» y «Verificación: Ejecutar el "Hola Mundo" en ARM (Modo SE)» del `README.md`.
    * Imagen `mmora05/gem5-env:latest`.
    * Plan de aprendizaje y ficha de vigilancia tecnológica (`plan_aprendizaje_Brayan_Pan`).

### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** Sí.
    * Trabajar en pareja con quien escribió los comandos fue más rápido que resolver los errores por mi cuenta, porque cada uno conocía una parte del problema.
    * Repetir el procedimiento desde cero fue lo que garantizó que el README sirviera para el resto del grupo.
    * Prueba de que funcionó: semanas después, todos los scripts de los experimentos (incluidos mis E3 y E4) ejecutaron gem5 automáticamente sobre esta imagen.
    * Limitación: la imagen trae una sola compilación de gem5 sin los protocolos de coherencia de Ruby, por lo que E5 tuvo que resolverlo aparte.
* **Ajustes para la próxima semana:**
    * Probar temprano el programa SVE dentro de gem5. Hasta ahora `gemm_sve` solo se había probado fuera del simulador, y E3 es mi primera brecha prioritaria.
    * Antes de lanzar un barrido completo, correr una prueba corta con un tamaño pequeño.


## Semana 2: Paralelismo dentro del núcleo (Superescalar y Vectorial)

### 1. Registro de Actividades y Brechas
* **Acción realizada:**
    * **Priorización por el examen:** Esta semana tuve examen, así que el estudio tuvo prioridad y no corrí simulaciones del proyecto.
    * **Lectura del instructivo:** Dediqué el tiempo del proyecto a leer el instructivo y a investigar en qué consistían mis dos experimentos:
        * E3: comparar el código escalar con SVE variando la longitud vectorial de 128 a 1024 bits, y medir instrucciones, ciclos y speedup.
        * E4: ejecutar el GEMM paralelo con 1, 2, 4 y 8 núcleos, y medir speedup, eficiencia y fracción serial con la ley de Amdahl.
    * **Relación con E6:** Revisé qué datos de E3 y E4 necesita E6 para el modelo de costo (`núcleos × (ancho/2 + VL/128)`).
* **Necesidad / Brecha detectada:**
    * No tenía claro qué se medía en cada experimento ni cómo se relacionaban entre sí.
* **Estrategia de cierre aplicada:**
    * **Priorización:** Puse el examen primero, pero reservé tiempo para entender los experimentos antes de ejecutarlos.
    * **Estudio dirigido:** Leí el instructivo e investigué los conceptos de E3 y E4.
* **Tiempo invertido:** 5 horas

### 2. Resultados y Evidencia
* **Resultado obtenido:**
    * Terminé la semana con claridad sobre qué variable barre cada experimento, qué métricas pide y qué pregunta guía responde: «¿la ganancia escala con VL?» en E3 y «¿qué fracción serial estima Amdahl?» en E4.
    * La meta de la brecha prioritaria 1 (E3 completo para el fin de la semana 2) **no se cumplió**: el experimento pasó a la semana siguiente.
* **Evidencia verificable:** Esta semana no generó evidencia escrita en el repositorio.

### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** Parcialmente.
    * **Lo que funcionó:** Priorizar el examen fue la decisión correcta. Además, entender los experimentos de antemano hizo que después pudiera reconocer de inmediato resultados que parecían errores, como un speedup mayor que el número de carriles en E3.
    * **El costo:** E3, que correspondía a esta semana, se atrasó, y E3 y E4 terminaron haciéndose juntos al final.
* **Ajustes para la próxima semana:**
    * Recuperar el atraso de E3 antes de empezar E4, porque E4 y E6 usan la misma configuración de núcleo.
    * Hacer una prueba corta en gem5 antes de cada barrido completo.


## Semana 3: Paralelismo entre núcleos e integración (E3 y E4)
 
 
### 1. Registro de Actividades y Brechas
* **Acción realizada:**
    * **Revisión del proyecto:** Leí el instructivo y el repositorio para entender el proyecto completo y el estado de cada experimento. E1, E2 y E5 ya tenían resultados; E3 y E4 eran solo esqueletos de script.
    * **E3 (vectorial):** Implementé `scripts/run_e3.sh`, el archivo de métricas `scripts/metrics/e3.metrics` y un modo `e3` en `parse_stats.py`. El barrido compara el GEMM escalar contra `gemm_sve` con VL de 128, 256, 512 y 1024 bits, para N = 64 y 128 (10 corridas), en el mismo núcleo O3 de ancho 2. Corrí primero una prueba de humo con N = 16 y después el barrido completo. Redacté `results/e3/E3_analisis.md`.
    * **E4 (multiprocesador):** Implementé `scripts/run_e4.sh`, `scripts/metrics/e4.metrics` y un modo `e4` del parser. Corrí `gemm_omp` con 1, 2, 4 y 8 núcleos O3 de ancho 2 para N = 64 y 128 (8 corridas). Calculé speedup, eficiencia y fracción serial (Karp–Flatt y ajuste de Amdahl), y redacté `results/e4/E4_analisis.md`.
    * **Integración:** Preparé el PR de E3 hacia `develop`.
* **Necesidad / Brecha detectada:**
    1. **Verificar código SVE.** No sabía cómo confirmar que el código realmente usaba SVE. Tampoco sabía cuál era el nombre del parámetro de gem5 que fija la longitud vectorial. El comando que sugería el instructivo (`-fopt-info-vec`) no reportaba nada, porque `gemm_sve.c` usa intrínsecos ACLE escritos a mano y no autovectorización.
    2. **Interpretar resultados que parecían errores.**
        * En la prueba con N = 16, las instrucciones no bajaban de VL 512 a VL 1024, y el script lo marcó como advertencia.
        * En el barrido completo, el speedup de SVE superaba al número de carriles (eficiencia > 1).
    3. **Medir el tiempo en un multiprocesador simulado.** No sabía qué contador de gem5 representa el tiempo paralelo. Tampoco sabía si OpenMP funcionaba en modo SE.
    4. **Git.** No sabía qué era un archivo *patch* ni qué información poner en un *pull request*.
* **Estrategia de cierre aplicada:**
    * **Consulta a un asistente de IA:**
        * Le pedí que me explicara con detalle en que consistían los experimentos y que debía saber para aplicarlos
        * Usé sus explicaciones para entender qué es un parche, cómo armar el PR y cómo interpretar los resultados.
    * **Inspección directa del binario y de los archivos de gem5:**
        * La vectorización la confirmé con el desensamblado (`aarch64-linux-gnu-objdump -d bin/gemm_sve`). El bucle interno usa `whilelo`, `ld1w`, `fmad` y `st1w`, y procesa VL/32 floats por vuelta.
        * El nombre del parámetro de VL (`system.cpu[0].isa[0].sve_vl_se`) lo confirmé en el `config.json` de las corridas de E2.
        * Revisé las corridas de E5 que ya tenían 4 núcleos y vi dos cosas:
            * OpenMP sí reparte el trabajo en modo SE.
            * El `numCycles` de los núcleos que estaban dormidos antes de `m5_reset_stats()` es mayor que la propia región de interés. Por eso el tiempo de E4 se mide con el núcleo 0 y se valida contra `simTicks`.
    * **Prueba pequeña antes del barrido completo:** Corrí E3 con N = 16 antes del barrido real. Así comprobé en pocos segundos que gem5 aplicaba la VL pedida. La advertencia que salió en esa prueba la entendí con el propio código: con N = 16 una fila cabe completa en un registro de 512 bits, así que subir a 1024 ya no puede reducir instrucciones. Era un límite esperado, no un error.
    * **Validación cruzada con resultados previos:** Comparé el escalar de E3 y el `gemm_omp` con 1 hilo de E4 contra la corrida `w2_rob192` de E2, que usa el mismo núcleo.
* **Tiempo invertido:** 14 horas.
### 2. Resultados y Evidencia
* **Resultado obtenido:**
    * **E3:** Las 10 corridas dieron `resultado=CORRECTO`. En cada una, el propio programa confirmó la VL pedida. El escalar reproduce E2 `w2_rob192` con una diferencia de ciclos de 0.000 %.
        * El speedup frente al escalar fue de 5.3×, 9.5×, 17.3× y 29.2× para N = 128 y VL de 128, 256, 512 y 1024 bits.
        * Hasta 512 bits la ganancia supera al número de carriles por dos razones:
            * El escalar se compila con `-std=c11`, que no fusiona la multiplicación y la suma. SVE usa una sola instrucción `fmad`.
            * El código SVE tiene mayor IPC que el escalar.
        * En 1024 bits la eficiencia cae a 0.78 (N = 64) y 0.91 (N = 128) por dos causas:
            * El costo fijo de preparar cada fila no se vectoriza.
            * El puerto de la L1D es de 64 bytes, así que las cargas de 128 B se dividen en dos accesos.
    * **E4:** Las 8 corridas dieron `resultado=CORRECTO` y en todas trabajaron todos los núcleos simulados.
        * Con 8 núcleos: speedup de 7.81× para N = 128 (97.6 % de eficiencia) y 6.74× para N = 64 (84.2 %).
        * La ley de Amdahl estima una fracción serial de 0.33 % (N = 128) y 2.6 % (N = 64).
        * Pasada a ciclos, esa parte serial es casi igual en ambos tamaños, unos 42 000 ciclos. Es el costo fijo de abrir y cerrar la región paralela de OpenMP (≈ 18 000 + 2 600·k ciclos), no un problema de memoria ni de coherencia.
* **Evidencia verificable:**
    * `results/e3/e3.csv`, `results/e3/plots/` y `results/e3/E3_analisis.md`.
    * `results/e4/e4.csv`, `results/e4/plots/` y `results/e4/E4_analisis.md`.
    * `scripts/run_e3.sh`, `scripts/run_e4.sh`, `scripts/metrics/e3.metrics`, `scripts/metrics/e4.metrics` y la sección de E3 y E4 en `scripts/docu_scripts.md`.
    * Commit E3: https://github.com/mmora05/proyecto-gem5/commit/dbc5657a3619b3dcef330053a18ad82522aa9eeb
    * Commit E4: https://github.com/mmora05/proyecto-gem5/commit/3e74979b4731cba42e37db24a82404b7490e46b4
### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** Sí
    * Lo que funcionó: las verificaciones automáticas, estas detectaron si algo no se aplicó. Dos de esas verificaciones atraparon problemas reales:
        * La advertencia de N = 16, que obligó a entender el límite de la VL.
        * El rechazo de una corrida de E5 que usaba otro reloj.
    Lo que más aprendí vino de los resultados que no esperaba (speedup > carriles, `numCycles` mayor que la ROI). Para explicarlos tuve que volver al desensamblado y a los `stats.txt`.
* **Ajustes para la próxima semana:**
    * Antes de presentar, repasar los dos análisis hasta poder explicar cada cifra sin leerlas.
    * Seguir haciendo una prueba pequeña antes de cada barrido completo.
---
 
## Semana 4: Cierre, Informe y Reflexión Final
 
### 1. Registro de Actividades y Brechas
* **Acción realizada:**
    * **Gráficos de E4:** Revisé los gráficos de E4 con los datos reales y corregí la leyenda del gráfico de eficiencia, que tapaba una barra. Quité del análisis de E4 una proyección de núcleos con SVE que no estaba medida, para dejar solo cifras respaldadas por simulaciones.
    * **Entorno de E5:** Intenté correr E5 para reproducirlo. Fallaba porque faltaban los dos simuladores de gem5 con protocolos Ruby. Los descargué como artefactos de GitHub Actions y los extraje en `~/gem5-e5/<protocolo>`, siguiendo `scripts/guia_e5.md`.
    * **E6:** Intenté correr `scripts/run_e6.sh` y obtuve "Permiso denegado". Lo resolví usando el comando`bash scripts/run_e6.sh`. Le indiqué esto a mis compañeros los cuales solucionaron el problema.
    * [COMPLETAR: secciones del informe IEEE que redactaste, tu parte del video, coevaluación.]
* **Necesidad / Brecha detectada:**
    * No sabía por qué E5 necesitaba un gem5 distinto al del contenedor del curso. La razón es que el protocolo de coherencia se fija al compilar gem5.
    * No sabía qué es GitHub Actions ni dónde se descargan sus artefactos.
    * El error "Permiso denegado" venía de que el script había perdido el permiso de ejecución en el repositorio.
* **Estrategia de cierre aplicada:**
    * **Lectura de la guía:** seguí `scripts/guia_e5.md`, apoyándome en el asistente de IA para entender los pasos.
    * **Diagnóstico antes de reintentar:** confirmé que el fallo de E5 ocurría antes de simular y que no había dañado los resultados ya guardados de mi compañera.
    * Las pruebas las dirigí a una carpeta aparte (`results/prueba-e5`). Además, no subí al repositorio los zips de los simuladores ni la carpeta `m5out/`.
* **Tiempo invertido:** 8 horas.
### 2. Resultados y Evidencia
* **Resultado obtenido:** Complete mi parte del reporte y video. Logré correr todos los experimentos sin presentar porblemas. 
* **Evidencia verificable:** Enlace de video que está en el reporte y reporte en sí
### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** Si
* **Ajustes para futuros proyectos:**
    * Probar el entorno de cada experimento con un caso pequeño apenas empieza el proyecto, no al final.
    * Leer la guía de un compañero antes de ejecutar su script.
    * Usar la IA para avanzar más rápido, pero cerrar cada sesión verificando y explicando con mis propias palabras lo que produjo.
