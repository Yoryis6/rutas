# Sitio actual (Rutas de Reparto) traído al proyecto

Copia del código que está publicado en https://rutas-de-reparto.vercel.app, traída el 20-12-2026
para formalizar el proyecto con la plantilla. Desde el 20-12-2026 lo publicado sale de estos mismos archivos (`index.html`, `assets/`, `vercel.json`; hasta el 21-12-2026 el código estaba en `public/js/app.js`).
El nombre visible de la app es «Rutas de Reparto» (antes «Cuentas de la ruta»).

## Qué se trajo

| Archivo | Qué es |
|---|---|
| `index.html` | La página completa: ingreso, registro, jornada, pedidos, arqueo, historial y edición |
| `assets/js/app.js` | Toda la lógica: conexión con Supabase, totales, billeteras, pago mixto, Excel, código del conductor |
| `vercel.json` | Configuración de Vercel: cabeceras y redirección de la dirección anterior |
| `supabase/migrations/2026121915….sql` | Las 6 migraciones aplicadas en la base, copiadas tal como están en Supabase y en orden |

## Dónde vive hoy

- **Publicación:** Vercel, proyecto `rutas` (antes `cuentas-ruta`; equipo `diomedes-padilla-s-projects`), dirección `rutas-de-reparto.vercel.app`. La dirección anterior `cuentas-ruta.vercel.app` redirige a la nueva (regla en `vercel.json`); `rutas.vercel.app` y `rutas-reparto.vercel.app` ya tenían dueño en Vercel.
  Se publicó subiendo los archivos directamente, todavía no desde GitHub.
- **Base de datos:** Supabase, proyecto `rutas` (antes `cuentas-ruta`; organización «Infinity Systems», referencia `jynblbunspdkfjdxgjme`).
  La página usa la clave publicable (`sb_publishable_…`), que puede estar en el código.
- **Configuración publicada en Vercel:** el `vercel.json` de la raíz del proyecto (el mismo que está en línea).
- **Ojo con la carpeta `public/` en Vercel:** Vercel no publica lo que está dentro de una carpeta llamada `public`
  en un sitio sin compilación (el 20-12-2026 la app quedó en blanco por eso). Desde el 21-12-2026 el código está en
  `assets/` y ya no hay carpeta `public/` ni copia `app.js` en la raíz. `vercel.json` le dice a Vercel que compile con
  `bash scripts/build-site.sh` y publique `dist/` (solo `index.html`, `assets/`, `robots.txt` y `.well-known/`; nunca
  `docs/`, `supabase/` ni la configuración). Por eso ya no se publica subiendo 3 archivos sueltos: se publica el
  proyecto completo (desde GitHub o con la herramienta de Vercel) y Vercel arma `dist/`.


## Cómo está armada la seguridad de la base

- Todas las tablas tienen RLS activo **sin políticas** y sin permisos para `anon`: nadie lee ni escribe tablas directamente.
- Todo pasa por funciones `security definer` que revisan el token de sesión (`tokens`) en cada llamada.
- Ingreso con cédula y PIN de 4 dígitos (cifrado con `crypt`). 5 intentos fallidos bloquean la cuenta 10 minutos.
- El administrador es un permiso (`usuarios.es_admin`), no se puede asignar desde la página.
- Las billeteras están en la tabla `metodos_pago`. Para agregar una no hay que cambiar la página:
  `insert into public.metodos_pago (nombre, orden) values ('NombreBilletera', 5);`

## Diferencias con las reglas de la plantilla (corregidas el 21-12-2026)

1. ~~Letras desde Google Fonts~~ → alojadas en `assets/fonts/` (los mismos archivos que entregaba Google).
2. ~~`xlsx 0.18.5` desde cdnjs~~ → SheetJS 0.20.3 guardada en `assets/vendor/xlsx/`.
3. ~~Sin CSP ni cabeceras completas~~ → en `vercel.json`; los estilos se pasaron a `assets/css/app.css` para que la CSP no permita estilos en línea.
4. ~~`permisos.sql` sin pruebas de la app~~ → 44 ataques simulados; encontraron los permisos abiertos de `metodos_pago` (migración `20261221090343_cerrar_metodos_pago.sql`).

## Historial de jornadas (20-12-2026)
- El botón **Historial** (y «Ver jornadas pasadas» en la pantalla de iniciar jornada) muestra todas las jornadas pasadas agrupadas por día,
  con filtros por rango de fechas y por ruta, nombre o placa, y el total de pedidos, efectivo y billeteras de cada una.
- Regla: cada usuario (conductor o auxiliar) ve en su historial **solo sus propias jornadas**; el conductor ya no ve las jornadas pasadas de su auxiliar
  (el seguimiento en vivo del auxiliar durante el día sigue igual). La base de datos lo aplica (`mis_jornadas`, `ver_jornada`), no solo la pantalla.
- El administrador tiene un botón aparte, **Administración**, que muestra todas las jornadas (`admin_jornadas`).
- Migración: `20261221045106_historial_solo_propio`.
- Base de datos: migración `20261221044350_historial_jornadas` (la función `mis_jornadas` devuelve además `propia`, `placa` y `efectivo`).
- Al publicar, Vercel compila el proyecto y publica `dist/` (ver «Ojo con la carpeta `public/`» arriba).
