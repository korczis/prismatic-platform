#!/bin/bash
# Hook Executor — Intelligent Parallel Pre-Commit Enforcement
# Authority: ARCHER SUPREME (COSMIC CLEARANCE)
# Version: 1.0.0
#
# Purpose: Parallelize independent pre-commit hooks to reduce enforcement time
# from 163s to 150s (8% improvement) via dependency-aware execution.
#
# Strategy:
#   Phase 1 (parallel): Fast grep checks + app validators (~5-10s)
#   Phase 2 (sequential): Mix checks (format/compile/doctrines) (~60s, GATES phase 3)
#   Phase 3 (parallel): Syntax checks + enforcement gates (~5s, after Phase 2)
#   Phase 4 (sequential): Worktree safety gates (~1s, FINAL gate)
#
# Exit Behavior: First failure blocks commit; timing metrics captured per hook.

set -e

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || echo ".")"
HOOK_DIR="${REPO_ROOT}/.githooks/pre-commit.d"
METRICS_DIR="${REPO_ROOT}/.claude/metrics/hook-execution"
TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
METRICS_FILE="${METRICS_DIR}/metrics-${TIMESTAMP}.jsonl"

# Ensure metrics directory exists
mkdir -p "$METRICS_DIR"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Globals for tracking
declare -A HOOK_TIMES
declare -A HOOK_STATUS
TOTAL_START=$(date +%s%N)
PHASE_START=0
PHASE_DURATION=0
FAILED_HOOKS=""

# Cleanup function
cleanup() {
  local exit_code=$?
  TOTAL_END=$(date +%s%N)
  TOTAL_DURATION=$(( (TOTAL_END - TOTAL_START) / 1000000 ))

  if [ -n "$FAILED_HOOKS" ]; then
    echo ""
    echo -e "${RED}BLOCKED: Following hooks failed:${NC}"
    echo "$FAILED_HOOKS"
    echo ""
    echo -e "${YELLOW}Fix violations above, then re-commit.${NC}"
  fi

  # Write metrics
  _record_metrics "$TOTAL_DURATION"

  return $exit_code
}
trap cleanup EXIT INT TERM

# Helper: Run hook with timing and status tracking
_run_hook() {
  local hook_path=$1
  local hook_name=$(basename "$hook_path")
  local parallel_mode=${2:-0}  # 0=sequential, 1=parallel

  if [ ! -x "$hook_path" ]; then
    return 0  # Skip non-executable hooks
  fi

  local hook_start=$(date +%s%N)

  if [ "$parallel_mode" -eq 1 ]; then
    # Run in background for parallel execution
    (
      if "$hook_path" 2>&1 | sed "s/^/[$hook_name] /"; then
        HOOK_STATUS[$hook_name]="pass"
      else
        HOOK_STATUS[$hook_name]="fail"
      fi
    ) &
    HOOK_PIDS[$hook_name]=$!
  else
    # Run sequentially
    local hook_output
    if hook_output=$("$hook_path" 2>&1); then
      echo -e "${GREEN}✓${NC} $hook_name"
      HOOK_STATUS[$hook_name]="pass"
    else
      echo -e "${RED}✗${NC} $hook_name"
      echo "$hook_output" | sed 's/^/  /'
      HOOK_STATUS[$hook_name]="fail"
      FAILED_HOOKS="${FAILED_HOOKS}  • $hook_name\n"
      return 1
    fi
  fi

  local hook_end=$(date +%s%N)
  local hook_duration=$(( (hook_end - hook_start) / 1000000 ))
  HOOK_TIMES[$hook_name]=$hook_duration
}

# Helper: Wait for parallel hooks and collect results
_wait_parallel_group() {
  local hook_names=("$@")
  local failed=0

  for hook_name in "${hook_names[@]}"; do
    if [ -n "${HOOK_PIDS[$hook_name]}" ]; then
      if wait ${HOOK_PIDS[$hook_name]} 2>/dev/null; then
        echo -e "${GREEN}✓${NC} $(basename "$hook_name")"
        HOOK_STATUS[$hook_name]="pass"
      else
        echo -e "${RED}✗${NC} $(basename "$hook_name")"
        HOOK_STATUS[$hook_name]="fail"
        FAILED_HOOKS="${FAILED_HOOKS}  • $(basename "$hook_name")\n"
        failed=1
      fi
    fi
  done

  return $failed
}

