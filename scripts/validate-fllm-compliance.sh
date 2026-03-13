#!/bin/bash
# FLLM (Flowbite LLM) Universal Compliance Validation
# Authority: ARCHER SUPREME (COSMIC CLEARANCE)
# Doctrine: 3NL+NMND+NWB+FLLM
# Version: 2.0.0

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
VALIDATION_RESULTS_DIR="$PROJECT_ROOT/.fllm-validation"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
RESULTS_FILE="$VALIDATION_RESULTS_DIR/fllm_validation_$TIMESTAMP.json"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Create results directory
mkdir -p "$VALIDATION_RESULTS_DIR"

echo -e "${CYAN}🛡️  FLLM Universal Compliance Validation${NC}"
echo -e "${CYAN}Authority: ARCHER SUPREME (COSMIC CLEARANCE)${NC}"
echo -e "${CYAN}Doctrine: 3NL+NMND+NWB+FLLM${NC}"
echo ""

# Initialize results
RESULTS='{
  "timestamp": "'$TIMESTAMP'",
  "validation_version": "2.0.0",
  "doctrine": "3NL+NMND+NWB+FLLM",
  "authority": "ARCHER_SUPREME_COSMIC_CLEARANCE",
  "results": {
    "component_compliance": {},
    "color_system_compliance": {},
    "typography_compliance": {},
    "responsive_design_compliance": {},
    "documentation_compliance": {},
    "agent_compliance": {}
  },
  "violations": [],
  "summary": {
    "total_files_checked": 0,
    "violations_found": 0,
    "compliance_score": 0,
    "blocking_issues": 0
  }
}'

# Validation functions

validate_component_compliance() {
    echo -e "${BLUE}🔍 Validating Component Compliance...${NC}"
    local violations=0
    local files_checked=0

    # Check for non-Flowbite alert patterns (markdown blockquotes used as alerts)
    while IFS= read -r -d '' file; do
        ((files_checked++))

        # Check for markdown blockquote alerts
        if grep -q "^> \*\*⚠️\|^> \*\*💡\|^> \*\*🚨" "$file"; then
            echo -e "${RED}❌ VIOLATION: $file uses markdown blockquotes for alerts (must use Flowbite alert components)${NC}"
            ((violations++))
        fi

        # Check for missing Flowbite alert components in documentation
        if [[ "$file" == *.md ]] && grep -q "CRITICAL\|WARNING\|ERROR\|INFO" "$file"; then
            if ! grep -q 'class="flex p-4.*alert"' "$file"; then
                # Only flag as violation if it's clearly meant to be an alert
                if grep -q "🚨\|⚠️\|❌\|💡" "$file"; then
                    echo -e "${YELLOW}⚠️  WARNING: $file has alert-like content but may not use proper Flowbite alert components${NC}"
                fi
            fi
        fi

        # Check for proper badge usage
        if [[ "$file" == *.md ]] && grep -q "MANDATORY\|CRITICAL\|COSMIC\|ARCHER" "$file"; then
            if ! grep -q 'class=".*bg-.*-600.*text-white.*px-2\.5.*py-0\.5.*rounded' "$file"; then
                # Check if badges are used properly
                if ! grep -q '<span class="bg-.*-.*".*</span>' "$file"; then
                    echo -e "${YELLOW}⚠️  INFO: $file contains status terms but may not use proper Flowbite badge components${NC}"
                fi
            fi
        fi

    done < <(find "$PROJECT_ROOT" \( -name "*.md" -o -name "*.html" -o -name "*.heex" -o -name "*.eex" \) -not -path "*/node_modules/*" -not -path "*/.git/*" -print0)

    echo -e "${GREEN}✅ Component compliance check: $files_checked files checked, $violations violations${NC}"

    # Update results JSON
    RESULTS=$(echo "$RESULTS" | jq ".results.component_compliance = {
        \"files_checked\": $files_checked,
        \"violations\": $violations,
        \"status\": \"$([ $violations -eq 0 ] && echo "COMPLIANT" || echo "VIOLATIONS_FOUND")\"
    }")

    return $violations
}

