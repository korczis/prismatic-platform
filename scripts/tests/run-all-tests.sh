#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# Prismatic Scripts - Master Test Runner
# ═══════════════════════════════════════════════════════════════════════════════
#
# Runs all shell script tests in the test suite.
#
# Usage:
#   ./scripts/tests/run-all-tests.sh              # Run all tests
#   ./scripts/tests/run-all-tests.sh --verbose    # Verbose output
#   ./scripts/tests/run-all-tests.sh --json       # JSON output
#   ./scripts/tests/run-all-tests.sh lib          # Run only lib tests
#   ./scripts/tests/run-all-tests.sh unit         # Run only unit tests
#   ./scripts/tests/run-all-tests.sh integration  # Run only integration tests
#
# Version: 1.0.0
# ═══════════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Configuration
VERBOSE=false
JSON_OUTPUT=false
FILTER=""
PARALLEL=false

# Colors
if [[ -t 1 ]]; then
  RED='\033[0;31m'
  GREEN='\033[0;32m'
  YELLOW='\033[1;33m'
  BLUE='\033[0;34m'
  CYAN='\033[0;36m'
  BOLD='\033[1m'
  DIM='\033[2m'
  NC='\033[0m'
else
  RED='' GREEN='' YELLOW='' BLUE='' CYAN='' BOLD='' DIM='' NC=''
fi

# Parse arguments
while [[ $# -gt 0 ]]; do
  case "$1" in
    -v|--verbose)
      VERBOSE=true
      export TEST_VERBOSE=true
      shift
      ;;
    -j|--json)
      JSON_OUTPUT=true
      export TEST_JSON_OUTPUT=true
      shift
      ;;
    -p|--parallel)
      PARALLEL=true
      shift
      ;;
    -h|--help)
      echo "Usage: $0 [OPTIONS] [FILTER]"
      echo ""
      echo "Options:"
      echo "  -v, --verbose    Show detailed test output"
      echo "  -j, --json       Output in JSON format"
      echo "  -p, --parallel   Run test suites in parallel"
      echo "  -h, --help       Show this help"
      echo ""
      echo "Filters:"
      echo "  lib              Run only lib tests"
      echo "  unit             Run only unit tests"
      echo "  integration      Run only integration tests"
      echo "  <pattern>        Run tests matching pattern"
      exit 0
      ;;
    *)
      FILTER="$1"
      shift
      ;;
  esac
done

# State tracking
TOTAL_SUITES=0
PASSED_SUITES=0
FAILED_SUITES=0
declare -a SUITE_RESULTS=()
declare -a FAILED_SUITE_NAMES=()
START_TIME=$(date +%s)

# Print header
print_header() {
  if [[ "$JSON_OUTPUT" != "true" ]]; then
    echo ""
    echo -e "${BOLD}${CYAN}╔═══════════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BOLD}${CYAN}║                                                                       ║${NC}"
    echo -e "${BOLD}${CYAN}║      PRISMATIC SCRIPTS TEST SUITE                                     ║${NC}"
    echo -e "${BOLD}${CYAN}║                                                                       ║${NC}"
    echo -e "${BOLD}${CYAN}╚═══════════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
  fi
}

# Run a single test suite
run_suite() {
  local suite="$1"
  local suite_name
  suite_name=$(basename "$suite" .sh)
  local suite_dir
  suite_dir=$(dirname "$suite" | xargs basename)

  TOTAL_SUITES=$((TOTAL_SUITES + 1))

  if [[ "$JSON_OUTPUT" != "true" ]]; then
    echo -e "${CYAN}Running:${NC} ${suite_dir}/${suite_name}"
  fi

  local output
  local exit_code=0
  local start end duration

  start=$(date +%s)

  if [[ "$VERBOSE" == "true" ]]; then
    if bash "$suite"; then
      exit_code=0
    else
      exit_code=$?
    fi
  else
    output=$(bash "$suite" 2>&1) || exit_code=$?
  fi

  end=$(date +%s)
  duration=$((end - start))

  if [[ $exit_code -eq 0 ]]; then
    PASSED_SUITES=$((PASSED_SUITES + 1))
    SUITE_RESULTS+=("{\"suite\":\"${suite_dir}/${suite_name}\",\"status\":\"pass\",\"duration\":$duration}")
    if [[ "$JSON_OUTPUT" != "true" ]] && [[ "$VERBOSE" != "true" ]]; then
      echo -e "  ${GREEN}PASSED${NC} ${DIM}(${duration}s)${NC}"
    fi
  else
    FAILED_SUITES=$((FAILED_SUITES + 1))
    FAILED_SUITE_NAMES+=("${suite_dir}/${suite_name}")
    SUITE_RESULTS+=("{\"suite\":\"${suite_dir}/${suite_name}\",\"status\":\"fail\",\"duration\":$duration}")
    if [[ "$JSON_OUTPUT" != "true" ]]; then
      echo -e "  ${RED}FAILED${NC} ${DIM}(${duration}s)${NC}"
      if [[ "$VERBOSE" != "true" ]] && [[ -n "${output:-}" ]]; then
        echo ""
        echo "$output" | tail -20 | sed 's/^/    /'
        echo ""
      fi
    fi
  fi
}

