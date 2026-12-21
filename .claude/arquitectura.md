# Arquitectura del sistema — [PENDIENTE DE CONFIGURAR] nombre del proyecto

Resumen corto para orientarse. La fuente completa y obligatoria es `CLAUDE.md` (y su copia `AGENTS.md`); si algo de aquí no coincide, manda `CLAUDE.md`.

## Qué es
[PENDIENTE DE CONFIGURAR] Una o dos frases: qué hace el proyecto y para quién.

## Cómo está hecho
- Stack: [PENDIENTE DE CONFIGURAR]
- Páginas: [PENDIENTE DE CONFIGURAR] (cuáles son públicas y cuáles privadas).
- Código propio: `public/js/` · Estilos: `public/css/` · Datos públicos: `public/data/`.
- Archivos que no se editan a mano: [PENDIENTE DE CONFIGURAR] (los mismos de `.claude/hooks/proteger.py`).

## Publicación
[PENDIENTE DE CONFIGURAR] `npm run build` o `bash scripts/build-site.sh` arma `dist/`; Cloudflare Pages o Vercel publica solo cada envío a `main`. GitHub Actions: `mantenimiento.yml` (revisiones automáticas, ver `docs/mantenimiento.md`).

## Datos (Supabase)
- Tablas principales: [PENDIENTE DE CONFIGURAR]
- Roles de usuario: [PENDIENTE DE CONFIGURAR] (por ejemplo visitante, cliente, administrador).
- Seguridad: RLS en todas las tablas; pruebas en `supabase/tests/permisos.sql`.
- Migraciones en `supabase/migrations/` (una nueva por cada cambio; las aplicadas no se tocan).
