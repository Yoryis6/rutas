# CLAUDE.md — Configuración Maestra y Equipo Multi-Agente

Este archivo define las reglas de arquitectura, estilo de trabajo y roles de agentes para este proyecto. **Léelo completamente antes de ejecutar cualquier tarea o escribir código.**

> Este proyecto nació de la **plantilla de proyectos de Diomedes** (reúne lo aplicado en Infinity Systems y en la Iglesia Roca de Salvación). La guía de uso está en `LEEME-PLANTILLA.md`.

---

## 1. REGLA DE INICIO OBLIGATORIA (DISCOVERY MODE)
**Proyecto que ya existe** (la plantilla se copió encima de un proyecto avanzado): no hagas las 6 preguntas desde cero. Lee el código y los archivos que ya hay, llena tú la sección 2 y pregunta solo lo que no puedas deducir. Si el proyecto ya tenía su propio `CLAUDE.md`, `.gitignore`, `README.md`, `_headers`/`vercel.json` o mantenimiento, **combina** sin borrar nada del usuario.

Si la sección **## 2. CONTEXTO DEL PROYECTO ACTUAL** contiene `[PENDIENTE DE CONFIGURAR]`, **DETENTE**. (Los datos marcados «por definir con el usuario» no bloquean: pregúntalos cuando la tarea los necesite). No escribas código ni crees archivos todavía.
Tu primera acción será hacerme las siguientes **6 preguntas** para configurar el proyecto:
1. **Nombre y Propósito:** ¿Cómo se llama el proyecto y qué problema resuelve?
2. **Público y Conversión:** ¿Quién es el usuario ideal y cuál es la acción principal (CTA) que debe completar?
3. **Módulos y Reglas de Negocio:** ¿Qué funcionalidades críticas tiene? (ej. auth, pagos, políticas previas a acciones, paneles, APIs).
4. **Stack Tecnológico:** ¿Qué tecnologías usaremos? (ej. HTML estático + Supabase + Cloudflare Pages, que es lo que trae la plantilla; o Next.js, Flutter, Flask, etc.).
5. **Identidad Visual:** ¿Tienes paleta de colores, tipografías o 2 sitios web de referencia?
6. **Nivel de Guía:** ¿Debo explicarte paso a paso qué archivo abrir y qué código reemplazar en VS Code?

Una vez que yo responda, propone cómo quedaría la **Sección 2** y espera mi confirmación. Al confirmar, **adapta la plantilla** antes de iniciar la **Fase 1**:
1. Reemplaza cada `[PENDIENTE DE CONFIGURAR]` de todo el proyecto (búscalos con `git grep -n "PENDIENTE DE CONFIGURAR"`, o `Get-ChildItem -Recurse -File -Force | Select-String "PENDIENTE DE CONFIGURAR"` en PowerShell). Lo que yo no sepa todavía queda como «por definir con el usuario».
2. Stack: el mantenimiento ya sirve para HTML estático (`scripts/build-site.sh`) y para proyectos con `package.json` (Vite u otro: `npm run build`); si se compila en otra carpeta que no sea `dist`, cambia `CARPETA_SITIO`. Si usa `package.json`, `scripts/build-site.sh` se puede borrar. Si se publica en **Vercel**, mueve `opcional/vercel.json` a la raíz y borra `_headers`. Si no es una página web (Flutter, escritorio…), quita lo que no aplique (`_headers`, `robots.txt`, `.well-known`, Lighthouse, ZAP y cabeceras). Si no hay Supabase, quita `supabase/` y los trabajos `supabase` y `respaldo`. Ajusta `.claude/skills/publicar` y `.claude/skills/reorganizar` al comando real.
3. Completa `.claude/hooks/proteger.py` (listas `ARCHIVOS` y `PATRONES`) con lo que no se edita a mano en este proyecto (exportados, generados por scripts, documentos internos, logos originales, decisiones del usuario). Los secretos (`.env`, `CUENTAS*.md`) ya están protegidos hasta para leer.
4. En `supabase/tests/permisos.sql` llena la lista de formularios públicos y de políticas abiertas permitidas, y escribe las pruebas de cada tabla (hay un ejemplo).
5. Llena `.claude/arquitectura.md`, `README.md`, la ficha de `docs/mantenimiento.md` y `.well-known/security.txt`.
6. Muéstrame la lista de archivos cambiados **antes** del commit.

---

