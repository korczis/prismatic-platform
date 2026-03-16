#!/bin/bash

# ZERO DOCTRINE VIOLATION VALIDATION SCRIPT
# COSMIC CLEARANCE SECURITY AUDIT
# Authority: ARCHER SUPREME

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
TOTAL_VIOLATIONS=0
BINARY_TO_TERM_VIOLATIONS=0
STRING_TO_ATOM_VIOLATIONS=0
BARE_RESCUE_VIOLATIONS=0

echo -e "${BLUE}🔒 ZERO DOCTRINE SECURITY VALIDATION${NC}"
echo -e "${BLUE}====================================${NC}"
echo ""

# Function to check binary_to_term violations
check_binary_to_term() {
    echo -e "${YELLOW}🔍 Scanning for binary_to_term violations...${NC}"

    # Find all binary_to_term usage
    local binary_term_files=$(grep -r "binary_to_term" lib/ apps/ 2>/dev/null || true)

    if [[ -n "$binary_term_files" ]]; then
        BINARY_TO_TERM_VIOLATIONS=$(echo "$binary_term_files" | wc -l)
        echo -e "${RED}❌ Found $BINARY_TO_TERM_VIOLATIONS binary_to_term violations:${NC}"
        echo "$binary_term_files" | head -20
        if [[ $(echo "$binary_term_files" | wc -l) -gt 20 ]]; then
            echo -e "${YELLOW}... and $((BINARY_TO_TERM_VIOLATIONS - 20)) more${NC}"
        fi
        echo ""

        # Check for unsafe usage (without [:safe] option)
        local unsafe_usage=$(echo "$binary_term_files" | grep -v ":safe" | grep -v "# Safe usage" || true)
        if [[ -n "$unsafe_usage" ]]; then
            local unsafe_count=$(echo "$unsafe_usage" | wc -l)
            echo -e "${RED}🚨 CRITICAL: $unsafe_count unsafe binary_to_term instances (without [:safe]):${NC}"
            echo "$unsafe_usage" | head -10
            echo ""
        fi
    else
        echo -e "${GREEN}✅ No binary_to_term violations found${NC}"
    fi
}

# Function to check String.to_atom violations
check_string_to_atom() {
    echo -e "${YELLOW}🔍 Scanning for String.to_atom violations...${NC}"

    # Find String.to_atom usage (excluding comments and safe patterns)
    local string_atom_files=$(grep -r "String\.to_atom" lib/ apps/ 2>/dev/null | grep -v "#" | grep -v "String.to_existing_atom" || true)

    if [[ -n "$string_atom_files" ]]; then
        STRING_TO_ATOM_VIOLATIONS=$(echo "$string_atom_files" | wc -l)
        echo -e "${RED}❌ Found $STRING_TO_ATOM_VIOLATIONS String.to_atom violations:${NC}"
        echo "$string_atom_files" | head -15
        if [[ $(echo "$string_atom_files" | wc -l) -gt 15 ]]; then
            echo -e "${YELLOW}... and $((STRING_TO_ATOM_VIOLATIONS - 15)) more${NC}"
        fi
        echo ""

        # Categorize by risk
        local external_input=$(echo "$string_atom_files" | grep -E "(params|input|request|user)" || true)
        if [[ -n "$external_input" ]]; then
            local external_count=$(echo "$external_input" | wc -l)
            echo -e "${RED}🚨 HIGH RISK: $external_count instances with external input:${NC}"
            echo "$external_input"
            echo ""
        fi
    else
        echo -e "${GREEN}✅ No String.to_atom violations found${NC}"
    fi
}

# Function to check bare rescue clauses
check_bare_rescue() {
    echo -e "${YELLOW}🔍 Scanning for bare rescue clauses...${NC}"

    # Find bare rescue clauses (rescue without specific exception)
    local bare_rescue_files=$(grep -r "rescue\s*$" lib/ apps/ 2>/dev/null || true)

    if [[ -n "$bare_rescue_files" ]]; then
        BARE_RESCUE_VIOLATIONS=$(echo "$bare_rescue_files" | wc -l)
        echo -e "${YELLOW}⚠️ Found $BARE_RESCUE_VIOLATIONS bare rescue clause violations:${NC}"
        echo "$bare_rescue_files" | head -15
        if [[ $(echo "$bare_rescue_files" | wc -l) -gt 15 ]]; then
            echo -e "${YELLOW}... and $((BARE_RESCUE_VIOLATIONS - 15)) more${NC}"
        fi
        echo ""
    else
        echo -e "${GREEN}✅ No bare rescue clause violations found${NC}"
    fi
}

