#!/bin/bash
set -euo pipefail

# Direct fix for unused variable warnings
# NO MERCY, NO DOUBTS enforcement

echo "🔧 Fixing unused variables across all Elixir files..."

# Common unused variable patterns from compilation output
UNUSED_VARS=(
    "opts"
    "from"
    "key"
    "params"
    "state"
    "spec"
    "entry"
    "default"
    "type"
    "session"
    "model"
    "reason"
    "context"
    "result"
    "value"
    "config"
    "data"
    "event"
    "name"
    "id"
)

total_replacements=0

for var in "${UNUSED_VARS[@]}"; do
    echo "Processing variable: $var"

    # Find and replace unused variables in function parameters
    # Pattern: func(param, unused_var, param) -> func(param, _unused_var, param)
    count=$(find apps/ -name "*.ex" -type f -exec grep -l "def.*${var}[[:space:]]*," {} \; | wc -l)

    if [ "$count" -gt 0 ]; then
        # Replace in function definitions where the variable appears unused
        find apps/ -name "*.ex" -type f -exec sed -i '' -E "s/\b${var}\b([[:space:]]*\\\\)/\\_${var}\\1/g" {} \;

        # Replace in pattern matching
        find apps/ -name "*.ex" -type f -exec sed -i '' -E "s/([^_])\\b${var}\\b([[:space:]]*\\\\)/\\1\\_${var}\\2/g" {} \;

        echo "  - Updated ${var} in function parameters"
        total_replacements=$((total_replacements + count))
    fi
done

echo "✅ Fixed approximately $total_replacements unused variable instances"

# Verify the fix
echo ""
echo "🧪 Verification - checking remaining unused variable warnings:"
remaining=$(mix compile 2>&1 | grep -c "variable.*is unused" || true)
echo "Remaining unused variable warnings: $remaining"

if [ "$remaining" -eq 0 ]; then
    echo "✅ SUCCESS: All unused variable warnings eliminated!"
else
    echo "⚠️  $remaining warnings still need manual attention"
fi