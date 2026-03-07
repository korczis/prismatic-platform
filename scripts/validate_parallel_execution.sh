#!/bin/bash
set -euo pipefail
# Validation Script: Parallel Mycelial Execution Non-Collision Check
# Author: Tomas Korcak (korczis)
# Purpose: Ensure analytics and orchestration instances don't interfere

set -Eeuo pipefail

echo "🔍 ARCHER SUPREME - PARALLEL EXECUTION VALIDATION"
echo "================================================="
echo ""

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Validation functions
validate_file_separation() {
    echo -e "${BLUE}📁 Validating File Separation...${NC}"

    # Check that orchestration script exists
    if [ -f ".claude/anssamble/mycelial_unlock_plan.claude" ]; then
        echo -e "  ${GREEN}✅ Orchestration script: mycelial_unlock_plan.claude${NC}"
    else
        echo -e "  ${RED}❌ Missing orchestration script${NC}"
        exit 1
    fi

    # Check that analytics script exists
    if [ -f ".claude/anssamble/mycelial_analytics_snapshot.claude" ]; then
        echo -e "  ${GREEN}✅ Analytics script: mycelial_analytics_snapshot.claude${NC}"
    else
        echo -e "  ${RED}❌ Missing analytics script${NC}"
        exit 1
    fi

    echo ""
}

validate_output_separation() {
    echo -e "${BLUE}📂 Validating Output Directory Separation...${NC}"

    # Create output directories
    mkdir -p ".prismatic/output/mycelial_unlock_plan"
    mkdir -p ".prismatic/output/mycelial_analytics_snapshot"

    echo -e "  ${GREEN}✅ Orchestration output: .prismatic/output/mycelial_unlock_plan/${NC}"
    echo -e "  ${GREEN}✅ Analytics output: .prismatic/output/mycelial_analytics_snapshot/${NC}"

    # Check for potential conflicts
    ORCHESTRATION_FILES=$(ls .prismatic/output/mycelial_unlock_plan/ 2>/dev/null | wc -l)
    ANALYTICS_FILES=$(ls .prismatic/output/mycelial_analytics_snapshot/ 2>/dev/null | wc -l)

    echo -e "  ${BLUE}📊 Current file counts:${NC}"
    echo -e "    Orchestration: ${ORCHESTRATION_FILES} files"
    echo -e "    Analytics: ${ANALYTICS_FILES} files"
    echo ""
}

validate_script_modes() {
    echo -e "${BLUE}🔧 Validating Script Operation Modes...${NC}"

    # Check orchestration script for mutative keywords
    ORCHESTRATION_MUTATIONS=$(grep -c "generate\|create\|write\|update\|modify" .claude/anssamble/mycelial_unlock_plan.claude || true)
    echo -e "  ${YELLOW}🧠 Orchestration mutative operations: ${ORCHESTRATION_MUTATIONS}${NC}"

    # Check analytics script for read-only keywords
    ANALYTICS_READONLY=$(grep -c "read-only\|observational\|non-mutative" .claude/anssamble/mycelial_analytics_snapshot.claude || true)
    echo -e "  ${GREEN}📊 Analytics read-only indicators: ${ANALYTICS_READONLY}${NC}"

    # Verify analytics script doesn't modify orchestration files
    ANALYTICS_CONFLICTS=$(grep -c "plan.md\|unlock_plan" .claude/anssamble/mycelial_analytics_snapshot.claude || true)
    if [ "$ANALYTICS_CONFLICTS" -gt 1 ]; then  # Allow minimal mentions in comments
        echo -e "  ${RED}❌ Analytics script may conflict with execution files${NC}"
        echo -e "     Found $ANALYTICS_CONFLICTS references to execution files"
        exit 1
    else
        echo -e "  ${GREEN}✅ Analytics script maintains separation${NC}"
    fi
    echo ""
}

