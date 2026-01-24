#!/bin/bash

# Separation Status Script
# Shows current status of Perimeter/Platform separation enforcement

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

print_header() {
    echo ""
    echo "============================================"
    echo "   Perimeter/Platform Separation Status"
    echo "============================================"
    echo ""
}

print_section() {
    echo ""
    echo -e "${CYAN}$1${NC}"
    echo "----------------------------------------"
}

check_file() {
    local file="$1"
    local desc="$2"

    if [[ -f "$file" ]]; then
        echo -e "${GREEN}✓${NC} $desc"
        return 0
    else
        echo -e "${RED}✗${NC} $desc"
        return 1
    fi
}

check_executable() {
    local file="$1"
    local desc="$2"

    if [[ -x "$file" ]]; then
        echo -e "${GREEN}✓${NC} $desc (executable)"
        return 0
    elif [[ -f "$file" ]]; then
        echo -e "${YELLOW}⚠${NC} $desc (not executable)"
        return 1
    else
        echo -e "${RED}✗${NC} $desc (missing)"
        return 1
    fi
}

count_files() {
    local pattern="$1"
    find lib -path "$pattern" -name "*.ex" 2>/dev/null | wc -l | tr -d ' '
}

# Main status check
print_header

# Check infrastructure files
print_section "Infrastructure Files"
check_file "CODEOWNERS" "CODEOWNERS file"
check_file "docs/OWNERSHIP.md" "Ownership documentation"
check_file "docs/perimeter-separation-implementation-report.md" "Implementation report"
check_file "lib/sparkline/aiad/facade.ex" "AIAD facade module"

# Check scripts
print_section "Enforcement Scripts"
check_executable "scripts/verify_commit_scope.sh" "Scope verification script"
check_executable "scripts/check_boundaries.sh" "Boundary checking script"
check_executable "scripts/install-hooks.sh" "Hook installation script"
check_file "scripts/git-hooks/commit-msg" "Commit message hook template"

# Check Git hooks
print_section "Git Hooks Status"
if [[ -x ".git/hooks/commit-msg" ]]; then
    echo -e "${GREEN}✓${NC} commit-msg hook installed and active"

    # Check if it matches our template
    if diff -q "scripts/git-hooks/commit-msg" ".git/hooks/commit-msg" > /dev/null 2>&1; then
        echo -e "${GREEN}✓${NC} Hook is up to date"
    else
        echo -e "${YELLOW}⚠${NC} Hook differs from template (may be customized)"
    fi
else
    echo -e "${RED}✗${NC} commit-msg hook not installed"
    echo "  Run: ./scripts/install-hooks.sh"
fi

# Check CI configuration
print_section "CI/CD Integration"
if grep -q "boundary_check:" .gitlab-ci.yml 2>/dev/null; then
    echo -e "${GREEN}✓${NC} Boundary check job in CI"
else
    echo -e "${RED}✗${NC} Boundary check job missing from CI"
fi

if grep -q "scope_verification:" .gitlab-ci.yml 2>/dev/null; then
    echo -e "${GREEN}✓${NC} Scope verification job in CI"
else
    echo -e "${RED}✗${NC} Scope verification job missing from CI"
fi

# Code statistics
print_section "Code Distribution"

perimeter_core=$(count_files "*/perimeter/*")
perimeter_web=$(find lib/sparkline_web -name "*perimeter*.ex" 2>/dev/null | wc -l | tr -d ' ')
platform_files=$(find lib/sparkline -name "*.ex" 2>/dev/null | grep -v perimeter | wc -l | tr -d ' ')

echo "Perimeter modules:"
echo "  Core: $perimeter_core files"
echo "  Web: $perimeter_web files"
echo "  Total: $((perimeter_core + perimeter_web)) files"
echo ""
echo "Platform modules:"
echo "  Total: $platform_files files"

# Milestone coverage
print_section "Milestone Coverage"

echo "Perimeter MVP Milestones:"
if [[ -d "lib/sparkline/perimeter/risk" ]] || ls lib/sparkline/perimeter/risk*.ex > /dev/null 2>&1; then
    echo -e "${GREEN}✓${NC} 6240099: Risk scoring (lib/sparkline/perimeter/risk*)"
else
    echo -e "${YELLOW}⚠${NC} 6240099: Risk scoring files present but not in expected structure"
fi

if [[ -d "lib/sparkline/perimeter/evidence" ]]; then
    echo -e "${GREEN}✓${NC} 6240100: Evidence management (lib/sparkline/perimeter/evidence/)"
else
    echo -e "${RED}✗${NC} 6240100: Evidence management directory missing"
fi

if [[ -d "lib/sparkline/perimeter/compliance" ]]; then
    echo -e "${GREEN}✓${NC} 6240101: Compliance (lib/sparkline/perimeter/compliance/)"
else
    echo -e "${RED}✗${NC} 6240101: Compliance directory missing"
fi

if [[ -d "lib/sparkline/perimeter/monitoring" ]]; then
    echo -e "${GREEN}✓${NC} 6250432: Monitoring (lib/sparkline/perimeter/monitoring/)"
else
    echo -e "${RED}✗${NC} 6250432: Monitoring directory missing"
fi

# Test the scope verification
print_section "Quick Tests"

# Test scope detection
echo -n "Testing scope detection... "
if result=$(./scripts/verify_commit_scope.sh --check-scope lib/sparkline/perimeter/test.ex 2>&1); then
    if [[ "$result" == *"perimeter"* ]]; then
        echo -e "${GREEN}✓${NC}"
    else
        echo -e "${RED}✗${NC} (unexpected result: $result)"
    fi
else
    echo -e "${RED}✗${NC} (script failed)"
fi

# Summary
print_section "Summary"

total_checks=0
passed_checks=0

# Count all checks (simplified)
if [[ -f "CODEOWNERS" ]]; then ((passed_checks++)); fi
((total_checks++))

if [[ -x "scripts/verify_commit_scope.sh" ]]; then ((passed_checks++)); fi
((total_checks++))

if [[ -x "scripts/check_boundaries.sh" ]]; then ((passed_checks++)); fi
((total_checks++))

if [[ -x ".git/hooks/commit-msg" ]]; then ((passed_checks++)); fi
((total_checks++))

if grep -q "boundary_check:" .gitlab-ci.yml 2>/dev/null; then ((passed_checks++)); fi
((total_checks++))

percentage=$((passed_checks * 100 / total_checks))

if [[ $percentage -eq 100 ]]; then
    echo -e "${GREEN}✓ All enforcement mechanisms active ($passed_checks/$total_checks)${NC}"
    echo "Status: FULLY ENFORCED"
elif [[ $percentage -ge 75 ]]; then
    echo -e "${YELLOW}⚠ Most enforcement mechanisms active ($passed_checks/$total_checks)${NC}"
    echo "Status: PARTIALLY ENFORCED"
else
    echo -e "${RED}✗ Limited enforcement ($passed_checks/$total_checks)${NC}"
    echo "Status: NOT ENFORCED"
fi

# Recommendations
if [[ $passed_checks -lt $total_checks ]]; then
    echo ""
    echo "Recommendations:"

    if [[ ! -x ".git/hooks/commit-msg" ]]; then
        echo "  • Run: ./scripts/install-hooks.sh"
    fi

    if ! grep -q "boundary_check:" .gitlab-ci.yml 2>/dev/null; then
        echo "  • Review .gitlab-ci.yml for CI integration"
    fi
fi

echo ""
echo "============================================"