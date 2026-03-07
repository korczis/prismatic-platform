#!/bin/bash
set -euo pipefail
# Report remaining compilation warnings by category
# Generated: 2025-10-29

set -Eeuo pipefail

echo "======================================"
echo "Compilation Warnings Report"
echo "======================================"
echo ""

# Create temporary file for full output
TMPFILE=$(mktemp)
mix compile --force 2>&1 > "$TMPFILE"

# Count total warnings
TOTAL=$(grep -c "warning:" "$TMPFILE" || echo "0")
echo "Total Warnings: $TOTAL"
echo ""

# Count by category
echo "Warnings by Category:"
echo "----------------------------------------"

UNUSED_IMPORTS=$(grep -c "unused import" "$TMPFILE" || echo "0")
echo "  Unused imports: $UNUSED_IMPORTS"

UNDEFINED_FUNCS=$(grep -c "is undefined" "$TMPFILE" || echo "0")
echo "  Undefined functions: $UNDEFINED_FUNCS"

NEVER_MATCH=$(grep -c "will never match" "$TMPFILE" || echo "0")
echo "  Never-matching clauses: $NEVER_MATCH"

DEPRECATIONS=$(grep -c "is deprecated" "$TMPFILE" || echo "0")
echo "  Deprecations: $DEPRECATIONS"

TYPING=$(grep -c "typing violation" "$TMPFILE" || echo "0")
echo "  Type violations: $TYPING"

echo ""
echo "----------------------------------------"
echo "Top 10 Files with Most Warnings:"
echo "----------------------------------------"

grep "└─" "$TMPFILE" | \
  sed 's/.*└─ //' | \
  cut -d' ' -f1 | \
  sed 's/([^)]*)//' | \
  sort | uniq -c | sort -rn | head -10 | \
  while read count file; do
    echo "  $count warnings: $file"
  done

echo ""
echo "----------------------------------------"
echo "Quick Fixes Available:"
echo "----------------------------------------"

if [ "$UNUSED_IMPORTS" -gt 0 ]; then
  echo "  ✓ Run: ./scripts/fix_unused_imports.sh"
fi

if grep -q "SSEConsumer\|Orchestrator\|VariableValidator" "$TMPFILE"; then
  echo "  ✓ Run: ./scripts/fix_missing_aliases.sh"
fi

if grep -q "subscribe_to_society\|PubSub.subscribe" "$TMPFILE"; then
  echo "  ✓ Run: ./scripts/fix_societies_functions.sh"
fi

echo ""
echo "----------------------------------------"
echo "Files Requiring Manual Review:"
echo "----------------------------------------"

# List files with never-matching clauses
if [ "$NEVER_MATCH" -gt 0 ]; then
  echo ""
  echo "  Never-matching clauses (remove dead code):"
  grep -A3 "will never match" "$TMPFILE" | grep "└─" | \
    sed 's/.*└─ //' | cut -d' ' -f1 | sed 's/([^)]*)//' | sort -u | \
    while read file; do
      echo "    - $file"
    done
fi

# List files with undefined functions
if [ "$UNDEFINED_FUNCS" -gt 0 ]; then
  echo ""
  echo "  Undefined functions (needs implementation):"
  grep "is undefined" "$TMPFILE" | grep "└─" | \
    sed 's/.*└─ //' | cut -d' ' -f1 | sed 's/([^)]*)//' | sort -u | \
    while read file; do
      echo "    - $file"
    done
fi

# Cleanup
rm "$TMPFILE"

echo ""
echo "======================================"
echo "For detailed analysis, see:"
echo "  tmp/self/reports/compilation-warnings-analysis-2025-10-29.md"
echo "======================================"
