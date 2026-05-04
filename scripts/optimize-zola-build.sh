#!/usr/bin/env bash
# optimize-zola-build.sh — DEPRECATED legacy shim → safe-zola-build + zola-doctor.
#
# 🇨🇿 Tento skript byl experimentální memory-optimization wrapper (Task #32) z doby
#     PŘED zavedením canonical safe-zola-build.sh. Měl několik nebezpečných vzorů:
#       - `zola build &` na pozadí bez `trap` cleanup (řádek 133 původní verze)
#       - `chunked_build` modifikoval config.toml in-place (DANGER: na Ctrl-C
#         zůstal config v rozbitém stavu)
#       - timeout 300s byl nedostatečný (full build 4744 stránek = ~700s)
#       - žádný stale-process guard, žádná recursion guard
#
# Veškerou jeho funkčnost (a víc) nyní poskytuje:
#       sites/promo/scripts/safe-zola-build.sh    — bounded build s trap cleanup
#       sites/promo/scripts/zola-doctor.sh        — paměťová a procesní diagnostika
#
# Použití:
#   bash scripts/optimize-zola-build.sh                # běží doctor + safe build
#   ZOLA_MEM_LIMIT_MB=2048 ZOLA_TIMEOUT_SEC=900 \
#     bash scripts/optimize-zola-build.sh              # custom limits
#
# Pro plnou kontrolu:
#   bash sites/promo/scripts/zola-doctor.sh
#   bash sites/promo/scripts/safe-zola-build.sh

set -Eeuo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DOCTOR="$REPO_ROOT/sites/promo/scripts/zola-doctor.sh"
SAFE_BUILD="$REPO_ROOT/sites/promo/scripts/safe-zola-build.sh"

for path in "$DOCTOR" "$SAFE_BUILD"; do
    if [[ ! -x "$path" ]]; then
        echo "[optimize-zola-build] FATAL: missing $path" >&2
        exit 1
    fi
done

echo "[optimize-zola-build] DEPRECATED — delegating to safe-zola-build pipeline."
echo "[optimize-zola-build] Step 1/2: zola-doctor (diagnostic)"
bash "$DOCTOR" || true
echo ""
echo "[optimize-zola-build] Step 2/2: safe-zola-build (bounded build)"
exec bash "$SAFE_BUILD"