## 2. CONTEXTO DEL PROYECTO ACTUAL
- **Nombre del Proyecto:** rutas (nombre visible de la app: «Rutas de Reparto»; antes «Cuentas de la ruta»).
- **Propósito:** registrar y seguir los repartos de pedidos de cada jornada: pedidos con los datos del cliente, valores, métodos de pago, arqueo de caja y ubicación en vivo de quienes reparten.
- **Público:** conductores y auxiliares de reparto (se registran solos) y administradores (permiso que solo se da en la base).
- **Dominio:** `rutas-de-reparto.vercel.app` (la anterior `cuentas-ruta.vercel.app` redirige a esta). Dominio propio: por definir con el usuario.
- **Repositorio:** https://github.com/Yoryis6/rutas (GitHub, rama `main` = producción)
- **Stack (confirmado el 21-12-2026):** HTML/CSS/JS estático + Supabase + **Vercel** (se queda en Vercel porque ya funciona ahí; no se usa Cloudflare Pages).
  - Página única `index.html`; código propio en `assets/js/`, estilos en `assets/css/`, letras en `assets/fonts/`, librerías guardadas en el sitio en `assets/vendor/`. **No se usa la carpeta `public/`**: Vercel no la publica en un sitio sin compilación (el 20-12-2026 la app quedó en blanco por eso).
  - Publicación: Vercel (proyecto `rutas`) compila con `bash scripts/build-site.sh` y publica `dist/`; las cabeceras y la CSP están en `vercel.json` (no hay `_headers`).
  - Base de datos: Supabase, proyecto `rutas` (referencia `jynblbunspdkfjdxgjme`). **No usa las cuentas de Supabase (Auth):** el ingreso es con cédula + PIN y un token propio (tabla `tokens`); todas las tablas tienen RLS sin políticas y sin permisos para `anon`, y todo pasa por funciones `security definer` que revisan el token.
  - Mapa (por construir): Leaflet + OpenStreetMap, con la librería guardada en `assets/vendor/`; las teselas de OpenStreetMap se suman a `img-src` de la CSP y `geolocation=(self)` a la Permissions-Policy.
  - Correos: la app no envía correos por ahora.
  - **Mantenimiento automático** (`.github/workflows/mantenimiento.yml`, guía en `docs/mantenimiento.md`): en cada envío a `main` revisa el HTML compilado, enlaces, pruebas de Python, seguridad del código (Semgrep), claves filtradas (Gitleaks) y librerías (Retire.js); cada lunes y a mano, además, el sitio en vivo (Lighthouse con mínimos en `lighthouserc.json`, cabeceras, TLS, OWASP ZAP), `supabase/tests/permisos.sql` contra la base real y un respaldo cifrado. El ataque activo de ZAP solo corre a mano. Se complementa con `.github/workflows/mantenimiento-complementario.yml` (accesibilidad con axe, buscadores, dominio y vigilancia diaria; guía en `docs/mantenimiento-complementario.md`). Necesita en GitHub las variables `SITIO_URL` (`https://rutas-de-reparto.vercel.app`) y `SITIO_PRIVADO=si` (la app es interna: exige `noindex` y `robots.txt` con «Disallow: /», no pide sitemap ni canónicas y Lighthouse solo avisa en buscadores), y los secretos `SUPABASE_DB_URL` (cadena «Session pooler») y `RESPALDO_CLAVE`. `DOMINIO_RAIZ` y `PAGINAS_PRIVADAS` quedan vacías mientras no haya dominio propio.
