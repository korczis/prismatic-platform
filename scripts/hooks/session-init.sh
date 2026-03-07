#!/usr/bin/env bash
set -euo pipefail
#
# Session initialization hook for Prismatic Plugin
# Called on SessionStart event
#

set -Eeuo pipefail

SESSION_DIR="${PRISMATIC_ROOT:-.}/.claude/session-context"
TIMESTAMP=$(date +%Y-%m-%d_%H-%M-%S)
SESSION_FILE="$SESSION_DIR/active-session-$TIMESTAMP.json"

mkdir -p "$SESSION_DIR"

# Create session tracking file
cat > "$SESSION_FILE" << EOF
{
  "session_id": "$(uuidgen 2>/dev/null || echo "session-$TIMESTAMP")",
  "started_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "plugin_version": "1.0.0",
  "environment": {
    "cwd": "$(pwd)",
    "user": "${USER:-unknown}",
    "shell": "${SHELL:-unknown}"
  }
}
EOF

# Log session start
echo "[PLUGIN] Session initialized: $SESSION_FILE" >&2

exit 0