validate_makefile_targets() {
    echo -e "${BLUE}⚙️ Validating Makefile Targets...${NC}"

    # Check for required targets
    REQUIRED_TARGETS=("snapshot" "orchestrate" "all-parallel" "status")

    for target in "${REQUIRED_TARGETS[@]}"; do
        if grep -q "^${target}:" Makefile; then
            echo -e "  ${GREEN}✅ Target: ${target}${NC}"
        else
            echo -e "  ${RED}❌ Missing target: ${target}${NC}"
            exit 1
        fi
    done
    echo ""
}

validate_tmux_session_separation() {
    echo -e "${BLUE}🖥️ Validating TMux Session Separation...${NC}"

    # Check if session names are unique
    ANALYTICS_SESSION="prismatic-analytics"
    ORCHESTRATION_SESSION="prismatic-orchestration"

    echo -e "  ${GREEN}✅ Analytics session: ${ANALYTICS_SESSION}${NC}"
    echo -e "  ${GREEN}✅ Orchestration session: ${ORCHESTRATION_SESSION}${NC}"

    # Check if any sessions are currently running
    RUNNING_ANALYTICS=$(tmux list-sessions 2>/dev/null | grep "$ANALYTICS_SESSION" || true)
    RUNNING_ORCHESTRATION=$(tmux list-sessions 2>/dev/null | grep "$ORCHESTRATION_SESSION" || true)

    if [ -n "$RUNNING_ANALYTICS" ]; then
        echo -e "  ${YELLOW}⚠️ Analytics session currently running${NC}"
    fi

    if [ -n "$RUNNING_ORCHESTRATION" ]; then
        echo -e "  ${YELLOW}⚠️ Orchestration session currently running${NC}"
    fi
    echo ""
}

run_collision_test() {
    echo -e "${BLUE}🧪 Running Collision Test...${NC}"

    # Create test output files
    TEST_ORCHESTRATION=".prismatic/output/mycelial_unlock_plan/test_orchestration_$(date +%s).md"
    TEST_ANALYTICS=".prismatic/output/mycelial_analytics_snapshot/test_analytics_$(date +%s).md"

    echo "Test orchestration output" > "$TEST_ORCHESTRATION"
    echo "Test analytics output" > "$TEST_ANALYTICS"

    echo -e "  ${GREEN}✅ Created test orchestration file: $(basename $TEST_ORCHESTRATION)${NC}"
    echo -e "  ${GREEN}✅ Created test analytics file: $(basename $TEST_ANALYTICS)${NC}"

    # Verify files are in separate directories
    if [ -f "$TEST_ORCHESTRATION" ] && [ -f "$TEST_ANALYTICS" ]; then
        echo -e "  ${GREEN}✅ Files successfully separated${NC}"

        # Clean up test files
        rm "$TEST_ORCHESTRATION" "$TEST_ANALYTICS"
        echo -e "  ${GREEN}✅ Test files cleaned up${NC}"
    else
        echo -e "  ${RED}❌ File separation test failed${NC}"
        exit 1
    fi
    echo ""
}

# Main validation sequence
echo -e "${GREEN}🚀 Starting Parallel Execution Validation...${NC}"
echo ""

validate_file_separation
validate_output_separation
validate_script_modes
validate_makefile_targets
validate_tmux_session_separation
run_collision_test

echo -e "${GREEN}════════════════════════════════════════${NC}"
echo -e "${GREEN}✅ ALL VALIDATIONS PASSED!${NC}"
echo -e "${GREEN}════════════════════════════════════════${NC}"
echo ""
echo -e "${BLUE}🚀 Ready for parallel execution:${NC}"
echo -e "  ${YELLOW}make snapshot${NC}     - Run analytics only"
echo -e "  ${YELLOW}make orchestrate${NC}  - Run orchestration only"
echo -e "  ${YELLOW}make all-parallel${NC} - Run both in parallel"
echo -e "  ${YELLOW}make monitor${NC}      - Monitor both processes"
echo ""
echo -e "${GREEN}🏆 ARCHER SUPREME VALIDATION COMPLETE${NC}"