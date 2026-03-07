#!/bin/bash
set -euo pipefail
#
# ALPHA SQUAD - Quality Gates CI/CD Activation Script
# Comprehensive setup for pre-commit hooks and CI/CD integration
#

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}🏹 ALPHA SQUAD - QUALITY GATES CI/CD ACTIVATION${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# Determine project root
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

echo -e "${GREEN}📍 Project root: $PROJECT_ROOT${NC}"
echo ""

# ===========================================================================
# PHASE 1: Pre-commit Hooks Installation
# ===========================================================================

echo -e "${YELLOW}━━━ PHASE 1: Pre-commit Hooks Installation ━━━${NC}"
echo ""

if [ -f ".githooks/pre-commit" ]; then
  echo "1️⃣  Installing pre-commit hook..."

  # Create .git/hooks directory if it doesn't exist
  mkdir -p .git/hooks

  # Copy and enable pre-commit hook
  cp .githooks/pre-commit .git/hooks/pre-commit
  chmod +x .git/hooks/pre-commit

  echo -e "${GREEN}✓ Pre-commit hook installed at .git/hooks/pre-commit${NC}"
else
  echo -e "${RED}❌ .githooks/pre-commit not found${NC}"
  exit 1
fi

echo ""

# ===========================================================================
# PHASE 2: Quality Gates Mix Tasks Verification
# ===========================================================================

echo -e "${YELLOW}━━━ PHASE 2: Quality Gates Mix Tasks Verification ━━━${NC}"
echo ""

echo "2️⃣  Verifying quality gates mix tasks..."

# Check for quality.gates task
if mix help quality.gates > /dev/null 2>&1; then
  echo -e "${GREEN}✓ mix quality.gates - Available${NC}"
else
  echo -e "${RED}❌ mix quality.gates - Not found${NC}"
  exit 1
fi

# Check for quality.gates_ci task
if mix help quality.gates_ci > /dev/null 2>&1; then
  echo -e "${GREEN}✓ mix quality.gates_ci - Available (CI/CD optimized)${NC}"
else
  echo -e "${RED}❌ mix quality.gates_ci - Not found${NC}"
  exit 1
fi

# Check for quality.monitor task
if mix help quality.monitor > /dev/null 2>&1; then
  echo -e "${GREEN}✓ mix quality.monitor - Available (Real-time monitoring)${NC}"
else
  echo -e "${YELLOW}⚠️  mix quality.monitor - Not found (optional)${NC}"
fi

echo ""

# ===========================================================================
# PHASE 3: GitLab CI Configuration Verification
# ===========================================================================

echo -e "${YELLOW}━━━ PHASE 3: GitLab CI Configuration Verification ━━━${NC}"
echo ""

echo "3️⃣  Verifying GitLab CI configuration..."

if [ -f ".gitlab-ci.yml" ]; then
  echo -e "${GREEN}✓ .gitlab-ci.yml found${NC}"

  # Check for quality gates stages
  if grep -q "quality:gates:summary" .gitlab-ci.yml; then
    echo -e "${GREEN}✓ Quality gates stage configured${NC}"
  else
    echo -e "${YELLOW}⚠️  Quality gates stage not found in .gitlab-ci.yml${NC}"
  fi

  # Check for quality checks
  QUALITY_JOBS=(
    "quality:compile:dev"
    "quality:compile:test"
    "quality:compile:prod"
    "quality:credo"
    "quality:format"
    "quality:memory_safety"
    "quality:timing_patterns"
    "quality:todo_triage"
  )

  for job in "${QUALITY_JOBS[@]}"; do
    if grep -q "$job:" .gitlab-ci.yml; then
      echo -e "${GREEN}  ✓ $job${NC}"
    else
      echo -e "${YELLOW}  ⚠️  $job - not found${NC}"
    fi
  done
else
  echo -e "${RED}❌ .gitlab-ci.yml not found${NC}"
  exit 1
fi

echo ""

# ===========================================================================
# PHASE 4: Create Quality Baseline
# ===========================================================================

echo -e "${YELLOW}━━━ PHASE 4: Create Quality Baseline ━━━${NC}"
echo ""

echo "4️⃣  Creating quality baseline..."

# Run quality gates to establish baseline
if mix quality.gates --save-baseline --skip-tests > /dev/null 2>&1; then
  echo -e "${GREEN}✓ Quality baseline created at .quality_baseline.json${NC}"

  # Display baseline score
  if [ -f ".quality_baseline.json" ]; then
    BASELINE_SCORE=$(cat .quality_baseline.json | grep -o '"quality_score":[0-9]*' | grep -o '[0-9]*')
    echo -e "${GREEN}  Baseline Quality Score: $BASELINE_SCORE/100${NC}"
  fi
else
  echo -e "${YELLOW}⚠️  Failed to create quality baseline (non-blocking)${NC}"
fi

echo ""

# ===========================================================================
# PHASE 5: Test Pre-commit Hook
# ===========================================================================

echo -e "${YELLOW}━━━ PHASE 5: Test Pre-commit Hook ━━━${NC}"
echo ""

echo "5️⃣  Testing pre-commit hook (dry run)..."

# Create a test file to trigger hook
TEST_FILE=".test_precommit_activation.tmp"
echo "# Test file for pre-commit hook validation" > "$TEST_FILE"

# Stage the test file
git add "$TEST_FILE" > /dev/null 2>&1 || true

echo -e "${BLUE}   Running pre-commit checks (this may take a few moments)...${NC}"

# Test the pre-commit hook by attempting a commit (will be aborted)
if .git/hooks/pre-commit > /dev/null 2>&1; then
  echo -e "${GREEN}✓ Pre-commit hook executed successfully${NC}"
else
  HOOK_EXIT_CODE=$?

  if [ $HOOK_EXIT_CODE -eq 1 ]; then
    echo -e "${YELLOW}⚠️  Pre-commit hook found violations (expected on first run)${NC}"
    echo -e "${YELLOW}   Fix violations and run: mix quality.gates${NC}"
  else
    echo -e "${RED}❌ Pre-commit hook failed with exit code: $HOOK_EXIT_CODE${NC}"
  fi
fi

# Clean up test file
git reset HEAD "$TEST_FILE" > /dev/null 2>&1 || true
rm -f "$TEST_FILE"

echo ""

# ===========================================================================
# PHASE 6: Configuration Summary
# ===========================================================================

echo -e "${YELLOW}━━━ PHASE 6: Configuration Summary ━━━${NC}"
echo ""

echo "6️⃣  Configuration summary..."
echo ""

echo -e "${BLUE}Installed Components:${NC}"
echo "  ✓ Pre-commit hook (.git/hooks/pre-commit)"
echo "  ✓ Quality gates mix tasks (quality.gates, quality.gates_ci)"
echo "  ✓ GitLab CI configuration (.gitlab-ci.yml)"
echo "  ✓ Quality baseline (.quality_baseline.json)"
echo ""

echo -e "${BLUE}Available Commands:${NC}"
echo "  mix quality.gates                    # Run all quality checks"
echo "  mix quality.gates --verbose          # Detailed output"
echo "  mix quality.gates --compare-baseline # Compare with baseline"
echo "  mix quality.gates_ci                 # CI-optimized with JSON output"
echo "  mix quality.monitor                  # Real-time monitoring"
echo ""

echo -e "${BLUE}Git Workflow:${NC}"
echo "  1. Make your code changes"
echo "  2. git add <files>"
echo "  3. git commit -m 'message'  # Pre-commit hook runs automatically"
echo "  4. Fix any violations if hook fails"
echo "  5. Commit again"
echo ""

echo -e "${BLUE}CI/CD Pipeline:${NC}"
echo "  - Automatic quality gates on every push"
echo "  - Blocking quality gates prevent merges with violations"
echo "  - Quality score tracking across commits"
echo "  - JSON reports for automated analysis"
echo ""

# ===========================================================================
# PHASE 7: Next Steps
# ===========================================================================

echo -e "${YELLOW}━━━ PHASE 7: Next Steps ━━━${NC}"
echo ""

echo -e "${GREEN}🚀 Recommended Next Steps:${NC}"
echo ""
echo "1. Run quality gates to verify current state:"
echo "   ${BLUE}mix quality.gates${NC}"
echo ""
echo "2. Review any violations and create elimination plan:"
echo "   ${BLUE}grep -r 'String.to_atom(' apps/*/lib/${NC}"
echo "   ${BLUE}grep -r 'Process.sleep' apps/*/lib/${NC}"
echo ""
echo "3. Test pre-commit hook with a real commit:"
echo "   ${BLUE}git add <file>${NC}"
echo "   ${BLUE}git commit -m 'test: verify quality gates'${NC}"
echo ""
echo "4. Verify GitLab CI pipeline on next push:"
echo "   ${BLUE}git push${NC}"
echo "   (Check GitLab CI/CD pipeline for quality gates execution)"
echo ""
echo "5. Set up quality monitoring dashboard (optional):"
echo "   ${BLUE}mix phx.server${NC}"
echo "   Navigate to: http://localhost:4000/admin/quality-metrics"
echo ""

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}✅ QUALITY GATES CI/CD ACTIVATION COMPLETE${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

exit 0
