---
name: reorganizar
description: Guía para reorganizar o limpiar código sin romper el sitio, las cuentas ni la publicación.
---

# Reorganizar código sin romper nada

1. **Antes de tocar código**
   - Busca quién usa la función, clase o archivo (`git grep "nombre"`): páginas, `public/js/`, `public/css/`, `scripts/` y `supabase/`.
   - No cambies nombres de columnas o tablas de Supabase ni direcciones públicas sin actualizar todas sus referencias (y `_headers`, `_redirects`, `robots.txt` y `sitemap.xml`).
   - Si un script busca textos exactos en otros archivos, no cambies espacios ni saltos de línea en lo que busca.
2. **Durante el cambio**
   - Cambios pequeños y verificables, uno a la vez.
   - No agregues dependencias ni cambies de stack sin permiso del usuario.
   - Conserva las clases CSS y el diseño.
3. **Verificación**
   - `npm run build` (si hay `package.json`) o `bash scripts/build-site.sh` termina sin errores.
   - `python -m unittest discover -s tests` pasa (si hay pruebas).
   - Abre las páginas afectadas en computador y en celular y revisa la consola del navegador.
4. **Entrega**
   - Indica la ruta exacta de cada archivo, si es nuevo o modificado y qué bloque cambió, y entrega el código completo (ver sección 3 de `CLAUDE.md`).
