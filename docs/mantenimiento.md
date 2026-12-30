# Plan de mantenimiento

Este documento dice qué se revisa en el sitio, cada cuánto y cómo. Lo automático lo hace
GitHub Actions con `.github/workflows/mantenimiento.yml`; lo manual se anota en la bitácora del final.

## 1. Ficha del sitio

| Parte | Dónde está |
|---|---|
| Dominio | `rutas-de-reparto.vercel.app` (dirección de Vercel; `cuentas-ruta.vercel.app` redirige a ella). Dominio propio: por definir con el usuario |
| Código | https://github.com/Yoryis6/rutas. Rama `main` = producción |
| Publicación | Vercel, proyecto `rutas`, con `bash scripts/build-site.sh` → carpeta `dist`. Cabeceras y CSP en `vercel.json` |
| Base de datos y cuentas | Supabase, proyecto `rutas` (referencia `jynblbunspdkfjdxgjme`). Cuentas propias con cédula + PIN (no usa Supabase Auth) |
| Correos | La app no envía correos |
| Responsable | Diomedes Padilla |

## 2. Reglas

1. Para cambios grandes: rama nueva → solicitud de cambio → revisión → unir a `main`.
2. Cada commit dice en español qué cambió y por qué.
3. Antes de una migración en la base de datos, ejecutar el respaldo a mano (sección 5).
4. Claves solo en los secretos de Supabase, del servicio de correo y de GitHub. En el HTML solo la clave pública.
5. Toda tabla nueva lleva RLS y se agrega su prueba en `supabase/tests/permisos.sql`.
6. Si se agrega un servicio externo, se suma a la CSP de `_headers`.
7. Si una publicación falla, se vuelve a la anterior: Cloudflare Pages (Deployments → la anterior → Rollback) o Vercel (Deployments → la anterior → Promote to Production).
8. Todo cambio respeta `CLAUDE.md`.

## 3. Qué hace el proceso automático

| Revisión | Cuándo | Qué hace |
|---|---|---|
| HTML y enlaces | Cada envío a `main` | Compila el sitio (`npm run build` si hay `package.json`; si no, `scripts/build-site.sh`), valida las páginas y busca enlaces rotos. Rojo si dentro de lo que se publica hay respaldos, bases de datos, claves o documentos internos |
| Pruebas de Python | Cada envío | Ejecuta `tests/` (si hay pruebas) |
| Código (sombrero blanco) | Cada envío | Semgrep: OWASP Top 10, JavaScript, Python y secretos |
| Claves filtradas | Cada envío | Gitleaks revisa todo el historial |
| Librerías | Cada envío | Retire.js revisa el sitio compilado y `npm audit` las dependencias (si hay `package-lock.json`) |
| Rendimiento | Lunes | Lighthouse en Inicio y en `PAGINAS_LIGHTHOUSE`, 3 veces cada una. Mínimos en `lighthouserc.json` |
| Cabeceras (sombrero gris) | Lunes | CSP, HSTS, marcos, `no-store` y `noindex` de `PAGINAS_PRIVADAS`, security.txt, redirecciones a `SITIO_URL`. Además intenta descargar respaldos, `.git`, `.env` y documentos internos (deben dar error), y pide la nota de Mozilla Observatory: rojo por debajo de A, aviso si no es A+ |
| TLS | Lunes | Informe del cifrado (no bloquea) |
| Intrusión pasiva | Lunes | OWASP ZAP observa el sitio sin atacarlo; detienen el proceso solo las reglas marcadas FAIL en `.zap/reglas.tsv` |
| Base de datos (sombrero negro) | Lunes | Revisión rápida de RLS y permisos de visitantes, y luego `supabase/tests/permisos.sql` contra la base real (se deshace solo). Si el SQL falla o alguna prueba sale en FALLA, sale en rojo |
| Respaldo | Lunes | Esquema y datos de Supabase, cifrados, guardados 30 días |
| Intrusión activa | Solo a mano | OWASP ZAP ataca una **copia de pruebas** (entrada `objetivo_activo`, por ejemplo una vista previa del sitio); si se deja vacía ataca el sitio en vivo y avisa. Llena formularios con datos de prueba |
| Auditoría | Siempre | Resumen de todo; si algo falla en lunes o a mano, abre una incidencia |