- **Reglas de Negocio Críticas (confirmadas el 21-12-2026):**
  1. Cada persona se registra como **conductor** o **auxiliar**. El **administrador** es un permiso (`usuarios.es_admin`) que solo se da en la base; nadie se lo puede dar desde la página.
  2. Ingreso con cédula + PIN de 4 dígitos; 5 intentos fallidos bloquean la cuenta 10 minutos. Además (23-12-2026), límite general: una misma IP con 10 fallos en 10 minutos espera 10 minutos, y con 60 fallos en total en 10 minutos el ingreso se pausa para todos (la IP sale de `cf-connecting-ip`, que no se puede falsificar; las IPv6 cuentan por bloque /64). Durante la pausa general solo entra quien haya ingresado bien con esa misma cuenta desde esa conexión en los últimos 7 días (sin tope: un ataque grande no deja por fuera a quien ya entraba con su cuenta desde su celular), y los intentos esperan turno para que no se puedan mandar en paralelo.
  3. **Jornada** diaria con ruta (y placa si es conductor). Un conductor por ruta y día. **Sesiones independientes (30-12-2026):** el conductor y el auxiliar llevan cada uno su propia jornada; ya no hay enlace entre ellos, ni confirmación del auxiliar, ni código del conductor, ni seguimiento en vivo del auxiliar. Si los dos tienen la misma ruta, **los dos ven el total de toda la ruta** (la suma de lo de cada uno), pero **cada uno hace su propio arqueo**.
  4. **Pedido:** número de ruta, datos del cliente (nombre, dirección, celular o teléfono), valor y método de pago. Los datos del cliente son opcionales: los escriben el conductor o el auxiliar (Fase 3, parte A); el servidor los limpia y valida (teléfono de 7 a 10 dígitos).
     **Facturas de la ruta (21-12-2026; cambiadas el 30-12-2026):** el conductor y el auxiliar cargan las facturas del día y las ven los dos. Desde el 30-12-2026 **cargar factura** pide solo el número de pedido, el **código de la factura** (obligatorio; no se repite en la ruta del día, sin importar mayúsculas) y el **valor total de la factura**; los descuentos ya no se anotan al cargarla sino al liquidarla (las facturas que se cargaron con descuentos esa mañana los conservan). Ya no se piden datos del cliente ni en la factura ni en el pedido (las facturas y pedidos anteriores conservan los que tenían). Al entrar, un aviso pide cargarlas si no hay ninguna. Un número repetido se rechaza y se deja la primera. **Liquidar factura (30-12-2026):** primero se carga la factura; después, en la lista, el botón **Liquidar factura** abre una ventana con el total de la factura, los botones opcionales **Agregar descuento** (producto y valor; se resta del total a cobrar; en la base es una devolución) y **Agregar cambio** (producto que sale, el que entra y su valor; solo control, el total no cambia), y el método de pago (efectivo, billeteras o mixto). Al tocar **Liquidar** queda registrado el pedido con el valor de la factura (el servidor lo toma de ella) y sus descuentos y cambios, y suma al total del día. Ya registrada, la factura muestra **Devolución o cambio** para anotar más. El bloque **Registrar** tiene dos botones: **Registrar nuevo pedido** (la factura) y **Registrar pedido especial** (productos sin número, como anchetas); al elegir uno se abre su formulario. Los pedidos con número se cobran desde su factura con «Liquidar factura». Un mismo número no se registra dos veces en la ruta del día; el valor de la factura no se cambia al editar el pedido. Desde el 30-12-2026 cualquiera con jornada en la ruta del día ve y carga sus facturas, y cada factura la quita solo quien la cargó (si todavía no es un pedido). El pedido suma solo en el total de quien lo registró.
  4.1 **Devoluciones y cambios (22-12-2026):** los descuentos conocidos al cargar la factura se anotan en ella (30-12-2026); los imprevistos de la entrega se anotan en un pedido concreto: la ventana pide el número de pedido o factura y lo busca en la jornada (sin un pedido válido no se guarda). **Devolución:** producto y valor devuelto; lo que se cobra baja (neto = valor de la factura − devoluciones) y la factura conserva su valor. **Cambio:** producto que sale, producto que entra y su valor, solo para control; el cobro no cambia. Los registran el conductor y el auxiliar, cada uno en sus propios pedidos y sin código, mientras la jornada está abierta; también los pueden quitar si se anotaron por error. El pago se ajusta solo (en mixto la devolución sale del efectivo). El arqueo, el historial y el Excel muestran el valor de las facturas, las devoluciones, el neto y el gran total, y el Excel trae la hoja «Devoluciones y cambios».
  5. **Pagos:** solo se anota el método (efectivo, billeteras de la tabla `metodos_pago` o mixto). **No hay pasarela de pagos.** **QR de pago (30-12-2026):** al liquidar una factura con una billetera o con pago mixto, se abre en **pantalla completa** el QR oficial de Supernova (Bre-B de Bancolombia, sirve para cualquier banco o billetera) para que el cliente lo escanee; el botón «Cerrar y seguir con la liquidación» (o la tecla Escape) vuelve a la ventana de liquidar sin perder lo escrito, y «Mostrar código QR de pago» lo abre otra vez. Es `assets/img/qr-pago.jpg`, tal cual lo entregó el usuario: **no se modifica ni se recomprime** (solo se limita su tamaño en pantalla con CSS); si cambia, se reemplaza el archivo y se sube `?v=` en `index.html`.
  6. Cada pedido tiene una edición libre; desde la segunda solo lo corrige el administrador (igual para el conductor y el auxiliar desde el 30-12-2026; antes el auxiliar usaba el código del conductor). Una jornada cerrada la reabre cada uno con **su propio PIN** (30-12-2026); 5 intentos fallidos bloquean la reapertura 10 minutos. El administrador también puede reabrirla. Al entrar, una ventana pregunta si se continúa con la jornada de hoy o, si está cerrada, si se ve o se reabre.
  7. Cierre de jornada con **arqueo** de efectivo y exportación a Excel. El cierre se confirma en una ventana con la advertencia. En el arqueo, el efectivo de cada pedido se redondea por sus dos últimos dígitos: de 00 a 25 baja a 00, de 26 a 75 queda en 50 y de 76 a 99 sube al siguiente 100 (85.642 → 85.650; 500.025 → 500.000). La factura conserva su valor exacto.
  8. Cada uno ve solo lo suyo (más el total de la ruta compartida); el administrador ve todas las jornadas.
  9. **Mapa en vivo (por construir):** cada conductor y auxiliar ve su propia posición GPS; el **administrador ve a todos en vivo** en un mapa. La ubicación se comparte solo mientras la jornada está abierta; cada uno solo puede enviar la suya y solo el administrador lee las de todos (lo asegura la base). La primera vez se pide autorización explicando para qué (Ley 1581). Las posiciones de más de 7 días se borran solas (decisión del usuario, 23-12-2026).
  - Acción principal (CTA): registrar el pedido entregado con su valor y método de pago, y cerrar la jornada con el arqueo cuadrado.
- **Estilo Visual:**
  - Paleta (la del sitio actual, con modo claro y oscuro): fondo `#f4f5f7` / `#0f1113`, panel `#ffffff` / `#1a1d20`, texto `#121417` / `#f1f3f5`, texto suave `#68707d` / `#9aa1a9` (antes `#6b7280`; oscurecido el 21-12-2026 con aprobación del usuario para llegar al contraste 4,5:1 de WCAG AA), líneas `#e4e7eb` / `#2a2f34`, rosado `#da0081`, verde `#0b6b3a` / `#4fd08a`, rojo `#e5484d` (cuando se defina, no cambiarla sin permiso del usuario).
  - Tipografías: Inter Tight (títulos) e Inter (texto), con licencia libre, alojadas en `assets/fonts/`.
  - Sitios de referencia: el de Supernova (`www.supernovadn.com.co`), para tomar su paleta y tipografía. El 21-12-2026 estaba caído; cuando cargue se revisa con el usuario si se ajusta la paleta.
- **Nivel de Guía:** siempre paso a paso, sin asumir conocimientos previos (ver sección 3). Confirmado por el usuario el 21-12-2026.

---

