#!/bin/bash
set -euo pipefail

set -Eeuo pipefail

# Session 8: Extract unused alias warnings with file locations

echo "=== Extracting unused alias warnings with locations ==="

mix compile --force 2>&1 | \
  grep -A6 "warning: unused alias" | \
  grep -E "(warning: unused alias|└─)" | \
  paste - - | \
  sed 's/warning: unused alias //' | \
  sed 's/└─ //' | \
  awk -F'[()]' '{
    # Extract alias name from first column
    alias_name = $1
    # Extract file:line from within parentheses
    gsub(/^ +/, "", $2)  # trim spaces
    location = $2
    print location " | " alias_name
  }' | \
  sort > /tmp/session8-all-warnings.txt

echo "Total warnings extracted:"
wc -l /tmp/session8-all-warnings.txt

echo ""
echo "Sample (first 10):"
head -10 /tmp/session8-all-warnings.txt

echo ""
echo "Full list saved to: /tmp/session8-all-warnings.txt"