Dependabot (`.github/dependabot.yml`) propone cada mes versiones nuevas de las acciones de GitHub.

## 4. Configuración (una sola vez)

En PowerShell, dentro de la carpeta del proyecto (cambia los valores de ejemplo):

```powershell
winget install --id GitHub.cli -e
gh auth login
gh variable set SITIO_URL --body "https://www.midominio.com"
gh variable set DOMINIO_RAIZ --body "midominio.com"
gh variable set PAGINAS_PRIVADAS --body "panel mi-cuenta"
gh variable set PAGINAS_LIGHTHOUSE --body "soporte nosotros"
gh secret set SUPABASE_DB_URL
gh secret set RESPALDO_CLAVE
```

- `SUPABASE_DB_URL`: en Supabase → botón **Connect** → cadena **Session pooler** (no la directa:
  los servidores de GitHub no tienen IPv6). Reemplaza `[YOUR-PASSWORD]` por la contraseña de la base.
- `RESPALDO_CLAVE`: una frase larga inventada por ti. Guárdala en tu gestor de contraseñas:
  sin ella no se pueden abrir los respaldos.
- Mientras el sitio no esté publicado, no crees `SITIO_URL`: las revisiones del sitio en vivo se saltan solas.

## 5. Comandos del día a día

```powershell
# Ejecutar todo ahora (incluye sitio en vivo, permisos y respaldo)
gh workflow run "Mantenimiento automatico"

# Ataque simulado completo (mensual, en horas de poco tráfico)
gh workflow run "Mantenimiento automatico" -f escaneo_activo=true
# Mejor contra una copia de pruebas (cambia la dirección por la de la vista previa):
gh workflow run "Mantenimiento automatico" -f escaneo_activo=true -f objetivo_activo=https://direccion-de-la-copia

# Ver las últimas ejecuciones y abrir la más reciente
gh run list --workflow "Mantenimiento automatico" --limit 5
gh run view --web

# Ver incidencias abiertas por la auditoría
gh issue list

# Descargar y abrir un respaldo (pide la RESPALDO_CLAVE)
gh run download --name respaldo-NUMERO
gpg -d respaldo.tar.gz.gpg > respaldo.tar.gz
tar -xzf respaldo.tar.gz
```

Después de un ataque simulado, borra en la base de datos los registros de prueba que haya creado ZAP.

## 6. Tareas manuales

| Frecuencia | Tarea |
|---|---|
| Semanal | Revisar incidencias abiertas por la auditoría y corregirlas |
| Mensual | Ataque simulado completo (sección 5) y limpieza de datos de prueba |
| Mensual | Supabase → Advisors → Security y Performance |
| Mensual | Unir las solicitudes de cambio de Dependabot |
| Mensual | Descargar un respaldo y guardarlo fuera de GitHub (disco externo o nube personal) |
| Mensual | Autenticación en dos pasos activa en GitHub, Cloudflare, Supabase, registrador del dominio, correo |
| Trimestral | Pruebas manuales de `docs/pruebas-seguridad.md` |
| Trimestral | Restaurar un respaldo en un proyecto de prueba para confirmar que sirve |
| Trimestral | Revisar colaboradores y miembros de cada cuenta; cambiar contraseñas críticas |
| Anual | Confirmar la renovación del dominio |
| Anual | Cambiar la fecha `Expires` de `.well-known/security.txt` |
| Anual | Revisar la política de privacidad y tratamiento de datos (Ley 1581 de 2012 en Colombia) |

## 7. Falsos positivos revisados

