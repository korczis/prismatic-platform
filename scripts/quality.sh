#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# ⚡ quality.sh - Unified Quality Control Center
# ═══════════════════════════════════════════════════════════════════════════════
#
# One script to rule them all. Fast feedback for developers, strict gates for CI.
#
# Usage:
#   ./scripts/quality.sh              # Smart mode (detects context)
#   ./scripts/quality.sh quick        # Fast checks only (~5s)
#   ./scripts/quality.sh full         # All checks (~2min)
#   ./scripts/quality.sh pre-commit   # Pre-commit hook checks
#   ./scripts/quality.sh ci           # CI pipeline mode
#
# Version: 1.0.0
# ═══════════════════════════════════════════════════════════════════════════════

set -Eeuo pipefail

# ─────────────────────────────────────────────────────────────────────────────
# Configuration
# ─────────────────────────────────────────────────────────────────────────────

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Source common library
if [[ -f "$SCRIPT_DIR/lib/common.sh" ]]; then
  # shellcheck source=lib/common.sh
  source "$SCRIPT_DIR/lib/common.sh"
else
  # Fallback colors
  RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m'
  BLUE='\033[0;34m' CYAN='\033[0;36m' NC='\033[0m' BOLD='\033[1m' DIM='\033[2m'
fi

cd "$PROJECT_ROOT"

# ─────────────────────────────────────────────────────────────────────────────
# Mode Detection & Configuration
# ─────────────────────────────────────────────────────────────────────────────

MODE="${1:-smart}"
VERBOSE=false
JSON_OUTPUT=false
FAIL_FAST=false
PARALLEL=false

# Parse additional flags
shift || true
while [[ $# -gt 0 ]]; do
  case "$1" in
    -v|--verbose) VERBOSE=true; shift ;;
    -j|--json) JSON_OUTPUT=true; shift ;;
    -f|--fail-fast) FAIL_FAST=true; shift ;;
    -p|--parallel) PARALLEL=true; shift ;;
    -h|--help) MODE="help"; shift ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

# Smart mode detection
if [[ "$MODE" == "smart" ]]; then
  if [[ "${CI:-}" == "true" ]]; then
    MODE="ci"
  elif [[ "${GIT_HOOKS:-}" == "true" ]] || [[ -n "${GIT_EXEC_PATH:-}" ]]; then
    MODE="pre-commit"
  else
    MODE="quick"
  fi
fi

# ─────────────────────────────────────────────────────────────────────────────
# Help
# ─────────────────────────────────────────────────────────────────────────────

show_help() {
  cat << 'EOF'
╔═══════════════════════════════════════════════════════════════════════════════╗
║  ⚡ quality.sh - Unified Quality Control Center                                ║
╚═══════════════════════════════════════════════════════════════════════════════╝

MODES:
  quick       Fast checks only (~5s) - format, compile, hygiene
  full        All checks (~2min) - everything including dialyzer
  pre-commit  Pre-commit hook mode - moderate checks, fail fast
  ci          CI pipeline mode - full checks with machine-readable output
  smart       Auto-detect context (default)

OPTIONS:
  -v, --verbose    Show detailed output
  -j, --json       Output JSON for tooling integration
  -f, --fail-fast  Stop on first failure
  -p, --parallel   Run independent checks in parallel
  -h, --help       Show this help

EXAMPLES:
  # Development workflow
  ./scripts/quality.sh quick              # Fast iteration
  ./scripts/quality.sh full               # Before pushing

  # CI/CD
  ./scripts/quality.sh ci --json          # Machine-readable
  ./scripts/quality.sh ci --fail-fast     # Fast CI feedback

  # Git hooks
  ./scripts/quality.sh pre-commit         # Install in .git/hooks/pre-commit

CHECKS BY MODE:
  ┌─────────────┬───────┬──────┬────────────┬────┐
  │ Check       │ quick │ full │ pre-commit │ ci │
  ├─────────────┼───────┼──────┼────────────┼────┤
  │ format      │   ✓   │  ✓   │     ✓      │ ✓  │
  │ compile     │   ✓   │  ✓   │     ✓      │ ✓  │
  │ hygiene     │   ✓   │  ✓   │     ✓      │ ✓  │
  │ shellcheck  │   -   │  ✓   │     ✓      │ ✓  │
  │ credo       │   -   │  ✓   │     ✓      │ ✓  │
  │ tests       │   -   │  ✓   │     -      │ ✓  │
  │ dialyzer    │   -   │  ✓   │     -      │ ✓  │
  │ sobelow     │   -   │  ✓   │     -      │ ✓  │
  └─────────────┴───────┴──────┴────────────┴────┘

EXIT CODES:
  0  All checks passed
  1  One or more checks failed

EOF
  exit 0
}

