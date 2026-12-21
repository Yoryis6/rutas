---
name: publicar
description: Lista de verificación antes de enviar cambios a main, que Vercel publica solo.
---

# Antes de publicar

Cada envío a `main` se publica solo, así que revisa esto antes:

1. **Al día con el repositorio:** `git pull --rebase` (el asistente también sube cambios).
2. **Compilación limpia:** `bash scripts/build-site.sh` (el mismo que ejecuta Vercel), sin errores ni avisos nuevos. Si cambió `assets/js/app.js` o `assets/css/app.css`, subir su `?v=` en `index.html`.
3. **Pruebas:** `python -m unittest discover -s tests` (si hay pruebas).
4. **Base de datos (si hubo migración):** respaldo previo, migración aplicada en Supabase, sus pruebas sumadas a `supabase/tests/permisos.sql` y el archivo corrido en el SQL Editor con todas las filas en OK; sin avisos nuevos en el asesor de seguridad.
5. **Nada personal en el commit:** `git status` no debe mostrar `.env`, `CUENTAS*.md`, `.vscode/` ni `.claude/settings.local.json`.
6. **Pruebas a mano en el sitio publicado** (`rutas-de-reparto.vercel.app`, en el celular): ingresar con cédula + PIN, iniciar jornada, agregar un pedido con efectivo y otro con billetera o mixto, editarlo, revisar el arqueo, «Exportar a Excel», el historial y salir; con la cuenta de administrador, ver «Todas» las jornadas. Abrir la consola: sin errores de CSP. La lista completa está en la «Lista de regresión» de `CLAUDE.md`.
7. **Después de publicar:** revisar en Vercel que el despliegue terminó bien y en GitHub que `mantenimiento.yml` terminó en verde. Para volver atrás en Vercel: Deployments → el anterior → **Promote to Production**.
8. **Nunca** subir `.env`, claves ni contraseñas (Gitleaks las detecta y falla la revisión).