# Collect test files
collect_tests() {
  local tests=()

  # Lib tests
  if [[ -z "$FILTER" ]] || [[ "$FILTER" == "lib" ]] || [[ "lib" == *"$FILTER"* ]]; then
    for f in "$SCRIPT_DIR"/lib/*_test.sh; do
      [[ -f "$f" ]] && tests+=("$f")
    done
  fi

  # Unit tests
  if [[ -z "$FILTER" ]] || [[ "$FILTER" == "unit" ]] || [[ "unit" == *"$FILTER"* ]]; then
    for f in "$SCRIPT_DIR"/unit/*_test.sh; do
      [[ -f "$f" ]] && tests+=("$f")
    done
  fi

  # Integration tests
  if [[ -z "$FILTER" ]] || [[ "$FILTER" == "integration" ]] || [[ "integration" == *"$FILTER"* ]]; then
    for f in "$SCRIPT_DIR"/integration/*_test.sh; do
      [[ -f "$f" ]] && tests+=("$f")
    done
  fi

  # Pattern filter
  if [[ -n "$FILTER" ]] && [[ "$FILTER" != "lib" ]] && [[ "$FILTER" != "unit" ]] && [[ "$FILTER" != "integration" ]]; then
    local filtered=()
    for t in "${tests[@]}"; do
      if [[ "$t" == *"$FILTER"* ]]; then
        filtered+=("$t")
      fi
    done
    tests=("${filtered[@]}")
  fi

  printf '%s\n' "${tests[@]}"
}

# Print summary
print_summary() {
  local end_time
  end_time=$(date +%s)
  local total_time=$((end_time - START_TIME))

  if [[ "$JSON_OUTPUT" == "true" ]]; then
    local results_json
    results_json=$(printf '%s,' "${SUITE_RESULTS[@]}")
    results_json="[${results_json%,}]"

    cat << EOF
{
  "runner": "run-all-tests.sh",
  "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "duration_seconds": $total_time,
  "total_suites": $TOTAL_SUITES,
  "passed_suites": $PASSED_SUITES,
  "failed_suites": $FAILED_SUITES,
  "success": $([ $FAILED_SUITES -eq 0 ] && echo "true" || echo "false"),
  "suites": $results_json
}
EOF
  else
    echo ""
    echo -e "${BOLD}═══════════════════════════════════════════════════════════════════════${NC}"
    echo ""

    if [[ $FAILED_SUITES -eq 0 ]]; then
      echo -e "  ${GREEN}${BOLD}ALL TEST SUITES PASSED${NC}  ${DIM}(${total_time}s)${NC}"
    else
      echo -e "  ${RED}${BOLD}${FAILED_SUITES} SUITE(S) FAILED${NC}  ${DIM}(${total_time}s)${NC}"
      echo ""
      echo -e "  ${DIM}Failed suites:${NC}"
      for suite in "${FAILED_SUITE_NAMES[@]}"; do
        echo -e "    ${RED}${NC} $suite"
      done
    fi

    echo ""
    echo -e "  ${DIM}Passed:${NC}  ${GREEN}$PASSED_SUITES${NC}"
    echo -e "  ${DIM}Failed:${NC}  ${RED}$FAILED_SUITES${NC}"
    echo -e "  ${DIM}Total:${NC}   $TOTAL_SUITES"
    echo ""
    echo -e "${BOLD}═══════════════════════════════════════════════════════════════════════${NC}"
    echo ""
  fi
}

# Main
main() {
  print_header

  cd "$PROJECT_ROOT"

  # Make test files executable
  find "$SCRIPT_DIR" -name "*_test.sh" -exec chmod +x {} \;

  # Collect and run tests
  local tests
  mapfile -t tests < <(collect_tests)

  if [[ ${#tests[@]} -eq 0 ]]; then
    if [[ "$JSON_OUTPUT" != "true" ]]; then
      echo -e "${YELLOW}No tests found matching filter: ${FILTER:-all}${NC}"
    fi
    exit 0
  fi

  if [[ "$JSON_OUTPUT" != "true" ]]; then
    echo -e "${DIM}Found ${#tests[@]} test suite(s)${NC}"
    echo ""
  fi

  for test_file in "${tests[@]}"; do
    run_suite "$test_file"
  done

  print_summary

  # Exit with error if any tests failed
  [[ $FAILED_SUITES -eq 0 ]]
}

main "$@"
