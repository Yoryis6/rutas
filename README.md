# rutas — Rutas de Reparto

Aplicación web para conductores y auxiliares de reparto: registran los pedidos de cada jornada (valor y método de pago), cuadran el efectivo con el arqueo y cierran la jornada. El administrador ve todas las jornadas.

- **En línea:** https://rutas-de-reparto.vercel.app
- **Repositorio:** https://github.com/Yoryis6/rutas (rama `main` = producción)
- **Tecnología:** HTML/CSS/JS estático + Supabase + Vercel

## Estructura

| Carpeta o archivo | Para qué sirve |
|---|---|
| `index.html` | La app completa (una sola página) |
| `assets/js/`, `assets/css/`, `assets/fonts/`, `assets/vendor/` | Código, estilos, letras y librerías |
| `scripts/build-site.sh` | Arma la carpeta `dist/` que publica Vercel |
| `vercel.json` | Cabeceras de seguridad (CSP), compilación y redirección de la dirección anterior |
| `supabase/migrations/` | Cambios de la base de datos, en orden |
| `supabase/tests/permisos.sql` | Ataques simulados a la base de datos |
| `tests/` | Pruebas automáticas de Python |
| `docs/` | Mantenimiento, pruebas de seguridad y notas del sitio |
| `robots.txt`, `.well-known/` | Buscadores y contacto de seguridad |
| `CLAUDE.md` / `AGENTS.md` | Reglas para Claude Code y Codex |
| `.claude/` | Protecciones y habilidades de Claude Code |
| `.github/` | Mantenimiento automático y Dependabot |
