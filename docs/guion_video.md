# Estructura del guion del video: Proyecto gem5 GEMM

**Curso:** Arquitectura de Computadoras · Proyecto de grupo
**Proyecto:** Arquitecturas paralelas para la multiplicación de matrices en gem5
**Entregable:** Video de conclusiones (YouTube, modo no listado)

---

## 1. Integrantes y rol en el video

| Persona | Integrante |
|---------|------------|
| Persona 1 | Mariano Mora |
| Persona 2 | Brayan Pan |
| Persona 3 | Ana Fallas |

---

## 2. Distribución del guion

Cada integrante expone una parte del video. La siguiente tabla resume qué presenta cada uno, en qué diapositivas y cuánto tiempo habla.

| Persona | Integrante | Qué presenta | Diapositivas | Tiempo |
|---------|------------|--------------|--------------|--------|
| Persona 1 | Mariano Mora | Problema, método, E1 y E2 | 1 - 6 | ~4:30 |
| Persona 2 | Brayan Pan | E3, E4 y conclusiones | 7, 8, 17, 18 | ~3:55 |
| Persona 3 | Ana Fallas | E5 completo, resultados y la propuesta de E6 | 9 -13 | ~5:15 |
| Los 3 | Mariano, Brayan y Ana | Aprendizaje continuo (~40 s cada uno) | 14,15,16 | ~2:00 |

**Tiempo total estimado:** ~15:40

---

## 3. Detalle por integrante

### Persona 1: Mariano Mora (~4:30)
- **Abre el video** presentando el problema: acelerar la multiplicación de matrices densas (GEMM) y la pregunta que debe responder el grupo bajo el presupuesto de 32 unidades de costo.
- Explica el **método**: gem5 en modo SE con ARMv8 + SVE y el modelo de costo.
- Presenta los resultados de **E1** (línea base: TimingSimple, Minor y O3) y **E2** (superescalar: ancho de emisión y ROB).
- **Diapositivas:** 1 - 6.

### Persona 2: Brayan Pan (~3:55)
- Presenta **E3** (vectorial: escalar vs. SVE y efecto de la longitud vectorial).
- Presenta **E4** (multiprocesador: speedup, eficiencia y ley de Amdahl).
- **Cierra el video** con las conclusiones y la recomendación final.
- **Diapositivas:** 7, 8, 17, 18.

### Persona 3: Ana Fallas (~5:15)
- Presenta **E5 completo** (coherencia MESI vs. MOESI y el costo del falso compartido).
- Presenta los **resultados** y la **propuesta de E6** (arquitectura óptima dentro del presupuesto de costo) con su justificación.
- **Diapositivas:** 9 - 13.

### Los 3 juntos (~2:00)
- Bloque de **aprendizaje continuo**: qué necesitábamos aprender, qué hicimos y qué estrategias funcionaron.
- Cada integrante interviene unos **40 segundos** (3 × 40 s = 2:00).
- **Diapositivas:** 14,15,16

---

## 4. Flujo del video (según la numeración de diapositivas)

| Orden | Diapositiva(s) | Quién habla | Contenido |
|-------|----------------|-------------|-----------|
| 1 | 1 - 6 | Mariano Mora | Problema, método, E1 y E2 |
| 2 | 7, 8 | Brayan Pan | E3 y E4 |
| 3 | 9 - 13 | Ana Fallas | E5, resultados y propuesta de E6 |
| 4 | 14,15,16 | Los 3 | Aprendizaje continuo |
| 5 | 17, 18 | Brayan Pan | Conclusiones |

---

## 5. Nota sobre la duración

El enunciado pide un video de **12 a 15 minutos**. Con los tiempos actuales la suma es de ~15:40, es decir, unos **40 segundos por encima** del máximo. Para ajustarlo se puede recortar alrededor de 15 segundos a cada persona, o reducir el bloque de aprendizaje continuo de ~40 s a ~30 s por integrante.
