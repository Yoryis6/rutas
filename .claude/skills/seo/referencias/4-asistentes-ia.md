# 4. Asistentes de IA

## rastreadores-ia — ¿pueden leer el sitio?
*Original: ai-crawler-check.*

1. Revisa en `robots.txt` qué regla aplica a cada uno: GPTBot, OAI-SearchBot, ChatGPT-User, ClaudeBot, Claude-SearchBot, Claude-User, PerplexityBot, Perplexity-User. Confirma los nombres vigentes en la documentación de cada empresa.
2. `Google-Extended` y `Applebot-Extended` son solo permisos de `robots.txt`: no visitan páginas, así que no se pueden probar con una visita.
3. En sitios publicados, pide las páginas clave con la identificación de cada rastreador (`curl -A`) para detectar bloqueos de Cloudflare o Vercel. Una prueba desde el PC no es concluyente: algunos bloqueos dependen de la dirección de red real del rastreador.
4. Comprueba que el contenido esté en el HTML sin JavaScript (tarea `sin-javascript`).
5. Distingue los que entrenan modelos de los que buscan para responder. Permitir unos y otros es una decisión del usuario.

**Límite:** un permiso en `robots.txt` no prueba que el rastreador entre. Pregunta antes de cambiar un bloqueo puesto a propósito.

## preguntas-fijas — diez preguntas, iguales cada mes
*Original: ai-prompt-set.*

1. Escribe diez preguntas que haría un cliente real y guárdalas en `docs/seo/preguntas-ia.md`. No las cambies durante el trimestre.
2. El usuario las hace en una cuenta sin historial, tres veces, en tres conversaciones nuevas.
3. Anota si aparece el negocio y en qué lugar, quién más aparece y qué fuentes usa la respuesta.

**Límite:** no saques una tendencia de una sola ronda. No respondas tú las preguntas como si fueras el resultado de otro asistente.

## citable — que el comienzo de cada sección responda solo
*Original: citability-rewrite.*

1. Reescribe las primeras 40 palabras, más o menos, de cada sección con `<h2>`: primero la respuesta, después el dato o ejemplo.
2. Conserva los hechos y la voz del sitio.
3. Entrega antes y después, lado a lado.

**Límite:** no inventes cifras ni afirmaciones que la página no pueda sostener.

## ausencias — donde nombran a otros y no a este negocio
*Original: citation-gaps. Datos: resultados de `preguntas-fijas`.*

1. Toma las tres preguntas más cercanas a una compra o contacto donde aparece un competidor y no nosotros.
2. Anota a quién nombran, de qué fuente sale y si tenemos una página que sirva.
3. Elige una acción: corregir la página, escribirla, conseguir aparecer en la fuente (di cuál y cómo) o dejarlo así.

**Límite:** «dejarlo así» es una respuesta válida cuando la pregunta está lejos de una decisión.
