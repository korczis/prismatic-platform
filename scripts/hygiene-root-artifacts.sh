#!/bin/bash
set -euo pipefail
#
# HYGIENE Root-Artifact Scanner & Cleaner
# Detects (and optionally removes) stale gitignored artifacts at repo root.
#
# Pattern: build/test/deploy loops repeatedly drop *.tar.gz, *.log, *.tmp at
# repo root. All gitignored, but accumulate disk space (167MB observed in
# cycle-7 cleanup, 4 separate cleanups in 8h). This script automates the
# detection + reclamation pattern.
#
# Modes:
#   (default)   Report only — list artifacts + total size, exit 0
#   --dry-run   Same as default, explicit
#   --force     Delete artifacts without prompting, report reclaimed size
#   --check     Used by pre-push hook — advisory exit 0 even if artifacts found
#
# Escape hatch (for pre-push integration): HYGIENE_RATCHET_SKIP=1
#

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_ROOT"

MODE="${1:-}"

# Patterns scanned at repo root only (maxdepth 1)
# These are all gitignored per .gitignore — never touches tracked files.
PATTERNS=(
    "*.tar.gz"
    "*.log"
    "*.tmp"
    "tar.gz.manifest.json"
)

# Build find expression
find_args=("." "-maxdepth" "1" "-type" "f" "(")
first=1
for pat in "${PATTERNS[@]}"; do
    if [[ $first -eq 1 ]]; then
        find_args+=("-name" "$pat")
        first=0
    else
        find_args+=("-o" "-name" "$pat")
    fi
done
find_args+=(")")

# Collect artifacts
artifacts=$(find "${find_args[@]}" 2>/dev/null | sort)

if [[ -z "$artifacts" ]]; then
    echo "OK: no stale root artifacts"
    exit 0
fi

# Count + total size (bytes, then human-readable)
count=$(echo "$artifacts" | wc -l | tr -d ' ')
total_bytes=0
while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    sz=$(stat -f%z "$f" 2>/dev/null || stat -c%s "$f" 2>/dev/null || echo 0)
    total_bytes=$((total_bytes + sz))
done <<< "$artifacts"

# Human-readable size
if [[ $total_bytes -gt 1073741824 ]]; then
    human=$(awk "BEGIN {printf \"%.1f GB\", $total_bytes/1073741824}")
elif [[ $total_bytes -gt 1048576 ]]; then
    human=$(awk "BEGIN {printf \"%.1f MB\", $total_bytes/1048576}")
elif [[ $total_bytes -gt 1024 ]]; then
    human=$(awk "BEGIN {printf \"%.1f KB\", $total_bytes/1024}")
else
    human="${total_bytes} B"
fi

case "$MODE" in
    --force)
        echo "HYGIENE: removing $count stale root artifact(s) ($human total)..."
        echo "$artifacts" | while IFS= read -r f; do
            [[ -z "$f" ]] && continue
            rm -f "$f" && echo "  removed: $f"
        done
        echo ""
        echo "Reclaimed: $human"
        exit 0
        ;;
    --check)
        # Advisory mode for pre-push hook — warn but don't fail
        echo "Stale root artifacts detected ($count file(s), $human total):"
        echo "$artifacts" | head -10 | sed 's/^/  /'
        if [[ $count -gt 10 ]]; then
            echo "  ... and $((count - 10)) more"
        fi
        echo ""
        echo "Cleanup: bash scripts/hygiene-root-artifacts.sh --force"
        echo "Skip: HYGIENE_RATCHET_SKIP=1 (rare)"
        exit 0
        ;;
    --dry-run|"")
        echo "Stale root artifacts ($count file(s), $human total):"
        echo "$artifacts" | sed 's/^/  /'
        echo ""
        echo "Run with --force to delete and reclaim disk space."
        exit 0
        ;;
    *)
        echo "Unknown mode: $MODE"
        echo "Usage: $0 [--dry-run|--force|--check]"
        exit 2
        ;;
esac
