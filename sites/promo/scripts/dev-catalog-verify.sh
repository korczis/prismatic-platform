#!/usr/bin/env bash
# dev-catalog-verify.sh — isolated, low-memory Zola build of ONLY the /dev/ section.
# The full promo site (~4.7k pages) OOMs on constrained hosts; this validates the
# Dev Observatory templates + content against the REAL templates/static/data
# without rendering the whole glossary.
set -Eeuo pipefail
export PATH="$HOME/.local/bin:$PATH"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMO="$(cd "$HERE/.." && pwd)"
T="$(mktemp -d /tmp/dev-observatory-verify.XXXXXX)"
trap 'rm -rf "$T"' EXIT

ln -s "$PROMO/templates" "$T/templates"
ln -s "$PROMO/static"    "$T/static"
cp -r "$PROMO/data"      "$T/data"   # copy (not symlink): load_data rejects out-of-tree paths
mkdir -p "$T/content"
cp -r "$PROMO/content/dev" "$T/content/dev"
cat > "$T/content/_index.md" <<'EOF'
+++
title = "root"
template = "index.html"
+++
EOF

# Minimal config inheriting the real one's [extra]/taxonomies so base.html resolves.
python3 - "$PROMO/config.toml" "$T/config.toml" <<'PY'
import sys
src, dst = sys.argv[1], sys.argv[2]
t = open(src).read()
t = t.replace('base_url = "https://prismatic-reality-com.github.io/prismatic-promo"',
              'base_url = "http://127.0.0.1:1111"')
open(dst, "w").write(t)
PY

echo "[verify] building isolated /dev/ section at $T"
cd "$T"
zola build 2>&1 | tail -20
echo "[verify] output pages:"
find "$T/public/dev" -name index.html | wc -l
test -f "$T/public/dev/index.html"        && echo "  /dev/ ok"
test -f "$T/public/dev/projects/index.html" && echo "  /dev/projects/ ok"
test -f "$T/public/dev/health/index.html"   && echo "  /dev/health/ ok"
# public-mode leak guard on rendered HTML
if grep -rIl "/home/korczis" "$T/public/dev" >/dev/null 2>&1; then
  echo "  LEAK: /home/korczis found in public HTML"; exit 1
else echo "  no absolute-path leaks in rendered HTML"; fi
echo "[verify] PASS"
