#!/bin/bash
set -euo pipefail

# =============================================================================
# QUALITY GATES TESTING SCRIPT
# =============================================================================
#
# Tests the new supreme quality gates system for functionality and performance.
#
# Usage:
#   ./scripts/test-quality-gates.sh
#   ./scripts/test-quality-gates.sh --fast
#   ./scripts/test-quality-gates.sh --critical
#
# =============================================================================

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

echo -e "${BOLD}🧪 QUALITY GATES TESTING SUITE${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Check if we're in the right directory
if [ ! -f "mix.exs" ]; then
    echo -e "${RED}❌ Error: Not in project root directory${NC}"
    exit 1
fi

# Parse arguments
MODE="all"
if [ "$1" = "--fast" ]; then
    MODE="fast"
elif [ "$1" = "--critical" ]; then
    MODE="critical"
fi

echo -e "Test Mode: ${YELLOW}${MODE}${NC}"
echo ""

# =============================================================================
# TEST 1: Basic Compilation Check
# =============================================================================

echo -e "${YELLOW}🔨 TEST 1: Basic Compilation${NC}"
echo "────────────────────────────────────────────────────────────────"

COMPILE_START=$(date +%s%N)
if mix compile --warnings-as-errors >/dev/null 2>&1; then
    COMPILE_TIME=$(( ($(date +%s%N) - COMPILE_START) / 1000000 ))
    echo -e "${GREEN}✅ Compilation: Success (${COMPILE_TIME}ms)${NC}"
else
    COMPILE_TIME=$(( ($(date +%s%N) - COMPILE_START) / 1000000 ))
    echo -e "${RED}❌ Compilation: Failed (${COMPILE_TIME}ms)${NC}"
    echo -e "${RED}   Fix compilation errors before proceeding${NC}"
    exit 1
fi

echo ""

# =============================================================================
# TEST 2: Individual Quality Checks
# =============================================================================

if [ "$MODE" = "all" ] || [ "$MODE" = "fast" ]; then
    echo -e "${YELLOW}🔍 TEST 2: Individual Quality Checks${NC}"
    echo "────────────────────────────────────────────────────────────────"

    # Test memory safety check
    echo -n "Memory Safety... "
    if timeout 10s mix quality.memory_safety --count-only >/dev/null 2>&1; then
        echo -e "${GREEN}✅${NC}"
    else
        echo -e "${RED}❌${NC}"
    fi

    # Test forbidden patterns check
    echo -n "Forbidden Patterns... "
    if timeout 10s mix quality.forbidden_patterns --count-only >/dev/null 2>&1; then
        echo -e "${GREEN}✅${NC}"
    else
        echo -e "${RED}❌${NC}"
    fi

    # Test regression prevention
    echo -n "Regression Prevention... "
    if timeout 10s mix quality.regression_prevention --mode critical_only >/dev/null 2>&1; then
        echo -e "${GREEN}✅${NC}"
    else
        echo -e "${RED}❌${NC}"
    fi

    echo ""
fi

# =============================================================================
# TEST 3: Fast Quality Gates
# =============================================================================

if [ "$MODE" = "all" ] || [ "$MODE" = "fast" ]; then
    echo -e "${YELLOW}⚡ TEST 3: Fast Quality Gates${NC}"
    echo "────────────────────────────────────────────────────────────────"

    FAST_START=$(date +%s%N)
    if timeout 30s mix quality.gates.check --fast --count-only > /tmp/fast_result.txt 2>&1; then
        FAST_TIME=$(( ($(date +%s%N) - FAST_START) / 1000000 ))
        VIOLATIONS=$(cat /tmp/fast_result.txt | tail -1)

        echo -e "Execution time: ${FAST_TIME}ms"
        echo -e "Violations: ${VIOLATIONS}"

        if [ "$VIOLATIONS" = "0" ]; then
            echo -e "${GREEN}✅ Fast Gates: Passed${NC}"
        else
            echo -e "${YELLOW}⚠️  Fast Gates: ${VIOLATIONS} violations${NC}"
        fi

        # Performance check
        if [ "$FAST_TIME" -lt 10000 ]; then
            echo -e "${GREEN}🚀 Performance: Within target (<10s)${NC}"
        else
            echo -e "${YELLOW}⚠️  Performance: Exceeded target (${FAST_TIME}ms)${NC}"
        fi
    else
        FAST_TIME=$(( ($(date +%s%N) - FAST_START) / 1000000 ))
        echo -e "${RED}❌ Fast Gates: Failed or timeout (${FAST_TIME}ms)${NC}"
    fi

    rm -f /tmp/fast_result.txt
    echo ""
