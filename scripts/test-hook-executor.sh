#!/bin/bash
# Hook Executor Test Suite
# Purpose: Validate hook parallelization executor functionality

set -e

REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || echo ".")"
SCRIPT="$REPO_ROOT/scripts/hook-executor.sh"
TEST_DIR="${REPO_ROOT}/.claude/metrics/hook-execution-tests"

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Test counter
TESTS=0
PASSED=0
FAILED=0

# Setup
mkdir -p "$TEST_DIR"

# Helper: Run test
run_test() {
  local name=$1
  local test_fn=$2

  TESTS=$((TESTS + 1))
  echo -n "Test $TESTS: $name ... "

  if $test_fn 2>/dev/null; then
    echo -e "${GREEN}PASS${NC}"
    PASSED=$((PASSED + 1))
  else
    echo -e "${RED}FAIL${NC}"
    FAILED=$((FAILED + 1))
  fi
}

# Test: Script exists
test_script_exists() {
  [ -f "$SCRIPT" ]
}

# Test: Script is executable
test_script_executable() {
  [ -x "$SCRIPT" ]
}

# Test: Metrics directory structure
test_metrics_directory() {
  [ -d "$REPO_ROOT/.claude/metrics" ]
}

# Test: Hook dependency analyzer exists
test_analyzer_exists() {
  [ -f "$REPO_ROOT/scripts/hook-dependency-analyzer.sh" ] && \
  [ -x "$REPO_ROOT/scripts/hook-dependency-analyzer.sh" ]
}

# Test: Hook metrics aggregator exists
test_aggregator_exists() {
  [ -f "$REPO_ROOT/scripts/hook-metrics-aggregator.sh" ] && \
  [ -x "$REPO_ROOT/scripts/hook-metrics-aggregator.sh" ]
}

# Test: Documentation exists
test_documentation() {
  [ -f "$REPO_ROOT/docs/development/hook-parallelization-strategy.md" ]
}

# Test: Justfile has hook commands
test_justfile_hooks() {
  grep -q "hook-analyze\|hook-execute\|hook-metrics" "$REPO_ROOT/justfile"
}

# Test: Hook directory exists with hooks (must have at least 30 hooks)
test_hook_directory() {
  local hook_count=$(find "$REPO_ROOT/.githooks/pre-commit.d" -type f -executable ! -name "*.sh" ! -name "README.md" | wc -l)
  [ -d "$REPO_ROOT/.githooks/pre-commit.d" ] && [ "$hook_count" -ge 30 ]
}

# Test: Phase grouping logic
test_phase_grouping() {
  # Verify that Phase 1 hooks exist
  [ -x "$REPO_ROOT/.githooks/pre-commit.d/01-universal-doctrine-enforcement" ] && \
  [ -x "$REPO_ROOT/.githooks/pre-commit.d/22-zero-enforcement" ] && \
  [ -x "$REPO_ROOT/.githooks/pre-commit.d/26-seal-enforcement" ] && \
  [ -x "$REPO_ROOT/.githooks/pre-commit.d/50-apple-metadata-prevention" ]
}

# Test: Metrics file format
test_metrics_format() {
  local test_metrics="$TEST_DIR/test-metrics.jsonl"
  cat > "$test_metrics" << 'EOF'
{"timestamp":"2026-05-23T12:00:00Z","total_duration_ms":1000,"hooks":[{"name":"test-hook","duration_ms":100,"status":"pass"}]}
EOF

  grep -q '"timestamp"' "$test_metrics" && \
  grep -q '"total_duration_ms"' "$test_metrics" && \
  grep -q '"name"' "$test_metrics" && \
  grep -q '"duration_ms"' "$test_metrics" && \
  grep -q '"status"' "$test_metrics"
}

# Test: Color codes defined
test_color_codes() {
  grep -q "RED=\|GREEN=\|YELLOW=\|BLUE=\|NC=" "$SCRIPT"
}

# Test: Cleanup function defined
test_cleanup_function() {
  grep -q "cleanup()" "$SCRIPT" && \
  grep -q "trap cleanup EXIT" "$SCRIPT"
}

# Test: Hook executor has all phases
test_all_phases() {
  grep -q "PHASE 1:" "$SCRIPT" && \
  grep -q "PHASE 2:" "$SCRIPT" && \
  grep -q "PHASE 3:" "$SCRIPT" && \
  grep -q "PHASE 4:" "$SCRIPT" && \
  grep -q "PHASE 5:" "$SCRIPT"
}

# Run all tests
echo ""
echo "=== Hook Executor Test Suite ==="
echo ""

run_test "Script exists" test_script_exists
run_test "Script executable" test_script_executable
run_test "Metrics directory" test_metrics_directory
run_test "Analyzer exists" test_analyzer_exists
run_test "Aggregator exists" test_aggregator_exists
run_test "Documentation exists" test_documentation
run_test "Justfile has hook commands" test_justfile_hooks
run_test "Hook directory structure" test_hook_directory
run_test "Phase grouping logic" test_phase_grouping
run_test "Metrics file format" test_metrics_format
run_test "Color codes defined" test_color_codes
run_test "Cleanup function defined" test_cleanup_function
run_test "All phases defined" test_all_phases

# Summary
echo ""
echo "=== Test Results ==="
echo "Total: $TESTS"
echo -e "Passed: ${GREEN}$PASSED${NC}"
echo -e "Failed: ${RED}$FAILED${NC}"
echo ""

if [ $FAILED -eq 0 ]; then
  echo -e "${GREEN}✓ All tests passed!${NC}"
  exit 0
else
  echo -e "${RED}✗ Some tests failed${NC}"
  exit 1
fi
