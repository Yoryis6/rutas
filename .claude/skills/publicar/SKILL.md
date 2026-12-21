---
name: publicar
description: Lista de verificación antes de enviar cambios a main, que Cloudflare Pages publica solo.
---

# Antes de publicar

Cada envío a `main` se publica solo, así que revisa esto antes:

1. **Al día con el repositorio:** `git pull --rebase` (el asistente también sube cambios).
2. **Compilación limpia:** `npm run build` (si hay `package.json`) o `bash scripts/build-site.sh`, sin errores ni avisos nuevos.
3. **Pruebas:** `python -m unittest discover -s tests` (si hay pruebas).
4. **Base de datos (si hubo migración):** respaldo previo, migración aplicada en Supabase, sus pruebas sumadas a `supabase/tests/permisos.sql` y el archivo corrido en el SQL Editor con todas las filas en OK; sin avisos nuevos en el asesor de seguridad.
5. **Nada personal en el commit:** `git status` no debe mostrar `.env`, `CUENTAS*.md`, `.vscode/` ni `.claude/settings.local.json`.
6. **Pruebas a mano en el sitio publicado:** [PENDIENTE DE CONFIGURAR] (los recorridos principales del proyecto: por ejemplo enviar un formulario, iniciar sesión, usar el panel) y revisar Inicio en el celular.
7. **Después de publicar:** revisar en GitHub que `mantenimiento.yml` terminó en verde.
8. **Nunca** subir `.env`, claves ni contraseñas (Gitleaks las detecta y falla la revisión).
