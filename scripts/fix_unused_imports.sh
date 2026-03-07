#!/bin/bash
set -euo pipefail
# Automated fix for unused imports
# Generated: 2025-10-29

set -Eeuo pipefail

echo "======================================"
echo "Fixing Unused Imports"
echo "======================================"

# Remove unused Ecto.Query import from Investigation module
FILE="apps/prismatic/lib/prismatic/investigations/investigation.ex"
if [ -f "$FILE" ]; then
  echo "Fixing: $FILE"
  # Remove line containing only "  import Ecto.Query"
  sed -i.bak '/^  import Ecto\.Query$/d' "$FILE"
  rm "${FILE}.bak"
  echo "✓ Removed unused Ecto.Query import"
else
  echo "⚠ File not found: $FILE"
fi

echo ""
echo "======================================"
echo "Verification"
echo "======================================"
echo "Checking if warning is resolved..."

# Compile and check for the specific warning
if mix compile --force 2>&1 | grep -q "unused import Ecto.Query"; then
  echo "✗ Warning still present"
  exit 1
else
  echo "✓ Warning resolved!"
fi

echo ""
echo "======================================"
echo "Done! Unused import warnings fixed."
echo "======================================"