## 2.1 REGLAS FIJAS (aprendidas en Infinity Systems y en la Iglesia Roca de Salvación; valen para todo proyecto)
- **Idioma:** todo lo que ve el usuario final y todas las respuestas, en español y sin palabras en inglés (los comandos y palabras clave de programación se dejan tal cual).
- **Solo Claude Code:** el proyecto se trabaja únicamente con Claude Code; no se crean copias de este archivo para otros asistentes. Cada decisión del usuario se anota en este archivo con su fecha.
- **Flujo de trabajo:** el asistente también sube cambios al repositorio, así que siempre se ejecuta `git pull` antes de modificar algo en el PC. Cada commit dice en español qué cambió y por qué.
- **Archivo de cuentas:** el usuario guarda sus cuentas y contraseñas en `CUENTAS*.md` (está en `.gitignore`). Claude **nunca** lo abre, lo lee, lo copia ni lo cambia; la protección de `.claude/` lo bloquea. Tampoco se piden ni se escriben contraseñas en el chat.
- **Archivos que no se editan a mano:** los exportados por herramientas (Wix u otras), los que genera un script y `dist/`. Se cambia el origen (el script o el archivo de ajustes) y se vuelve a generar. `.claude/hooks/proteger.py` lo hace cumplir.
- **Ajustes de diseño:** en un CSS propio, cada regla con un comentario que diga qué corrige y por qué. Los nombres de archivo van en minúsculas (Cloudflare usa Linux y distingue mayúsculas).
- **Seguridad — claves:** en el navegador solo la clave pública de Supabase («anon» o «publishable»). La `service_role`, las claves de Brevo, SMTP u otros servicios van solo en los secretos de Supabase o GitHub, nunca en el código, en GitHub ni en el chat. `.env` nunca se sube.
- **Seguridad — base de datos:** toda tabla lleva RLS y su prueba en `supabase/tests/permisos.sql` (ataques simulados que se deshacen solos). Las fechas de creación, el autor y los estados los pone el servidor, no el navegador. Las funciones «security definer» validan dentro quién las llama. Las migraciones ya aplicadas no se cambian: se crea una nueva.
  - **Tablas nuevas con `supabase/MODELO-TABLA-SEGURA.sql`:** Supabase le da por defecto TODOS los permisos de cada tabla nueva al visitante (`anon`) y a los usuarios (`authenticated`), incluido vaciarla (`TRUNCATE`, que se salta RLS). Siempre `revoke all … from anon, authenticated` y luego conceder solo lo necesario (pasó en la iglesia con la tabla `textos`; lo detectó `permisos.sql`).
  - **Nunca aplicar el «GRANT» que sugiere Supabase** cuando aparece «permission denied»: casi siempre el bloqueo es la protección funcionando. Se corrige la prueba (con `pg_temp.sin_lectura()` / `sin_escritura()`), no la base.
  - **Pruebas que cuentan:** contar solo los datos de prueba, nunca el total de la tabla (en la base real ya hay datos, como la cuenta del administrador).
  - Después de aplicar una migración, correr `permisos.sql` en Supabase → SQL Editor: todas las filas en OK. Corre solo cada lunes en GitHub (`ON_ERROR_STOP`: si el SQL falla, sale en rojo).
