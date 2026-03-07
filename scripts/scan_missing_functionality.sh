#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# Scan all apps for missing functionality

echo "App|Placeholders|Stubs|TODOs|Mocks|Total"
echo "---|-----------|-----|-----|-----|-----"

for app in apps/*/; do
  app_name=$(basename "$app")

  placeholder_count=$(grep -r -l -E "placeholder|Placeholder|PLACEHOLDER" "$app/lib" 2>/dev/null | wc -l | tr -d ' ')
  stub_count=$(grep -r -l -E "stub|Stub|STUB" "$app/lib" 2>/dev/null | wc -l | tr -d ' ')
  todo_count=$(grep -r -l -E "TODO|FIXME|XXX|HACK" "$app/lib" 2>/dev/null | wc -l | tr -d ' ')
  mock_count=$(grep -r -l -E "mock|Mock|MOCK" "$app/lib" 2>/dev/null | wc -l | tr -d ' ')

  total=$((placeholder_count + stub_count + todo_count + mock_count))

  if [ "$total" -gt 0 ]; then
    echo "$app_name|$placeholder_count|$stub_count|$todo_count|$mock_count|$total"
  fi
done | sort -t'|' -k6 -nr
