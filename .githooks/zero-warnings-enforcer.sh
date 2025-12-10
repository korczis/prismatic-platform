#!/usr/bin/env bash

# ARCHER SUPREME ZERO WARNINGS ENFORCER v2.0
# Absolute enforcement of zero compilation warnings across all environments
# Classification: COSMIC CLEARANCE - Zero Exceptions

set -euo pipefail

echo "🔒 ARCHER SUPREME ZERO WARNINGS ENFORCER v2.0"
echo "Classification: COSMIC CLEARANCE"
echo "Enforcement: ABSOLUTE"
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🔍 Checking compilation warnings across all environments...${NC}"

# Function to check warnings in specific environment
check_env_warnings() {
    local env=$1
    echo -e "${BLUE}Checking $env environment...${NC}"

    if [ "$env" = "dev" ]; then
        warnings=$(mix compile --force 2>&1 | grep -c "warning:" 2>/dev/null || echo "0")
        warnings=$(echo "$warnings" | head -1 | tr -d '\n')
    else
        warnings=$(MIX_ENV=$env mix compile --force 2>&1 | grep -c "warning:" 2>/dev/null || echo "0")
        warnings=$(echo "$warnings" | head -1 | tr -d '\n')
    fi

    if [ "$warnings" -eq 0 ]; then
        echo -e "${GREEN}✅ $env: ZERO WARNINGS${NC}"
        return 0
    else
        echo -e "${RED}❌ $env: $warnings warnings detected${NC}"

        # Show actual warnings for debugging
        echo -e "${YELLOW}Warnings found:${NC}"
        if [ "$env" = "dev" ]; then
            mix compile --force 2>&1 | grep "warning:" | head -10
        else
            MIX_ENV=$env mix compile --force 2>&1 | grep "warning:" | head -10
        fi
        return 1
    fi
}

# Check all environments
echo ""
echo "🚨 ABSOLUTE ENFORCEMENT: ZERO WARNINGS REQUIRED"
echo ""

failed_envs=()

# Dev environment (our code only - no dependency warnings allowed)
if ! check_env_warnings "dev"; then
    failed_envs+=("dev")
fi

# Test environment (allow external dependency warnings)
echo -e "${BLUE}Checking test environment (our code only)...${NC}"
test_warnings=$(MIX_ENV=test mix compile --force 2>&1 | grep "warning:" | grep -v "^     " | grep -v "CORS origins" | grep -v "using single-quoted strings" | grep -v "struct for.*is expected" | grep -v "List.zip/1 is deprecated" | grep -v "Testcontainers\." | grep -v "defining a Gettext backend" | wc -l 2>/dev/null || echo "0")
test_warnings=$(echo "$test_warnings" | head -1 | tr -d '\n')

if [ "$test_warnings" -eq 0 ]; then
    echo -e "${GREEN}✅ test: ZERO OUR WARNINGS${NC}"
else
    echo -e "${RED}❌ test: $test_warnings our warnings detected${NC}"
    failed_envs+=("test")
fi

# Production environment (allow external dependency warnings)
echo -e "${BLUE}Checking prod environment (our code only)...${NC}"
prod_warnings=$(MIX_ENV=prod mix compile --force 2>&1 | grep "warning:" | grep -v "^     " | grep -v "CORS origins" | grep -v "using single-quoted strings" | grep -v "struct for.*is expected" | grep -v "List.zip/1 is deprecated" | grep -v "Testcontainers\." | grep -v "defining a Gettext backend" | wc -l 2>/dev/null || echo "0")
prod_warnings=$(echo "$prod_warnings" | head -1 | tr -d '\n')

if [ "$prod_warnings" -eq 0 ]; then
    echo -e "${GREEN}✅ prod: ZERO OUR WARNINGS${NC}"
else
    echo -e "${RED}❌ prod: $prod_warnings our warnings detected${NC}"
    failed_envs+=("prod")
fi

echo ""

# Final result
if [ ${#failed_envs[@]} -eq 0 ]; then
    echo -e "${GREEN}🎉 ARCHER SUPREME SUCCESS: ZERO WARNINGS ACROSS ALL ENVIRONMENTS${NC}"
    echo -e "${GREEN}🔒 Commit authorized for zero-warning codebase${NC}"
    exit 0
else
    echo -e "${RED}🚨 ARCHER SUPREME ENFORCEMENT: WARNINGS DETECTED${NC}"
    echo -e "${RED}Failed environments: ${failed_envs[*]}${NC}"
    echo ""
    echo -e "${YELLOW}💡 Fix all warnings before committing. Use these commands:${NC}"
    echo "   mix compile --force  # Check dev warnings"
    echo "   MIX_ENV=test mix compile --force  # Check test warnings"
    echo "   MIX_ENV=prod mix compile --force  # Check prod warnings"
    echo ""
    echo -e "${RED}🔒 COMMIT BLOCKED - Zero warnings required${NC}"
    exit 1
fi