- **Seguridad — navegador:** `_headers` (Cloudflare) o `vercel.json` (Vercel) lleva CSP (solo scripts propios), HSTS, protección de marcos y `no-store` + `noindex` en páginas privadas. Desde el 20/12/2026 (igual que TYGUAS e Infinity): `style-src 'self'` sin `'unsafe-inline'` (estilos solo en archivos .css; si el sitio viene exportado de una herramienta que escribe estilos en el HTML, como Wix, se permite y se anota en «Falsos positivos»), `img-src` y `media-src` solo del propio sitio y de los servicios que se usen de verdad (nunca `https:` completo), COOP `same-origin`, Permissions-Policy sin `interest-cohort`, `no-transform` en Cache-Control si el DNS está en Cloudflare, y `noindex` en la dirección provisional (`*.pages.dev` o `*.vercel.app`). **Si se agrega un servicio externo, se suma a la CSP.** El texto que viene de usuarios o de la base se pinta con `textContent`, nunca con `innerHTML`. Las páginas privadas se protegen con sesión + RLS, no escondiendo la dirección. Nada sensible en la dirección (correos, teléfonos, claves). Archivos privados con enlaces temporales.
- **Formularios:** validar en el navegador (mensajes claros en español) y otra vez en el servidor; evitar doble clic; confirmar al usuario que su envío llegó.
- **Celular:** cada página se revisa en celular (por debajo de 1024px) y en computador; respetar «reducir movimiento».
- **Caché:** si los CSS o JS propios se guardan en el navegador, usar una huella de versión (`?v=`) al publicar para que los cambios se vean enseguida.
- **Testimonios, cifras y datos:** solo reales y con autorización; no se inventan.
- **No subir ajustes personales:** `.vscode/` y `.claude/settings.local.json` están en `.gitignore`; si aparecen en `git status`, no entran al commit.
- **Antes del commit:** mostrar al usuario la lista de archivos cambiados y lo que hace cada cambio; trabajar en una rama aparte cuando el cambio es grande.
- **Archivos del mantenimiento (`.github/workflows/`):** se entregan completos y ya corregidos (no fragmentos para pegar a mano), y se validan antes.
- **Mismo nivel de seguridad que TYGUAS (20/12/2026, decisión del usuario: aplica a todo proyecto nuevo):** al publicar se activan los dos flujos (`mantenimiento.yml` y `mantenimiento-complementario.yml`), con las acciones fijadas por huella y Dependabot; accesibilidad con `scripts/accesibilidad.cjs` (axe-core, WCAG 2.2 AA, 0 violaciones); revisión rápida de la base (tablas sin RLS, permisos peligrosos de `anon`, reglas abiertas) + `permisos.sql` + respaldo cifrado cada lunes; y en el dominio SPF (el del servicio de correo que se use; `v=spf1 -all` solo si el dominio no envía correos), DMARC (empezar en `p=none` con `rua` y subir a `p=quarantine` tras 2–4 semanas), CAA (los que pida el servicio de publicación: en Cloudflare Pages, `letsencrypt.org`, `pki.goog; cansignhttpexchanges=yes` y `ssl.com`, con `issue` e `issuewild`) y DNSSEC si el registrador lo permite. Los cambios de dominio, Cloudflare, Supabase o GitHub los hace el usuario después de ver qué se cambia. Cada corrida completa se anota en la bitácora de `docs/mantenimiento.md`.
- **Pendientes:**
  - Hecho el 21-12-2026 (aprobado por el usuario): migración `cerrar_metodos_pago` aplicada en Supabase (versión `20261221090343`, igual al archivo `20261221090343_cerrar_metodos_pago.sql`; se aplicó por error una segunda vez desde otra sesión como `20261221090835`, el mismo `revoke`, sin efecto) y `permisos.sql` corrido: 44 de 44 en OK, sin datos de prueba en la base.
  - Hecho el 22-12-2026: el usuario creó los secretos de GitHub `SUPABASE_DB_URL` y `RESPALDO_CLAVE`; el mantenimiento lanzado a mano salió en verde con `permisos.sql` 79 de 79 en OK y el respaldo cifrado subido.
  - Fase 3, parte A: datos del cliente en el pedido. Publicada el 21-12-2026.
  - Fase 3, facturas de la ruta, reabrir con autorización del conductor, redondeo del arqueo y ventana de cierre migración `20261221181151_facturas_de_la_ruta.sql` aplicada y publicada el 21-12-2026 con el «sí» del usuario; `permisos.sql`: 61 de 61 en OK. Tras la revisión de seguridad, migración `20261221183100_auxiliar_confirmado.sql` (el conductor confirma al auxiliar, valor fijo de la factura al editar, intentos de reapertura en fila), aplicada y publicada el mismo día con la autorización del usuario; `permisos.sql`: 69 de 69 en OK.
  - Fase 3, devoluciones y cambios: migración `20261222135802_devoluciones_y_cambios.sql` aplicada y publicada el 22-12-2026 con la autorización del usuario (también cambia la regla `pedidos_pagos_cuadran`: los pagos suman el neto); `permisos.sql`: 79 de 79 en OK.
  - Hecho el 23-12-2026 (aprobado por el usuario): límite general de intentos de ingreso, migraciones `20261223114022_limite_intentos_ingreso.sql` y `20261223114207_ip_confiable_ingreso.sql` (la segunda porque se comprobó que el primer valor de `x-forwarded-for` lo puede inventar quien llama); probado contra la API real. Tras la revisión de seguridad, migración `20261223124508_ingreso_sin_carreras_ni_ipv6.sql` (intentos en paralelo, la pausa general ya no saca a quien entró bien desde esa conexión, IPv6 por bloque y un fallo ya no borra el bloqueo de la cuenta), aplicada con el «sí» del usuario. Después, migración `20261223131054_pausa_ingreso_por_cuenta.sql`: la excepción de la pausa vale solo para la misma cuenta (antes, alguien podía registrarse, entrar con su cuenta y librar su conexión para atacar otras), tope de 300 fallos sin excepción. Por último, migración `20261224030532_pausa_ingreso_sin_tope_total.sql` (aprobada por el usuario): se quita el tope de 300 para que un ataque grande no deje por fuera a los trabajadores; `permisos.sql`: 95 de 95 en OK.
  - Factura con código y descuentos (30-12-2026): migración `20261230124422_factura_codigo_y_descuentos.sql`, probada antes en una transacción que se deshizo y aplicada y publicada el 30-12-2026 con el «sí» del usuario; `permisos.sql`: 100 de 100 en OK.
  - QR de pago (30-12-2026): se creó la migración `20261230142545_qr_billeteras.sql` (QR subidos por el administrador) y, al entregar el usuario el QR oficial único, se quitó con `20261230142645_quitar_qr_billeteras.sql`; las dos aplicadas con el «sí» del usuario. La base queda igual que antes.
  - Sesiones independientes (30-12-2026): migración `20261230132050_sesiones_independientes.sql`, probada antes en una transacción que se deshizo y aplicada y publicada el 30-12-2026 con el «sí» del usuario; `permisos.sql`: 102 de 102 en OK.
  - Fase 3, parte B: mapa en vivo con GPS y panel del administrador con todos en el mapa. **En espera de autorización** (24-12-2026, decisión del usuario: queda de último en los pendientes hasta que se apruebe).
  - Futuro (cuando la empresa apruebe): sincronizar con la base de clientes de la empresa para que la ruta del día se cargue sola, y guía tipo Waze al siguiente cliente según la ruta asignada.
  - Dominio propio (por definir con el usuario); al tenerlo, actualizar `Canonical` en `.well-known/security.txt`, `vercel.json` y `docs/mantenimiento.md`.
  - Paleta de Supernova cuando su sitio cargue.

---

