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
6. Sincroniza `AGENTS.md` (sección 2.1, «Sincronizar AGENTS.md») y muéstrame la lista de archivos cambiados **antes** del commit.

---

## 2. CONTEXTO DEL PROYECTO ACTUAL
- **Nombre del Proyecto:** [PENDIENTE DE CONFIGURAR]
- **Propósito:** [PENDIENTE DE CONFIGURAR]
- **Público:** [PENDIENTE DE CONFIGURAR]
- **Dominio:** [PENDIENTE DE CONFIGURAR]
- **Repositorio:** [PENDIENTE DE CONFIGURAR] (GitHub, rama `main` = producción)
- **Stack:** [PENDIENTE DE CONFIGURAR]
  - Base de la plantilla (cambiar si se eligió otro stack): páginas HTML/CSS estáticas + JavaScript propio en `public/js/`, estilos en `public/css/`; publicación en Cloudflare Pages (cada envío a `main` se publica solo; comando `bash scripts/build-site.sh`, salida `dist`); base de datos y cuentas en Supabase; correos con Brevo.
  - **Mantenimiento automático** (`.github/workflows/mantenimiento.yml`, guía en `docs/mantenimiento.md`): en cada envío a `main` revisa el HTML compilado, enlaces, pruebas de Python, seguridad del código (Semgrep), claves filtradas (Gitleaks) y librerías (Retire.js); cada lunes y a mano, además, el sitio en vivo (Lighthouse con mínimos en `lighthouserc.json`, cabeceras, TLS, OWASP ZAP), `supabase/tests/permisos.sql` contra la base real y un respaldo cifrado. El ataque activo de ZAP solo corre a mano. Necesita en GitHub las variables `SITIO_URL`, `DOMINIO_RAIZ` y `PAGINAS_PRIVADAS`, y los secretos `SUPABASE_DB_URL` (cadena «Session pooler») y `RESPALDO_CLAVE`.
- **Reglas de Negocio Críticas:** [PENDIENTE DE CONFIGURAR]
  - Acción principal (CTA) del visitante: [PENDIENTE DE CONFIGURAR]
- **Estilo Visual:**
  - Paleta: [PENDIENTE DE CONFIGURAR] (cuando se defina, no cambiarla sin permiso del usuario).
  - Tipografías: [PENDIENTE DE CONFIGURAR] (con licencia libre, alojadas en el propio sitio).
  - Sitios de referencia: [PENDIENTE DE CONFIGURAR]
- **Nivel de Guía:** [PENDIENTE DE CONFIGURAR] (por defecto: paso a paso, sin asumir conocimientos previos; ver sección 3).

---

## 2.1 REGLAS FIJAS (aprendidas en Infinity Systems y en la Iglesia Roca de Salvación; valen para todo proyecto)
- **Idioma:** todo lo que ve el usuario final y todas las respuestas, en español y sin palabras en inglés (los comandos y palabras clave de programación se dejan tal cual).
- **Sincronizar AGENTS.md:** `AGENTS.md` es copia de este archivo para Codex. Después de cada cambio aquí, ejecutar `bash scripts/sincronizar-agentes.sh` (o `powershell -File scripts/sincronizar-agentes.ps1` en Windows). Cada decisión del usuario se anota en este archivo con su fecha.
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
- **Pendientes:** [PENDIENTE DE CONFIGURAR]

---

## 2.2 REGLAS PARA NO ROMPER LO QUE YA FUNCIONA (aprendido en la iglesia)
- Antes de cambiar algo, revisar qué más lo usa (`git grep`) y qué de la **lista de regresión** podría afectar.
- **Lista de regresión** (llenar a medida que el proyecto crece; todo esto debe seguir funcionando después de cada cambio): [PENDIENTE DE CONFIGURAR] (ejemplos: el menú abre en celular, los formularios envían y confirman, el inicio de sesión, el panel, los datos en vivo).
- **Decisiones del usuario:** se anotan aquí con fecha y no se revierten sin su permiso.

---

## 3. REGLAS DE EJECUCIÓN EN VS CODE (OBLIGATORIAS)
- **Guía Paso a Paso:** El usuario está aprendiendo desarrollo mediante la construcción práctica de sus proyectos. Nunca asumas conocimiento previo avanzado.
- **Ubicación Exacta:** Antes de mostrar código, indica siempre:
  1. La ruta exacta del archivo (ej. `public/js/app.js`).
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

## MANTENIMIENTO SEGÚN LA GUÍA DEL 2026-12-20 — ESTADO: PENDIENTE (el sitio aún no está publicado)
Pedido del usuario (2026-12-20): mientras el sitio no esté publicado con su dirección definitiva, el mantenimiento nuevo queda **pendiente** y **siempre se le pregunta antes de aplicarlo o ejecutarlo**.
- Lo preparado está en la carpeta `mantenimiento-pendiente/` (flujo `mantenimiento-complementario.yml` y su guía). **No lo actives, no lo copies a `.github/`, no crees variables ni secretos de GitHub y no ejecutes pruebas contra un sitio en vivo sin preguntarle antes al usuario y esperar su «sí».**
- Cuando el usuario diga que el sitio se publica (o al terminar la fase de lanzamiento), pregúntale: «¿Activo el mantenimiento completo?». Con su «sí»: mover `mantenimiento-pendiente/mantenimiento-complementario.yml` a `.github/workflows/`, la guía a `docs/mantenimiento-complementario.md`, configurar lo de su sección 2, cambiar el título de esta sección a «ESTADO: ACTIVO» y correr todo una vez para dejarlo en verde.
- Mientras tanto, al construir el sitio sí se siguen las metas de la guía (Lighthouse 100, WCAG 2.2 AA, título, descripción y canónica en cada página, Ley 1581 si hay formularios), porque son más fáciles de cumplir desde el principio.
- Cambios a este archivo: sincronizar `AGENTS.md` si el proyecto lo tiene.
