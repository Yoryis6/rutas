#!/usr/bin/env bash
# Copia CLAUDE.md en AGENTS.md (las instrucciones para Codex), cambiando solo el título
# y la mención de la herramienta de subagentes. Ejecutar después de cada cambio en CLAUDE.md.
set -euo pipefail
cd "$(dirname "$0")/.."
sed -e '1s/CLAUDE.md/AGENTS.md/' -e 's/(`Task tool` en Claude Code)/(`Task tool` en Codex)/' CLAUDE.md > AGENTS.md
echo "AGENTS.md sincronizado con CLAUDE.md"
