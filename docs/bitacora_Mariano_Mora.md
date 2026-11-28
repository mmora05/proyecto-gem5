# Bitácora de Aprendizaje Continuo (AC3)
**Nombre del Integrante:** Mariano Andres Mora Leon   
**Rol Principal en el Grupo:**  Líder de E1 y E2 / Responsable de Integración E1 y E2     

---

## Semana 1: Arranque y Línea Base

### 1. Registro de Actividades y Brechas
* **Acción realizada:** Configurar el repositorio (issue tracking y project board en Github), setup del docker, compilar gem5 y subirlo al docker, 
* **Necesidad / Brecha detectada:** Dificultades en el setup del docker, para saber como subir la imagen de gme5 y que los compañeros de trabajo tengan acceso fácil a la imagen para no tener que compilar gem5 localmente, y que no se subiera accidentalmente nada de gem5 a github
* **Estrategia de cierre aplicada:** Consultar diferentes videos sobre Docker, consultar con diferentes LLMS (Gemini/Claude) sobre la configuracion del Dockerfile  y .gitignore para que el contenedor no subiera nada de gem5 accidentalmente al repositorio. Verificar con el compañero Bryan Pan que la imagen de gem5 se subió correctamente, dondo el pudo descargarla adecuamente y correr el hola mundo de prueba. 
* **Tiempo invertido:** 4 horas en el setup de Docker, 2 horas en el setup del repositorio (issues, project board, milestones, branching strategy). 

### 2. Resultados y Evidencia
* **Resultado obtenido:** Se superó la brecha exitosamente, el Docker contiene adecuadamente la imagen del gem5 y con los comandos del readme principal el compañero Bryan pudo verificar que se descarga adecuadamente y se pueden correr códigos dentro del workspace de Docker con gem5. 
* **Evidencia verificable:** La branch Docker_setup contiene el trabajo de configurar el contenedor, los commits de [DOCS] reflejan la estructura dada al repo y los comandos necesarios para instanciar el contenedor para los demas compañeros. 
 ### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** Si, funciono adecuamente. 
* **Ajustes para la próxima semana:** Consultar antes la opinion de un segundo compañero, que me ayude a verificar si algo está corriendo adecuademente en otra máquina, como se hizo con el setup de Docker, para verificar que funciona en cualquier hardware y que los resultados son reproducibles. 

---

## Semana 2: Paralelismo dentro del núcleo (E1 y E2)

### 1. Registro de Actividades y Brechas
* **Acción realizada:** Esta semana la dedicamos en conjunto para estudiar para el examen final del curso, por lo que el trabajo del proyecto se postergó hasta después del examen. Antes de esta semana, había logrado hacer los archivos benchmark src/gemm_scalar.c, src/gemm_opm.c
src/gemm_sve.c, src/false_sharing.c y los compañeros los aprobaron con el PR hecho para dicho fin. Posterior al examen me correspondió gestionar la salida del grupo del compañero Gustavo por abandono de curso, causando una redistribución del trabajo de los experimentos entre los compañeros restantes, acordando que yo haría E1 y E2, Brayan E3 y E4, y Ana E5 y E6. Asimismo, asumí la tarea de comunicar la decisión por correo al profesor y orientar al grupo para cumplir con el trabajo con un integrante menos. Esta semana hice los experimentos E1 y E2, en las ramas M6_ex1_linea_base y M7_ex2_superescalar respectivamente. Los resultados de ambos experimentos fueron exitosos, generando sus respectivas gráficas para el posterior análisis dentro de la carpeta /results. 
* **Necesidad / Brecha detectada:** mi caso personal, la dificultad no fue técnica, ya que la comprensión de lo realizado en E1 y E2 no supuso mayor reto. La dificultad real fue en la gestión del recurso humano tras el abandono de curso del compañero, puesto que implicó consolidar el apoyo y respaldo de los demás compañeros para proceder con el resto del proyecto, dividir equitativamente el trabajo que correspondía al compañero e informar prontamente la decisión tomada por el equipo al docente. 

* **Estrategia de cierre aplicada:** aprobación del PR de ambos experimentos de parte de ambos compañeros, para confirmar que se ejecutaban correctamente y producian las gráficas correspondientes en /results/e1 y /results/e2 respectivamente. Asimismo, ejercer adecuadamente las habilidades blandas para el trabajo en equipo, buscando el consenso mediante la conversación con los compañeros sobre cómo mejor abordar la situación surgida con el compañero y lograr un mutuo acuerdo para garantizar cumplir con éxito el proyecto. 
* **Tiempo invertido:** 3 horas en los experimentos E1 y E2, 1 hora gestionando la situación del grupo. 

### 2. Resultados y Evidencia
* **Resultado obtenido:** tanto el E1 como el E2 funcionan adecuadamente y entregan los resultados esperados. Tras la salida del compañero, el flujo de trabajo del grupo mejora considerablemente y el progreso en el proyecto aumenta notoriamente. 
* **Evidencia verificable:** las gráficas y respectivos csv en las carpetas /results/e1 y /results/e2, regenerables con el script maestro scripts/run_all.sh

### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** si, reorganizar el grupo con 3 integrantes restantes produjo un aumento satisfactorio en la productividad general del grupo, para cumplir adecuadamente con lo estipulado en el proyecto y cubir la ausencia de uno de los miembros. 
* **Ajustes para la próxima semana:** aprobar el trabajo de E3 y E4 de Brayan y de E5 y E6 de Ana cuando lo tengan listo. Comenzar la fase de documentación del informe y el video de presentación. 

