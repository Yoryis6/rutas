#!/usr/bin/env bash
# Prepara la carpeta dist/ que publica Vercel (vercel.json: buildCommand = "bash scripts/build-site.sh",
# outputDirectory = "dist"). Solo copia lo que forma parte del sitio: páginas .html de la raíz,
# assets/ y archivos de configuración web; nunca docs/, supabase/ ni la configuración del proyecto.
# El código va en assets/ y no en public/: en Vercel, una carpeta «public» en un sitio sin
# compilación no se publica (el 20-12-2026 la app quedó en blanco por eso). Si el proyecto usa otro stack (Next.js, etc.), reemplazar este script
# por su comando de compilación (ver CLAUDE.md, sección 1).
set -euo pipefail

cd "$(dirname "$0")/.."

rm -rf dist
mkdir -p dist

# Páginas del sitio (todas las .html de la raíz).
shopt -s nullglob
paginas=(*.html)
if [ ${#paginas[@]} -eq 0 ]; then
  echo "Aviso: todavía no hay páginas .html en la raíz del proyecto."
else
  cp "${paginas[@]}" dist/
fi

# Archivos web de la raíz (solo los que existan).
for f in _headers _redirects robots.txt sitemap.xml favicon.ico; do
  [ -f "$f" ] && cp "$f" dist/
done

# Contacto para reportar fallas de seguridad (/.well-known/security.txt).
[ -d .well-known ] && cp -R .well-known dist/.well-known

# Estilos, scripts, letras y librerías.
[ -d assets ] && cp -R assets dist/assets
find dist -name .gitkeep -delete

# Ningún archivo debería pasar de 25 MiB (límite de Cloudflare Pages; también sirve en Vercel).
too_big=$(find dist -type f -size +24M -print)
if [ -n "$too_big" ]; then
  echo "Archivos demasiado grandes:" >&2
  echo "$too_big" >&2
  exit 1
fi

echo "Sitio listo en dist/"
