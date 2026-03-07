#!/usr/bin/env bash
set -euo pipefail
#
# Quality Debt Elimination Verification Script
#
# Verifies that quality debt elimination requirements are met:
# - Calculates total QDP (TODOs + Credo violations)
# - Determines required quota based on total QDP
# - Verifies elimination tracking file exists
# - Validates QDP quota was met
#
# Usage:
#   ./scripts/verify-quality-debt-elimination.sh \
#     --session-file .claude/quality-debt-eliminations/2025-11-13-session.md \
#     --min-qdp 10
#

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
SESSION_FILE=""
MIN_QDP=""
VERBOSE=false

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --session-file)
      SESSION_FILE="$2"
      shift 2
      ;;
    --min-qdp)
      MIN_QDP="$2"
      shift 2
      ;;
    --verbose)
      VERBOSE=true
      shift
      ;;
    *)
      echo "Unknown argument: $1"
      exit 1
      ;;
  esac
done

echo -e "${BLUE}=================================================${NC}"
echo -e "${BLUE}Quality Debt Elimination Verification${NC}"
echo -e "${BLUE}=================================================${NC}"
echo ""

# Step 1: Count current TODOs
echo -e "${YELLOW}📊 Step 1: Counting TODOs...${NC}"
TODO_COUNT=$(find . -type f \( -name "*.ex" -o -name "*.exs" \) \
  -not -path "*/_build/*" \
  -not -path "*/deps/*" \
  -exec grep -h "# TODO" {} \; | wc -l | tr -d ' ')

TODO_QDP=$((TODO_COUNT * 2))
echo -e "${GREEN}✅ TODOs: ${TODO_COUNT} (${TODO_QDP} QDP)${NC}"
echo ""

# Step 2: Count Credo violations
echo -e "${YELLOW}📊 Step 2: Scanning Credo violations...${NC}"
CREDO_OUTPUT=$(mix credo --strict 2>&1 | tail -3 | head -1)

# Parse Credo output
CREDO_WARNINGS=$(echo "$CREDO_OUTPUT" | grep -o '[0-9]\+ warnings' | grep -o '[0-9]\+' || echo "0")
CREDO_REFACTORING=$(echo "$CREDO_OUTPUT" | grep -o '[0-9]\+ refactoring' | grep -o '[0-9]\+' || echo "0")
CREDO_READABILITY=$(echo "$CREDO_OUTPUT" | grep -o '[0-9]\+ code readability' | grep -o '[0-9]\+' || echo "0")

# Calculate Credo QDP
WARNINGS_QDP=$(echo "$CREDO_WARNINGS * 2" | bc)
REFACTORING_QDP=$(echo "$CREDO_REFACTORING * 1.5" | bc)
READABILITY_QDP=$CREDO_READABILITY
CREDO_QDP=$(echo "$WARNINGS_QDP + $REFACTORING_QDP + $READABILITY_QDP" | bc)

echo -e "${GREEN}✅ Credo Violations:${NC}"
echo -e "  Warnings: ${CREDO_WARNINGS} (${WARNINGS_QDP} QDP)"
echo -e "  Refactoring: ${CREDO_REFACTORING} (${REFACTORING_QDP} QDP)"
echo -e "  Readability: ${CREDO_READABILITY} (${READABILITY_QDP} QDP)"
echo -e "  ${GREEN}Total Credo: ${CREDO_QDP} QDP${NC}"
echo ""

# Step 3: Calculate total QDP
TOTAL_QDP=$(echo "$TODO_QDP + $CREDO_QDP" | bc)
echo -e "${YELLOW}📊 Step 3: Calculating Total QDP...${NC}"
echo -e "${GREEN}✅ Total QDP: ${TOTAL_QDP}${NC}"
echo ""

# Step 4: Determine required quota
echo -e "${YELLOW}📊 Step 4: Determining Required Quota...${NC}"

if (( $(echo "$TOTAL_QDP > 500" | bc -l) )); then
  REQUIRED_QDP=30
  PHASE="Crisis"
elif (( $(echo "$TOTAL_QDP > 300" | bc -l) )); then
  REQUIRED_QDP=20
  PHASE="Aggressive"
elif (( $(echo "$TOTAL_QDP > 150" | bc -l) )); then
  REQUIRED_QDP=15
  PHASE="Accelerated"
