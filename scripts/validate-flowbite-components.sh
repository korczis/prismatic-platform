#!/bin/bash

# Flowbite LLM Component Validation Script
# Enforces Flowbite component usage across documentation and templates
# Authority: ARCHER SUPREME (COSMIC CLEARANCE)
# Doctrine: NO MERCY, NO DOUBTS + NO WAY BACK

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

# Counters
VIOLATIONS=0
WARNINGS=0
CHECKS_PASSED=0

echo -e "${PURPLE}🏛️ FLOWBITE LLM COMPONENT VALIDATION${NC}"
echo -e "${PURPLE}═══════════════════════════════════════${NC}"
echo -e "Authority: ${PURPLE}ARCHER SUPREME${NC} (COSMIC CLEARANCE)"
echo -e "Doctrine: ${YELLOW}NO MERCY, NO DOUBTS${NC} + ${PURPLE}NO WAY BACK${NC}"
echo ""

# Function to report violation
report_violation() {
    local file="$1"
    local line="$2"
    local issue="$3"
    local severity="${4:-ERROR}"

    if [[ "$severity" == "ERROR" ]]; then
        echo -e "${RED}❌ VIOLATION${NC}: $file:$line"
        echo -e "   ${RED}Issue${NC}: $issue"
        ((VIOLATIONS++))
    else
        echo -e "${YELLOW}⚠️  WARNING${NC}: $file:$line"
        echo -e "   ${YELLOW}Issue${NC}: $issue"
        ((WARNINGS++))
    fi
    echo ""
}

# Function to report success
report_success() {
    local check="$1"
    echo -e "${GREEN}✅ PASSED${NC}: $check"
    ((CHECKS_PASSED++))
}

echo -e "${BLUE}🔍 Scanning for component compliance violations...${NC}"
echo ""

# Check 1: Forbidden markdown blockquote alerts in critical files
echo -e "${BLUE}📋 Check 1: Alert Component Compliance${NC}"

critical_files=(
    "CLAUDE.md"
    "AGENTS.md"
    ".aiad/policies/*.policy.md"
)

forbidden_blockquote_patterns=(
    "> \*\*⚠️"
    "> \*\*🚨"
    "> \*\*❌"
    "> \*\*✅"
    "> \*\*💡"
    "> \*\*📋"
)

for pattern in "${critical_files[@]}"; do
    while IFS= read -r -d '' file; do
        line_num=1
        while IFS= read -r line; do
            for forbidden in "${forbidden_blockquote_patterns[@]}"; do
                if echo "$line" | grep -qE "$forbidden"; then
                    report_violation "$file" "$line_num" "Using markdown blockquote instead of Flowbite alert component: $line"
                fi
            done
            ((line_num++))
        done < "$file"
    done < <(find "$PROJECT_ROOT" -path "*/$pattern" -type f -print0 2>/dev/null || true)
done

# Check 2: Missing Flowbite alert structure in documentation
echo -e "${BLUE}📋 Check 2: Flowbite Alert Structure${NC}"

required_alert_files=(
    "CLAUDE.md"
    "AGENTS.md"
)

for file in "${required_alert_files[@]}"; do
    if [[ -f "$PROJECT_ROOT/$file" ]]; then
        # Check for proper Flowbite alert div structure
        if ! grep -q 'class="flex p-4.*text-.*rounded-lg bg-.*border.*role="alert"' "$PROJECT_ROOT/$file"; then
            report_violation "$file" "0" "Missing required Flowbite alert components - critical sections should use proper alert styling"
        fi

        # Check for proper SVG icons in alerts
        if grep -q 'class="flex p-4.*role="alert"' "$PROJECT_ROOT/$file"; then
            if ! grep -q 'class="flex-shrink-0 inline w-4 h-4.*' "$PROJECT_ROOT/$file"; then
                report_violation "$file" "0" "Flowbite alerts missing proper SVG icon structure"
            fi
        fi
    fi
done

# Check 3: Badge component compliance
echo -e "${BLUE}📋 Check 3: Badge Component Compliance${NC}"

badge_files=(
    "CLAUDE.md"
    "AGENTS.md"
    ".aiad/policies/*.policy.md"
)

# Check for status indicators that should use badges
status_patterns=(
    "MANDATORY"
    "COSMIC CLEARANCE"
    "NMND"
    "NWB"
    "ARCHER SUPREME"
    "PERFECT"
    "CRITICAL"
    "ACTIVE"
)

for pattern in "${badge_files[@]}"; do
    while IFS= read -r -d '' file; do
        line_num=1
        while IFS= read -r line; do
            for status in "${status_patterns[@]}"; do
                # Check if status appears in text but not in proper badge format
                if echo "$line" | grep -q "\\*\\*$status\\*\\*" && ! echo "$line" | grep -q 'class="bg-.*text-.*px-2\.5 py-0\.5 rounded"'; then
                    # Skip if it's in a heading or certain contexts where badges aren't appropriate
                    if ! echo "$line" | grep -qE '^#{1,6}|^\*\*Version\*\*:|^\*\*Authority\*\*:'; then
                        report_violation "$file" "$line_num" "Status '$status' should use Flowbite badge component instead of bold text" "WARNING"
                    fi
                fi
            done
            ((line_num++))
        done < "$file"
    done < <(find "$PROJECT_ROOT" -path "*/$pattern" -type f -print0 2>/dev/null || true)
done

# Check 4: Card component usage for metrics and content groups
echo -e "${BLUE}📋 Check 4: Card Component Structure${NC}"

