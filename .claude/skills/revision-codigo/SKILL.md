---
name: revision-codigo
description: Revisión de seguridad, reglas del proyecto y calidad antes de aprobar o publicar cambios.
---

# Revisión de código

Revisa los archivos nuevos o cambiados (`git diff` y `git status`) en este orden:

1. **Archivos que no se tocan a mano**
   - Ningún cambio directo en los archivos que lista `.claude/hooks/proteger.py` ni en `dist/`.
   - Los ajustes de diseño van en el CSS propio, con un comentario que explique el porqué.
2. **Seguridad**
   - En el navegador solo la clave pública de Supabase; nunca `service_role` ni claves de otros servicios.
   - Toda tabla nueva sigue `supabase/MODELO-TABLA-SEGURA.sql` (empieza con `revoke all`), tiene RLS y sus pruebas en `supabase/tests/permisos.sql`.
   - Ningún `grant ... to anon` nuevo sin una razón escrita (formularios públicos).
   - Las migraciones ya aplicadas no se cambian: se crea una nueva.
   - Si se agrega un servicio externo, está en la CSP de `_headers`.
   - El texto que viene de usuarios o de la base de datos se pinta con `textContent`, nunca con `innerHTML`.
   - Nada sensible en direcciones ni en el almacenamiento del navegador.
   - Las páginas privadas tienen `no-store` y `noindex` en `_headers` y están en `robots.txt`.
3. **Reglas de negocio**
   - Se cumplen las «Reglas de Negocio Críticas» de `CLAUDE.md` (sección 2).
   - Los formularios validan en el navegador y en el servidor y evitan el doble clic.
4. **Interfaz**
   - Todos los textos visibles en español, sin palabras en inglés.
   - Se respeta la paleta y las tipografías de `CLAUDE.md`.
   - Se ve bien en computador y en celular (por debajo de 1024px).
5. **Documentación**
   - `CLAUDE.md` describe el cambio y `AGENTS.md` quedó sincronizado (`scripts/sincronizar-agentes`).
6. **Reporte final**
   - Primero los errores graves, luego las mejoras, cada uno con ruta del archivo y número de línea, en español sencillo.
