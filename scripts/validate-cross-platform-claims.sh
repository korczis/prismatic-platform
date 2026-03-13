#!/usr/bin/env bash

# Cross-Platform Claim Consistency Validation
# NCLB (No Claim Left Behind) Implementation
# Authority: ARCHER SUPREME (COSMIC CLEARANCE)
# Compliance: ULTRA-MANDATORY

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

echo -e "${BLUE}🔄 Cross-Platform Claim Consistency Validation${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Configuration
CONSISTENCY_ERRORS=0
WARNINGS=0
VALIDATION_START_TIME=$(date +%s)

# Key files to validate for consistency
KEY_FILES=(
    "CLAUDE.md"
    "AGENTS.md"
)

# Statistical claims to validate (type:pattern)
CLAIM_PATTERNS=(
    "aiad_agents:[0-9,]+ AIAD agents"
    "aiad_commands:[0-9,]+ AIAD commands"
    "apps:[0-9,]+ apps"
    "loc:[0-9,.]+ LOC|[0-9,.]+ lines of code"
    "quality_score:Quality [0-9]+/[0-9]+"
    "generation:Gen [0-9]+"
    "trinity_gate:[0-9]+-layer.*[Gg]ate"
    "osint_tools:[0-9,]+ OSINT tools"
)

# Function to extract claim values from file
extract_claim_value() {
    local file="$1"
    local pattern="$2"
    local claim_type="$3"

    if [ ! -f "$file" ]; then
        echo ""
        return
    fi

    local matches
    matches=$(grep -oE "$pattern" "$file" 2>/dev/null | head -1 || echo "")

    if [ -n "$matches" ]; then
        # Extract just the number part
        case "$claim_type" in
            "aiad_agents"|"aiad_commands"|"apps"|"osint_tools")
                echo "$matches" | grep -oE '[0-9,]+' | head -1 | tr -d ','
                ;;
            "loc")
                echo "$matches" | grep -oE '[0-9,.]+(M|K)?' | head -1
                ;;
            "quality_score")
                echo "$matches" | grep -oE '[0-9]+/[0-9]+' | head -1
                ;;
            "generation")
                echo "$matches" | grep -oE 'Gen [0-9]+' | head -1
                ;;
            "trinity_gate")
                echo "$matches" | grep -oE '[0-9]+-layer' | head -1
                ;;
            *)
                echo "$matches"
                ;;
        esac
    else
        echo ""
    fi
}

# Function to normalize claim values for comparison
normalize_claim_value() {
    local value="$1"
    local claim_type="$2"

    case "$claim_type" in
        "aiad_agents"|"aiad_commands"|"apps"|"osint_tools")
            # Remove commas and normalize numbers
            echo "$value" | tr -d ',' | sed 's/^0*//'
            ;;
        "loc")
            # Normalize LOC values (convert M to millions, K to thousands)
            if [[ "$value" =~ ^[0-9,.]+(M|m)$ ]]; then
                echo "$value" | sed 's/[Mm]/000000/' | tr -d '.'
            elif [[ "$value" =~ ^[0-9,.]+(K|k)$ ]]; then
                echo "$value" | sed 's/[Kk]/000/' | tr -d '.'
            else
                echo "$value" | tr -d ','
            fi
            ;;
        *)
            echo "$value"
            ;;
    esac
}

# Function to check claim consistency across files
check_claim_consistency() {
    local claim_spec="$1"
    local claim_type="${claim_spec%%:*}"
    local pattern="${claim_spec#*:}"

    echo -e "\n${PURPLE}📊 Checking $claim_type consistency...${NC}"

    local file_values=()
    local normalized_values=()
    local values_found=0

    # Extract values from each key file
    for file in "${KEY_FILES[@]}"; do
        local full_path="$PROJECT_ROOT/$file"
        local value
        value=$(extract_claim_value "$full_path" "$pattern" "$claim_type")

        if [ -n "$value" ]; then
            file_values+=("$file:$value")
            normalized_values+=("$file:$(normalize_claim_value "$value" "$claim_type")")
            values_found=$((values_found + 1))
            echo "  📄 $file: $value"
        fi
    done

    if [ $values_found -eq 0 ]; then
        echo -e "  ${YELLOW}ℹ️  No $claim_type claims found in key files${NC}"
        return 0
    fi

    # Check if all normalized values are the same
    local first_normalized=""
    local inconsistent=false

    for entry in "${normalized_values[@]}"; do
        local norm_value="${entry#*:}"

        if [ -z "$first_normalized" ]; then
            first_normalized="$norm_value"
        elif [ "$norm_value" != "$first_normalized" ]; then
            inconsistent=true
            break
        fi
    done

    if [ "$inconsistent" = true ]; then
        echo -e "  ${RED}❌ Inconsistency detected!${NC}"
        echo -e "  ${RED}   Different values found across files:${NC}"

        for file_entry in "${file_values[@]}"; do
            local file="${file_entry%%:*}"
            local value="${file_entry#*:}"
            local norm_value=""

            for norm_entry in "${normalized_values[@]}"; do
                if [[ "$norm_entry" == "$file:"* ]]; then
                    norm_value="${norm_entry#*:}"
                    break
                fi
            done

            echo -e "  ${RED}   $file: $value (normalized: $norm_value)${NC}"
        done

        CONSISTENCY_ERRORS=$((CONSISTENCY_ERRORS + 1))
        return 1
    else
        echo -e "  ${GREEN}✅ Values consistent across all files${NC}"
        return 0
    fi
}