elif (( $(echo "$TOTAL_QDP > 75" | bc -l) )); then
  REQUIRED_QDP=10
  PHASE="Standard"
else
  REQUIRED_QDP=$TOTAL_QDP
  PHASE="Final Push"
fi

echo -e "${GREEN}✅ Phase: ${PHASE}${NC}"
echo -e "${GREEN}✅ Required QDP: ${REQUIRED_QDP}${NC}"
echo ""

# Override with manual min-qdp if provided
if [ -n "$MIN_QDP" ]; then
  echo -e "${YELLOW}⚠️  Manual override: --min-qdp ${MIN_QDP}${NC}"
  REQUIRED_QDP=$MIN_QDP
  echo ""
fi

# Step 5: Verify session file exists
if [ -n "$SESSION_FILE" ]; then
  echo -e "${YELLOW}📊 Step 5: Verifying Session File...${NC}"
  if [ -f "$SESSION_FILE" ]; then
    echo -e "${GREEN}✅ Session file exists: ${SESSION_FILE}${NC}"

    # Extract eliminated QDP from session file (if present)
    if grep -q "QDP Eliminated" "$SESSION_FILE"; then
      ELIMINATED_QDP=$(grep "QDP Eliminated" "$SESSION_FILE" | grep -o '[0-9]\+' | head -1)
      echo -e "${GREEN}✅ QDP Eliminated (from file): ${ELIMINATED_QDP}${NC}"

      if (( $(echo "$ELIMINATED_QDP >= $REQUIRED_QDP" | bc -l) )); then
        echo -e "${GREEN}✅ Quota met! (${ELIMINATED_QDP} >= ${REQUIRED_QDP})${NC}"
      else
        echo -e "${RED}❌ Quota NOT met! (${ELIMINATED_QDP} < ${REQUIRED_QDP})${NC}"
        exit 1
      fi
    else
      echo -e "${YELLOW}⚠️  Session file exists but QDP not calculated${NC}"
    fi
  else
    echo -e "${RED}❌ Session file not found: ${SESSION_FILE}${NC}"
    exit 1
  fi
  echo ""
fi

# Step 6: Quality Gates Verification
echo -e "${YELLOW}📊 Step 6: Running Quality Gates...${NC}"

echo -e "${BLUE}  Running: mix compile --warnings-as-errors --force${NC}"
if mix compile --warnings-as-errors --force > /dev/null 2>&1; then
  echo -e "${GREEN}✅ Compilation: Zero warnings${NC}"
else
  echo -e "${RED}❌ Compilation: Has warnings${NC}"
  exit 1
fi

echo -e "${BLUE}  Running: mix credo --strict${NC}"
if mix credo --strict > /dev/null 2>&1; then
  echo -e "${GREEN}✅ Credo: Zero violations${NC}"
else
  # Credo might still have violations - show count
  echo -e "${YELLOW}⚠️  Credo: ${CREDO_QDP} QDP remaining${NC}"
fi

echo -e "${BLUE}  Running: mix test${NC}"
if mix test > /dev/null 2>&1; then
  echo -e "${GREEN}✅ Tests: All passing${NC}"
else
  echo -e "${RED}❌ Tests: Some failing${NC}"
  exit 1
fi

echo ""

# Final summary
echo -e "${BLUE}=================================================${NC}"
echo -e "${BLUE}Verification Summary${NC}"
echo -e "${BLUE}=================================================${NC}"
echo ""
echo -e "${GREEN}Current State:${NC}"
echo -e "  Total QDP: ${TOTAL_QDP}"
echo -e "  TODOs: ${TODO_COUNT} (${TODO_QDP} QDP)"
echo -e "  Credo: ${CREDO_WARNINGS} warnings + ${CREDO_REFACTORING} refactoring + ${CREDO_READABILITY} readability (${CREDO_QDP} QDP)"
echo ""
echo -e "${GREEN}Required Quota:${NC}"
echo -e "  Phase: ${PHASE}"
echo -e "  Required: ${REQUIRED_QDP} QDP"
echo ""

if [ "$PHASE" = "Final Push" ]; then
  echo -e "${YELLOW}🎯 FINAL PUSH PHASE${NC}"
  echo -e "${YELLOW}Next session MUST eliminate ALL ${TOTAL_QDP} QDP!${NC}"
  echo ""
fi

echo -e "${GREEN}✅ Verification Complete!${NC}"