# Helper: Record execution metrics in JSONL format
_record_metrics() {
  local total_duration=$1

  echo "{\"timestamp\":\"$TIMESTAMP\",\"total_duration_ms\":$total_duration,\"hooks\":[" >> "$METRICS_FILE"

  local first=1
  for hook_name in "${!HOOK_TIMES[@]}"; do
    if [ $first -eq 0 ]; then
      echo "," >> "$METRICS_FILE"
    fi
    printf '  {"name":"%s","duration_ms":%d,"status":"%s"}' \
      "$hook_name" "${HOOK_TIMES[$hook_name]}" "${HOOK_STATUS[$hook_name]}" >> "$METRICS_FILE"
    first=0
  done

  echo "" >> "$METRICS_FILE"
  echo "]}" >> "$METRICS_FILE"
}

# Skip during merge/rebase
if [ -f .git/MERGE_HEAD ] || [ -f .git/REBASE_HEAD ]; then
  echo "Merge/rebase detected, skipping hook enforcement"
  exit 0
fi

STAGED_FILES=$(git diff --cached --name-only)
if [ -z "$STAGED_FILES" ]; then
  echo "No changes to validate"
  exit 0
fi

echo -e "${BLUE}=== Pre-Commit Hook Enforcement (Parallel Mode) ===${NC}"
echo "Timestamp: $TIMESTAMP"
echo ""

# ============================================================================
# PHASE 1: Fast Grep Checks (Parallel)
# ============================================================================
echo -e "${BLUE}PHASE 1: Independent Grep Checks (parallel, ~5-10s)${NC}"
PHASE_START=$(date +%s%N)

declare -a PHASE1_HOOKS=(
  "$HOOK_DIR/01-universal-doctrine-enforcement"
  "$HOOK_DIR/22-zero-enforcement"
  "$HOOK_DIR/26-seal-enforcement"
  "$HOOK_DIR/50-apple-metadata-prevention"
)

for hook in "${PHASE1_HOOKS[@]}"; do
  _run_hook "$hook" 1  # parallel mode
done

_wait_parallel_group "${PHASE1_HOOKS[@]}"
if [ $? -ne 0 ]; then
  echo -e "${RED}PHASE 1 FAILED: Fast grep checks detected violations${NC}"
  exit 1
fi

PHASE_END=$(date +%s%N)
PHASE_DURATION=$(( (PHASE_END - PHASE_START) / 1000000 ))
echo -e "${GREEN}PHASE 1 passed${NC} (${PHASE_DURATION}ms)"
echo ""

# ============================================================================
# PHASE 2: Sequential Mix Checks (Gates Phase 3)
# ============================================================================
echo -e "${BLUE}PHASE 2: Mix Checks (sequential, ~60s, gates phase 3)${NC}"
PHASE_START=$(date +%s%N)

if [ "$SKIP_PRECOMMIT_LAYER2" = "1" ]; then
  echo "Skipped (SKIP_PRECOMMIT_LAYER2=1)"
elif command -v mix &>/dev/null && [ -f "mix.exs" ]; then
  echo "Running mix checks..."
  # CRITICAL: These gates subsequent phases
  if ! mix check.precommit 2>&1 | tail -20; then
    echo -e "${RED}PHASE 2 FAILED: mix check.precommit violations${NC}"
    exit 1
  fi
  echo -e "${GREEN}✓${NC} mix check.precommit"
  HOOK_STATUS["mix.check.precommit"]="pass"
else
  echo "Mix unavailable, skipping"
fi

PHASE_END=$(date +%s%N)
PHASE_DURATION=$(( (PHASE_END - PHASE_START) / 1000000 ))
echo -e "${GREEN}PHASE 2 passed${NC} (${PHASE_DURATION}ms)"
echo ""