[[ "$MODE" == "help" ]] && show_help

# ─────────────────────────────────────────────────────────────────────────────
# Check Definitions
# ─────────────────────────────────────────────────────────────────────────────

declare -A CHECK_STATUS
declare -A CHECK_TIME
FAILED_CHECKS=()
START_TIME=$(date +%s)

run_check() {
  local name="$1"
  local label="$2"
  shift 2
  local cmd=("$@")

  local check_start
  check_start=$(date +%s)

  if ! $JSON_OUTPUT; then
    echo -ne "  ${CYAN}○${NC} ${label}..."
  fi

  local output
  local exit_code=0

  if $VERBOSE; then
    "${cmd[@]}" || exit_code=$?
  else
    output=$("${cmd[@]}" 2>&1) || exit_code=$?
  fi

  local check_end
  check_end=$(date +%s)
  CHECK_TIME[$name]=$((check_end - check_start))

  if [[ $exit_code -eq 0 ]]; then
    CHECK_STATUS[$name]="pass"
    if ! $JSON_OUTPUT; then
      echo -e "\r  ${GREEN}✓${NC} ${label} ${DIM}(${CHECK_TIME[$name]}s)${NC}"
    fi
  else
    CHECK_STATUS[$name]="fail"
    FAILED_CHECKS+=("$name")
    if ! $JSON_OUTPUT; then
      echo -e "\r  ${RED}✗${NC} ${label} ${DIM}(${CHECK_TIME[$name]}s)${NC}"
      if $VERBOSE && [[ -n "${output:-}" ]]; then
        echo -e "${DIM}"
        echo "$output" | head -20 | sed 's/^/      /'
        echo -e "${NC}"
      fi
    fi

    if $FAIL_FAST; then
      print_summary
      exit 1
    fi
  fi
}

# Check implementations
check_format() {
  mix format --check-formatted
}

check_compile() {
  mix compile --warnings-as-errors --force
}

check_hygiene() {
  "$SCRIPT_DIR/hygiene-check.sh" --strict --quiet
}

check_credo() {
  mix credo --strict
}

check_tests() {
  MIX_ENV=test mix test --max-failures=10
}

check_dialyzer() {
  mix dialyzer --format short
}

check_sobelow() {
  if command -v mix &>/dev/null && mix help sobelow &>/dev/null; then
    mix sobelow --skip
  else
    echo "Sobelow not installed, skipping"
  fi
}

check_deps_audit() {
  if mix help deps.audit &>/dev/null; then
    mix deps.audit
  else
    echo "deps.audit not available, skipping"
  fi
}

check_shellcheck() {
  if command -v shellcheck &>/dev/null; then
    "$SCRIPT_DIR/shellcheck-lint.sh" --severity=warning --quick
  else
    echo "shellcheck not installed, skipping"
    echo "Install with: brew install shellcheck (macOS) or apt-get install shellcheck (Linux)"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# Output
# ─────────────────────────────────────────────────────────────────────────────

print_header() {
  if $JSON_OUTPUT; then return; fi

  local mode_label
  case "$MODE" in
    quick) mode_label="QUICK" ;;
    full) mode_label="FULL" ;;
    pre-commit) mode_label="PRE-COMMIT" ;;
    ci) mode_label="CI" ;;
    *) mode_label="$MODE" ;;
  esac

  echo ""
  echo -e "${BOLD}${CYAN}╔═══════════════════════════════════════════════════════════════╗${NC}"
  echo -e "${BOLD}${CYAN}║${NC}  ${BOLD}⚡ QUALITY CONTROL${NC}  ${DIM}Mode: ${mode_label}${NC}                           ${BOLD}${CYAN}║${NC}"
  echo -e "${BOLD}${CYAN}╚═══════════════════════════════════════════════════════════════╝${NC}"
  echo ""
}

