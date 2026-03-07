#!/bin/bash
set -euo pipefail

# Pre-Deployment CER Validation Script
# Runs all mandatory checks before deployment

set -Eeuo pipefail

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}   CER Pre-Deployment Validation       ${NC}"
echo -e "${BLUE}========================================${NC}"
echo -e "Timestamp: $(date -u +"%Y-%m-%d %H:%M:%S UTC")"
echo -e "${BLUE}========================================${NC}\n"

# Function to check command result
check_result() {
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✅ $1 PASSED${NC}"
        return 0
    else
        echo -e "${RED}❌ $1 FAILED${NC}"
        return 1
    fi
}

# Track overall status
FAILED_CHECKS=0

# Step 1: Clean build
echo -e "${YELLOW}Step 1: Clean build...${NC}"
mix clean > /dev/null 2>&1
check_result "Clean" || ((FAILED_CHECKS++))

# Step 2: Dependencies
echo -e "\n${YELLOW}Step 2: Dependencies...${NC}"
mix deps.get > /dev/null 2>&1
check_result "Dependencies" || ((FAILED_CHECKS++))

# Step 3: Compilation (dev)
echo -e "\n${YELLOW}Step 3: Compilation (dev)...${NC}"
mix compile --warnings-as-errors --force > /dev/null 2>&1
check_result "Dev compilation" || ((FAILED_CHECKS++))

# Step 4: Compilation (test)
echo -e "\n${YELLOW}Step 4: Compilation (test)...${NC}"
MIX_ENV=test mix compile --warnings-as-errors > /dev/null 2>&1
check_result "Test compilation" || ((FAILED_CHECKS++))

# Step 5: Compilation (prod)
echo -e "\n${YELLOW}Step 5: Compilation (prod)...${NC}"
MIX_ENV=prod mix compile --warnings-as-errors > /dev/null 2>&1
check_result "Prod compilation" || ((FAILED_CHECKS++))

# Step 6: Credo
echo -e "\n${YELLOW}Step 6: Credo analysis...${NC}"
mix credo --strict > /dev/null 2>&1
check_result "Credo" || ((FAILED_CHECKS++))

# Step 7: Quality gates
echo -e "\n${YELLOW}Step 7: Quality gates...${NC}"
mix quality.gates > /dev/null 2>&1
check_result "Quality gates" || ((FAILED_CHECKS++))

# Step 8: Tests
echo -e "\n${YELLOW}Step 8: Running tests...${NC}"
mix test --cover > /dev/null 2>&1
check_result "Tests" || ((FAILED_CHECKS++))

# Step 9: Database migrations check
echo -e "\n${YELLOW}Step 9: Database migrations...${NC}"
mix ecto.migrations > /dev/null 2>&1
check_result "Migration status" || ((FAILED_CHECKS++))

# Summary
echo -e "\n${BLUE}========================================${NC}"
echo -e "${BLUE}         VALIDATION SUMMARY             ${NC}"
echo -e "${BLUE}========================================${NC}"

if [ $FAILED_CHECKS -eq 0 ]; then
    echo -e "${GREEN}✅ ALL PRE-DEPLOYMENT CHECKS PASSED${NC}"
    echo -e "${GREEN}Ready for deployment!${NC}"
    exit 0
else
    echo -e "${RED}❌ PRE-DEPLOYMENT VALIDATION FAILED${NC}"
    echo -e "${RED}Failed checks: ${FAILED_CHECKS}${NC}"
    echo -e "${YELLOW}⚠️  Fix issues before deploying${NC}"
    exit 1
fi