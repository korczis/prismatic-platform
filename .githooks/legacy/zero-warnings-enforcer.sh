#!/usr/bin/env bash
set -euo pipefail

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

# Function to check warnings in specific environment using --warnings-as-errors --force
check_env_warnings() {
    local env=$1
    echo -e "${BLUE}Checking $env environment (--warnings-as-errors --force)...${NC}"

    local compile_output
    compile_output=$(mktemp)

    if [ "$env" = "dev" ]; then
        mix compile --warnings-as-errors --force 2>&1 | tee "$compile_output" > /dev/null
        local exit_code=${PIPESTATUS[0]}
    else
        MIX_ENV=$env mix compile --warnings-as-errors --force 2>&1 | tee "$compile_output" > /dev/null
        local exit_code=${PIPESTATUS[0]}
    fi

    if [ "$exit_code" -eq 0 ]; then
        echo -e "${GREEN}[OK] $env: ZERO WARNINGS (--warnings-as-errors passed)${NC}"
        rm -f "$compile_output"
        return 0
    else
        local warnings
        warnings=$(grep -c "warning:" "$compile_output" 2>/dev/null || echo "0")
        warnings=$(echo "$warnings" | head -1 | tr -d '\n')
        echo -e "${RED}[FAIL] $env: $warnings warning(s) detected (--warnings-as-errors FAILED)${NC}"

        # Show actual warnings for debugging
        echo -e "${YELLOW}Warnings found:${NC}"
        grep "warning:" "$compile_output" | head -10
        rm -f "$compile_output"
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

# Test environment - ZERO WARNINGS via --warnings-as-errors --force
if ! check_env_warnings "test"; then
    failed_envs+=("test")
fi

# Production environment - ZERO WARNINGS via --warnings-as-errors --force
if ! check_env_warnings "prod"; then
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
    echo -e "${YELLOW}Fix all warnings before committing. Use these commands:${NC}"
    echo "   mix compile --warnings-as-errors --force  # Check dev warnings"
    echo "   MIX_ENV=test mix compile --warnings-as-errors --force  # Check test warnings"
    echo "   MIX_ENV=prod mix compile --warnings-as-errors --force  # Check prod warnings"
    echo ""
    echo -e "${RED}🔒 COMMIT BLOCKED - Zero warnings required${NC}"
    exit 1
fi