validate_color_system_compliance() {
    echo -e "${PURPLE}🎨 Validating Color System Compliance...${NC}"
    local violations=0
    local files_checked=0

    while IFS= read -r -d '' file; do
        ((files_checked++))

        # Check for forbidden dark: prefixes when site is always dark
        if [[ "$file" == *"promo"* ]] && grep -q "dark:" "$file"; then
            echo -e "${RED}❌ VIOLATION: $file uses 'dark:' prefixes (site is always dark, use direct classes)${NC}"
            ((violations++))
        fi

        # Check for hardcoded color values
        if grep -q "#[0-9a-fA-F]\{3,6\}\|rgb(\|rgba(" "$file"; then
            echo -e "${RED}❌ VIOLATION: $file contains hardcoded color values (must use Tailwind/Flowbite classes)${NC}"
            ((violations++))
        fi

        # Check for non-standard color usage in documentation
        if [[ "$file" == *.md ]] && grep -q "bg-.*-[0-9]" "$file"; then
            # Check if colors follow Flowbite patterns
            if ! grep -qE "bg-(gray|red|orange|yellow|green|blue|indigo|purple|pink)-(50|100|200|300|400|500|600|700|800|900)" "$file"; then
                echo -e "${YELLOW}⚠️  WARNING: $file may use non-standard color patterns${NC}"
            fi
        fi

    done < <(find "$PROJECT_ROOT" \( -name "*.md" -o -name "*.html" -o -name "*.heex" -o -name "*.eex" -o -name "*.css" \) -not -path "*/node_modules/*" -not -path "*/.git/*" -print0)

    echo -e "${GREEN}✅ Color system compliance check: $files_checked files checked, $violations violations${NC}"

    RESULTS=$(echo "$RESULTS" | jq ".results.color_system_compliance = {
        \"files_checked\": $files_checked,
        \"violations\": $violations,
        \"status\": \"$([ $violations -eq 0 ] && echo "COMPLIANT" || echo "VIOLATIONS_FOUND")\"
    }")

    return $violations
}

validate_typography_compliance() {
    echo -e "${CYAN}📝 Validating Typography Compliance...${NC}"
    local violations=0
    local files_checked=0

    while IFS= read -r -d '' file; do
        ((files_checked++))

        # Check for proper heading hierarchy in documentation
        if [[ "$file" == *.md ]]; then
            # Check for inconsistent heading styles
            if grep -q "text-.*xl.*font-.*bold\|text-.*lg.*font-.*semibold" "$file"; then
                # Validate against Flowbite typography standards
                if ! grep -qE "text-(4xl|3xl|2xl|xl|lg).*font-(bold|semibold|medium)" "$file"; then
                    echo -e "${YELLOW}⚠️  INFO: $file may not follow Flowbite typography hierarchy${NC}"
                fi
            fi
        fi

        # Check for inline code styling
        if grep -q '`[^`]*`' "$file" && [[ "$file" == *.md ]]; then
            # Should use proper code styling in rendered components
            if grep -q '<code' "$file" && ! grep -q 'class="bg-gray-700.*text-gray-200.*px-2.*py-1.*rounded' "$file"; then
                echo -e "${YELLOW}⚠️  INFO: $file has code elements that may not use Flowbite code styling${NC}"
            fi
        fi

    done < <(find "$PROJECT_ROOT" \( -name "*.md" -o -name "*.html" -o -name "*.heex" -o -name "*.eex" \) -not -path "*/node_modules/*" -not -path "*/.git/*" -print0)

    echo -e "${GREEN}✅ Typography compliance check: $files_checked files checked, $violations violations${NC}"

    RESULTS=$(echo "$RESULTS" | jq ".results.typography_compliance = {
        \"files_checked\": $files_checked,
        \"violations\": $violations,
        \"status\": \"$([ $violations -eq 0 ] && echo "COMPLIANT" || echo "VIOLATIONS_FOUND")\"
    }")

    return $violations
}

