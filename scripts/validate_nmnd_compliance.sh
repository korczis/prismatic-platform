#!/bin/bash

# NMND (No Mercy, No Doubts) Platform Compliance Validator
# Validates entire platform against NMND doctrine violations
# Version: 1.0.0 (2026-03-11)

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
VIOLATIONS=0
FILES_CHECKED=0
CRITICAL_VIOLATIONS=0
TOTAL_ISSUES=0

echo -e "${BLUE}🎯 ARCHER SUPREME: NMND DOCTRINE VALIDATION${NC}"
echo "=============================================================="
echo "Scanning entire platform for NMND violations..."
echo "NO MERCY, NO DOUBTS - ZERO TOLERANCE ENFORCEMENT"
echo "=============================================================="

# Function to report violation
report_violation() {
    local level="$1"
    local file="$2"
    local line="$3"
    local violation="$4"

    ((VIOLATIONS++))
    ((TOTAL_ISSUES++))

    if [[ "$level" == "CRITICAL" ]]; then
        ((CRITICAL_VIOLATIONS++))
        echo -e "${RED}❌ CRITICAL: $file:$line - $violation${NC}"
    elif [[ "$level" == "HIGH" ]]; then
        echo -e "${YELLOW}⚠️  HIGH: $file:$line - $violation${NC}"
    else
        echo -e "${YELLOW}⚠️  MEDIUM: $file:$line - $violation${NC}"
    fi
}

# Function to scan file for violations
scan_file() {
    local file="$1"
    ((FILES_CHECKED++))

    # 1. Check for :not_implemented returns
    if grep -n ":not_implemented" "$file" >/dev/null 2>&1; then
        while IFS=: read -r line_num content; do
            # Skip comments explaining fixes
            if echo "$content" | grep -q "NMND DOCTRINE\|NMND doctrine"; then
                continue
            fi
            report_violation "CRITICAL" "$file" "$line_num" ":not_implemented violation"
        done < <(grep -n ":not_implemented" "$file" 2>/dev/null || true)
    fi

    # 2. Check for placeholder implementations
    if grep -n -i "placeholder\|stub\|todo\|fixme" "$file" >/dev/null 2>&1; then
        while IFS=: read -r line_num content; do
            # Skip documentation and comments
            if echo "$content" | grep -E "^\s*(#|//|\*|@doc|@moduledoc)" >/dev/null; then
                continue
            fi
            # Skip NMND doctrine comments
            if echo "$content" | grep -q "NMND DOCTRINE\|NMND doctrine"; then
                continue
            fi
            report_violation "HIGH" "$file" "$line_num" "Placeholder/stub code in production"
        done < <(grep -n -i "placeholder\|stub\|todo\|fixme" "$file" 2>/dev/null || true)
    fi

    # 3. Check for incomplete implementations
    if grep -n "raise.*not.*implement\|raise.*missing" "$file" >/dev/null 2>&1; then
        while IFS=: read -r line_num content; do
            report_violation "CRITICAL" "$file" "$line_num" "Incomplete implementation (raises not implemented)"
        done < <(grep -n "raise.*not.*implement\|raise.*missing" "$file" 2>/dev/null || true)
    fi

    # 4. Check for hardcoded values that should be configurable
    if grep -n -E "(localhost|127\.0\.0\.1|password.*=.*[\"'][^\"']+[\"'])" "$file" >/dev/null 2>&1; then
        while IFS=: read -r line_num content; do
            # Skip test files and development configs
            if [[ "$file" == *"test"* ]] || [[ "$file" == *"dev.exs"* ]]; then
                continue
            fi
            report_violation "MEDIUM" "$file" "$line_num" "Potential hardcoded value in production code"
        done < <(grep -n -E "(localhost|127\.0\.0\.1|password.*=.*[\"'][^\"']+[\"'])" "$file" 2>/dev/null || true)
    fi
}

# Main scanning logic
echo -e "${BLUE}🔍 Scanning platform files...${NC}"

# Scan all Elixir source files in lib/ directories
while IFS= read -r -d '' file; do
    scan_file "$file"
done < <(find apps/*/lib -name "*.ex" -type f -print0 2>/dev/null)

# Scan mix.exs files for quality configuration
echo -e "${BLUE}📦 Checking mix.exs files for quality configuration...${NC}"
while IFS= read -r -d '' file; do
    if ! grep -q "warnings_as_errors.*true" "$file" 2>/dev/null; then
        report_violation "HIGH" "$file" "0" "Missing warnings_as_errors configuration"
    fi
    if ! grep -q "dialyzer" "$file" 2>/dev/null; then
        report_violation "MEDIUM" "$file" "0" "Missing dialyzer configuration"
    fi
done < <(find apps/*/mix.exs -type f -print0 2>/dev/null)

# Check git hooks for NMND enforcement
echo -e "${BLUE}🪝 Checking git hooks for NMND enforcement...${NC}"
if [[ ! -f ".githooks/pre-commit-archer-supreme" ]]; then
    report_violation "HIGH" ".githooks" "0" "Missing NMND enforcement git hook"
fi

if [[ ! -f ".githooks/pre-push-quality-gates" ]]; then
    report_violation "MEDIUM" ".githooks" "0" "Missing quality gates enforcement"
fi

echo ""
echo "=============================================================="
echo -e "${BLUE}📊 NMND COMPLIANCE REPORT${NC}"
echo "=============================================================="
echo "Files Checked: $FILES_CHECKED"
echo "Total Issues: $TOTAL_ISSUES"
echo "NMND Violations: $VIOLATIONS"
echo "Critical Violations: $CRITICAL_VIOLATIONS"

if [[ $CRITICAL_VIOLATIONS -gt 0 ]]; then
    echo ""
    echo -e "${RED}🚨 NMND DOCTRINE VIOLATION DETECTED${NC}"
    echo -e "${RED}CRITICAL VIOLATIONS MUST BE FIXED IMMEDIATELY${NC}"
    echo -e "${RED}NO MERCY, NO DOUBTS - ZERO TOLERANCE${NC}"
    exit 1
elif [[ $VIOLATIONS -gt 0 ]]; then
    echo ""
    echo -e "${YELLOW}⚠️  NMND COMPLIANCE ISSUES DETECTED${NC}"
    echo -e "${YELLOW}Please address the violations above${NC}"
    exit 1
else
    echo ""
    echo -e "${GREEN}✅ NMND COMPLIANCE ACHIEVED${NC}"
    echo -e "${GREEN}Platform meets NO MERCY, NO DOUBTS standards${NC}"
    echo -e "${GREEN}ARCHER SUPREME APPROVAL: DOCTRINE ENFORCED${NC}"
fi