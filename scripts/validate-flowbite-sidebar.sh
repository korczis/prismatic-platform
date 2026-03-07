#!/usr/bin/env bash
set -euo pipefail
# Flowbite Sidebar Layout Validator
# Enforces responsive sidebar patterns in promo site templates
# Policy: .aiad/policies/flowbite-sidebar-layout.policy.md

set -euo pipefail

TEMPLATES_DIR="sites/promo/templates"
ERRORS=0
WARNINGS=0

# Colors
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
NC='\033[0m'

echo "=== Flowbite Sidebar Layout Validation ==="
echo ""

# R1: Check that sidebar divs in grid layouts have 'hidden lg:block'
echo "--- R1: Sidebar 'hidden lg:block' Check ---"
for template in "$TEMPLATES_DIR"/*/*.html; do
    if [ ! -f "$template" ]; then continue; fi

    # Find lines with sidebar comments followed by div without hidden lg:block
    # Look for sidebar divs that are inside grid layouts
    if grep -q "lg:grid-cols" "$template" 2>/dev/null; then
        # Check if there's a space-y div without hidden lg:block (sidebar pattern)
        while IFS= read -r line; do
            if echo "$line" | grep -qP 'class="(?!.*hidden).*space-y' 2>/dev/null; then
                # Check if this is inside a grid context (rough heuristic)
                echo -e "${RED}ERROR${NC}: $template"
                echo "  Sidebar div missing 'hidden lg:block': $line"
                ((ERRORS++))
            fi
        done < <(grep -n 'class=".*space-y' "$template" 2>/dev/null || true)
    fi
done

if [ $ERRORS -eq 0 ]; then
    echo -e "${GREEN}PASS${NC}: All sidebar divs have 'hidden lg:block'"
fi
echo ""

# R2: Check grid containers use lg: breakpoint
echo "--- R2: Grid Breakpoint Check ---"
for template in "$TEMPLATES_DIR"/*/*.html; do
    if [ ! -f "$template" ]; then continue; fi

    if grep -qP 'md:grid-cols-[34]' "$template" 2>/dev/null; then
        echo -e "${YELLOW}WARN${NC}: $template uses md:grid-cols instead of lg:grid-cols"
        ((WARNINGS++))
    fi
done

if [ $WARNINGS -eq 0 ]; then
    echo -e "${GREEN}PASS${NC}: All grids use lg: breakpoint"
fi
echo ""

# R5: Check prose wrapper (no <p> wrapping section.content)
echo "--- R5: Prose Content Wrapper Check ---"
P_TAG_ERRORS=0
for template in "$TEMPLATES_DIR"/*/*.html; do
    if [ ! -f "$template" ]; then continue; fi

    if grep -qP '<p[^>]*>.*\{\{.*section\.content.*safe.*\}\}' "$template" 2>/dev/null; then
        echo -e "${RED}ERROR${NC}: $template wraps section.content in <p> tags"
        ((P_TAG_ERRORS++))
        ((ERRORS++))
    fi
done

if [ $P_TAG_ERRORS -eq 0 ]; then
    echo -e "${GREEN}PASS${NC}: No <p> tags wrapping section.content"
fi
echo ""

# Summary
echo "=== Summary ==="
echo -e "Errors: ${ERRORS} | Warnings: ${WARNINGS}"

if [ $ERRORS -gt 0 ]; then
    echo -e "${RED}FAILED${NC}: Fix $ERRORS error(s) before committing"
    exit 1
else
    echo -e "${GREEN}PASSED${NC}: All Flowbite sidebar checks passed"
    exit 0
fi