validate_responsive_design_compliance() {
    echo -e "${GREEN}📱 Validating Responsive Design Compliance...${NC}"
    local violations=0
    local files_checked=0

    while IFS= read -r -d '' file; do
        ((files_checked++))

        # Check for proper grid breakpoint usage
        if grep -q "md:grid-cols-" "$file" && [[ "$file" == *"promo"* ]]; then
            echo -e "${RED}❌ VIOLATION: $file uses 'md:grid-cols-*' (must use 'lg:grid-cols-*' for promo site)${NC}"
            ((violations++))
        fi

        # Check for sidebar without proper responsive classes
        if grep -q "sidebar\|space-y-6" "$file" && ! grep -q "hidden lg:block" "$file"; then
            echo -e "${YELLOW}⚠️  WARNING: $file may have sidebar without proper responsive classes${NC}"
        fi

        # Validate grid column usage
        if grep -q "lg:col-span-[0-9]" "$file" && ! grep -q "lg:grid-cols-[0-9]" "$file"; then
            echo -e "${YELLOW}⚠️  WARNING: $file uses column spans without matching grid declaration${NC}"
        fi

    done < <(find "$PROJECT_ROOT" \( -name "*.html" -o -name "*.heex" -o -name "*.eex" \) -not -path "*/node_modules/*" -not -path "*/.git/*" -print0)

    echo -e "${GREEN}✅ Responsive design compliance check: $files_checked files checked, $violations violations${NC}"

    RESULTS=$(echo "$RESULTS" | jq ".results.responsive_design_compliance = {
        \"files_checked\": $files_checked,
        \"violations\": $violations,
        \"status\": \"$([ $violations -eq 0 ] && echo "COMPLIANT" || echo "VIOLATIONS_FOUND")\"
    }")

    return $violations
}

validate_documentation_compliance() {
    echo -e "${YELLOW}📚 Validating Documentation Compliance...${NC}"
    local violations=0
    local files_checked=0

    # Check core documentation files for FLLM compliance
    local core_files=("CLAUDE.md" "AGENTS.md" "README.md")

    for core_file in "${core_files[@]}"; do
        if [[ -f "$PROJECT_ROOT/$core_file" ]]; then
            ((files_checked++))

            # Check for FLLM mention in doctrine
            if ! grep -q "FLLM\|Flowbite LLM" "$PROJECT_ROOT/$core_file"; then
                echo -e "${RED}❌ VIOLATION: $core_file missing FLLM doctrine integration${NC}"
                ((violations++))
            fi

            # Check for proper component usage
            if grep -q "CRITICAL\|MANDATORY\|WARNING" "$PROJECT_ROOT/$core_file"; then
                if ! grep -q 'class="flex p-4.*text-sm.*rounded-lg.*border.*alert' "$PROJECT_ROOT/$core_file"; then
                    echo -e "${YELLOW}⚠️  WARNING: $core_file may not use proper Flowbite alert components${NC}"
                fi
            fi
        fi
    done

    # Check AIAD policy files
    while IFS= read -r -d '' file; do
        ((files_checked++))

        if ! grep -q "flowbite\|FLLM" "$file" && grep -q "ui\|design\|component" "$file"; then
            echo -e "${YELLOW}⚠️  INFO: $file is UI-related but may not reference FLLM compliance${NC}"
        fi

    done < <(find "$PROJECT_ROOT/.aiad/policies" -name "*.policy.md" -print0 2>/dev/null || true)

    echo -e "${GREEN}✅ Documentation compliance check: $files_checked files checked, $violations violations${NC}"

    RESULTS=$(echo "$RESULTS" | jq ".results.documentation_compliance = {
        \"files_checked\": $files_checked,
        \"violations\": $violations,
        \"status\": \"$([ $violations -eq 0 ] && echo "COMPLIANT" || echo "VIOLATIONS_FOUND")\"
    }")

    return $violations
}

