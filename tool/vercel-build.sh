#!/usr/bin/env bash
# Arma la web de Mi Plata en build/site: la página de presentación en / y la
# app en /app/. Lo usa Vercel (ver vercel.json).
set -euo pipefail
cd "$(dirname "$0")/.."

# La misma versión que en .github/workflows/release.yml.
VERSION=3.50.4

if ! command -v flutter >/dev/null 2>&1; then
  command -v unzip >/dev/null 2>&1 || dnf install -y unzip
  git clone --depth 1 --branch "$VERSION" https://github.com/flutter/flutter.git "$HOME/flutter"
  export PATH="$HOME/flutter/bin:$PATH"
fi

flutter pub get
flutter build web --release --no-pub --no-web-resources-cdn --base-href /app/

# Solo se usa CanvasKit (ver el workflow).
(cd build/web/canvaskit &&
  rm -rf skwasm* wimp* webparagraph experimental_webparagraph &&
  find . -name '*.symbols' -delete)
# El service worker de Flutter no se usa.
rm -f build/web/flutter_service_worker.js

rm -rf build/site
mkdir -p build/site/fonts
cp -r site/. build/site/
cp -r build/web build/site/app
cp assets/icono.png build/site/img/
cp web/favicon.png build/site/
cp assets/fonts/Manrope-{Regular,SemiBold,Bold}.ttf build/site/fonts/
