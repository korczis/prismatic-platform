#!/usr/bin/env bash
# dev-catalog-build.sh — scan ~/dev, render Zola content, validate.
#
#   bash sites/promo/scripts/dev-catalog-build.sh
#
# Env:
#   DEV_ROOT           source root (default ~/dev)
#   DEV_CATALOG_MODE   private|public (default public)
#   DEV_CATALOG_VERIFY 1 = isolated Zola build of just /dev/ (low-memory validation)
#   DEV_CATALOG_FULL   1 = full-site build via scripts/safe-zola-build.sh (heavy)
set -Eeuo pipefail
export PATH="$HOME/.local/bin:$PATH"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROMO="$(cd "$HERE/.." && pwd)"
cd "$PROMO"

echo "[dev-catalog] 1/4 scan  (mode=${DEV_CATALOG_MODE:-public})"
python3 scripts/dev-catalog-scan.py

echo "[dev-catalog] 2/4 render"
python3 scripts/dev-catalog-render.py

echo "[dev-catalog] 3/4 validate front matter + JSON"
python3 - <<'PY'
import json, glob, os
try: import tomllib
except ModuleNotFoundError: import tomli as tomllib
base=os.path.join(os.path.dirname(__file__) if '__file__' in globals() else '.', '')
root=os.environ.get("PROMO", os.getcwd())
for j in ("dev_projects","dev_relations","dev_health"):
    json.load(open(f"data/{j}.json"))
bad=0
for f in glob.glob("content/dev/**/*.md", recursive=True):
    t=open(f).read()
    if t.startswith("+++"):
        try: tomllib.loads(t.split("+++",2)[1])
        except Exception as e: bad+=1; print("BAD TOML", f, e)
assert bad==0, f"{bad} bad front matter blocks"
print("  json ok, front matter ok")
PY

if [ "${DEV_CATALOG_VERIFY:-0}" = "1" ]; then
  echo "[dev-catalog] 4/4 isolated Zola validation build"
  bash "$HERE/dev-catalog-verify.sh"
elif [ "${DEV_CATALOG_FULL:-0}" = "1" ] && [ -x scripts/safe-zola-build.sh ]; then
  echo "[dev-catalog] 4/4 full-site safe build"
  bash scripts/safe-zola-build.sh
else
  echo "[dev-catalog] 4/4 skipped build (set DEV_CATALOG_VERIFY=1 for isolated, DEV_CATALOG_FULL=1 for full)"
fi
echo "[dev-catalog] done."
