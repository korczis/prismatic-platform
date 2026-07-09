#!/usr/bin/env bash
# Build an isolated /dev/ dist, then run the Playwright suite against it.
set -Eeuo pipefail
export PATH="$HOME/.local/bin:$PATH"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMO="$(cd "$HERE/../.." && pwd)"
DIST="$HERE/.dist"

echo "[tests] scan + render (public mode)"
DEV_CATALOG_TS=2026-06-26T00:00:00Z python3 "$PROMO/scripts/dev-catalog-scan.py"
python3 "$PROMO/scripts/dev-catalog-render.py"

echo "[tests] isolated Zola build of /dev/"
T="$(mktemp -d /tmp/dev-obs-test.XXXXXX)"
trap 'rm -rf "$T"' EXIT
ln -s "$PROMO/templates" "$T/templates"
ln -s "$PROMO/static"    "$T/static"
cp -r "$PROMO/data"      "$T/data"
mkdir -p "$T/content"
cp -r "$PROMO/content/dev" "$T/content/dev"
printf '+++\ntitle="root"\ntemplate="index.html"\n+++\n' > "$T/content/_index.md"
sed 's#base_url = "https://prismatic-reality-com.github.io/prismatic-promo"#base_url = "http://127.0.0.1:8799"#' \
  "$PROMO/config.toml" > "$T/config.toml"
( cd "$T" && zola build >/dev/null 2>&1 )

rm -rf "$DIST"; mkdir -p "$DIST"
cp -r "$T/public/"* "$DIST/"
echo "[tests] dist ready: $(find "$DIST/dev" -name index.html | wc -l) pages"

echo "[tests] running Playwright (chromium, firefox, webkit)"
cd "$HERE"
# @playwright/test is installed globally; expose it to node's resolver
export NODE_PATH="$(npm root -g)${NODE_PATH:+:$NODE_PATH}"
npx playwright test "${@:-}"
