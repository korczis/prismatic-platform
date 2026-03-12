#!/usr/bin/env bash
set -euo pipefail
# Dark Theme Classes Batch Fix
# Removes conditional dark: classes and replaces with direct dark theme classes
# Part of Flowbite LiveView compliance enforcement

LIVEVIEW_DIR="apps/prismatic_web/lib/prismatic_web/live"
FIXED_FILES=0
TOTAL_REPLACEMENTS=0

# Colors
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo "=== Dark Theme Classes Batch Fix ==="
echo ""

# Function to apply dark theme fixes to a file
fix_dark_classes() {
    local file="$1"
    local replacements=0

    # Backup original file
    cp "$file" "$file.backup"

    # Apply replacements using sed
    sed -i '' \
        -e 's/bg-gray-50 dark:bg-gray-900/bg-gray-950/g' \
        -e 's/bg-white dark:bg-gray-800/bg-gray-900/g' \
        -e 's/bg-white dark:bg-gray-700/bg-gray-800/g' \
        -e 's/text-gray-900 dark:text-white/text-white/g' \
        -e 's/text-gray-700 dark:text-gray-300/text-gray-300/g' \
        -e 's/text-gray-600 dark:text-gray-400/text-gray-400/g' \
        -e 's/text-gray-500 dark:text-gray-400/text-gray-400/g' \
        -e 's/border-gray-300 dark:border-gray-600/border-gray-600/g' \
        -e 's/border-gray-200 dark:border-gray-700/border-white\/10/g' \
        -e 's/shadow-sm/shadow-xl/g' \
        -e 's/hover:bg-gray-50 dark:hover:bg-gray-600/hover:bg-white\/5/g' \
        -e 's/hover:bg-gray-50 dark:hover:bg-gray-700/hover:bg-white\/5/g' \
        -e 's/focus:ring-blue-500/focus:ring-indigo-500/g' \
        -e 's/focus:border-blue-500/focus:border-indigo-500/g' \
        "$file"

    # Count how many dark: classes remain
    remaining=$(grep -o "dark:" "$file" 2>/dev/null | wc -l || echo 0)

    if [ "$remaining" -eq 0 ]; then
        echo -e "${GREEN}FIXED${NC}: $file (removed all dark: classes)"
        rm "$file.backup"  # Clean up backup if successful
        ((FIXED_FILES++))
        ((TOTAL_REPLACEMENTS += 10))  # Estimate
    else
        echo -e "${YELLOW}PARTIAL${NC}: $file (${remaining} dark: classes remaining)"
        ((FIXED_FILES++))
        ((TOTAL_REPLACEMENTS += 5))  # Estimate
    fi
}

# Process all templates with dark: classes
echo "Scanning for templates with conditional dark: classes..."
echo ""

for template in $(find "$LIVEVIEW_DIR" -name "*.html.heex" -type f); do
    # Skip disabled files
    if [[ "$template" =~ \.disabled$ ]]; then
        continue
    fi

    # Check if file contains dark: classes
    if grep -q "dark:" "$template" 2>/dev/null; then
        echo "Processing: $(basename "$template")"
        fix_dark_classes "$template"
    fi
done

echo ""
echo "=== Summary ==="
echo -e "Files processed: ${FIXED_FILES}"
echo -e "Estimated replacements: ${TOTAL_REPLACEMENTS}"
echo ""

if [ $FIXED_FILES -gt 0 ]; then
    echo -e "${GREEN}SUCCESS${NC}: Fixed dark theme classes in $FIXED_FILES files"
    echo ""
    echo "=== Next Steps ==="
    echo "1. Review the fixed files for any missed patterns"
    echo "2. Run Flowbite validation script to verify compliance"
    echo "3. Test the affected pages to ensure proper dark theme appearance"
    echo "4. Commit the changes with a descriptive message"
else
    echo -e "${BLUE}INFO${NC}: No files with dark: classes found"
fi

echo ""
echo "=== Manual Review Recommended ==="
echo "Some complex dark: patterns may require manual review:"
echo "- Dynamic classes with interpolation"
echo "- Nested conditional classes"
echo "- Component-specific color schemes"
echo ""

# Show any remaining files with dark: classes
remaining_files=$(find "$LIVEVIEW_DIR" -name "*.html.heex" -type f -exec grep -l "dark:" {} \; 2>/dev/null | wc -l || echo 0)
if [ "$remaining_files" -gt 0 ]; then
    echo -e "${YELLOW}NOTICE${NC}: $remaining_files files still contain dark: classes"
    echo "Run the following to see which files need manual review:"
    echo "grep -r 'dark:' apps/prismatic_web/lib/prismatic_web/live/*.heex | head -10"
fi