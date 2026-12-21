# Plantilla de proyectos (Infinity Systems + Iglesia Roca de Salvación)

Estructura base para cualquier proyecto, con las mismas reglas, protecciones, pruebas de
seguridad y mantenimiento que ya funcionan en Infinity Systems y en la Iglesia Roca de Salvación.
**No se edita aquí para un proyecto:** se copia a la carpeta del proyecto y allí se adapta.

## Qué trae

| Archivo o carpeta | Qué hace |
|---|---|
| `CLAUDE.md` | Reglas para Claude Code: agentes, fases, guía paso a paso, reglas fijas de seguridad (2.1) y para no romper lo que funciona (2.2). La sección 2 está «[PENDIENTE DE CONFIGURAR]»: por eso Claude empieza haciendo las 6 preguntas |
| `AGENTS.md` | Copia de `CLAUDE.md` para Codex (se regenera con `scripts/sincronizar-agentes`) |
| `.claude/settings.json` + `.claude/hooks/proteger.py` | Claude no puede **ni leer ni cambiar** `.env` ni `CUENTAS*.md` (tu archivo de contraseñas); no puede editar a mano `dist/`, `build/` ni las migraciones ya existentes; y se le agregan los archivos propios de cada proyecto |
| `.claude/arquitectura.md` | Resumen del proyecto (se llena al adaptar) |
| `.claude/skills/` | `/revision-codigo`, `/reorganizar` y `/publicar` |
| `.github/workflows/mantenimiento.yml` | En cada cambio: HTML, enlaces, Python, Semgrep, Gitleaks, Retire.js y `npm audit`. Los lunes: Lighthouse, cabeceras, TLS, ZAP, la base de datos (RLS + `permisos.sql`) y un respaldo cifrado. Sirve para HTML estático y para Vite/npm sin cambiar nada |
| `.github/dependabot.yml` | Propone cada mes versiones nuevas de las acciones de GitHub (espera 7 días antes de proponer una recién publicada) |
| `.gitleaks.toml`, `.htmlvalidate.json`, `lighthouserc.json`, `.zap/reglas.tsv` | Configuración de esas revisiones |
| `_headers` | Seguridad del navegador en Cloudflare Pages (CSP, HSTS, marcos, páginas privadas) |
| `opcional/vercel.json` | Lo mismo para Vercel (se mueve a la raíz y se borra `_headers`) |
| `robots.txt`, `.well-known/security.txt` | Buscadores y contacto para reportar fallas de seguridad |
| `.gitignore`, `.env.example` | Lo que nunca se sube (`.env`, `CUENTAS*.md`, `.vscode/`…) y el modelo de variables |
| `scripts/build-site.sh` | Arma `dist/` en sitios HTML sin `package.json` |
| `scripts/sincronizar-agentes.sh` / `.ps1` | Copia `CLAUDE.md` en `AGENTS.md` |
| `scripts/accesibilidad.cjs` | Revisión de accesibilidad (axe-core, WCAG 2.2 AA, celular y computador) que usa el flujo complementario |
| `mantenimiento-pendiente/` | Flujo complementario (accesibilidad, buscadores, dominio, vigilancia diaria) y su guía, listos para activar cuando el sitio se publique (instrucciones adentro). Con los dos flujos el proyecto queda al nivel de seguridad de TYGUAS e Infinity Systems |
| `supabase/MODELO-TABLA-SEGURA.sql` | Modelo para crear tablas sin dejar puertas abiertas (`revoke all` primero) |
| `supabase/tests/permisos.sql` | Ataques simulados a la base: 5 reglas generales, funciones para probar «puede / no puede» sin que el script se detenga y un ejemplo completo. Se deshace solo |
| `supabase/LEEME.md` | Cómo aplicar migraciones y qué hacer si una prueba falla |
| `docs/mantenimiento.md`, `docs/pruebas-seguridad.md` | Guías de mantenimiento y pruebas manuales |
| `public/`, `tests/`, `supabase/migrations/` | Carpetas vacías listas para usar |

## A. Proyecto nuevo, desde cero

En PowerShell (cambia `MI-PROYECTO` por el nombre de la carpeta):

