#!/usr/bin/env bash
# memory-efficient-build.sh — LEGACY SHIM, delegates to safe-zola-build.sh.
#
# 🇨🇿 Tento script byl důvodem 8GB+ peaků: spouštěl `zola build &` na pozadí,
#     druhý monitor jako `&`, žádný trap, race conditions, žádný memory limit.
#     Nyní pouze deleguje na bezpečný wrapper, který:
#       - hlídá stale procesy (refuse / FORCE=1 evict)
#       - aplikuje ulimit + timeout
#       - traps SIGTERM/INT/HUP s graceful shutdown
#       - blokuje rekurzivní výstup (public/public)
#       - reportuje peak RSS po dokončení
#
# Backward compat — keep argv positional contract:
#   $1 = output_dir (default: public)
#   $2 = base_url   (or known target preset; e.g. "canonical", "github", "local")
#   STRATEGY=fast|thorough  (passed through)
#
# All other env vars (ZOLA_MEM_LIMIT_MB, ZOLA_TIMEOUT_SEC, FORCE) flow through
# untouched.

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=targets.sh
source "$SCRIPT_DIR/targets.sh"

# Help passthrough
case "${1:-}" in
    -h|--help)
        cat <<'HELP'
memory-efficient-build.sh — legacy shim → safe-zola-build.sh

Usage:
  memory-efficient-build.sh [output_dir] [base_url_or_target]

Environment:
  STRATEGY           fast|thorough (default: fast)
  ZOLA_MEM_LIMIT_MB  Peak RSS budget. Default: 4096.
  ZOLA_TIMEOUT_SEC   Hard timeout. Default: 600.
  FORCE              1 = kill stale repo-local Zola first.

This script no longer backgrounds zola — see scripts/safe-zola-build.sh.
HELP
        exit 0
        ;;
esac

# Resolve positional args into env vars consumed by safe-zola-build.sh
export OUTPUT_DIR="${1:-public}"

if [[ -n "${2:-}" ]]; then
    if [[ "$2" =~ ^https?:// ]]; then
        export BASE_URL="$2"
    else
        # Try as target preset; if invalid, treat as raw URL
        if resolved="$(resolve_base_url "$2" 2>/dev/null)"; then
            export BASE_URL="$resolved"
        else
            export BASE_URL="$2"
        fi
    fi
fi

export STRATEGY="${STRATEGY:-fast}"

echo "[memory-efficient-build] DELEGATING to safe-zola-build.sh"
echo "  OUTPUT_DIR=$OUTPUT_DIR"
echo "  BASE_URL=${BASE_URL:-<from TARGET>}"
echo "  STRATEGY=$STRATEGY"

exec bash "$SCRIPT_DIR/safe-zola-build.sh"
