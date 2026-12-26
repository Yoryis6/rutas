# 2. Técnico

Todo este grupo sirve antes de publicar. Trabaja sobre la versión compilada: `bash scripts/build-site.sh` en HTML estático, `npm run build` si hay `package.json`. En sitios publicados, repite con `curl -sL` sobre la dirección real.

## robots — qué está bloqueado
*Original: robots-check.*

1. Lee `robots.txt` (o el archivo que lo genera), las etiquetas `noindex` del HTML y `X-Robots-Tag` en `_headers`, `vercel.json` o la configuración de Next.js.
2. Señala: bloqueos que no deberían estar, reglas demasiado amplias, `noindex` en páginas públicas, reglas de prueba que quedaron tras publicar y páginas privadas sin protección.
3. Recuerda: `Disallow` impide leer la página, no garantiza que no aparezca; y si Google no puede leerla, tampoco ve su `noindex`.
4. Revisa aparte los rastreadores de IA (grupo 4).

**Límite:** cada bloqueo se informa con el número de páginas afectadas. No quites un bloqueo puesto a propósito.

## sin-javascript — ¿el contenido está en el HTML?
*Original: render-check.*

1. Compara el HTML original con la página ya cargada en Playwright.
2. Di qué aparece solo después de JavaScript: contenido principal, enlaces internos, título, descripción y datos estructurados.
3. Presta atención a lo que se carga de Supabase o de archivos JSON (catálogo, agenda, blog, noticias): si importa para buscadores, propone dejar una versión en el HTML al compilar, sin cambiar de tecnología.

**Límite:** no informes un problema sin una dirección de ejemplo. No pidas pasar a otro marco de trabajo.

## canonicas — páginas repetidas
*Original: canonical-sweep.*

1. Agrupa páginas iguales o casi iguales: con y sin `.html`, con y sin `www`, con y sin barra final, con parámetros, y la dirección provisional (`*.pages.dev`, `*.vercel.app`).
2. Por grupo: canónica que declara cada una y, si hay Search Console, la que eligió Google.
3. Recomienda una sola versión y el arreglo: canónica, redirección o `noindex`.

**Límite:** no recomiendes redirigir una página con enlaces externos sin decir a dónde irán esos enlaces. Sin Search Console, di que no se sabe cuál eligió Google.

## datos-estructurados — lo que se le declara a Google
*Original: schema-validator.*

1. Extrae cada bloque JSON-LD, comprueba que se pueda leer y que tenga los campos que Google exige hoy para ese tipo (consulta la documentación actual; cambia con frecuencia).
2. Compara cada dato con lo que se ve en la página: nombre, precios, horarios, fechas, autores, preguntas.
3. Entrega errores, campos que faltan y el JSON-LD corregido. Comprueba que la CSP del sitio lo permita.

Tipos habituales: `LocalBusiness` (o un subtipo) para negocios, `Church` para iglesias, `SportsClub` u `Organization` para grupos, `Event` para agenda, `Product` para catálogo, `Article` para blog, `BreadcrumbList` para navegación.

**Límite:** nunca agregues reseñas, calificaciones, direcciones ni precios que no estén en la página. No prometas que Google mostrará un resultado especial.

## mapa-del-sitio — sitemap.xml
*Original: sitemap-auditor.*

1. Compara `sitemap.xml` con las páginas públicas reales.
2. Señala direcciones que redirigen, dan 404 o llevan `noindex`; versiones que no son la canónica; páginas públicas que faltan; páginas privadas incluidas; dominio provisional.
3. Revisa `lastmod`: si cambia en cada compilación sin cambios de contenido, no sirve. Mejor quitarlo que mentir.
4. Comprueba que `robots.txt` apunte al mapa con la dirección oficial.

**Límite:** que una página esté en el mapa no prueba que esté indexada; eso solo lo dice la inspección de direcciones de Search Console.