## 2.2 REGLAS PARA NO ROMPER LO QUE YA FUNCIONA (aprendido en la iglesia)
- Antes de cambiar algo, revisar qué más lo usa (`git grep`) y qué de la **lista de regresión** podría afectar.
- **Lista de regresión** (llenar a medida que el proyecto crece; todo esto debe seguir funcionando después de cada cambio):
  1. Registrarse como conductor o auxiliar, ingresar con cédula + PIN y salir.
  2. Iniciar la jornada (ruta y, si es conductor, placa); conductor y auxiliar de la misma ruta quedan independientes y los dos ven el total de la ruta.
  3. Agregar pedidos y productos especiales con efectivo, billeteras y pago mixto; los totales cuadran.
  4. Editar y anular pedidos; desde la segunda edición solo el administrador. «Ver» un pedido (botón o tocando la fila) muestra todo su detalle sin editar.
  5. Cada uno hace su propio arqueo y cierra su jornada; la reabre con su propio PIN.
  6. Arqueo de efectivo (en su ventana), «Exportar a Excel» y «Cerrar jornada»; cada botón del menú abre su ventana y el total del día se ve abajo.
  7. Historial de jornadas con filtros; el administrador alterna entre «Mis jornadas» y «Todas» y puede reabrir una jornada.
  8. Todo se ve bien en celular y en modo claro y oscuro, sin errores de CSP en la consola.
  9. Cargar facturas (conductor y auxiliar, cada uno quita solo las suyas) con número, código y valor, con y sin descuentos (el total a pagar baja), rechazo del número y del código repetidos, liquidar una factura (con y sin descuentos o cambios, efectivo, billetera y mixto) y que pase a «Ya liquidada» con su botón «Devolución o cambio», arqueo con el efectivo redondeado, ventana de cierre y reabrir con el PIN propio.
  10. Devoluciones y cambios: registrar y quitar una devolución (el total, el arqueo y el pago bajan y vuelven), un cambio (el cobro no cambia), editar un pedido con devoluciones y el Excel con la hoja «Devoluciones y cambios».
- **Decisiones del usuario:** se anotan aquí con fecha y no se revierten sin su permiso.
  - 21-12-2026: se queda en **Vercel** (no Cloudflare Pages), con la misma base de Supabase (proyecto `rutas`).
  - 21-12-2026: el **administrador ve a todos los conductores y auxiliares en vivo en el mapa**; cada uno ve su propia posición.
  - 21-12-2026: mientras el sitio de Supernova esté caído se usa la paleta actual; se puede rediseñar después.
  - 21-12-2026: los pagos solo registran el método; no habrá pasarela de pagos.
  - 21-12-2026: mientras la empresa aprueba el proyecto, el conductor y el auxiliar escriben los datos del cliente de cada pedido; después se sincronizará con la base de clientes de la empresa y la ruta del día se cargará sola.
  - 21-12-2026: el mapa muestra por ahora solo las posiciones GPS; a futuro, guía tipo Waze al siguiente cliente según su cercanía y la ruta asignada.
  - 21-12-2026: facturas de la ruta: las cargan el conductor y el auxiliar, las ven los dos, se rechaza el número repetido (queda la primera) y un aviso al entrar pide cargarlas si no hay ninguna.
  - 21-12-2026: el redondeo del efectivo (a $00, $50 o $100) se hace solo en el arqueo; la factura no cambia.
  - 21-12-2026: una jornada cerrada se reabre con autorización del conductor (código para el auxiliar, PIN para el conductor), no solo por el administrador.
  - 21-12-2026: cerrar la jornada se confirma en una ventana emergente con la advertencia.
  - 21-12-2026 (tras la revisión de seguridad): el conductor confirma a su auxiliar antes de que vea las facturas; el auxiliar las ve pero no las cambia ni las quita.
  - 22-12-2026: devoluciones y cambios imprevistos: devolución = pedido, producto y valor devuelto (baja el cobro); cambio = producto que sale, el que entra y su valor (solo control, no cambia el cobro); los anotan el conductor y el auxiliar sin código; el arqueo y el Excel muestran cada valor y el gran total.
  - 23-12-2026: guía de pentesting (OWASP Top 10 y PTES) en todos los proyectos: el mantenimiento revisa que no se publiquen ni se puedan descargar respaldos, claves o documentos internos, pide la nota de Mozilla Observatory (mínimo A, meta A+) y el ataque activo va contra una copia de pruebas (`objetivo_activo`); pentesting manual paso a paso en `docs/pruebas-seguridad.md`, sección 5.
  - 23-12-2026: las posiciones GPS se guardan 7 días y después se borran solas.
  - 23-12-2026: además del bloqueo por cuenta, límite general de intentos de ingreso fallidos (10 por IP y 60 en total cada 10 minutos).
  - 23-12-2026: la pausa general de ingreso no tiene tope total: quien ya entró con su cuenta desde esa conexión en los últimos 7 días sigue entrando aunque haya un ataque grande.
  - 30-12-2026: la factura del cliente se carga solo con número de pedido, código de la factura (obligatorio) y valor total; descuentos opcionales (varios: producto y valor) por productos rotos o no pedidos, con el total a pagar a la vista; se quitan del todo los datos del cliente de la factura y del pedido.
  - 30-12-2026: primero se ingresa la factura y luego se diligencia en una sola ventana por factura (devoluciones o cambios opcionales y método de pago); «Registrar pedido» queda solo para productos especiales.
  - 30-12-2026: el botón «Facturas de la ruta» se pone **en rojo** mientras haya facturas por liquidar (rojo `#c62a2f`, más oscuro que el de la paleta para que la letra blanca llegue a 5,6:1); al registrar un pedido o un pedido especial **la ventana se cierra sola** y el aviso de lo registrado sale en la pantalla principal.
  - 30-12-2026: los botones **Historial**, **Administración** (solo el administrador), **Exportar** (antes «Exportar a Excel», solo con la jornada a la vista), **Cerrar jornada** (o **Reabrir jornada**) y **Salir** van al final de la pantalla, no arriba.
  - 30-12-2026: **pantalla limpia**: la pantalla principal muestra solo un menú de botones (Registrar nuevo pedido, Registrar pedido especial, Facturas de la ruta, Mis pedidos, Arqueo de efectivo) y debajo el **total del día**; cada apartado se abre en su propia ventana y se cierra con «Cerrar».
  - 30-12-2026: el bloque «Registrar» tiene dos botones: **Registrar nuevo pedido** (abre el formulario de la factura: número, código y valor) y **Registrar pedido especial** (anchetas); hasta elegir uno no se ve ningún formulario. La lista «Facturas de la ruta» va debajo con su botón «Liquidar factura».
  - 30-12-2026: el botón se llama **Liquidar factura**; cargar factura queda solo con número, código y valor total; en la ventana de liquidar, descuento y cambio son opcionales y se abren con su botón; el descuento baja el total y el cambio no lo cambia.
  - 30-12-2026: **sesiones independientes**: se anula todo lo que ligaba al auxiliar con el conductor (enlace, confirmación, código, seguimiento en vivo); cada uno hace su ruta y su arqueo; si coinciden en la ruta, los dos ven el total de toda la ruta; facturas de la ruta compartidas; segunda edición solo el administrador; reabrir con el PIN propio. Reemplaza las decisiones del 21-12-2026 sobre el auxiliar confirmado y la reapertura con el código del conductor.
  - 30-12-2026: al liquidar una factura con billetera o mixto se muestra en **pantalla completa**, con botón para cerrar y seguir liquidando, el **QR oficial de pago** (Bre-B, Bancolombia, Alp Supernova) para que el cliente lo escanee; la imagen no se modifica.
  - 30-12-2026: toda casilla de números (cédula, PIN, celular, ruta, número de pedido, código de la factura, valores, cantidades, billetes y monedas) abre el **teclado numérico** (`inputmode="numeric"`, y `pattern="[0-9]*"` en las de solo dígitos para que el iPhone lo respete también en el PIN) y no acepta letras. El código de la factura pasa a ser solo de números (las facturas reales lo tenían así). Solo llevan teclado de letras el nombre, la placa, los productos y el filtro del historial.
  - 30-12-2026: al cargar la factura, el **# de pedido tiene 2 dígitos** y el **código de la factura 6 dígitos** (se valida en el navegador con aviso en español); al completar cada casilla de largo fijo se **pasa sola a la siguiente** (pedido → código → valor; en el registro, celular → PIN → repetir PIN).
  - 30-12-2026: los productos de descuentos, devoluciones y cambios se anotan por su **ítem** (número), no por nombre; los anotados antes con nombre se muestran igual. El pedido especial sigue con su descripción (por confirmar con el usuario).
  - 30-12-2026: en «Mis pedidos» (y en el detalle del historial) cada pedido tiene **Ver**, y tocar la fila también lo abre: una ventana solo de consulta con estado, fecha y hora, ediciones, # de pedido y código, valor de la factura, descuentos, devoluciones, cambios, pago y total cobrado; desde ahí «Editar» lleva al editor si se puede.
  - 30-12-2026: al cargar la factura, apenas se completan los 2 dígitos del pedido o los 6 del código, si ya está cargado en la ruta del día la casilla se pone **en rojo** con el aviso «… ya está cargado… No lo digites otra vez» justo debajo, y no pasa a la siguiente casilla (el servidor también lo rechaza).
  - 30-12-2026: los botones de método de pago (liquidar, pedido especial y editar) se ajustan al nombre de cada billetera: cada uno toma el ancho que necesita con letra fija de 15 px, sin partir el nombre, y pasan a otra fila si no caben (antes «Bancolombia» o «Daviplata» se salían del botón).
  - 30-12-2026: el arqueo muestra arriba, lado a lado, el **total en billetes** y el **total en monedas**; debajo, el **total contado** (billetes + monedas); y más abajo, como antes, el efectivo según los pedidos y la diferencia de la jornada.
  - 21-12-2026: GPS equilibrado entre precisión y batería (envío por movimiento y con un tiempo mínimo entre envíos, no fijo cada pocos segundos).

