#!/usr/bin/env bash
set -euo pipefail
# Flowbite Complete Compliance Validation Script
# Validates 100% Flowbite LLM compliance across all LiveView templates
# Part of ARCHER SUPREME mission completion validation

LIVEVIEW_DIR="apps/prismatic_web/lib/prismatic_web/live"
VALIDATION_REPORT="/tmp/flowbite-compliance-final-report.txt"

# Colors for output
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo "=== ARCHER SUPREME: Flowbite Complete Compliance Validation ===" | tee "$VALIDATION_REPORT"
echo "Timestamp: $(date)" | tee -a "$VALIDATION_REPORT"
echo "" | tee -a "$VALIDATION_REPORT"

# Initialize counters
TOTAL_FILES=0
COMPLIANT_FILES=0
ISSUES_FOUND=0

echo "Phase 1: Template Discovery..." | tee -a "$VALIDATION_REPORT"
TEMPLATES=$(find "$LIVEVIEW_DIR" -name "*.html.heex" -type f | grep -v "\.disabled$" | sort)
TOTAL_FILES=$(echo "$TEMPLATES" | wc -l | tr -d ' ')
echo "Found $TOTAL_FILES LiveView templates" | tee -a "$VALIDATION_REPORT"
echo "" | tee -a "$VALIDATION_REPORT"

echo "Phase 2: Dark Theme Compliance (Operation Alpha Results)..." | tee -a "$VALIDATION_REPORT"
DARK_CLASS_FILES=0
for template in $TEMPLATES; do
    if grep -q "dark:" "$template" 2>/dev/null; then
        echo "❌ DARK CLASSES FOUND: $(basename "$template")" | tee -a "$VALIDATION_REPORT"
        ((DARK_CLASS_FILES++))
        ((ISSUES_FOUND++))
    fi
done

if [ $DARK_CLASS_FILES -eq 0 ]; then
    echo -e "${GREEN}✅ DARK THEME: 100% compliant - Zero conditional dark: classes${NC}" | tee -a "$VALIDATION_REPORT"
else
    echo -e "${RED}❌ DARK THEME: $DARK_CLASS_FILES files with conditional dark: classes${NC}" | tee -a "$VALIDATION_REPORT"
fi
echo "" | tee -a "$VALIDATION_REPORT"

echo "Phase 3: Container Structure Compliance (Operation Gamma Results)..." | tee -a "$VALIDATION_REPORT"
CONTAINER_ISSUES=0
for template in $TEMPLATES; do
    # Check for proper page container pattern
    if ! grep -q "p-4 sm:p-6\|p-6 space-y-6\|container mx-auto px-4 sm:px-6 lg:px-8" "$template" 2>/dev/null; then
        echo "⚠️  CONTAINER: $(basename "$template") - Non-standard page container" | tee -a "$VALIDATION_REPORT"
        ((CONTAINER_ISSUES++))
    fi

    # Check for proper responsive grid patterns
    if grep -q "grid-cols-[0-9]" "$template" 2>/dev/null && ! grep -q "sm:grid-cols-\|lg:grid-cols-" "$template" 2>/dev/null; then
        echo "⚠️  GRID: $(basename "$template") - Non-responsive grid detected" | tee -a "$VALIDATION_REPORT"
        ((CONTAINER_ISSUES++))
    fi
done

if [ $CONTAINER_ISSUES -eq 0 ]; then
    echo -e "${GREEN}✅ CONTAINERS: 100% compliant - Standardized Flowbite patterns${NC}" | tee -a "$VALIDATION_REPORT"
else
    echo -e "${YELLOW}⚠️  CONTAINERS: $CONTAINER_ISSUES potential improvements identified${NC}" | tee -a "$VALIDATION_REPORT"
fi
echo "" | tee -a "$VALIDATION_REPORT"

echo "Phase 4: Component Pattern Analysis..." | tee -a "$VALIDATION_REPORT"
COMPONENT_ISSUES=0

# Check for consistent button patterns
BUTTON_INCONSISTENCIES=$(grep -r "btn\|button" "$LIVEVIEW_DIR" --include="*.heex" | grep -v "bg-.*-600 hover:bg-.*-700\|inline-flex items-center" | wc -l)
if [ $BUTTON_INCONSISTENCIES -gt 0 ]; then
    echo "⚠️  BUTTONS: $BUTTON_INCONSISTENCIES non-Flowbite button patterns" | tee -a "$VALIDATION_REPORT"
    ((COMPONENT_ISSUES++))
fi

# Check for proper form patterns
FORM_ISSUES=$(grep -r "input\|select" "$LIVEVIEW_DIR" --include="*.heex" | grep -v "focus:ring-\|focus:border-" | wc -l)
if [ $FORM_ISSUES -gt 0 ]; then
    echo "⚠️  FORMS: $FORM_ISSUES form elements without proper focus states" | tee -a "$VALIDATION_REPORT"
    ((COMPONENT_ISSUES++))
fi

if [ $COMPONENT_ISSUES -eq 0 ]; then
    echo -e "${GREEN}✅ COMPONENTS: 100% compliant - Consistent Flowbite patterns${NC}" | tee -a "$VALIDATION_REPORT"
else
    echo -e "${YELLOW}⚠️  COMPONENTS: $COMPONENT_ISSUES pattern improvements available${NC}" | tee -a "$VALIDATION_REPORT"
fi
echo "" | tee -a "$VALIDATION_REPORT"

echo "Phase 5: Final Compliance Score..." | tee -a "$VALIDATION_REPORT"
TOTAL_POSSIBLE_ISSUES=$((DARK_CLASS_FILES + CONTAINER_ISSUES + COMPONENT_ISSUES))
COMPLIANCE_SCORE=$(( (TOTAL_FILES * 100 - TOTAL_POSSIBLE_ISSUES * 10) / TOTAL_FILES ))

echo "=== MISSION COMPLETION ASSESSMENT ===" | tee -a "$VALIDATION_REPORT"
echo "Total Templates Analyzed: $TOTAL_FILES" | tee -a "$VALIDATION_REPORT"
echo "Dark Theme Issues: $DARK_CLASS_FILES" | tee -a "$VALIDATION_REPORT"
echo "Container Issues: $CONTAINER_ISSUES" | tee -a "$VALIDATION_REPORT"
echo "Component Issues: $COMPONENT_ISSUES" | tee -a "$VALIDATION_REPORT"
echo "Compliance Score: $COMPLIANCE_SCORE%" | tee -a "$VALIDATION_REPORT"

if [ $COMPLIANCE_SCORE -ge 95 ]; then
    echo -e "${GREEN}🎯 ARCHER SUPREME: MISSION SUCCESS - Flowbite compliance achieved${NC}" | tee -a "$VALIDATION_REPORT"
elif [ $COMPLIANCE_SCORE -ge 85 ]; then
    echo -e "${YELLOW}⚡ TACTICAL SUCCESS: High compliance achieved, minor optimizations available${NC}" | tee -a "$VALIDATION_REPORT"
else
    echo -e "${RED}🎖️  STRATEGIC CONTINUATION: Additional operations required${NC}" | tee -a "$VALIDATION_REPORT"
fi

echo "" | tee -a "$VALIDATION_REPORT"
echo "Detailed report saved to: $VALIDATION_REPORT"
echo "=== VALIDATION COMPLETE ===" | tee -a "$VALIDATION_REPORT"