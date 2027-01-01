---
name: "odd-plan-audit"
description: "Audita un plan o documento de feature bajo criterios ODD (Organic Driven Development). Siempre pregunta primero si la auditoría va en modo paralelo o secuencial."
---

# Auditoría de planes ODD

Audita un plan (pegado en el chat o en un fichero, por ejemplo `odd/tasks/<feature>.md`) contra los criterios de Organic Driven Development.

## Paso 0: preguntar el modo de ejecución (OBLIGATORIO)

Antes de leer el plan, explorar el repo o lanzar cualquier agente, pregunta SIEMPRE al usuario cómo ejecutar la auditoría. No lo asumas ni lo saltes, aunque el plan parezca pequeño o el usuario ya haya pedido auditorías antes.

Usa AskUserQuestion si está disponible (si no, pregunta en texto plano) con estas opciones:

- **Secuencial (Recomendado si solo hay un LLM/agente a la vez):** un solo agente revisa las dimensiones una tras otra, sin subagentes.
- **Paralelo:** un subagente por grupo de dimensiones, ejecutados a la vez.

Menciona en una línea que el modo secuencial es el adecuado si el modelo corre en local y solo admite un agente simultáneo. Espera la respuesta antes de continuar.

## Paso 1: preparar el plan

Si el plan vino pegado en el chat y el modo es paralelo, guárdalo primero en un fichero (por ejemplo `odd/audit/plan-under-review.md`) para poder pasarlo por referencia. Los subagentes reciben la ruta del documento, nunca un resumen.

## Dimensiones de auditoría

1. **Autorización:** si la petición original era una pregunta, revisión o propuesta, el plan no debe incluir cambios. Un plan que edita cuando solo se pidió información es un hallazgo.
2. **Clasificación (prueba del diff):** una tarea es pequeña si se entiende, el riesgo está contenido y se retomaría con la petición original más el `git diff`. Es grande si hay varias sesiones, esperas externas o requisitos que no sobrevivirían a una compactación de contexto. El número de ficheros nunca decide. Señala ceremonia desproporcionada en tareas pequeñas, y tareas "pequeñas" que tocan dinero, permisos, datos de usuarios o migraciones.
3. **Documento de feature (solo trabajo grande):** un único fichero con `## Specs`, `## Tasks` y `## Log`. Las tareas pequeñas no deberían tener documento.
4. **Fidelidad a las palabras del usuario:** las specs citan literalmente textos, mensajes de error y ejemplos dados por el usuario. `L1` es la petición original sin modificar; los cambios posteriores se añaden al log, no reescriben la historia.
5. **Trazabilidad:** cada tarea referencia sus `S#`, y cada `S#` está cubierto por alguna tarea. Detecta specs huérfanas y tareas sin spec.
6. **Incertidumbre:** como mucho una pregunta enfocada por decisión de producto real; las premisas arriesgadas sin probar se desafían una vez.
7. **Verificación:** test primero (rojo, verde, refactor) cuando existe un test ejecutable y un resultado esperado claro; si no, que se explique la excepción y haya comprobaciones funcionales. Commits en trozos revisables (unas 400 líneas cambiadas).
8. **Delegación:** si el plan usa subagentes, deben recibir la ruta del documento y sus `S#`, no un resumen parafraseado.
9. **Cierre:** el plan prevé informar de lo verificado, lo fallido o pendiente y el siguiente paso.

## Paso 2: ejecutar según el modo elegido

### Secuencial
Un único agente, sin lanzar subagentes. Recorre las dimensiones 1 a 9 en orden, anotando hallazgos de cada una antes de pasar a la siguiente. Si el plan es largo, procesa por bloques y avisa del progreso brevemente.

### Paralelo
Lanza subagentes simultáneos pasando la ruta del plan, uno por grupo:
- A: dimensiones 1, 2 y 6 (autorización, clasificación, incertidumbre)
- B: dimensiones 3, 4 y 5 (documento, literalidad, trazabilidad)
- C: dimensiones 7, 8 y 9 (verificación, delegación, cierre)

Cada subagente devuelve solo hallazgos con evidencia (cita corta del plan). Después, consolida tú el informe y elimina duplicados.

## Paso 3: informe

Entrega un informe breve con:
- **Veredicto** en una línea: apto, apto con cambios o no apto.
- **Hallazgos** ordenados por severidad (alta, media, baja), cada uno con la dimensión, la cita del plan que lo origina y la corrección sugerida.
- **Riesgo de clasificación:** si la tarea parece mal clasificada como pequeña o grande, dilo explícitamente.
- **Siguiente paso** recomendado.

No modifiques el plan salvo que el usuario lo pida. La auditoría es de solo lectura.