#!/usr/bin/env bash
set -euo pipefail
set -Eeuo pipefail

# Bulk Credo Fix Script
# Automatically fixes common Credo issues across the codebase

echo "🔧 Prismatic Platform - Credo Bulk Fix Script"
echo "=============================================="

# Backup creation
BACKUP_DIR=".credo_backup_$(date +%Y%m%d_%H%M%S)"
echo "📦 Creating backup at $BACKUP_DIR..."
mkdir -p "$BACKUP_DIR"
find apps/ lib/ -name "*.ex" -o -name "*.exs" | xargs -I {} cp --parents {} "$BACKUP_DIR/"

echo "✅ Backup created"

# Counter for tracking fixes
UNSAFE_MAP_FIXES=0
LENGTH_FIXES=0
RERAISE_FIXES=0

echo "🔍 Scanning for fixable issues..."

# Fix 1: Unsafe map access - Replace map[:key] with Map.get(map, :key)
echo "🔧 Fixing unsafe map access patterns..."

find apps/ lib/ -name "*.ex" -o -name "*.exs" | while read -r file; do
    if [[ -f "$file" ]]; then
        # Handle various map access patterns
        # Pattern 1: simple map[:key]
        if grep -q '\w\+\[:' "$file"; then
            # More conservative approach - only fix obvious cases
            sed -i.bak 's/\([a-zA-Z_][a-zA-Z0-9_]*\)\[:\([a-zA-Z_][a-zA-Z0-9_]*\)\]/Map.get(\1, :\2)/g' "$file" && UNSAFE_MAP_FIXES=$((UNSAFE_MAP_FIXES + 1))
            rm -f "$file.bak"
        fi
    fi
done

echo "📊 Fixed $UNSAFE_MAP_FIXES unsafe map access patterns"

# Fix 2: Inefficient length/1 usage - Replace length(x) == 0 with Enum.empty?(x)
echo "🔧 Fixing inefficient length/1 usage..."

find apps/ lib/ test/ -name "*.ex" -o -name "*.exs" | while read -r file; do
    if [[ -f "$file" ]]; then
        # Pattern: length(something) == 0
        if grep -q 'length(' "$file"; then
            # Replace various empty check patterns
            sed -i.bak 's/length(\([^)]*\)) == 0/Enum.empty?(\1)/g' "$file"
            sed -i.bak 's/length(\([^)]*\)) === 0/Enum.empty?(\1)/g' "$file"
            sed -i.bak 's/length(\([^)]*\)) != 0/not Enum.empty?(\1)/g' "$file"
            sed -i.bak 's/length(\([^)]*\)) !== 0/not Enum.empty?(\1)/g' "$file"
            sed -i.bak 's/length(\([^)]*\)) > 0/not Enum.empty?(\1)/g' "$file"
            sed -i.bak 's/0 == length(\([^)]*\))/Enum.empty?(\1)/g' "$file"
            sed -i.bak 's/0 === length(\([^)]*\))/Enum.empty?(\1)/g' "$file"

            # Similar for Enum.count
            sed -i.bak 's/Enum\.count(\([^)]*\)) == 0/Enum.empty?(\1)/g' "$file"
            sed -i.bak 's/Enum\.count(\([^)]*\)) === 0/Enum.empty?(\1)/g' "$file"
            sed -i.bak 's/Enum\.count(\([^)]*\)) != 0/not Enum.empty?(\1)/g' "$file"
            sed -i.bak 's/Enum\.count(\([^)]*\)) !== 0/not Enum.empty?(\1)/g' "$file"
            sed -i.bak 's/Enum\.count(\([^)]*\)) > 0/not Enum.empty?(\1)/g' "$file"

            rm -f "$file.bak"
            LENGTH_FIXES=$((LENGTH_FIXES + 1))
        fi
    fi
done

echo "📊 Fixed $LENGTH_FIXES length/count patterns"

# Fix 3: Missing reraise - Replace raise with reraise in rescue blocks
echo "🔧 Fixing missing reraise in rescue blocks..."

find apps/ lib/ -name "*.ex" -o -name "*.exs" | while read -r file; do
    if [[ -f "$file" ]]; then
        # Look for raise in rescue blocks (simple heuristic)
        if grep -A 10 -B 2 'rescue' "$file" | grep -q 'raise ' && ! grep -q 'reraise'; then
            # This needs manual review due to complexity
            echo "⚠️  Manual review needed for reraise in: $file"
        fi
    fi
done

echo "📊 Identified files needing manual reraise fixes"

# Verify compilation still works
echo "🔍 Verifying compilation after fixes..."
if mix compile --warnings-as-errors 2>/dev/null; then
    echo "✅ Compilation successful after fixes"
else
    echo "❌ Compilation failed - restoring backup"
    find "$BACKUP_DIR" -name "*.ex" -o -name "*.exs" | while read -r backup_file; do
        original_file="${backup_file#$BACKUP_DIR/}"
        cp "$backup_file" "$original_file"
    done
    echo "🔄 Backup restored"
    exit 1
fi

# Run updated Credo check
echo "🔍 Running Credo analysis to verify improvements..."
echo "Before fixes: ~4,325 warnings"

if command -v mix >/dev/null 2>&1; then
    NEW_COUNT=$(mix credo --strict 2>&1 | grep -o '[0-9]* warnings' | head -1 | grep -o '[0-9]*' || echo "unknown")
    echo "After fixes: $NEW_COUNT warnings"

    if [[ "$NEW_COUNT" =~ ^[0-9]+$ ]] && [[ "$NEW_COUNT" -lt 4000 ]]; then
        echo "✅ Significant improvement achieved!"
    fi
fi

echo ""
echo "📋 SUMMARY OF FIXES"
echo "==================="
echo "🗺️  Unsafe map access patterns: $UNSAFE_MAP_FIXES files"
echo "📏 Inefficient length/count patterns: $LENGTH_FIXES files"
echo "📄 Files needing manual reraise review: see above"
echo ""
echo "💾 Backup location: $BACKUP_DIR"
echo "🔍 Run 'mix credo --strict' to see remaining issues"
echo ""
echo "✅ Bulk fixes completed successfully!"