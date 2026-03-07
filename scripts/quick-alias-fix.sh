#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# Quick alias elimination script for Session 8 Phase 2

echo "Finding next unused alias to eliminate..."

# Get the first unused alias warning with file location
WARNING_INFO=$(mix compile --force 2>&1 | grep -A 3 "warning: unused alias" | head -8)

echo "Current warning:"
echo "$WARNING_INFO"
echo ""

# Extract the alias name and line number
ALIAS_NAME=$(echo "$WARNING_INFO" | grep "warning: unused alias" | head -1 | sed 's/.*warning: unused alias //')
LINE_NUM=$(echo "$WARNING_INFO" | grep "│" | head -1 | awk '{print $1}' | sed 's/│//')

echo "Alias to remove: $ALIAS_NAME"
echo "Line number: $LINE_NUM"

# Find which file contains this line
if [[ -n "$LINE_NUM" ]]; then
    # Search for files that might contain this alias pattern
    FILES=$(grep -r "alias.*$ALIAS_NAME" apps/ | head -5)
    echo ""
    echo "Files containing this alias:"
    echo "$FILES"
fi