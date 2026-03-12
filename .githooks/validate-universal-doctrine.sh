#!/bin/bash
# Universal Doctrine Validation Script
# Validates 3NL + NMND + NWB enforcement across the platform

echo "🔍 Universal Doctrine Validation (3NL + NMND + NWB)..."

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
NC='\033[0m'

validation_errors=0
total_checks=0

check_file() {
  local file="$1"
  local description="$2"

  total_checks=$((total_checks + 1))

  if [ -f "$file" ]; then
    echo -e "${GREEN}✅ $description: $file${NC}"
    return 0
  else
    echo -e "${RED}❌ Missing: $description - $file${NC}"
    validation_errors=$((validation_errors + 1))
    return 1
  fi
}

echo -e "${CYAN}========================================${NC}"
echo -e "${CYAN}  3NL ARCHITECTURE VALIDATION          ${NC}"
echo -e "${CYAN}========================================${NC}"

check_file "docs/reports/archive/UNIVERSAL_PROJECT_INSTRUCTIONS_3NL.md" "3NL Universal Instructions"
check_file ".aiad/doctrine/three-nested-loops.doctrine.md" "3NL Doctrine"
check_file ".aiad/doctrine/no-mercy-no-doubts.doctrine.md" "NMND Doctrine"
check_file ".aiad/doctrine/no-way-back.doctrine.md" "NWB Doctrine"

echo -e "${CYAN}========================================${NC}"
echo -e "${CYAN}  POLICY ENFORCEMENT VALIDATION        ${NC}"
echo -e "${CYAN}========================================${NC}"

check_file ".aiad/policies/universal-doctrine-enforcement.policy.md" "Universal Enforcement Policy"
check_file ".githooks/pre-commit.d/01-universal-doctrine-enforcement" "Pre-commit Hook"

echo -e "${CYAN}========================================${NC}"
echo -e "${CYAN}  DOCUMENTATION INTEGRATION             ${NC}"
echo -e "${CYAN}========================================${NC}"

# Check if main documentation has been updated
if grep -q "3NL + NMND + NWB" "AGENTS.md"; then
  echo -e "${GREEN}✅ AGENTS.md: Universal doctrine integration${NC}"
else
  echo -e "${RED}❌ AGENTS.md: Missing universal doctrine integration${NC}"
  validation_errors=$((validation_errors + 1))
fi
total_checks=$((total_checks + 1))

if grep -q "UNIVERSAL DOCTRINE ENFORCEMENT" "CLAUDE.md"; then
  echo -e "${GREEN}✅ CLAUDE.md: Universal doctrine enforcement${NC}"
else
  echo -e "${RED}❌ CLAUDE.md: Missing universal doctrine enforcement${NC}"
  validation_errors=$((validation_errors + 1))
fi
total_checks=$((total_checks + 1))

if grep -q "3NL + NMND + NWB" ".aiad/README.md"; then
  echo -e "${GREEN}✅ .aiad/README.md: Universal doctrine integration${NC}"
else
  echo -e "${RED}❌ .aiad/README.md: Missing universal doctrine integration${NC}"
  validation_errors=$((validation_errors + 1))
fi
total_checks=$((total_checks + 1))

echo -e "${CYAN}========================================${NC}"
echo -e "${CYAN}  VALIDATION SUMMARY                    ${NC}"
echo -e "${CYAN}========================================${NC}"

if [ $validation_errors -eq 0 ]; then
  echo -e "${GREEN}✅ ALL VALIDATIONS PASSED${NC}"
  echo -e "${GREEN}   Total Checks: $total_checks${NC}"
  echo -e "${GREEN}   Errors: $validation_errors${NC}"
  echo -e "${GREEN}   Status: UNIVERSAL DOCTRINE ENFORCED${NC}"
  exit 0
else
  echo -e "${RED}❌ VALIDATION FAILURES DETECTED${NC}"
  echo -e "${RED}   Total Checks: $total_checks${NC}"
  echo -e "${RED}   Errors: $validation_errors${NC}"
  echo -e "${RED}   Status: DOCTRINE ENFORCEMENT INCOMPLETE${NC}"
  exit 1
fi