```powershell
robocopy H:\PROYECTOS\plantilla H:\PROYECTOS\MI-PROYECTO /E
cd H:\PROYECTOS\MI-PROYECTO
git init -b main
code .
```

`robocopy` copia todo, también las carpetas que empiezan con punto (`.claude`, `.github`…).

En la terminal de VS Code abre Claude Code (`claude`) y escribe:

```
Adapta la plantilla a este proyecto
```

Claude hará las 6 preguntas y con tus respuestas llenará todos los `[PENDIENTE DE CONFIGURAR]`.

## B. Proyecto que ya existe (avanzado)

Copia **solo lo que le falta, sin pisar nada** (`/XC /XN /XO` = no sobrescribir archivos que ya existen), en una rama aparte:

```powershell
cd H:\PROYECTOS\MI-PROYECTO
git pull
git checkout -b plantilla
robocopy H:\PROYECTOS\plantilla H:\PROYECTOS\MI-PROYECTO /E /XC /XN /XO
git status
```

Si `robocopy` termina con «1» o «3», no es error: significa que copió archivos.

Si el proyecto ya tiene su propio mantenimiento (como la iglesia), copia solo las piezas que faltan en vez del comando anterior:

```powershell
robocopy H:\PROYECTOS\plantilla\.claude H:\PROYECTOS\MI-PROYECTO\.claude /E /XC /XN /XO
robocopy H:\PROYECTOS\plantilla\supabase\tests H:\PROYECTOS\MI-PROYECTO\supabase\tests permisos.sql /XC /XN /XO
robocopy H:\PROYECTOS\plantilla\supabase H:\PROYECTOS\MI-PROYECTO\supabase MODELO-TABLA-SEGURA.sql /XC /XN /XO
robocopy H:\PROYECTOS\plantilla\docs H:\PROYECTOS\MI-PROYECTO\docs pruebas-seguridad.md /XC /XN /XO
```

Luego, en Claude Code dentro del proyecto, pega:

```
Copié la plantilla de proyectos (ver LEEME-PLANTILLA.md) en este proyecto, que ya está avanzado. No me hagas las 6 preguntas desde cero: lee el código y los archivos que ya existen y llena tú los [PENDIENTE DE CONFIGURAR]; pregúntame solo lo que no puedas deducir. No borres nada mío: si ya existían CLAUDE.md, .gitignore, README.md, _headers, vercel.json o mantenimiento.yml, combínalos. Adapta .claude/hooks/proteger.py a los archivos de este proyecto, las habilidades al comando real de compilación y publicación, y escribe en supabase/tests/permisos.sql pruebas reales para cada tabla de las migraciones. Responde siempre en español. Muéstrame los cambios antes del commit.
```

Cuando esté bien:

```powershell
git add -A
git commit -m "Plantilla de reglas, pruebas y mantenimiento adaptada al proyecto"
git checkout main
git merge plantilla
git push
```

## C. Después de adaptarla (proyecto nuevo o existente)

1. Repositorio en GitHub: `gh repo create MI-PROYECTO --private --source . --push` (si aún no existe).
2. Publicación: Cloudflare Pages (`bash scripts/build-site.sh` o `npm run build`, salida `dist`) o Vercel.
3. Variables y secretos del mantenimiento: `docs/mantenimiento.md`, sección 4.
4. Base de datos: aplica las migraciones y corre `supabase/tests/permisos.sql` en el SQL Editor de Supabase: **todas las filas en OK**. Si sale «permission denied» con la sugerencia «GRANT … TO anon», **no la apliques** (ver `supabase/LEEME.md`).
5. Prueba el mantenimiento sin esperar al lunes: `gh workflow run "Mantenimiento automatico"`.
6. La primera vez que Claude Code pida aprobar la protección (`proteger.py`), acéptala.

## Cómo mantener la plantilla al día

Cuando en un proyecto se aprenda una regla que sirva para todos (como pasó con Infinity y con la iglesia),
pídele a Claude que la agregue también aquí: en la sección 2.1 o 2.2 de `CLAUDE.md` de la plantilla y,
si aplica, en `permisos.sql`, `mantenimiento.yml` o `proteger.py`.
