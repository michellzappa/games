#!/usr/bin/env bash
# Render one app's panels on the mini (Playwright) and bring them back.
# Never run the renderer on the laptop: it launches headless Chrome.
#
#   appstore/render.sh <app>
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="${1:?usage: render.sh <app>}"
HOST="${RENDER_HOST:-mini}"
DIR="remote-builds/appstore-render"
ssh -o BatchMode=yes "$HOST" "mkdir -p ~/$DIR"
rsync -a --delete --exclude node_modules --exclude screenshots --exclude product-page "$ROOT/appstore/" "$HOST:$DIR/appstore/"
ssh -o BatchMode=yes "$HOST" "zsh -lc 'cd ~/$DIR/appstore && npm install --silent --no-audit --no-fund && npx playwright install chromium >/dev/null && for d in \$(node --input-type=module -e \"import { app } from \\\"./app.mjs\\\"; console.log(app(\\\"$APP\\\").devices.join(\\\" \\\"))\"); do node render-product-page.mjs --app $APP --device \$d | tail -1; done'"
rsync -a --delete "$HOST:$DIR/appstore/$APP/screenshots/" "$ROOT/appstore/$APP/screenshots/"
rsync -a --delete "$HOST:$DIR/appstore/$APP/product-page/" "$ROOT/appstore/$APP/product-page/"
node "$ROOT/appstore/validate.mjs" --app "$APP"
