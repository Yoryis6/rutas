# Mantenimiento pendiente

Este proyecto **todavía no está publicado**, así que el mantenimiento nuevo (guía del 2026-12-20)
quedó preparado aquí pero **sin activar**. Claude Code debe preguntarle al usuario antes de
aplicarlo o ejecutarlo (regla en `CLAUDE.md`, sección «MANTENIMIENTO SEGÚN LA GUÍA DEL 2026-12-20»).

| Archivo | Para qué |
|---|---|
| `mantenimiento-complementario.yml` | Flujo de GitHub Actions: accesibilidad, buscadores, pruebas de JavaScript, dominio y vigilancia diaria. Al activar va a `.github/workflows/` |
| `guia-complementaria.md` | Qué revisa, cómo se configura y las tareas manuales. Al activar va a `docs/mantenimiento-complementario.md` |

## Activar (solo con el «sí» del usuario y el sitio ya publicado)

En PowerShell, dentro de la carpeta del proyecto:

```powershell
New-Item -ItemType Directory -Force .github\workflows, docs | Out-Null
Move-Item mantenimiento-pendiente\mantenimiento-complementario.yml .github\workflows\ -Force
Move-Item mantenimiento-pendiente\guia-complementaria.md docs\mantenimiento-complementario.md -Force
```

Después: configurar las variables de la sección 2 de la guía, cambiar en `CLAUDE.md` el estado a
«ACTIVO», hacer el commit y correr el flujo una vez para dejarlo en verde.