# Function to generate detailed analysis
generate_analysis() {
    echo -e "${BLUE}📊 DETAILED SECURITY ANALYSIS${NC}"
    echo -e "${BLUE}=============================${NC}"
    echo ""

    # Categorize binary_to_term by file type
    if [[ $BINARY_TO_TERM_VIOLATIONS -gt 0 ]]; then
        echo -e "${YELLOW}Binary_to_term by category:${NC}"
        echo "  - Auth/Security: $(grep -r "binary_to_term" lib/ apps/ 2>/dev/null | grep -E "(auth|security|token|jwt)" | wc -l)"
        echo "  - Cache/Storage: $(grep -r "binary_to_term" lib/ apps/ 2>/dev/null | grep -E "(cache|storage|ets|redis)" | wc -l)"
        echo "  - Serialization: $(grep -r "binary_to_term" lib/ apps/ 2>/dev/null | grep -E "(serial|compress|snapshot)" | wc -l)"
        echo "  - Other: $((BINARY_TO_TERM_VIOLATIONS - $(grep -r "binary_to_term" lib/ apps/ 2>/dev/null | grep -E "(auth|security|token|jwt|cache|storage|ets|redis|serial|compress|snapshot)" | wc -l)))"
        echo ""
    fi

    # High-priority files that need immediate attention
    echo -e "${RED}🚨 HIGH-PRIORITY SECURITY FIXES REQUIRED:${NC}"
    echo "1. Authentication Systems:"
    grep -r "binary_to_term" lib/ apps/ 2>/dev/null | grep -E "(guardian|auth)" || echo "  ✅ No auth violations"

    echo "2. External Input Processing:"
    grep -r "binary_to_term" lib/ apps/ 2>/dev/null | grep -E "(web|api|controller)" | head -5 || echo "  ✅ No web input violations"

    echo "3. Session Management:"
    grep -r "binary_to_term" lib/ apps/ 2>/dev/null | grep -E "(session|redis)" | head -3 || echo "  ✅ No session violations"
    echo ""
}

# Function to provide remediation recommendations
provide_recommendations() {
    echo -e "${BLUE}🛠️ REMEDIATION RECOMMENDATIONS${NC}"
    echo -e "${BLUE}==============================${NC}"
    echo ""

    if [[ $BINARY_TO_TERM_VIOLATIONS -gt 0 ]]; then
        echo -e "${RED}CRITICAL: Binary_to_term violations require immediate action:${NC}"
        echo "1. Replace with JSON serialization for external input"
        echo "2. Add [:safe] option for internal deserialization"
        echo "3. Implement size limits and input validation"
        echo "4. Use schema validation for untrusted data"
        echo ""
    fi

    if [[ $STRING_TO_ATOM_VIOLATIONS -gt 0 ]]; then
        echo -e "${YELLOW}WARNING: String.to_atom violations should be fixed:${NC}"
        echo "1. Use String.to_existing_atom/1 with whitelists"
        echo "2. Replace with string-keyed maps where possible"
        echo "3. Add compile-time validation for static atoms"
        echo ""
    fi

    if [[ $BARE_RESCUE_VIOLATIONS -gt 0 ]]; then
        echo -e "${YELLOW}INFO: Bare rescue clauses should be specific:${NC}"
        echo "1. Catch specific exception types"
        echo "2. Add proper error logging"
        echo "3. Avoid masking critical errors"
        echo ""
    fi
}

