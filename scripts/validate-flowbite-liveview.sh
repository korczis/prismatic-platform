#!/usr/bin/env bash
set -euo pipefail
# Flowbite LiveView Compliance Validator
# Enforces Flowbite LLM best practices across Phoenix LiveView templates
# Policy: .aiad/policies/flowbite-liveview-compliance.policy.md

LIVEVIEW_DIR="apps/prismatic_web/lib/prismatic_web/live"
ERRORS=0
WARNINGS=0
CHECKED_FILES=0

# Colors
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo "=== Flowbite LiveView Compliance Validation ==="
echo ""

# Function to check if file is a template
is_template_file() {
    local file="$1"
    [[ "$file" =~ \.html\.heex$ ]]
}

# Function to check if file should be skipped
should_skip_file() {
    local file="$1"
    # Skip test files and disabled files
    [[ "$file" =~ \.disabled$ ]] || [[ "$file" =~ _test\.heex$ ]]
}

# R1: Check page container structure
echo "--- R1: Page Container Structure Check ---"
R1_ERRORS=0
for template in $(find "$LIVEVIEW_DIR" -name "*.html.heex" -type f); do
    if should_skip_file "$template"; then continue; fi

    ((CHECKED_FILES++))

    # Check for proper page container with responsive padding
    if ! grep -qP 'class="[^"]*p-4[^"]*sm:p-6' "$template" 2>/dev/null; then
        # Check for alternative valid patterns
        if ! grep -qP 'class="[^"]*p-6[^"]*space-y-6' "$template" 2>/dev/null; then
            echo -e "${RED}ERROR${NC}: $template"
            echo "  Missing proper page container structure (p-4 sm:p-6 space-y-6)"
            ((R1_ERRORS++))
            ((ERRORS++))
        fi
    fi
done

if [ $R1_ERRORS -eq 0 ]; then
    echo -e "${GREEN}PASS${NC}: All templates have proper page container structure"
else
    echo -e "${RED}FAIL${NC}: $R1_ERRORS templates missing proper page container structure"
fi
echo ""

# R2: Check responsive grid usage
echo "--- R2: Responsive Grid Patterns Check ---"
R2_WARNINGS=0
for template in $(find "$LIVEVIEW_DIR" -name "*.html.heex" -type f); do
    if should_skip_file "$template"; then continue; fi

    # Check for non-responsive grids (just "grid-cols-X" without breakpoint)
    if grep -qP 'grid-cols-[0-9]+(?!\s|")' "$template" 2>/dev/null; then
        if ! grep -qP 'sm:grid-cols-|md:grid-cols-|lg:grid-cols-|xl:grid-cols-' "$template" 2>/dev/null; then
            echo -e "${YELLOW}WARN${NC}: $template uses non-responsive grid classes"
            ((R2_WARNINGS++))
            ((WARNINGS++))
        fi
    fi
done

if [ $R2_WARNINGS -eq 0 ]; then
    echo -e "${GREEN}PASS${NC}: All grids use responsive patterns"
else
    echo -e "${YELLOW}WARN${NC}: $R2_WARNINGS templates use non-responsive grids"
fi
echo ""

# R3: Check dark theme class consistency
echo "--- R3: Dark Theme Classes Check ---"
R3_ERRORS=0
for template in $(find "$LIVEVIEW_DIR" -name "*.html.heex" -type f); do
    if should_skip_file "$template"; then continue; fi

    # Check for conditional dark classes (should use direct classes)
    if grep -qP 'dark:' "$template" 2>/dev/null; then
        echo -e "${RED}ERROR${NC}: $template"
        echo "  Uses conditional dark: classes instead of direct dark classes"
        ((R3_ERRORS++))
        ((ERRORS++))
    fi

    # Check for inconsistent background usage
    if grep -qP 'bg-white[^/]' "$template" 2>/dev/null; then
        echo -e "${RED}ERROR${NC}: $template"
        echo "  Uses light backgrounds (should use dark theme: bg-gray-800, bg-white/[0.03], etc.)"
        ((R3_ERRORS++))
        ((ERRORS++))
    fi
done

if [ $R3_ERRORS -eq 0 ]; then
    echo -e "${GREEN}PASS${NC}: All templates use direct dark theme classes"
else
    echo -e "${RED}FAIL${NC}: $R3_ERRORS templates have dark theme inconsistencies"
fi
echo ""

# R4: Check button patterns
echo "--- R4: Button Patterns Check ---"
R4_WARNINGS=0
for template in $(find "$LIVEVIEW_DIR" -name "*.html.heex" -type f); do
    if should_skip_file "$template"; then continue; fi

    # Check for buttons without proper Flowbite classes
    button_lines=$(grep -n '<button' "$template" 2>/dev/null || true)
    if [ -n "$button_lines" ]; then
        while IFS= read -r line; do
            line_num=$(echo "$line" | cut -d: -f1)
            line_content=$(echo "$line" | cut -d: -f2-)

            # Check if button has proper styling
            if ! echo "$line_content" | grep -qP 'px-[0-9]+.*py-[0-9]+.*text-sm.*font-medium.*rounded-lg' 2>/dev/null; then
                echo -e "${YELLOW}WARN${NC}: $template:$line_num"
                echo "  Button may not follow Flowbite patterns"
                ((R4_WARNINGS++))
                ((WARNINGS++))
                break  # Only report once per file
            fi
        done <<< "$button_lines"
    fi
