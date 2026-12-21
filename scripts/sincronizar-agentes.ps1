# Copia CLAUDE.md en AGENTS.md (las instrucciones para Codex), cambiando solo el título
# y la mención de la herramienta de subagentes. Ejecutar después de cada cambio en CLAUDE.md:
#   powershell -ExecutionPolicy Bypass -File scripts\sincronizar-agentes.ps1
$raiz = Split-Path -Parent $PSScriptRoot
$texto = [IO.File]::ReadAllText((Join-Path $raiz 'CLAUDE.md'), [Text.Encoding]::UTF8)
$texto = $texto -replace '^# CLAUDE\.md', '# AGENTS.md'
$texto = $texto.Replace('(`Task tool` en Claude Code)', '(`Task tool` en Codex)')
[IO.File]::WriteAllText((Join-Path $raiz 'AGENTS.md'), $texto, (New-Object Text.UTF8Encoding $false))
Write-Host 'AGENTS.md sincronizado con CLAUDE.md'
