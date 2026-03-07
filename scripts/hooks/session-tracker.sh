#!/usr/bin/env bash
set -euo pipefail
#
# Session activity tracker for Prismatic Plugin
# Called on UserPromptSubmit event
#

set -Eeuo pipefail

# This hook runs on every prompt - keep it fast
# Just track activity count

TRACKER_FILE="${PRISMATIC_ROOT:-.}/.claude/session-context/.activity-count"

if [[ -f "$TRACKER_FILE" ]]; then
    COUNT=$(cat "$TRACKER_FILE")
    echo $((COUNT + 1)) > "$TRACKER_FILE"
else
    echo "1" > "$TRACKER_FILE"
fi

exit 0
