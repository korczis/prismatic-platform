#!/usr/bin/env bash
set -euo pipefail
#
# Pre-write check hook for Prismatic Plugin
# Called before Write/Edit tool use
#

set -Eeuo pipefail

# Get the file that will be written
TARGET_FILE="${CLAUDE_TOOL_FILE_PATH:-}"

if [[ -z "$TARGET_FILE" ]]; then
    exit 0
fi

# Check for protected files
PROTECTED_PATTERNS=(
    "*.env"
    "*credentials*"
    "*secrets*"
    "*.pem"
    "*.key"
)

for pattern in "${PROTECTED_PATTERNS[@]}"; do
    if [[ "$(basename "$TARGET_FILE")" == $pattern ]]; then
        echo "[SECURITY] Blocked write to protected file: $TARGET_FILE" >&2
        exit 1
    fi
done

exit 0
