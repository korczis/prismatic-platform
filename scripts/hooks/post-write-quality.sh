#!/usr/bin/env bash
set -euo pipefail
#
# Post-write quality check hook for Prismatic Plugin
# Called after Write/Edit tool use
#

set -Eeuo pipefail

# Get the file that was written from environment
MODIFIED_FILE="${CLAUDE_TOOL_FILE_PATH:-}"

if [[ -z "$MODIFIED_FILE" ]]; then
    exit 0
fi

# Only check Elixir files
if [[ ! "$MODIFIED_FILE" =~ \.(ex|exs)$ ]]; then
    exit 0
fi

PROJECT_ROOT="${PRISMATIC_ROOT:-$(pwd)}"
cd "$PROJECT_ROOT"

# Quick syntax check (fast)
if command -v elixirc &>/dev/null; then
    if ! elixirc --ignore-module-conflict -o /dev/null "$MODIFIED_FILE" 2>/dev/null; then
        echo "[QUALITY] Syntax error detected in $MODIFIED_FILE" >&2
        # Don't block, just warn
    fi
fi

exit 0