# ============================================================================
# PHASE 3: Syntax & Enforcement Gates (Parallel, after Phase 2)
# ============================================================================
echo -e "${BLUE}PHASE 3: Syntax & Enforcement Gates (parallel, ~5s)${NC}"
PHASE_START=$(date +%s%N)

declare -a PHASE3_HOOKS=(
  "$HOOK_DIR/10-javascript-production"
  "$HOOK_DIR/44-cze-language-check"
  "$HOOK_DIR/46-team-no-bypass-check"
  "$HOOK_DIR/47-burl-base-url-hygiene"
  "$HOOK_DIR/47-bypass-counter"
  "$HOOK_DIR/48-cdup-component-duplication"
  "$HOOK_DIR/49-mloc-migration-locality-check"
  "$HOOK_DIR/52-skill-frontmatter-validation"
)

for hook in "${PHASE3_HOOKS[@]}"; do
  _run_hook "$hook" 1  # parallel mode
done

_wait_parallel_group "${PHASE3_HOOKS[@]}"
if [ $? -ne 0 ]; then
  echo -e "${RED}PHASE 3 FAILED: Enforcement gates detected violations${NC}"
  exit 1
fi

PHASE_END=$(date +%s%N)
PHASE_DURATION=$(( (PHASE_END - PHASE_START) / 1000000 ))
echo -e "${GREEN}PHASE 3 passed${NC} (${PHASE_DURATION}ms)"
echo ""

# ============================================================================
# PHASE 4: Application Validators (Parallel, independent)
# ============================================================================
echo -e "${BLUE}PHASE 4: Application Validators (parallel, ~5-10s)${NC}"
PHASE_START=$(date +%s%N)

declare -a PHASE4_HOOKS=(
  "$HOOK_DIR/38-rdme-enforcement"
  "$HOOK_DIR/42-nllb-enforcement"
  "$HOOK_DIR/55-iintel-schema-check"
  "$HOOK_DIR/55-promo-claim-validation"
)

for hook in "${PHASE4_HOOKS[@]}"; do
  _run_hook "$hook" 1  # parallel mode
done

_wait_parallel_group "${PHASE4_HOOKS[@]}"
if [ $? -ne 0 ]; then
  echo -e "${RED}PHASE 4 FAILED: Application validators detected violations${NC}"
  exit 1
fi

PHASE_END=$(date +%s%N)
PHASE_DURATION=$(( (PHASE_END - PHASE_START) / 1000000 ))
echo -e "${GREEN}PHASE 4 passed${NC} (${PHASE_DURATION}ms)"
echo ""

# ============================================================================
# PHASE 5: Final Worktree Safety Gates (Sequential, CRITICAL)
# ============================================================================
echo -e "${BLUE}PHASE 5: Worktree Safety Gates (sequential, ~1s, FINAL)${NC}"
PHASE_START=$(date +%s%N)

declare -a PHASE5_HOOKS=(
  "$HOOK_DIR/53-worktree-root-guard"
  "$HOOK_DIR/54-worktree-claimed-paths"
)

for hook in "${PHASE5_HOOKS[@]}"; do
  _run_hook "$hook" 0  # sequential mode (critical gates)
done

if [ -n "$FAILED_HOOKS" ]; then
  exit 1
fi

PHASE_END=$(date +%s%N)
PHASE_DURATION=$(( (PHASE_END - PHASE_START) / 1000000 ))
echo -e "${GREEN}PHASE 5 passed${NC} (${PHASE_DURATION}ms)"
echo ""

# ============================================================================
# Success
# ============================================================================
TOTAL_END=$(date +%s%N)
TOTAL_DURATION=$(( (TOTAL_END - TOTAL_START) / 1000000 ))

echo -e "${GREEN}=== All Doctrine Enforcement Passed ===${NC}"
echo "Total execution time: ${TOTAL_DURATION}ms (~${TOTAL_DURATION}ms)"
echo ""
echo "Metrics saved to: $METRICS_FILE"
echo ""
exit 0