validate_agent_compliance() {
    echo -e "${PURPLE}🤖 Validating Agent Compliance...${NC}"
    local violations=0
    local files_checked=0

    # Check agent specification files
    while IFS= read -r -d '' file; do
        ((files_checked++))

        # Check for FLLM compliance in UI-related agents
        if grep -q "ui\|interface\|component\|design" "$file"; then
            if ! grep -q "flowbite\|FLLM" "$file"; then
                echo -e "${YELLOW}⚠️  WARNING: $file is UI-related but may not enforce FLLM compliance${NC}"
            fi
        fi

    done < <(find "$PROJECT_ROOT/.aiad/agents" -name "*.agent.md" -print0 2>/dev/null || true)

    echo -e "${GREEN}✅ Agent compliance check: $files_checked files checked, $violations violations${NC}"

    RESULTS=$(echo "$RESULTS" | jq ".results.agent_compliance = {
        \"files_checked\": $files_checked,
        \"violations\": $violations,
        \"status\": \"$([ $violations -eq 0 ] && echo "COMPLIANT" || echo "VIOLATIONS_FOUND")\"
    }")

    return $violations
}

# Execute validation pipeline
echo -e "${CYAN}🚀 Starting FLLM Universal Compliance Validation Pipeline...${NC}"

total_violations=0

validate_component_compliance || total_violations=$((total_violations + $?))
validate_color_system_compliance || total_violations=$((total_violations + $?))
validate_typography_compliance || total_violations=$((total_violations + $?))
validate_responsive_design_compliance || total_violations=$((total_violations + $?))
validate_documentation_compliance || total_violations=$((total_violations + $?))
validate_agent_compliance || total_violations=$((total_violations + $?))

# Calculate compliance score
total_files=$(echo "$RESULTS" | jq '.results | to_entries | map(.value.files_checked) | add')
compliance_score=$(echo "scale=2; (($total_files - $total_violations) / $total_files) * 100" | bc -l 2>/dev/null || echo "0")

# Update final results
RESULTS=$(echo "$RESULTS" | jq ".summary = {
    \"total_files_checked\": $total_files,
    \"violations_found\": $total_violations,
    \"compliance_score\": $compliance_score,
    \"blocking_issues\": $([ $total_violations -gt 0 ] && echo "1" || echo "0"),
    \"status\": \"$([ $total_violations -eq 0 ] && echo "FULLY_COMPLIANT" || echo "VIOLATIONS_REQUIRE_ATTENTION")\"
}")

# Save results
echo "$RESULTS" > "$RESULTS_FILE"

# Display summary
echo ""
echo -e "${CYAN}📊 FLLM COMPLIANCE VALIDATION SUMMARY${NC}"
echo -e "${CYAN}======================================${NC}"
echo -e "Total Files Checked: ${BLUE}$total_files${NC}"
echo -e "Violations Found: ${RED}$total_violations${NC}"
echo -e "Compliance Score: ${GREEN}$compliance_score%${NC}"

if [[ $total_violations -eq 0 ]]; then
    echo -e "${GREEN}✅ FLLM COMPLIANCE: PERFECT (100%)${NC}"
    echo -e "${GREEN}🏆 ARCHER SUPREME COSMIC CLEARANCE APPROVAL${NC}"
    exit 0
elif [[ $total_violations -lt 5 ]]; then
    echo -e "${YELLOW}⚠️  FLLM COMPLIANCE: MINOR VIOLATIONS DETECTED${NC}"
    echo -e "${YELLOW}🔧 RECOMMEND: Address violations to achieve perfect compliance${NC}"
    exit 1
else
    echo -e "${RED}❌ FLLM COMPLIANCE: CRITICAL VIOLATIONS DETECTED${NC}"
    echo -e "${RED}🚨 MANDATORY: Immediate violation resolution required${NC}"
    echo -e "${RED}🛡️ COSMIC CLEARANCE: Blocking until compliance achieved${NC}"
    exit 2
fi