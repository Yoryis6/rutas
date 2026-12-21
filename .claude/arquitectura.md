# Arquitectura del sistema — rutas («Rutas de Reparto»)

Resumen corto para orientarse. La fuente completa y obligatoria es `CLAUDE.md` (y su copia `AGENTS.md`); si algo de aquí no coincide, manda `CLAUDE.md`.

## Qué es
Aplicación web para conductores y auxiliares de reparto: registran los pedidos de cada jornada (valor y método de pago), cuadran el efectivo con el arqueo y cierran la jornada. El administrador ve todas las jornadas. Por construir: los datos del cliente en cada pedido y el mapa en vivo con GPS.

## Cómo está hecho
- Stack: HTML/CSS/JS estático + Supabase + Vercel.
- Páginas: una sola, `index.html` (ingreso, registro, jornada, pedidos, arqueo, historial y edición). Es privada: se usa con sesión, y todo el sitio lleva `noindex`.
- Código propio: `assets/js/app.js` · Estilos: `assets/css/app.css` · Letras: `assets/fonts/` · Librerías: `assets/vendor/` (xlsx).
- No se usa `public/`: Vercel no publica esa carpeta en un sitio sin compilación.
- Archivos que no se editan a mano: `dist/`, las migraciones ya aplicadas, `AGENTS.md` (copia de `CLAUDE.md`), `assets/vendor/`, `assets/fonts/` y `conversaciones/` (los mismos de `.claude/hooks/proteger.py`).

## Publicación
Vercel (proyecto `rutas`, dirección `rutas-de-reparto.vercel.app`) ejecuta `bash scripts/build-site.sh`, que arma `dist/`, y publica cada envío a `main`. Las cabeceras y la CSP están en `vercel.json`. GitHub Actions: `mantenimiento.yml` y `mantenimiento-complementario.yml` (ver `docs/mantenimiento.md`).

## Datos (Supabase, proyecto `rutas`)
- Tablas: `usuarios`, `tokens` (sesiones), `jornadas`, `pedidos`, `historial` (cambios a pedidos), `arqueos` y `metodos_pago` (billeteras).
- Roles: conductor, auxiliar y administrador (`usuarios.es_admin`, que solo se da en la base).
- No usa las cuentas de Supabase (Auth): ingreso con cédula + PIN y un token propio. La página llama solo funciones `security definer` (`/rest/v1/rpc/...`) que revisan el token; las tablas tienen RLS sin políticas y sin permisos para `anon` ni `authenticated`.
- Seguridad: pruebas en `supabase/tests/permisos.sql`.
- Migraciones en `supabase/migrations/` (una nueva por cada cambio; las aplicadas no se tocan).