metric_files=(
    "CLAUDE.md"
    "AGENTS.md"
)

for file in "${metric_files[@]}"; do
    if [[ -f "$PROJECT_ROOT/$file" ]]; then
        # Check if files with metrics have proper card structure
        if grep -qE '(agents|commands|apps|quality|performance).*[0-9]+' "$PROJECT_ROOT/$file"; then
            # Should have card grid structure
            if ! grep -q 'class="grid.*gap.*lg:grid-cols' "$PROJECT_ROOT/$file"; then
                report_violation "$file" "0" "Metrics should be displayed in Flowbite card grid layout"
            fi

            # Should have card styling
            if ! grep -q 'class="p-6 bg-.*border border-.*rounded-lg"' "$PROJECT_ROOT/$file"; then
                report_violation "$file" "0" "Missing Flowbite card component structure for metrics display"
            fi
        fi
    fi
done

# Check 5: Color system compliance
echo -e "${BLUE}📋 Check 5: Color System Compliance${NC}"

template_files=(
    "sites/promo/templates/**/*.html"
    "apps/*/lib/*/components/**/*.ex"
)

forbidden_color_patterns=(
    'dark:bg-'  # Should use direct classes since site is always dark
    'class=".*bg-white'  # Should use dark theme colors
    'text-black'  # Should use light text colors
)

for pattern in "${template_files[@]}"; do
    while IFS= read -r -d '' file; do
        line_num=1
        while IFS= read -r line; do
            for forbidden in "${forbidden_color_patterns[@]}"; do
                if echo "$line" | grep -qE "$forbidden"; then
                    report_violation "$file" "$line_num" "Color system violation: $forbidden - should use dark theme direct classes"
                fi
            done
            ((line_num++))
        done < "$file"
    done < <(find "$PROJECT_ROOT" -path "*/$pattern" -type f -print0 2>/dev/null || true)
done

# Check 6: Typography hierarchy compliance
echo -e "${BLUE}📋 Check 6: Typography Hierarchy${NC}"

if [[ -f "$PROJECT_ROOT/CLAUDE.md" ]]; then
    # Check for consistent heading structure
    h1_count=$(grep -c '^# ' "$PROJECT_ROOT/CLAUDE.md" || true)
    h2_count=$(grep -c '^## ' "$PROJECT_ROOT/CLAUDE.md" || true)
    h3_count=$(grep -c '^### ' "$PROJECT_ROOT/CLAUDE.md" || true)

    if [[ $h1_count -gt 1 ]]; then
        report_violation "CLAUDE.md" "0" "Multiple H1 headings found - should have only one primary heading" "WARNING"
    fi

    if [[ $h1_count -eq 0 ]]; then
        report_violation "CLAUDE.md" "0" "No H1 heading found - document should start with primary heading"
    fi
fi

# Check 7: Responsive design compliance for templates
echo -e "${BLUE}📋 Check 7: Responsive Design Compliance${NC}"

html_templates=(
    "sites/promo/templates/**/*.html"
)

for pattern in "${html_templates[@]}"; do
    while IFS= read -r -d '' file; do
        line_num=1
        while IFS= read -r line; do
            # Check for md: breakpoint usage instead of lg: for grids
            if echo "$line" | grep -qE 'md:grid-cols' && echo "$line" | grep -qvE 'lg:grid-cols'; then
                report_violation "$file" "$line_num" "Should use 'lg:grid-cols' instead of 'md:grid-cols' for sidebar layouts"
            fi

            # Check for sidebar without proper visibility classes
            if echo "$line" | grep -qE 'space-y-6"' && ! echo "$line" | grep -qE 'hidden lg:block'; then
                report_violation "$file" "$line_num" "Sidebar div should have 'hidden lg:block' classes to prevent mobile overlap"
            fi

            ((line_num++))
        done < "$file"
    done < <(find "$PROJECT_ROOT" -path "*/$pattern" -type f -print0 2>/dev/null || true)
done

# Summary
echo ""
echo -e "${PURPLE}📊 VALIDATION SUMMARY${NC}"
echo -e "${PURPLE}════════════════════${NC}"
echo -e "Checks Passed: ${GREEN}$CHECKS_PASSED${NC}"
echo -e "Warnings: ${YELLOW}$WARNINGS${NC}"
echo -e "Violations: ${RED}$VIOLATIONS${NC}"

if [[ $VIOLATIONS -eq 0 && $WARNINGS -eq 0 ]]; then
    echo ""
    echo -e "${GREEN}🏆 FLOWBITE COMPLIANCE: PERFECT${NC}"
    echo -e "${GREEN}All components meet Flowbite LLM standards${NC}"
    exit 0
elif [[ $VIOLATIONS -eq 0 ]]; then
    echo ""
    echo -e "${YELLOW}⚠️  FLOWBITE COMPLIANCE: WARNINGS PRESENT${NC}"
    echo -e "${YELLOW}$WARNINGS warnings found - consider addressing for perfect compliance${NC}"
    exit 0
else
    echo ""
    echo -e "${RED}❌ FLOWBITE COMPLIANCE: FAILED${NC}"
    echo -e "${RED}$VIOLATIONS violations must be fixed before commit${NC}"
    echo ""
    echo -e "${PURPLE}ARCHER SUPREME ENFORCEMENT${NC}: NO MERCY, NO DOUBTS"
    echo -e "Fix all violations and re-run validation."
    exit 1
fi