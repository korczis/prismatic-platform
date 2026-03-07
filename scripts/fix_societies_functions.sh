#!/bin/bash
set -euo pipefail
# Automated fix for Societies module function calls
# Generated: 2025-10-29

set -Eeuo pipefail

echo "======================================"
echo "Fixing Societies Function Calls"
echo "======================================"

# Fix subscribe_to_society to subscribe_society
FILE="apps/prismatic_web/lib/prismatic_web/live/societies/show_live.ex"
if [ -f "$FILE" ]; then
  echo "Fixing subscribe_to_society in: $FILE"
  sed -i.bak 's/Events\.subscribe_to_society/Events.subscribe_society/g' "$FILE"
  rm "${FILE}.bak"
  echo "  ✓ Fixed subscribe_to_society -> subscribe_society"
else
  echo "⚠ File not found: $FILE"
fi

# Fix PubSub.subscribe arity in DeployLive
FILE="apps/prismatic_web/lib/prismatic_web/live/admin/deploy_live.ex"
if [ -f "$FILE" ]; then
  echo "Fixing PubSub.subscribe call in: $FILE"
  # Change PubSub.subscribe(PubSub, topic) to Phoenix.PubSub.subscribe(PubSub, topic)
  sed -i.bak 's/PrismaticWeb\.PubSub\.subscribe(PrismaticWeb\.PubSub,/Phoenix.PubSub.subscribe(Prismatic.PubSub,/g' "$FILE"
  rm "${FILE}.bak"
  echo "  ✓ Fixed PubSub.subscribe call"
else
  echo "⚠ File not found: $FILE"
fi

echo ""
echo "======================================"
echo "Note: Some Societies functions need implementation"
echo "======================================"
echo ""
echo "The following functions are called but not implemented:"
echo "  - Societies.get_society/1 (use get_society!/1 with error handling)"
echo "  - Societies.list_society_members/1 (use list_members/1)"
echo "  - Societies.list_society_tasks/1 (needs implementation)"
echo "  - Societies.list_society_runs/1 (needs implementation)"
echo "  - Societies.list_society_artifacts/1 (needs implementation)"
echo ""
echo "These require manual implementation in:"
echo "  apps/prismatic/lib/prismatic/societies.ex"

echo ""
echo "======================================"
echo "Verification"
echo "======================================"
echo "Checking which warnings are resolved..."

# Compile and check for specific warnings
WARNINGS=0
if mix compile --force 2>&1 | grep -q "subscribe_to_society/1 is undefined"; then
  echo "✗ subscribe_to_society warning still present"
  WARNINGS=$((WARNINGS + 1))
else
  echo "✓ subscribe_to_society warning resolved"
fi

if mix compile --force 2>&1 | grep -q "Prismatic.PubSub.subscribe/2 is undefined"; then
  echo "✗ PubSub.subscribe warning still present"
  WARNINGS=$((WARNINGS + 1))
else
  echo "✓ PubSub.subscribe warning resolved"
fi

if [ $WARNINGS -eq 0 ]; then
  echo ""
  echo "✓ All automated fixes successful!"
else
  echo ""
  echo "⚠ $WARNINGS warnings remain - review needed"
fi

echo ""
echo "======================================"
echo "Done! Societies function warnings partially fixed."
echo "======================================"
