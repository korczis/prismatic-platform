#!/bin/bash
set -euo pipefail

# Script to fix camelCase module names in test files to PascalCase
# This fixes the systematic issue with generated test files

set -Eeuo pipefail

TEST_DIR="apps/prismatic_web/test/prismatic_web/live"
BACKUP_DIR=".test_fixes_backup"

echo "🔧 ARCHER SUPREME Module Name Fixer"
echo "=================================="

# Create backup
echo "📦 Creating backup of test files..."
mkdir -p "$BACKUP_DIR"
cp -r "$TEST_DIR" "$BACKUP_DIR/"

# Function to convert camelCase to PascalCase
convert_to_pascal_case() {
    local camel_case="$1"
    # Split on capital letters and capitalize each part
    echo "$camel_case" | sed -E 's/([A-Z])/\n\1/g' | sed '/^$/d' | while read word; do
        echo -n "$(echo ${word:0:1} | tr '[:lower:]' '[:upper:]')${word:1}"
    done
}

# Find all test files and fix module names
echo "🔍 Scanning for camelCase module names..."

find "$TEST_DIR" -name "*.exs" -type f | while read file; do
    # Extract module name from file
    module_line=$(grep -n "^defmodule " "$file" | head -1)

    if [[ -n "$module_line" ]]; then
        line_num=$(echo "$module_line" | cut -d: -f1)
        current_module=$(echo "$module_line" | sed 's/.*defmodule \([^ ]*\).*/\1/')

        # Check if it ends with camelCase pattern (lowercase then uppercase)
        if echo "$current_module" | grep -q '[a-z][A-Z]'; then
            # Extract the camelCase part (last component after the last dot)
            prefix=$(echo "$current_module" | sed 's/\.[^.]*$//')
            camel_part=$(echo "$current_module" | sed 's/.*\.//')

            # Convert camelCase to PascalCase
            pascal_part=$(echo "$camel_part" | sed -E 's/([a-z])([A-Z])/\1\2/g' | sed -E 's/([a-z]+)([A-Z])/\1\2/g' | sed -E 's/([a-z])([A-Z])/\1 \2/g' | awk '{for(i=1;i<=NF;i++) {$i=toupper(substr($i,1,1)) tolower(substr($i,2))}} 1' | tr -d ' ')

            # Reconstruct the module name
            new_module="$prefix.$pascal_part"

            echo "  📝 Fixing: $file"
            echo "    Old: $current_module"
            echo "    New: $new_module"

            # Replace the module name in the file
            sed -i.bak "${line_num}s|defmodule ${current_module}|defmodule ${new_module}|" "$file"
            rm "${file}.bak"
        fi
    fi
done

echo ""
echo "✅ Module name fixes completed!"
echo ""

# Verify compilation
echo "🧪 Testing compilation of fixed files..."
if mix test --no-start "$TEST_DIR" --dry-run > /dev/null 2>&1; then
    echo "✅ All test files compile successfully!"
else
    echo "⚠️  Some compilation issues remain, checking specific errors..."
    mix test --no-start "$TEST_DIR" --dry-run 2>&1 | grep -A 3 -B 3 "invalid module name" | head -20
fi

echo ""
echo "🎯 Summary:"
echo "  - Backup created in: $BACKUP_DIR"
echo "  - Fixed camelCase module names to PascalCase"
echo "  - Test directory: $TEST_DIR"

echo ""
echo "🔥 To test the fixes:"
echo "  mix test $TEST_DIR --cover"

echo ""
echo "📊 To restore from backup if needed:"
echo "  rm -rf $TEST_DIR && mv $BACKUP_DIR/live $TEST_DIR"