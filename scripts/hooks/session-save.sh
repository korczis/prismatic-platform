#!/usr/bin/env bash
set -euo pipefail
#
# Session save hook for Prismatic Plugin
# Called on SessionEnd event
#

set -Eeuo pipefail

SESSION_DIR="${PRISMATIC_ROOT:-.}/.claude/session-context"
TIMESTAMP=$(date +%Y-%m-%d)

# Find active session
ACTIVE_SESSION=$(ls -t "$SESSION_DIR"/active-session-*.json 2>/dev/null | head -1 || true)

if [[ -n "$ACTIVE_SESSION" && -f "$ACTIVE_SESSION" ]]; then
    # Update session with end time
    TMP_FILE=$(mktemp)
    jq --arg ended "$(date -u +%Y-%m-%dT%H:%M:%SZ)" '. + {ended_at: $ended}' "$ACTIVE_SESSION" > "$TMP_FILE"
    mv "$TMP_FILE" "$ACTIVE_SESSION"

    # Rename to completed session
    COMPLETED_FILE="$SESSION_DIR/completed-session-$TIMESTAMP.json"
    mv "$ACTIVE_SESSION" "$COMPLETED_FILE"

    echo "[PLUGIN] Session saved: $COMPLETED_FILE" >&2
fi

exit 0