---

## Semana 3: Paralelismo entre núcleos e integración (E3, E4, E5 y E6)

### 1. Registro de Actividades y Brechas
* **Acción realizada:** al haber terminado el E1 y E2 que se me fueron asignados, mi rol con los demás experimentos fue auxiliar y orientar a los compañeros en la implementación de los mismos. Participé activamente en la revisión de su trabajo, puesto que aprobé los PR respectivos de los 4 experimentos. Ayudé a la compañera Ana para hacer un hotfix de su experimento E5, ya que al ejecutarse con el script maestro, requería ingresar la contraseña de usuario mediante sudo y rompía el flujo continuo de la realización de los experimentos. También le ayudé con su E6, puesto que el script individual scripts/run_e6.sh no se podía ejecutar por si solo como los demás scripts de los experimentos, entonces implementamos un hotfix que permitía justamente que se ejecute como script individual, y como parte del script maestro. Ayudé a corregir un error de integración del compañero Brayan, donde uno de sus experimentos se había solicitado y se aprobó integrar desde su rama de desarrollo a main, en lugar de develop como establece la estrategia de ramas del proyecto. Tuve que investigar como deshacer el commit asociado al merge, dejando de nuevo limpio main hasta la entrega final, e integrando adecuadamente el trabajo en develop. 
* **Necesidad / Brecha detectada:** verificar que el pipeline de ejecución de los 6 experimentos permaneciera íntegro después de la incorporación de cada uno de los experimentos. 
* **Estrategia de cierre aplicada:** mantenerme en contacto con los compañeros y ejercer un rol auxiliar y de verificación de los experimentos conforme los iban incorporando al pipeline, ejecutandolo siempre completo para hallar errores intermedios durante la ejecución (como el caso de la contraseña con sudo). 
* **Tiempo invertido:** 8 horas.

### 2. Resultados y Evidencia
* **Resultado obtenido:** los scripts implementados para los 4 experimentos se ejecutan correctamente, junto con los que tuve que implementar para E1 y E2. Los resultados del pipeline completo se reproducen con scripts/run_all.sh y/o con los scripts individuales para cada experimento dentro de la carpeta /results, regenerando los plots y csv correspondientes. 
* **Evidencia verificable:** ejecutar el script maestro corre el pipeline completo, sin interrupciones por E/S (ej. contraseña con sudo), de forma tal que puede correr de forma autónoma, tardando entre 30 y 40 minutos si se decide correr completo con los 6 experimentos. 

### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** funcionó completamente, verificar el trabajo de los compañeros mediante el mecanismo de aprobación de Pull Requests garantiza que al pipeline completo de experimentos sólo lleguen los experimentos cuya funcionalidad y resultados han sido verificados y probados independientemente por alguien distinto a quién tuvo que implementarlo. 
* **Ajustes para la próxima semana:** utilizar las gráficas y resultados obtenidos en los seis experimentos, incluir los más relevantes dentro del informe IEEE y explicarlos de forma coherente con la teoría vista en el curso, y el comportamiento esperado según la característica de la arquitectura que se busca validar con cada uno. 

---

## Semana 4: Cierre, Informe y Reflexión Final

### 1. Registro de Actividades y Brechas
* **Acción realizada:** creación de la plantilla Latex del informe en formato IEEE para que cada miembro del grupo documente los resultados de sus respectivos experimentos, y explicarlos acorde a la teoría desarrollada en el curso. Colocación de los mismos resultados de los experimentos E1 y E2 en la presentación de Canva para grabar el video del proyecto. Grabación de las partes correspondientes al E1 y E2 del video, así como la introducción del mismo y explicación del problema.  
* **Necesidad / Brecha detectada:** dificultad organizando todos los entregables para el final del trabajo (informe, guion, video, y los AC de cada miembro). 
* **Estrategia de cierre aplicada:** agregar ramas de documentacion para que cada miembro llenara las plantillas de los entregables del AC, haciendose responsable de sus entregables de AC (plan de aprendizaje, bitácora y reflexión individual). Dividir el video acorde al guion, donde cada parsona explica los resultados de sus experimentos. 
* **Tiempo invertido:** 6 horas.

### 2. Resultados y Evidencia
* **Resultado obtenido:** positivo, se completan los entregables no - funcionales (documentacion y similares) del proyecto, junto con los funciones del codigo, dentro del repo para la entrega final. 
* **Evidencia verificable:** todos los entregables presentes dentro de la carpeta /docs para cada miembro, y el informe dentro de la carpeta /report 

### 3. Reflexión sobre la Estrategia
* **¿Funcionó la estrategia elegida?:** funcionó correctamente, cada miembro pudo llenar la plantilla de cada entregable del AC, y todas se presentan dentro la carpeta para documentacion /docs
* **Ajustes para futuros proyectos:** el trabajo grupal funciona mediante el seguimiento de un riguroso orden de trabajo (issues, milestones, feature branches y pull requests), y manteniendo constante comunicación entre los miembros del equipo. La repartición equitativa de trabajo es crucial, para que ningún miembro quede sobrecargado y evitar que atrase a los demás por tener un exceso de trabajo pendiente por completar. Para futuras tecnologías, seguir un orden similar de trabajo garantizaría el éxito de un proyecto que se base en ellas, donde se realiza un investigación teórica de la tecnología, se aplica a resolver a un problema real y se estudia su funcionamiento por partes, como se realizó en el caso de este proyecto, con experimentos dedicados a partes específicas de la arquitectura. 