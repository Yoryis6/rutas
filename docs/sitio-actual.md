# Sitio actual (Rutas de Reparto) traído al proyecto

Copia del código que está publicado en https://rutas-de-reparto.vercel.app, traída el 20-12-2026
para formalizar el proyecto con la plantilla. Desde el 20-12-2026 lo publicado sale de estos mismos archivos (`index.html`, `public/js/app.js`, `vercel.json`).
El nombre visible de la app es «Rutas de Reparto» (antes «Cuentas de la ruta»).

## Qué se trajo

| Archivo | Qué es |
|---|---|
| `index.html` | La página completa: ingreso, registro, jornada, pedidos, arqueo, historial y edición |
| `public/js/app.js` | Toda la lógica: conexión con Supabase, totales, billeteras, pago mixto, Excel, código del conductor |
| `vercel.json` | Configuración de Vercel: cabeceras y redirección de la dirección anterior |
| `supabase/migrations/2026121915….sql` | Las 6 migraciones aplicadas en la base, copiadas tal como están en Supabase y en orden |

## Dónde vive hoy

- **Publicación:** Vercel, proyecto `rutas` (antes `cuentas-ruta`; equipo `diomedes-padilla-s-projects`), dirección `rutas-de-reparto.vercel.app`. La dirección anterior `cuentas-ruta.vercel.app` redirige a la nueva (regla en `vercel.json`); `rutas.vercel.app` y `rutas-reparto.vercel.app` ya tenían dueño en Vercel.
  Se publicó subiendo los archivos directamente, todavía no desde GitHub.
- **Base de datos:** Supabase, proyecto `rutas` (antes `cuentas-ruta`; organización «Infinity Systems», referencia `jynblbunspdkfjdxgjme`).
  La página usa la clave publicable (`sb_publishable_…`), que puede estar en el código.
- **Configuración publicada en Vercel:** el `vercel.json` de la raíz del proyecto (el mismo que está en línea).
- **Ojo con la carpeta `public/` en Vercel:** Vercel no publica lo que está dentro de una carpeta llamada `public`
  en un sitio sin compilación (el 20-12-2026 la app quedó en blanco por eso). Por eso, al publicar se sube también
  una copia de `public/js/app.js` en la raíz como `app.js`, y `vercel.json` redirige internamente `/public/js/app.js`
  a `/app.js`. En la configuración del proyecto en Vercel, la carpeta de salida es `.` (la raíz).
  Cuando se publique desde GitHub, el paso de compilación debe hacer esa copia (o mover el código a otra carpeta, por ejemplo `assets/`).


## Cómo está armada la seguridad de la base

- Todas las tablas tienen RLS activo **sin políticas** y sin permisos para `anon`: nadie lee ni escribe tablas directamente.
- Todo pasa por funciones `security definer` que revisan el token de sesión (`tokens`) en cada llamada.
- Ingreso con cédula y PIN de 4 dígitos (cifrado con `crypt`). 5 intentos fallidos bloquean la cuenta 10 minutos.
- El administrador es un permiso (`usuarios.es_admin`), no se puede asignar desde la página.
- Las billeteras están en la tabla `metodos_pago`. Para agregar una no hay que cambiar la página:
  `insert into public.metodos_pago (nombre, orden) values ('NombreBilletera', 5);`

## Diferencias con las reglas de la plantilla (para corregir al adaptar)

1. Las letras (Inter, Inter Tight) se cargan desde Google Fonts; la plantilla pide alojarlas en el sitio.
2. Excel se genera con `xlsx 0.18.5` desde cdnjs; la plantilla solo permite scripts propios y esa versión tiene fallas conocidas.
3. El sitio no tiene todavía la CSP ni las cabeceras completas de `opcional/vercel.json`.
4. `supabase/tests/permisos.sql` aún no tiene pruebas para las tablas de estas migraciones.

## Historial de jornadas (20-12-2026)
- El botón **Historial** (y «Ver jornadas pasadas» en la pantalla de iniciar jornada) muestra todas las jornadas pasadas agrupadas por día,
  con filtros por rango de fechas y por ruta, nombre o placa, y el total de pedidos, efectivo y billeteras de cada una.
- Regla: cada usuario (conductor o auxiliar) ve en su historial **solo sus propias jornadas**; el conductor ya no ve las jornadas pasadas de su auxiliar
  (el seguimiento en vivo del auxiliar durante el día sigue igual). La base de datos lo aplica (`mis_jornadas`, `ver_jornada`), no solo la pantalla.
- El administrador tiene un botón aparte, **Administración**, que muestra todas las jornadas (`admin_jornadas`).
- Migración: `20261221045106_historial_solo_propio`.
- Base de datos: migración `20261221044350_historial_jornadas` (la función `mis_jornadas` devuelve además `propia`, `placa` y `efectivo`).
- Al publicar en Vercel solo se suben `index.html`, `app.js` (copia de `public/js/app.js`) y `vercel.json`.