fi

# =============================================================================
# TEST 4: Supreme Quality Gates (if not in fast mode)
# =============================================================================

if [ "$MODE" = "all" ]; then
    echo -e "${YELLOW}🏆 TEST 4: Supreme Quality Gates${NC}"
    echo "────────────────────────────────────────────────────────────────"

    SUPREME_START=$(date +%s%N)
    SUPREME_OUTPUT=$(mktemp)

    # Test if the task exists
    if mix help | grep -q "quality.gates_supreme"; then
        if timeout 60s mix quality.gates_supreme --json > "$SUPREME_OUTPUT" 2>&1; then
            SUPREME_TIME=$(( ($(date +%s%N) - SUPREME_START) / 1000000 ))

            # Try to parse JSON if jq is available
            if command -v jq >/dev/null 2>&1; then
                SCORE=$(jq -r '.score // 0' "$SUPREME_OUTPUT" 2>/dev/null || echo "0")
                PERFORMANCE_MET=$(jq -r '.performance_target_met // false' "$SUPREME_OUTPUT" 2>/dev/null || echo "false")
            else
                SCORE="unknown"
                PERFORMANCE_MET="unknown"
            fi

            echo -e "Execution time: ${SUPREME_TIME}ms"
            echo -e "Quality score: ${SCORE}/100"
            echo -e "Performance target met: ${PERFORMANCE_MET}"

            if [ "$SCORE" != "unknown" ] && [ "$SCORE" -ge 95 ]; then
                echo -e "${GREEN}✅ Supreme Gates: Excellent quality${NC}"
            elif [ "$SCORE" != "unknown" ] && [ "$SCORE" -ge 80 ]; then
                echo -e "${YELLOW}⚠️  Supreme Gates: Acceptable quality${NC}"
            else
                echo -e "${RED}❌ Supreme Gates: Quality issues detected${NC}"
            fi

            # Performance check
            if [ "$SUPREME_TIME" -lt 30000 ]; then
                echo -e "${GREEN}🚀 Performance: Within target (<30s)${NC}"
            else
                echo -e "${YELLOW}⚠️  Performance: Exceeded target (${SUPREME_TIME}ms)${NC}"
            fi
        else
            SUPREME_TIME=$(( ($(date +%s%N) - SUPREME_START) / 1000000 ))
            echo -e "${RED}❌ Supreme Gates: Failed or timeout (${SUPREME_TIME}ms)${NC}"
        fi
    else
        echo -e "${BLUE}ℹ️  Supreme Gates task not available${NC}"
    fi

    rm -f "$SUPREME_OUTPUT"
    echo ""
fi

# =============================================================================
# TEST 5: Pre-commit Hook Integration
# =============================================================================

if [ "$MODE" = "all" ]; then
    echo -e "${YELLOW}🪝 TEST 5: Pre-commit Hook Integration${NC}"
    echo "────────────────────────────────────────────────────────────────"

    if [ -x ".githooks/pre-commit-quality-supreme" ]; then
        echo -e "${GREEN}✅ Supreme pre-commit hook: Executable${NC}"

        # Test hook syntax
        if bash -n .githooks/pre-commit-quality-supreme; then
            echo -e "${GREEN}✅ Hook syntax: Valid${NC}"
        else
            echo -e "${RED}❌ Hook syntax: Invalid${NC}"
        fi
    else
        echo -e "${YELLOW}⚠️  Supreme pre-commit hook: Not found or not executable${NC}"
    fi

    if [ -x ".githooks/pre-commit" ]; then
        echo -e "${GREEN}✅ Main pre-commit hook: Available${NC}"
    else
        echo -e "${YELLOW}⚠️  Main pre-commit hook: Not available${NC}"
    fi

    echo ""
fi

# =============================================================================
# SUMMARY
# =============================================================================

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "${BOLD}📊 TEST SUMMARY${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

echo -e "Test Mode: ${YELLOW}${MODE}${NC}"
echo -e "Platform: $(uname -s) $(uname -m)"
echo -e "Timestamp: $(date)"

echo ""
echo -e "${GREEN}✅ Quality gates testing completed${NC}"
echo -e "${BLUE}💡 Run with --fast or --critical for focused testing${NC}"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"