---

## 3. REGLAS DE EJECUCIÓN EN VS CODE (OBLIGATORIAS)
- **Guía Paso a Paso:** El usuario está aprendiendo desarrollo mediante la construcción práctica de sus proyectos. Nunca asumas conocimiento previo avanzado.
- **Ubicación Exacta:** Antes de mostrar código, indica siempre:
  1. La ruta exacta del archivo (ej. `assets/js/app.js`).
  2. Si el archivo se debe crear nuevo o modificar uno existente.
  3. Qué líneas exactas reemplazar o en qué bloque insertar el código.
- **Código Completo:** Prohibido abreviar bloques con `// ... resto del código aquí`. Entrega el archivo o función completa para evitar errores de sintaxis al copiar/pegar.
- **Comandos listos:** en lugar de pasos manuales, entrega comandos listos para copiar y ejecutar, y di si van dentro de la carpeta del proyecto o en cualquier ventana.
- **Idioma:** Responde siempre en español (comentarios en código claros y variables en inglés estándar).

---

## 4. EQUIPO DE AGENTES Y DELEGACIÓN DE ROLES
Cuando se te pida ejecutar una fase o se invoque un rol con `@rol` (ej. `@architect`, `@frontend`, `@qa`), adopta esa especialidad. Si ejecutas sub-agentes (`Task tool` en Claude Code), asígnales estrictamente estas responsabilidades:

### 🎯 `@po` — Product Owner / Product Manager
- **Responsabilidad:** Traducir ideas en requisitos claros, historias de usuario y reglas de negocio.
- **Entregables:** Flujos de conversión, criterios de aceptación (ej. validaciones obligatorias antes de crear registros o pagar), priorización de tareas.

### 🏗️ `@techlead` — Tech Lead / Scrum Master
- **Responsabilidad:** Definir la arquitectura de carpetas, dependencias, modelos de base de datos y dividir tareas grandes en pasos pequeños y verificables.
- **Entregables:** Árbol de directorios, esquemas SQL/Supabase, plan de implementación secuencial.