done

if [ $R4_WARNINGS -eq 0 ]; then
    echo -e "${GREEN}PASS${NC}: All buttons follow Flowbite patterns"
else
    echo -e "${YELLOW}WARN${NC}: $R4_WARNINGS templates may have non-Flowbite button styles"
fi
echo ""

# R5: Check Alpine.js usage patterns
echo "--- R5: Alpine.js Patterns Check ---"
R5_INFO=0
alpine_files=0
for template in $(find "$LIVEVIEW_DIR" -name "*.html.heex" -type f); do
    if should_skip_file "$template"; then continue; fi

    if grep -qP 'x-data|x-show|x-bind|@click' "$template" 2>/dev/null; then
        ((alpine_files++))

        # Check for proper Alpine.js transition patterns
        if grep -qP 'x-show' "$template" 2>/dev/null; then
            if ! grep -qP 'x-transition' "$template" 2>/dev/null; then
                echo -e "${BLUE}INFO${NC}: $template uses x-show but no x-transition (consider adding smooth transitions)"
                ((R5_INFO++))
            fi
        fi
    fi
done

echo -e "${GREEN}INFO${NC}: Found Alpine.js usage in $alpine_files templates"
if [ $R5_INFO -gt 0 ]; then
    echo -e "${BLUE}INFO${NC}: $R5_INFO templates could benefit from transition improvements"
fi
echo ""

# R6: Check form patterns
echo "--- R6: Form Patterns Check ---"
R6_WARNINGS=0
for template in $(find "$LIVEVIEW_DIR" -name "*.html.heex" -type f); do
    if should_skip_file "$template"; then continue; fi

    # Check for forms with proper spacing
    if grep -qP '<form' "$template" 2>/dev/null; then
        if ! grep -qP 'class="[^"]*space-y-[0-9]+' "$template" 2>/dev/null; then
            echo -e "${YELLOW}WARN${NC}: $template"
            echo "  Form may be missing proper spacing (space-y-*)"
            ((R6_WARNINGS++))
            ((WARNINGS++))
        fi
    fi
done

if [ $R6_WARNINGS -eq 0 ]; then
    echo -e "${GREEN}PASS${NC}: All forms use proper spacing patterns"
else
    echo -e "${YELLOW}WARN${NC}: $R6_WARNINGS forms may need spacing improvements"
fi
echo ""

# Summary
echo "=== Summary ==="
echo -e "Files checked: ${CHECKED_FILES}"
echo -e "Errors: ${RED}$ERRORS${NC} | Warnings: ${YELLOW}$WARNINGS${NC}"

# Priority file analysis
echo ""
echo "=== Priority Files Analysis ==="
priority_files=(
    "dashboard_live.html.heex"
    "labs/.*\.html\.heex"
    "osint/.*\.html\.heex"
    "dd/.*\.html\.heex"
    "perimeter/.*\.html\.heex"
)

priority_found=0
for pattern in "${priority_files[@]}"; do
    found_files=$(find "$LIVEVIEW_DIR" -name "*.html.heex" -type f | grep -E "$pattern" | wc -l)
    if [ "$found_files" -gt 0 ]; then
        ((priority_found+=found_files))
        echo -e "${BLUE}Priority pattern${NC}: $pattern -> $found_files files"
    fi
done

if [ $priority_found -eq 0 ]; then
    echo -e "${YELLOW}NOTE${NC}: No priority pattern files found (they may use inline templates)"
else
    echo -e "${GREEN}INFO${NC}: Found $priority_found priority template files"
fi

echo ""
if [ $ERRORS -gt 0 ]; then
    echo -e "${RED}FAILED${NC}: Fix $ERRORS error(s) before proceeding"
    echo ""
    echo "=== Recommended Actions ==="
    echo "1. Update templates to use proper page container structure (p-4 sm:p-6 space-y-6)"
    echo "2. Remove conditional dark: classes and use direct dark theme classes"
    echo "3. Fix light background usage (bg-white -> bg-gray-800 or bg-white/[0.03])"
    echo "4. Review button and form patterns for Flowbite compliance"
    exit 1
else
    echo -e "${GREEN}PASSED${NC}: All critical Flowbite checks passed"
    if [ $WARNINGS -gt 0 ]; then
        echo -e "${YELLOW}NOTE${NC}: Consider addressing $WARNINGS warning(s) for optimal compliance"
    fi
    exit 0
fi