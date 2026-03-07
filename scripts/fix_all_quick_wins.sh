#!/bin/bash
set -euo pipefail
# Master script to run all quick-win warning fixes
# Generated: 2025-10-29

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "========================================"
echo "Prismatic Platform - Quick Win Warning Fixes"
echo "========================================"
echo ""
echo "This script will automatically fix ~30 compilation warnings"
echo "by removing unused imports, fixing module aliases, and correcting"
echo "function calls."
echo ""
echo "Estimated time: < 1 minute"
echo ""
read -p "Press ENTER to continue or Ctrl-C to cancel..."
echo ""

# Step 1: Report current state
echo "======================================"
echo "Step 1/4: Current Warning Report"
echo "======================================"
"$SCRIPT_DIR/report_remaining_warnings.sh"
echo ""
echo "Press ENTER to continue with fixes..."
read

# Step 2: Fix unused imports
echo ""
echo "======================================"
echo "Step 2/4: Fixing Unused Imports"
echo "======================================"
if "$SCRIPT_DIR/fix_unused_imports.sh"; then
  echo "✓ Unused imports fixed successfully"
else
  echo "⚠ Some issues with unused imports - continuing..."
fi
echo ""
read -p "Press ENTER to continue..."

# Step 3: Fix missing aliases
echo ""
echo "======================================"
echo "Step 3/4: Fixing Missing Module Aliases"
echo "======================================"
if "$SCRIPT_DIR/fix_missing_aliases.sh"; then
  echo "✓ Module aliases fixed successfully"
else
  echo "⚠ Some issues with module aliases - continuing..."
fi
echo ""
read -p "Press ENTER to continue..."

# Step 4: Fix Societies functions
echo ""
echo "======================================"
echo "Step 4/4: Fixing Societies Function Calls"
echo "======================================"
if "$SCRIPT_DIR/fix_societies_functions.sh"; then
  echo "✓ Societies functions fixed successfully"
else
  echo "⚠ Some issues with Societies functions - continuing..."
fi
echo ""

# Final report
echo ""
echo "======================================"
echo "Final Warning Report"
echo "======================================"
"$SCRIPT_DIR/report_remaining_warnings.sh"

echo ""
echo "======================================"
echo "Quick Win Fixes Complete!"
echo "======================================"
echo ""
echo "Next Steps:"
echo "  1. Review the changes with: git diff"
echo "  2. Run tests: mix test"
echo "  3. Run full verification: mix compile --warnings-as-errors --force"
echo "  4. If satisfied, commit: git add . && git commit -m 'fix: eliminate quick-win compilation warnings'"
echo ""
echo "For remaining warnings, see:"
echo "  tmp/self/reports/compilation-warnings-analysis-2025-10-29.md"
echo ""
echo "======================================"