# Function to check for hardcoded statistics that should be dynamic
check_hardcoded_statistics() {
    echo -e "\n${PURPLE}🔍 Checking for hardcoded statistics...${NC}"

    local hardcoded_found=false

    for file in "${KEY_FILES[@]}"; do
        local full_path="$PROJECT_ROOT/$file"

        if [ -f "$full_path" ]; then
            echo "  📄 Scanning $file for hardcoded values..."

            # Check for specific patterns that indicate hardcoded values
            local hardcoded_patterns=(
                "1,084 AIAD agents"
                "539 AIAD agents"
                "223 AIAD commands"
                "140 apps"
                "2.7M LOC"
                "17-layer.*[Gg]ate"
            )

            for pattern in "${hardcoded_patterns[@]}"; do
                if grep -q "$pattern" "$full_path" 2>/dev/null; then
                    # Check if this file has NCLB:DYNAMIC_OK marker
                    if ! grep -q "# NCLB:DYNAMIC_OK" "$full_path" 2>/dev/null; then
                        echo -e "    ${YELLOW}⚠️  Potential hardcoded value: $pattern${NC}"
                        WARNINGS=$((WARNINGS + 1))
                        hardcoded_found=true
                    fi
                fi
            done
        fi
    done

    if [ "$hardcoded_found" = false ]; then
        echo -e "  ${GREEN}✅ No suspicious hardcoded statistics detected${NC}"
    fi
}

# Function to validate version consistency
check_version_consistency() {
    echo -e "\n${PURPLE}📋 Checking version consistency...${NC}"

    local claude_version
    local agents_version

    # Extract versions from files
    if [ -f "$PROJECT_ROOT/CLAUDE.md" ]; then
        claude_version=$(grep "^\\*\\*Version\\*\\*:" "$PROJECT_ROOT/CLAUDE.md" | head -1 | sed 's/.*Version\*\*: *\([^ ]*\).*/\1/')
        echo "  📄 CLAUDE.md version: $claude_version"
    fi

    if [ -f "$PROJECT_ROOT/AGENTS.md" ]; then
        agents_version=$(grep "^\\*\\*Version\\*\\*:" "$PROJECT_ROOT/AGENTS.md" | head -1 | sed 's/.*Version\*\*: *\([^ ]*\).*/\1/')
        echo "  📄 AGENTS.md version: $agents_version"
    fi

    # Check if versions should be synchronized
    if [ -n "$claude_version" ] && [ -n "$agents_version" ]; then
        # Extract major.minor versions for comparison
        local claude_major_minor
        local agents_major_minor

        claude_major_minor=$(echo "$claude_version" | grep -oE '^[0-9]+\.[0-9]+')
        agents_major_minor=$(echo "$agents_version" | grep -oE '^[0-9]+\.[0-9]+')

        if [ "$claude_major_minor" != "$agents_major_minor" ]; then
            echo -e "  ${YELLOW}⚠️  Major.minor version mismatch: CLAUDE.md=$claude_major_minor, AGENTS.md=$agents_major_minor${NC}"
            WARNINGS=$((WARNINGS + 1))
        else
            echo -e "  ${GREEN}✅ Major.minor versions consistent${NC}"
        fi
    fi
}

# Function to check doctrine compliance statements
check_doctrine_consistency() {
    echo -e "\n${PURPLE}🛡️ Checking doctrine compliance statements...${NC}"

    local claude_doctrine
    local agents_doctrine

    # Extract doctrine statements
    if [ -f "$PROJECT_ROOT/CLAUDE.md" ]; then
        claude_doctrine=$(grep "^\\*\\*Doctrine\\*\\*:" "$PROJECT_ROOT/CLAUDE.md" | head -1)
        echo "  📄 CLAUDE.md doctrine: ${claude_doctrine#**Doctrine**: }"
    fi

    if [ -f "$PROJECT_ROOT/AGENTS.md" ]; then
        # AGENTS.md has doctrine in the warning box
        agents_doctrine=$(grep "3NL + NMND + NWB + FLLM + M5M" "$PROJECT_ROOT/AGENTS.md" | head -1)
        echo "  📄 AGENTS.md doctrine: Contains 3NL+NMND+NWB+FLLM+M5M references"
    fi

    # Check for NCLB mention in both files
    local claude_has_nclb=false
    local agents_has_nclb=false

    if grep -q "NCLB\|No Claim Left Behind" "$PROJECT_ROOT/CLAUDE.md" 2>/dev/null; then
        claude_has_nclb=true
    fi

    if grep -q "NCLB\|No Claim Left Behind" "$PROJECT_ROOT/AGENTS.md" 2>/dev/null; then
        agents_has_nclb=true
    fi

    if [ "$claude_has_nclb" = true ] && [ "$agents_has_nclb" = true ]; then
        echo -e "  ${GREEN}✅ NCLB doctrine present in both files${NC}"
    elif [ "$claude_has_nclb" = true ] || [ "$agents_has_nclb" = true ]; then
        echo -e "  ${YELLOW}⚠️  NCLB doctrine missing from one file${NC}"
        WARNINGS=$((WARNINGS + 1))
    else
        echo -e "  ${RED}❌ NCLB doctrine missing from both files${NC}"
        CONSISTENCY_ERRORS=$((CONSISTENCY_ERRORS + 1))
    fi
}