# Function to check progress from baseline
check_progress() {
    local baseline_file="scripts/.security_baseline.txt"

    if [[ -f "$baseline_file" ]]; then
        echo -e "${BLUE}📈 PROGRESS TRACKING${NC}"
        echo -e "${BLUE}==================${NC}"

        local baseline_binary=$(grep "binary_to_term:" "$baseline_file" | cut -d: -f2)
        local baseline_string=$(grep "string_to_atom:" "$baseline_file" | cut -d: -f2)
        local baseline_rescue=$(grep "bare_rescue:" "$baseline_file" | cut -d: -f2)

        echo "Binary_to_term: $baseline_binary → $BINARY_TO_TERM_VIOLATIONS ($(($baseline_binary - $BINARY_TO_TERM_VIOLATIONS)) fixed)"
        echo "String.to_atom: $baseline_string → $STRING_TO_ATOM_VIOLATIONS ($(($baseline_string - $STRING_TO_ATOM_VIOLATIONS)) fixed)"
        echo "Bare rescue: $baseline_rescue → $BARE_RESCUE_VIOLATIONS ($(($baseline_rescue - $BARE_RESCUE_VIOLATIONS)) fixed)"
        echo ""
    else
        # Create baseline file
        mkdir -p "$(dirname "$baseline_file")"
        echo "binary_to_term:$BINARY_TO_TERM_VIOLATIONS" > "$baseline_file"
        echo "string_to_atom:$STRING_TO_ATOM_VIOLATIONS" >> "$baseline_file"
        echo "bare_rescue:$BARE_RESCUE_VIOLATIONS" >> "$baseline_file"
        echo -e "${YELLOW}📋 Baseline created: $baseline_file${NC}"
    fi
}

# Main execution
main() {
    check_binary_to_term
    check_string_to_atom
    check_bare_rescue

    TOTAL_VIOLATIONS=$((BINARY_TO_TERM_VIOLATIONS + STRING_TO_ATOM_VIOLATIONS + BARE_RESCUE_VIOLATIONS))

    echo -e "${BLUE}📋 SUMMARY REPORT${NC}"
    echo -e "${BLUE}================${NC}"
    echo "Binary_to_term violations: $BINARY_TO_TERM_VIOLATIONS"
    echo "String.to_atom violations: $STRING_TO_ATOM_VIOLATIONS"
    echo "Bare rescue violations: $BARE_RESCUE_VIOLATIONS"
    echo "TOTAL VIOLATIONS: $TOTAL_VIOLATIONS"
    echo ""

    if [[ $TOTAL_VIOLATIONS -eq 0 ]]; then
        echo -e "${GREEN}🎉 ZERO DOCTRINE COMPLIANCE ACHIEVED!${NC}"
        echo -e "${GREEN}All security violations eliminated.${NC}"
        exit 0
    else
        generate_analysis
        provide_recommendations
        check_progress

        echo -e "${RED}❌ ZERO DOCTRINE VIOLATIONS DETECTED${NC}"
        echo -e "${RED}Immediate remediation required.${NC}"

        # Determine exit code based on severity
        if [[ $BINARY_TO_TERM_VIOLATIONS -gt 0 ]]; then
            echo -e "${RED}🚨 CRITICAL: Binary_to_term violations present - SECURITY RISK${NC}"
            exit 2  # Critical security issues
        elif [[ $STRING_TO_ATOM_VIOLATIONS -gt 0 ]]; then
            exit 1  # Medium security issues
        else
            exit 0  # Only code quality issues
        fi
    fi
}

# Handle command line options
case "${1:-}" in
    --help|-h)
        echo "ZERO Doctrine Security Validation"
        echo "Usage: $0 [options]"
        echo ""
        echo "Options:"
        echo "  --help, -h     Show this help"
        echo "  --summary      Show summary only"
        echo "  --fix-hints    Show detailed fix hints"
        echo "  --baseline     Reset baseline tracking"
        exit 0
        ;;
    --summary)
        check_binary_to_term > /dev/null
        check_string_to_atom > /dev/null
        check_bare_rescue > /dev/null
        TOTAL_VIOLATIONS=$((BINARY_TO_TERM_VIOLATIONS + STRING_TO_ATOM_VIOLATIONS + BARE_RESCUE_VIOLATIONS))
        echo "Security violations: binary_to_term=$BINARY_TO_TERM_VIOLATIONS, string_to_atom=$STRING_TO_ATOM_VIOLATIONS, bare_rescue=$BARE_RESCUE_VIOLATIONS, total=$TOTAL_VIOLATIONS"
        exit $([[ $TOTAL_VIOLATIONS -gt 0 ]] && echo 1 || echo 0)
        ;;
    --baseline)
        rm -f scripts/.security_baseline.txt
        echo "Baseline reset. Run script again to create new baseline."
        exit 0
        ;;
    *)
        main
        ;;
esac