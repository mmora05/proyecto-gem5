# Reflexión Crítica Individual (AC4)
 
**Nombre:** Ana Cristina Fallas Quirós  **Rol:** Responsable de Integración y Líder del Experimento E5  **Fecha:** 27/11/26
**Bitácora:** `bitacora_Ana_Fallas.md`  **Plan inicial (AC1/AC2):** `plan_aprendizaje_Ana_Fallas.md`
 
## 1. Diagnóstico inicial vs. final
 
Escala: 0 Nulo · 1 Básico · 2 Intermedio · 3 Avanzado.
 
| # | Competencia | Inicial | Final | Δ | Evidencia del nivel final |
| :-: | :-- | :-: | :-: | :-: | :-- |
| 1 | Linux y contenedores (Docker) | 1 | 2 | +1 | Contenedor funcional y permisos resueltos (S1, S3) |
| 2 | Compilación cruzada AArch64 | 1 | 2 | +1 | Compilé 4 benchmarks con `build.sh cross` (S1) |
| 3 | Fundamentos de gem5 (modo SE) | 1 | 2 | +1 | 18 corridas de E5 y 10 de E6 válidas (S3) |
| 4 | MinorCPU y O3CPU | 2 | 2 | 0 | Sin trabajo propio; E1 y E2 los lideraron otros |
| 5 | Parámetros microarquitectónicos | 2 | 2 | 0 | Corrí el barrido de E6 (ancho, ROB), sin diseñarlo (S3) |
| 6 | Extensiones vectoriales (SVE) | 2 | 2 | 0 | Corrí GEMM-SVE; no escribí código SVE |
| 7 | Programación paralela | 2 | 2 | 0 | No programé hilos; E4 no fue mío |
| 8 | Coherencia (MESI/MOESI) y Ruby | 1 | 3 | +2 | Lideré E5; expliqué transiciones en `stats.txt` (S3) |
| 9 | Automatización en Bash | 1 | 2 | +1 | Ejecuté los barridos `run_all` y `run_e6` (S3) |
| 10 | Python: `stats.txt` a CSV | 2 | 3 | +1 | Generé `e5.csv`, `e6.csv` y gráficos (S3) |
| 11 | Git (ramas, commits, PRs) | 2 | 3 | +1 | Ramas `Docu_Ana`, `Desarrollo_E5` y `feat/E6` (PR #46 y #51); `git stash` (S1, S3) |
 
**Lectura global:** Avancé más en coherencia (+2), porque la lideré, y en Docker, compilación, gem5, Bash, Python y Git (+1). No avancé en las competencias 4 a 7 porque otros integrantes lideraron E1 a E4, así que mi nivel inicial de 2 en esas áreas quedó sin verificar. De mis 3 brechas, las 2 y 3 quedaron cerradas; la 1 solo parcialmente: dejé de partir de cero con Docker, pero usé artefactos de Actions en vez de construir mi propia imagen, y la meta del PR de `Docu_Ana` no se cumplió como la planteé: la rama tiene 23 commits, pero no tiene un PR abierto.
 
## 2. Evaluación de cada estrategia
 
| Estrategia (tipo) | Brecha | Qué hice (semana, horas) | Evidencia | Veredicto | Por qué / qué cambié |
| :-- | :-: | :-- | :-- | :-: | :-- |
| Prueba y error | 1 | Corrí `setup_m5.sh` dentro de Docker (S1, parte de 7 h) | Bitácora S1 | Parcial | Llegué a la causa (`sudo` como `root`), pero perdí tiempo; desde entonces leo `benchmarks.md` antes de ejecutar |
| Consulta a pares | 1 | Pregunté al autor del código por el error de `third_party` (S1) | Bitácora S1 | Eficaz | Una consulta resolvió lo que la prueba y error no pudo |
| Lectura dirigida y estudio | 3 | Leí instructivo y guías para entender E2–E6 (S2, 5 h) | Bitácora S2 | Parcial | Entendí el alcance de E5, pero sin evidencia escrita y el trabajo práctico se concentró en S3 |
| Compilación local de gem5 | 2 | Intenté construir la imagen en mi equipo (S3, ~3 h) | Bitácora S3 | No eficaz | Corrió 3 horas sin funcionar; la abandoné |
| Automatización (GitHub Actions) | 2 | Descargué los artefactos de ambos protocolos (S3, parte de 12 h) | Commits de E5 y E6 | Eficaz | Evitó el cuello de botella local y dio las 18 corridas de E5 |
| IA generativa verificada | 2 | Conceptos de Git, Docker y coherencia (S1, S3) | Nota de IA en bitácora S1 | Eficaz | Aceleró la comprensión; verifiqué las cifras contra `stats.txt` y los CSV |
 
## 3. Reflexión crítica
 
- **Expectativa vs. realidad:** Esperaba que lo difícil fuera interpretar la coherencia, y lo realmente difícil fue el entorno: Docker, permisos y compilar gem5 con los protocolos Ruby. Me bloqueé unas 3 horas con la compilación local y lo resolví cambiando de estrategia, no insistiendo.
- **Qué explica lo que funcionó y lo que no:** Las estrategias eficaces (consultar, usar Actions) delegaron el trabajo pesado o el conocimiento a quien o a lo que ya lo tenía resuelto, mientras que las ineficaces dependían de mi equipo o de insistir a ciegas. Tras la S2 me propuse preparar el entorno de E5 desde el inicio y solo lo cumplí en parte: aun así perdí 3 horas con la compilación local.
- **Vigilancia tecnológica (AC2):** CI/CD con Actions sí influyó como había previsto: fue lo que resolvió mi brecha de compilación. Arm SME no influyó en mis experimentos ni en mis secciones del informe, y mi ficha afirmaba que me ayudaría a argumentar el efecto de la VL; esa contribución quedó sin comprobar.
## 4. Mejoras transferibles
 
1. Si una herramienta exige compilaciones largas o varias variantes, entonces las lanzo en CI desde el día 1 y limito la prueba local a 30 minutos.
2. Si me bloqueo más de 1 hora con un error de entorno, entonces pregunto al autor o a un compañero con el comando y el mensaje de error exactos.
3. Si una semana está comprometida por un examen, entonces dejo una tarea corta y verificable (un caso pequeño en gem5 y notas de una página) para tener evidencia y no concentrar todo en la semana siguiente.
## 5. Aporte a los 2 minutos del video
 
**Mensaje clave:** Necesitábamos gem5 con los protocolos Ruby y yo no sabía construirlo. Intenté compilarlo localmente (3 horas, sin éxito) y lo resolví con GitHub Actions y consultando al autor del código, lo que me permitió liderar E5 y aportar a E6. La lección es delegar las compilaciones largas a CI y pedir ayuda pronto.
 