# Function to suggest remediation actions
suggest_remediation() {
    if [ $CONSISTENCY_ERRORS -gt 0 ] || [ $WARNINGS -gt 0 ]; then
        echo -e "\n${YELLOW}🔧 REMEDIATION SUGGESTIONS:${NC}"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

        if [ $CONSISTENCY_ERRORS -gt 0 ]; then
            echo -e "${BLUE}Critical Inconsistencies:${NC}"
            echo -e "  ${BLUE}• Run 'mix nclb.pipeline' to refresh all evidence and synchronize documentation${NC}"
            echo -e "  ${BLUE}• Run 'mix nclb.update-docs' to update documentation with current metrics${NC}"
            echo -e "  ${BLUE}• Manually review and align inconsistent values${NC}"
        fi

        if [ $WARNINGS -gt 0 ]; then
            echo -e "${BLUE}Warnings to Address:${NC}"
            echo -e "  ${BLUE}• Replace hardcoded statistics with dynamic data collection${NC}"
            echo -e "  ${BLUE}• Add '# NCLB:DYNAMIC_OK' comments for intentionally hardcoded values${NC}"
            echo -e "  ${BLUE}• Update version numbers to maintain synchronization${NC}"
            echo -e "  ${BLUE}• Ensure NCLB doctrine is properly documented in all key files${NC}"
        fi

        echo -e "\n${BLUE}Automated Tools:${NC}"
        echo -e "  ${BLUE}• just validate-nclb             # Complete NCLB validation${NC}"
        echo -e "  ${BLUE}• just validate-nclb-claims      # Validate all claims${NC}"
        echo -e "  ${BLUE}• just validate-nclb-evidence    # Refresh evidence${NC}"
        echo -e "  ${BLUE}• just fix-nclb                  # Auto-fix where possible${NC}"
    fi
}

# Function to generate summary report
generate_summary() {
    local validation_end_time
    validation_end_time=$(date +%s)
    local duration=$((validation_end_time - VALIDATION_START_TIME))

    echo -e "\n${BLUE}📊 VALIDATION SUMMARY:${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "  Duration: ${duration}s"
    echo "  Files Validated: ${#KEY_FILES[@]}"
    echo "  Claim Types Checked: ${#CLAIM_PATTERNS[@]}"
    echo "  Consistency Errors: $CONSISTENCY_ERRORS"
    echo "  Warnings: $WARNINGS"

    if [ $CONSISTENCY_ERRORS -eq 0 ] && [ $WARNINGS -eq 0 ]; then
        echo -e "  Status: ${GREEN}✅ PERFECT CONSISTENCY${NC}"
    elif [ $CONSISTENCY_ERRORS -eq 0 ]; then
        echo -e "  Status: ${YELLOW}⚠️  WARNINGS PRESENT${NC}"
    else
        echo -e "  Status: ${RED}❌ CRITICAL INCONSISTENCIES${NC}"
    fi

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

# Main execution flow
main() {
    echo "Starting cross-platform claim consistency validation..."
    echo "Scanning files: ${KEY_FILES[*]}"
    echo

    # Check each claim type for consistency
    for claim_pattern in "${CLAIM_PATTERNS[@]}"; do
        check_claim_consistency "$claim_pattern"
    done

    # Additional validation checks
    check_hardcoded_statistics
    check_version_consistency
    check_doctrine_consistency

    # Provide remediation suggestions
    suggest_remediation

    # Generate summary
    generate_summary

    # Exit with appropriate code
    if [ $CONSISTENCY_ERRORS -gt 0 ]; then
        echo -e "${RED}Cross-platform claim consistency validation FAILED${NC}"
        exit 1
    elif [ $WARNINGS -gt 0 ]; then
        echo -e "${YELLOW}Cross-platform claim consistency validation completed with warnings${NC}"
        exit 0
    else
        echo -e "${GREEN}Cross-platform claim consistency validation PASSED${NC}"
        exit 0
    fi
}

# Execute main function
main "$@"