Una revisión estricta también marca cosas que no son problemas. Cada excepción se revisa a mano,
se anota aquí y se configura en el archivo indicado. **Nunca se agrega una excepción sin revisarla.**

| Herramienta | Qué marca | Por qué no es un problema | Dónde se excluye |
|---|---|---|---|
| Gitleaks | `sb_publishable_…` | Es la clave **pública** de Supabase, hecha para el navegador. La secreta sí se detecta | `.gitleaks.toml` |
| axe-core (`scripts/accesibilidad.cjs`) | Avisos «por revisar» (`incomplete`): contraste de texto sobre fotos, videos o fondos | axe no puede medir el contraste encima de una imagen o un video y pide revisarlo a mano; solo las violaciones cuentan como error. Se revisan a mano cada trimestre (teclado y lector de pantalla) | `scripts/accesibilidad.cjs` (los lista como aviso) |
| Semgrep | `puppeteer-goto-injection` en `scripts/accesibilidad.cjs` | El script solo abre direcciones del servidor local de la prueba (`http://localhost:8099/<página>.html`) y rechaza cualquier otra antes de abrirla | Comentario `nosemgrep` en esa única línea |
| OWASP ZAP | «Cross-Origin-Embedder-Policy Header Missing» (COEP) | COEP `require-corp` bloquearía las imágenes y videos de otros dominios (Supabase Storage) que no envían `Cross-Origin-Resource-Policy` | No se agrega (aviso de ZAP, no bloquea) |
| Semgrep | Hallazgos dentro de `assets/vendor/` (SheetJS minificado) | Es una librería de terceros guardada tal cual (`xlsx.full.min.js` 0.20.3 de cdn.sheetjs.com); sus fallas conocidas las revisa Retire.js sobre `dist/`, y se actualiza bajando la versión nueva | `--exclude assets/vendor` en `mantenimiento.yml` |
| Lighthouse | Nota de buscadores (SEO) baja | La app es interna: lleva `noindex` y `robots.txt` con «Disallow: /» a propósito, para que no salga en Google. Con `SITIO_PRIVADO=si` esa categoría solo avisa; las otras tres siguen siendo error | `lighthouserc-revision.json` |
| Asesor de seguridad de Supabase | «RLS Enabled No Policy» en todas las tablas | Es el diseño: la app no usa Supabase Auth, así que nadie lee ni cambia las tablas directamente; todo pasa por funciones que revisan el token. `permisos.sql` comprueba que el visitante no lee ni escribe ninguna tabla | No se excluye (es un aviso informativo en el panel de Supabase) |
| Asesor de seguridad de Supabase | «Public Can Execute SECURITY DEFINER Function» en las funciones de la app (`ingresar`, `estado`, `agregar_pedido`…) | Son la API de la app y deben poder llamarse con la clave publicable; cada una revisa el token (o la cédula y el PIN) por dentro, fija su `search_path` y las internas (`_…`) no se pueden llamar. `permisos.sql` lo comprueba | No se excluye (aviso en el panel de Supabase) |

## 8. Bitácora

