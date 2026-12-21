#!/usr/bin/env bash
# Prepara la carpeta dist/ que publica Cloudflare Pages.
# Configuración en Cloudflare Pages: Build command = "bash scripts/build-site.sh", Output = "dist".
# Solo copia lo que forma parte del sitio: páginas .html de la raíz, public/ y archivos de
# configuración web. Si el proyecto usa otro stack (Next.js, etc.), reemplazar este script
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

# Configuración web de Cloudflare Pages (solo las que existan).
for f in _headers _redirects robots.txt sitemap.xml favicon.ico; do
  [ -f "$f" ] && cp "$f" dist/
done

# Contacto para reportar fallas de seguridad (/.well-known/security.txt).
[ -d .well-known ] && cp -R .well-known dist/.well-known

# Estilos, scripts, imágenes y datos.
[ -d public ] && cp -R public dist/public
find dist -name .gitkeep -delete

# Ningún archivo puede pasar de 25 MiB en Cloudflare Pages.
too_big=$(find dist -type f -size +24M -print)
if [ -n "$too_big" ]; then
  echo "Archivos demasiado grandes para Cloudflare Pages:" >&2
  echo "$too_big" >&2
  exit 1
fi

echo "Sitio listo en dist/"
