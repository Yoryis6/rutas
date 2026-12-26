# 8. Informes y trabajo

## prioridades — por lo que cuesta, no por lo fácil
*Original: priority-ranker. Datos: hallazgos de las otras tareas.*

Para cada hallazgo: qué cuesta (páginas o visitas afectadas), arreglo exacto en este proyecto y quién lo hace (Claude, el usuario en un panel, o un tercero). Ordena por costo y agrupa aparte lo que solo puede hacer el usuario.

**Límite:** sin datos de visitas, ordena por páginas afectadas y cercanía a la acción principal, y di que ese fue el criterio.

## lote-de-cambios — todo lo de código en un solo pedido
*Original: dev-batcher.*

Reúne los arreglos de código en una lista: archivo y dirección, qué está mal, cómo debe quedar, cómo comprobarlo y prioridad. Agrupa por origen común para que un cambio arregle varias páginas. Preséntala para aprobar; con el «sí», aplícala en una rama y revisa la lista de regresión de `CLAUDE.md`.

**Límite:** ningún arreglo sin forma de comprobarlo.

## antes-y-despues — medir cada cambio
*Original: closed-loop-check. Datos: Search Console y `docs/seo/bitacora.md`.*

1. Antes del cambio, anota fecha, página y punto de partida.
2. Anota qué cambió, el commit y cuándo se volverá a medir (por defecto, 28 días).
3. Al llegar la fecha, mide y decide: se queda o se revierte.

Si `docs/seo/bitacora.md` no existe, créala con esta tabla:

| Fecha | Página | Punto de partida | Cambio y commit | Volver a medir | Resultado y decisión |
|---|---|---|---|---|---|

**Límite:** no hay cambio sin punto de partida. En un sitio sin publicar, el punto de partida es el texto o estado anterior; escribe «sin datos de visitas».

## informe-mensual — una página que se entiende sola
*Original: monthly-report.*

1. Primero lo que no funcionó.
2. Qué se movió, con número y causa (o «causa sin confirmar»).
3. Qué se cambió y si se quedó o se revirtió.
4. Una sola recomendación para el mes siguiente.

**Límite:** ningún cambio sin su punto de partida. «No hubo movimientos importantes» es un mes válido.

## informe-cliente — para quien no sabe de posicionamiento
*Original: client-report. Datos: el informe mensual.*

Primero contactos, pedidos o inscripciones que llegaron por buscadores; después visitas; al final posiciones. Sin siglas. Termina con lo que se necesita del cliente y la fecha.

**Límite:** nunca quites un mal dato para que el mes se vea mejor.