| Fecha | Tarea | Resultado | Acción tomada |
|---|---|---|---|
| 2026-12-21 | Activar el mantenimiento igual que TYGUAS e Infinity | HTML válido, axe 0 violaciones (ingreso, conductor, edición e historial; 1280 y 390 px), Retire.js sin vulnerabilidades, CSP estricta sin bloqueos y la app idéntica píxel a píxel | Estilos a `assets/css/app.css`, letras y SheetJS 0.20.3 en el sitio, cabeceras en `vercel.json`, `robots.txt` cerrado, flujo complementario activo |
| 2026-12-21 | `permisos.sql` contra la base real (sin dejar datos) | 41 OK, 3 FALLA: `metodos_pago` con permisos por defecto para `anon` y `authenticated` (incluido TRUNCATE) | Migración `20261221090343_cerrar_metodos_pago.sql` (probada dentro de una transacción deshecha: la app sigue cargando billeteras y registrando pedidos mixtos). Aplicada el 21-12-2026 con el «sí» del usuario; luego 44 de 44 en OK |
| 2026-12-21 | Accesibilidad en GitHub (modo claro) | Contraste 4,43:1 del texto suave `#6b7280` sobre el fondo (pide 4,5:1) | Texto suave del modo claro a `#68707d` (4,6:1), aprobado por el usuario; axe 0 violaciones en modo claro y oscuro |
| 2026-12-21 | Primera revisión del sitio en vivo (variables `SITIO_URL` y `SITIO_PRIVADO` creadas) | Lighthouse velocidad 84 (mínimo 90): SheetJS (310 KB) bloqueaba el primer dibujo. El informe TLS no terminó: Vercel cortó las conexiones seguidas de testssl | SheetJS se descarga solo al tocar «Exportar a Excel» (`cargarXLSX` en `assets/js/app.js`; probado con la CSP: las dos exportaciones bajan el archivo y no hay errores). `MAX_SOCKET_FAIL=10` en el trabajo TLS. El SEO 63 es esperado (sitio privado con `noindex`, ya en «Falsos positivos»). Sin secretos aún, la prueba de la base y el respaldo se saltan |
| 2026-12-22 | Secretos `SUPABASE_DB_URL` y `RESPALDO_CLAVE` creados por el usuario; mantenimiento lanzado a mano (corrida 51238720133) | Todo en verde: `permisos.sql` 79 de 79 en OK contra la base real y respaldo cifrado `respaldo-21` (15 KB) subido; la intrusión activa de ZAP se salta (solo manual) | Ninguna: la prueba semanal de la base y el respaldo ya corren de verdad |
| 2026-12-23 | Guía de pentesting (OWASP Top 10 y PTES) en el mantenimiento (corrida 51244444170) | Semgrep: 1 hallazgo bloqueante en el paso «Objetivo del ataque» (la dirección se escribía directo en el comando) | Commit `1bd2054`: la dirección pasa por variable de entorno y se valida; Semgrep en verde desde entonces. Cierra la incidencia #6 |
| 2026-12-23 | «Resumen de auditoría» en rojo sin correr nada | GitHub no arrancó los trabajos: se agotaron los minutos de Actions de los repositorios privados | El usuario pasó el repositorio a público (Actions gratis); corrida 51314730873 en verde |
| 2026-12-23 | Límite general de intentos de ingreso (migraciones `20261223114022`, `20261223114207`, `20261223124508`, `20261223131054`) | Corridas 51324005175, 51335711580 y 51340605550 en verde; `permisos.sql` 93 de 93 OK. «Cifrado TLS (informe)» falló una vez y luego pasó (puntual) | Probado también contra la API real con curl; filas de prueba borradas |
| 2026-12-24 | Quitar el tope de 300 fallos de la pausa de ingreso (migración `20261224030532`, corrida 51497314960) | Todo en verde; `permisos.sql` 95 de 95 OK. Asesor de Supabase: sin hallazgos nuevos (los avisos de RLS sin políticas y funciones para `anon` son el diseño, ver «Falsos positivos») | La incidencia #5 (TLS del 21-12) también queda resuelta |
| 2026-12-30 | Mantenimiento completo a mano tras publicar la factura con código y descuentos | Todo en verde: `permisos.sql` 100 de 100 en OK, cabeceras, Lighthouse, ZAP pasiva, Semgrep, Gitleaks, Retire.js y respaldo cifrado | Migración `20261230124422_factura_codigo_y_descuentos.sql` aplicada con el «sí» del usuario |
| 2026-12-30 | Mantenimiento completo a mano tras las sesiones independientes | Todo en verde: `permisos.sql` 102 de 102 en OK (nuevas pruebas: auxiliar sin enlace, facturas compartidas, quitar solo las propias, total de la ruta, sin código del conductor) | Migración `20261230132050_sesiones_independientes.sql` aplicada con el «sí» del usuario |