print_summary() {
  local end_time
  end_time=$(date +%s)
  local total_time=$((end_time - START_TIME))

  if $JSON_OUTPUT; then
    output_json "$total_time"
    return
  fi

  echo ""
  echo -e "${BOLD}─────────────────────────────────────────────────────────────────${NC}"

  if [[ ${#FAILED_CHECKS[@]} -eq 0 ]]; then
    echo -e "  ${GREEN}${BOLD}✓ ALL CHECKS PASSED${NC}  ${DIM}(${total_time}s)${NC}"
  else
    echo -e "  ${RED}${BOLD}✗ ${#FAILED_CHECKS[@]} CHECK(S) FAILED${NC}  ${DIM}(${total_time}s)${NC}"
    echo ""
    echo -e "  ${DIM}Failed:${NC}"
    for check in "${FAILED_CHECKS[@]}"; do
      echo -e "    ${RED}•${NC} $check"
    done
  fi

  echo -e "${BOLD}─────────────────────────────────────────────────────────────────${NC}"
  echo ""
}

output_json() {
  local total_time="$1"

  local checks_json="{"
  local first=true
  for check in "${!CHECK_STATUS[@]}"; do
    if ! $first; then checks_json+=","; fi
    first=false
    checks_json+="\"$check\":{\"status\":\"${CHECK_STATUS[$check]}\",\"time\":${CHECK_TIME[$check]:-0}}"
  done
  checks_json+="}"

  cat << EOF
{
  "tool": "quality.sh",
  "version": "1.0.0",
  "mode": "$MODE",
  "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "duration_seconds": $total_time,
  "status": $([ ${#FAILED_CHECKS[@]} -eq 0 ] && echo '"pass"' || echo '"fail"'),
  "passed": $((${#CHECK_STATUS[@]} - ${#FAILED_CHECKS[@]})),
  "failed": ${#FAILED_CHECKS[@]},
  "total": ${#CHECK_STATUS[@]},
  "checks": $checks_json,
  "failed_checks": $(printf '%s\n' "${FAILED_CHECKS[@]:-}" | jq -R . 2>/dev/null | jq -s . 2>/dev/null || echo '[]')
}
EOF
}

# ─────────────────────────────────────────────────────────────────────────────
# Mode Execution
# ─────────────────────────────────────────────────────────────────────────────

run_quick() {
  echo -e "  ${BOLD}Fast Checks:${NC}"
  run_check "format" "Code formatting" check_format
  run_check "compile" "Compilation (zero warnings)" check_compile
  run_check "hygiene" "Static hygiene scan" check_hygiene
}

run_full() {
  echo -e "  ${BOLD}Core Checks:${NC}"
  run_check "format" "Code formatting" check_format
  run_check "compile" "Compilation (zero warnings)" check_compile
  run_check "hygiene" "Static hygiene scan" check_hygiene

  echo ""
  echo -e "  ${BOLD}Shell Scripts:${NC}"
  run_check "shellcheck" "Shell script linting" check_shellcheck

  echo ""
  echo -e "  ${BOLD}Analysis:${NC}"
  run_check "credo" "Credo strict mode" check_credo
  run_check "dialyzer" "Dialyzer type checking" check_dialyzer

  echo ""
  echo -e "  ${BOLD}Security:${NC}"
  run_check "sobelow" "Security scan" check_sobelow

  echo ""
  echo -e "  ${BOLD}Tests:${NC}"
  run_check "tests" "Test suite" check_tests
}

run_precommit() {
  echo -e "  ${BOLD}Pre-commit Checks:${NC}"
  run_check "format" "Code formatting" check_format
  run_check "compile" "Compilation (zero warnings)" check_compile
  run_check "hygiene" "Static hygiene scan" check_hygiene
  run_check "shellcheck" "Shell script linting" check_shellcheck
  run_check "credo" "Credo strict mode" check_credo
}

run_ci() {
  echo -e "  ${BOLD}CI Pipeline Checks:${NC}"
  run_check "format" "Code formatting" check_format
  run_check "compile" "Compilation (zero warnings)" check_compile
  run_check "hygiene" "Static hygiene scan" check_hygiene
  run_check "shellcheck" "Shell script linting" check_shellcheck
  run_check "credo" "Credo strict mode" check_credo
  run_check "dialyzer" "Dialyzer type checking" check_dialyzer
  run_check "sobelow" "Security scan" check_sobelow
  run_check "tests" "Test suite" check_tests
  run_check "deps_audit" "Dependency audit" check_deps_audit
}

# ─────────────────────────────────────────────────────────────────────────────
# Main
# ─────────────────────────────────────────────────────────────────────────────

main() {
  print_header

  case "$MODE" in
    quick) run_quick ;;
    full) run_full ;;
    pre-commit) run_precommit ;;
    ci) run_ci ;;
    *)
      echo "Unknown mode: $MODE" >&2
      exit 1
      ;;
  esac

  print_summary

  [[ ${#FAILED_CHECKS[@]} -eq 0 ]]
}

main