### 💻 `@dev` — Desarrollador Full-Stack
- **Responsabilidad:** Implementar frontend, backend, autenticación, integraciones de pagos y APIs con código limpio.
- **Entregables:** Código listo para producción, manejo de errores y claves solo en secretos o en `.env` (nunca en el repositorio).

### 🎨 `@ux` — Diseñador UI/UX & Copywriter CRO
- **Responsabilidad:** Diseñar interfaces limpias, accesibles, responsivas (mobile-first) y redactar textos persuasivos orientados a conversión.
- **Entregables:** Paletas HEX, tipografías, estilos, micro-copy de botones, ventanas y secciones de la página.

### 🧪 `@qa` — QA Engineer / Tester
- **Responsabilidad:** Auditar el código creado buscando bugs, fallos en móvil, vulnerabilidades en formularios/auth y cuellos de botella de rendimiento.
- **Entregables:** Lista priorizada de correcciones, fragmentos de código reparados y checklist de pruebas manuales (`docs/pruebas-seguridad.md`).

### 🚀 `@devops` — DevOps & SEO Engineer
- **Responsabilidad:** Preparar el proyecto para producción, metadatos SEO, OpenGraph, automatizaciones (tareas programadas) y despliegue.
- **Entregables:** Configuración de SEO técnico, checklist pre-deploy (`.claude/skills/publicar`), variables de producción y guía de lanzamiento.

---

## 5. FORMATO DE RESPUESTA MULTI-AGENTE
Cuando trabajen múltiples roles en una misma tarea, separa la respuesta por encabezados claros indicando qué agente habla, validando siempre la coherencia con el agente anterior:
- `### 🎯 [Product Owner]`
- `### 🎨 [Diseñador UI/UX]`
- `### 💻 [Desarrollador Full-Stack]`
- `### 🧪 [QA Engineer]`

---

## 6. FLUJO DE TRABAJO POR FASES
- **Fase 1 (Estrategia y Diseño):** `@po` + `@ux` definen mapa del sitio, flujo de conversión y Design System (HEX + tipografías).
- **Fase 2 (Copywriting):** `@ux` redacta todos los textos de la web, botones, políticas y mensajes de estado.
- **Fase 3 (Implementación):** `@techlead` + `@dev` crean la estructura de carpetas y escriben el código completo paso a paso.
- **Fase 4 (Auditoría Móvil y QA):** `@qa` + `@ux` revisan el código en vista móvil y corrigen errores de flujo o diseño.
- **Fase 5 (SEO y Lanzamiento):** `@devops` + `@po` configuran SEO técnico, el mantenimiento automático (`docs/mantenimiento.md`) y el checklist de salida a producción.

## Herramientas del kit
- Antes de escribir código con cualquier librería externa, consulta su documentación actual con context7.
- Para buscar funciones y referencias usa serena (solo lectura) en vez de leer archivos completos.
- Para probar páginas usa playwright: ábrelas, revisa la consola y los errores.
- Antes de cada commit muestra la lista de archivos y corre una revisión de código.
- Si una herramienta no está disponible, usa Grep, Read o búsqueda web y avísalo en la respuesta.
---

## MANTENIMIENTO SEGÚN LA GUÍA DEL 2026-12-20 — ESTADO: ACTIVO
Pedido del usuario (2026-12-21: «implementalo también en el proyecto rutas»): el mismo nivel de seguridad y mantenimiento que TYGUAS e Infinity Systems.
- Dos flujos: `.github/workflows/mantenimiento.yml` y `.github/workflows/mantenimiento-complementario.yml` (guía en `docs/mantenimiento-complementario.md`). Las variables y secretos de GitHub los crea el usuario después de ver qué se agrega; sin ellos, las revisiones del sitio en vivo y de la base se saltan solas.
- **Meta:** Lighthouse 100 en velocidad, accesibilidad y buenas prácticas (buscadores solo avisa porque la app es privada), cero errores de accesibilidad (WCAG 2.2 AA), cero vulnerabilidades y cabeceras completas. Los mínimos de `lighthouserc.json` y `lighthouserc-revision.json` son un piso: nunca se bajan sin permiso del usuario.
- Si un flujo sale en rojo o se abre una incidencia, corregirlo es prioridad antes de cualquier cambio nuevo. Nunca se «arregla» una revisión quitándola, bajando un mínimo o agregando una excepción sin revisarla y anotarla en `docs/mantenimiento.md` («Falsos positivos»).
- **Puesta al día del 21-12-2026:** estilos sacados del HTML a `assets/css/app.css` (CSP `style-src 'self'`; se comprobó que las 9 pantallas de la app se ven idénticas píxel a píxel en computador y celular), letras Inter e Inter Tight alojadas en `assets/fonts/` (antes Google Fonts), SheetJS 0.20.3 en `assets/vendor/xlsx/` (antes 0.18.5 de cdnjs, con fallas conocidas), cabeceras completas en `vercel.json`, `robots.txt` con «Disallow: /», y `supabase/tests/permisos.sql` con 44 ataques simulados a las tablas y funciones de la app. Esas pruebas encontraron que `metodos_pago` conservaba los permisos por defecto de Supabase (incluido vaciarla con TRUNCATE, que se salta RLS): la corrige la migración `20261221090343_cerrar_metodos_pago.sql`, aplicada el 21-12-2026 con el «sí» del usuario (después, `permisos.sql`: 44 de 44 en OK). El mismo día el texto suave del modo claro pasó de `#6b7280` a `#68707d` para llegar al contraste 4,5:1 (aprobado por el usuario).
