# Estrategia de Ramas (Git Branching Strategy) y Convenciones de Commits

Para garantizar la colaboración ordenada, la estabilidad del código y una trazabilidad profesional durante el desarrollo del proyecto en gem5, el equipo adopta un flujo de trabajo basado en Git Flow simplificado, acompañado de un estándar estricto de Conventional Commits.

---

## 1. Estrategia de Ramas (Git Flow)

La estructura del repositorio se divide en tres tipos principales de ramas:

### A. Rama `main` (Producción / Entrega Final)
* **Propósito:** Contiene exclusivamente el código estable, probado y listo para la calificación final o entrega del proyecto.
* **Restricciones:** No se commitea directamente en `main`. Solo recibe un `merge` proveniente de `develop` al finalizar la Semana 4 cuando todo el sistema esté validado.

### B. Rama `develop` (Integración)
* **Propósito:** Es la rama central de desarrollo diario. Nace directamente de `main` al inicio del proyecto.
* **Restricciones:** Todo el equipo integra aquí los avances semanales una vez que las funcionalidades individuales han sido probadas en un entorno local o de Docker.

### C. Ramas `feature/*` (Desarrollo de Funcionalidades o Hitos)
* **Propósito:** Ramas temporales creadas para desarrollar una tarea específica, experimento (E1, E2, E3, etc.), script de automatización o documentación.
* **Ciclo de vida:** 
  1. Se crean a partir de `develop` (`git checkout -b feature/nombre-caracteristica`).
  2. Se trabaja y se hacen commits frecuentes.
  3. Se fusionan de regreso a `develop` mediante un Pull Request o merge local una vez completadas y probadas.

---

## 2. Flujo Gráfico del Repositorio

```text
main       (●)------------------------------------------(●) [Entrega Final]
            │                                            ▲
            └─►(●)───────────(●)───────────(●)───────────(●) [develop]
                │             │             ▲
                │             └─►(●)──(●)───┘ [feature/experimento-e2]
                │
                └─►(●)──────────────(●)─────┘ [feature/entorno-docker]

## 3. Convenciones de Commits (Conventional Commits)

Para mantener un historial limpio y legible, cada mensaje de commit debe seguir una estructura estandarizada utilizando etiquetas específicas entre corchetes, seguidas de una descripción clara en imperativo.

### Estructura del Mensaje:

```plaintext
[ETIQUETA] Breve descripción del cambio realizado
```

### Etiquetas Principales Autorizadas:

- `[ADD]`: Para la creación de nuevos archivos, scripts, códigos fuente (`src/`), configuraciones de gem5 o carpetas estructurales.
  - *Ejemplo:* `[ADD] Añadir script run_e1.sh para automatizar la linea base`
- `[FIX]`: Para corrección de errores, fallos de compilación, parámetros erróneos o ajustes en scripts.
  - *Ejemplo:* `[FIX] Corregir la ruta de se.py en el script de simulación`
- `[TEST]`: Relacionado con la ejecución de experimentos, validaciones de código o pruebas de rendimiento.
  - *Ejemplo:* `[TEST] Ejecutar barrido de ROB de 32 a 192 para el experimento E2`
- `[DOCS]`: Creación o modificación de documentación, bitácoras individuales (AC3), planes de aprendizaje (AC1) o el informe técnico.
  - *Ejemplo:* `[DOCS] Actualizar bitácora de la semana 2 y agregar notas de SVE`
- `[REFACTOR]`: Mejora de código o scripts existentes sin alterar su funcionalidad externa (limpieza de código, optimización de funciones).
  - *Ejemplo:* `[REFACTOR] Modularizar el script de parseo de stats.txt en Python`
- `[CHORE]`: Tareas de mantenimiento general, configuración de Docker, archivos temporales o ignorados (`.gitignore`).
  - *Ejemplo:* `[CHORE] Actualizar Dockerfile con dependencias de cross-compiler`

## 4. Guía Rápida de Comandos para el Equipo

1. **Crear una nueva rama para una tarea:**

   ```bash
   git checkout develop
   git pull origin develop
   git checkout -b feature/experimento-e2
   ```

2. **Registrar cambios usando la convención:**

   ```bash
   git add .
   git commit -m "[TEST] Agregar resultados CSV del experimento E2 para ancho 4"
   ```

3. **Subir la rama al repositorio remoto:**

   ```bash
   git push origin feature/experimento-e2
   ```

4. **Integrar a develop (mediante Pull Request):**

   La integración a `develop` **no se hace directamente** con `git merge` ni `git push` local. Todo cambio debe pasar por un Pull Request (PR) en GitHub y ser revisado antes de integrarse.

   **Flujo a seguir:**

   1. Asegúrate de haber subido tu rama al repositorio remoto (paso 3).
   2. En GitHub, abre un **Pull Request** con base en `develop` y comparando contra tu rama (`feature/experimento-e2`).
   3. Usa un título que siga la convención de commits y agrega una breve descripción de los cambios realizados.
   4. En el panel **Reviewers**, solicita la revisión del **encargado de integración de la etapa** correspondiente.
   5. El encargado de integración revisa el código y puede aprobarlo o solicitar cambios.
   6. Si se solicitan cambios, realiza los ajustes en tu misma rama, haz `commit` y `push`; el PR se actualizará automáticamente.
   7. Una vez que el PR esté **aprobado**, el encargado de integración realiza el merge a `develop`.

   > **Importante:** el autor del PR no debe mergear su propio Pull Request sin la aprobación del encargado de integración.

   **Después del merge, actualiza tu repositorio local:**

   ```bash
   git checkout develop
   git pull origin develop
   ```

   **Opcional: eliminar la rama ya integrada:**

   ```bash
   git branch -d feature/experimento-e2
   git push origin --delete feature/experimento-e2
   ```