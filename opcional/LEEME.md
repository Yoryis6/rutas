# Archivos opcionales

Se usan solo si el proyecto los necesita; si no, esta carpeta se puede borrar.

| Archivo | Cuándo usarlo |
|---|---|
| `vercel.json` | Si el sitio se publica en **Vercel** en vez de Cloudflare Pages. Muévelo a la raíz del proyecto, borra `_headers` (es de Cloudflare) y cambia `TU-PROYECTO` por la referencia de Supabase y `panel|mi-cuenta` por las páginas privadas. Para volver a una versión anterior en Vercel: Deployments → la anterior → **Promote to Production**. |

Consejo aprendido: si la CSP es nueva, se puede empezar con `Content-Security-Policy-Report-Only` (solo avisa en la consola, no bloquea), revisar que no salgan errores en ninguna página y luego pasarla a `Content-Security-Policy`.
