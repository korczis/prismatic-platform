#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# Test Suite: scripts/validate-production.sh
# ═══════════════════════════════════════════════════════════════════════════════
#
# Integration tests for the production validation script covering:
# - Pre-deploy validation (local checks)
# - Post-deploy validation (endpoint health)
# - Smoke test (quick endpoint check)
# - Dry-run mode
# - Error handling and graceful degradation
#
# Usage: ./scripts/tests/test_validate_production.sh
# ═══════════════════════════════════════════════════════════════════════════════

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
VALIDATOR="${PROJECT_ROOT}/scripts/validate-production.sh"

# Counters
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m'

assert_exit_code() {
  local expected="$1"
  local actual="$2"
  local test_name="$3"
  TESTS_RUN=$((TESTS_RUN + 1))
  if [[ "$expected" -eq "$actual" ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "  ${GREEN}PASS${NC} $test_name"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo -e "  ${RED}FAIL${NC} $test_name (expected exit $expected, got $actual)"
  fi
}

assert_output_contains() {
  local output="$1"
  local expected="$2"
  local test_name="$3"
  TESTS_RUN=$((TESTS_RUN + 1))
  if echo "$output" | grep -q "$expected"; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "  ${GREEN}PASS${NC} $test_name"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo -e "  ${RED}FAIL${NC} $test_name (output missing: $expected)"
  fi
}

assert_output_not_contains() {
  local output="$1"
  local unexpected="$2"
  local test_name="$3"
  TESTS_RUN=$((TESTS_RUN + 1))
  if echo "$output" | grep -q "$unexpected"; then
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo -e "  ${RED}FAIL${NC} $test_name (output contains unexpected: $unexpected)"
  else
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "  ${GREEN}PASS${NC} $test_name"
  fi
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 1: Script existence and permissions
# ═══════════════════════════════════════════════════════════════════════════════

test_script_exists() {
  echo -e "\n${PURPLE}--- Script Existence & Permissions ---${NC}"

  TESTS_RUN=$((TESTS_RUN + 1))
  if [[ -f "$VALIDATOR" ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "  ${GREEN}PASS${NC} validate-production.sh exists"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo -e "  ${RED}FAIL${NC} validate-production.sh not found at $VALIDATOR"
    return 1
  fi

  TESTS_RUN=$((TESTS_RUN + 1))
  if [[ -x "$VALIDATOR" ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "  ${GREEN}PASS${NC} validate-production.sh is executable"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo -e "  ${RED}FAIL${NC} validate-production.sh is not executable"
  fi
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 2: Dry-run mode
# ═══════════════════════════════════════════════════════════════════════════════

test_dry_run_pre() {
  echo -e "\n${PURPLE}--- Dry-Run Pre-Deploy ---${NC}"

  local output
  output=$(bash "$VALIDATOR" pre --dry-run --target=staging 2>&1) || true
  local exit_code=$?

  assert_output_contains "$output" "PRE-DEPLOY VALIDATION" "Pre-deploy header shown"
  assert_output_contains "$output" "DRY RUN" "Dry-run mode indicated"
  assert_output_contains "$output" "PRODUCTION VALIDATION" "Results section shown"
}

test_dry_run_post() {
  echo -e "\n${PURPLE}--- Dry-Run Post-Deploy ---${NC}"

  local output
  output=$(bash "$VALIDATOR" post --dry-run --target=staging 2>&1) || true

  assert_output_contains "$output" "POST-DEPLOY VALIDATION" "Post-deploy header shown"
  assert_output_contains "$output" "DRY RUN" "Dry-run mode indicated"
  assert_output_contains "$output" "Health endpoints" "Health check described"
  assert_output_contains "$output" "Response times" "Response time check described"
}

test_dry_run_smoke() {
  echo -e "\n${PURPLE}--- Dry-Run Smoke Test ---${NC}"

  local output
  output=$(bash "$VALIDATOR" smoke --dry-run --target=staging 2>&1) || true

  assert_output_contains "$output" "SMOKE TEST" "Smoke test header shown"
  assert_output_contains "$output" "DRY RUN" "Dry-run mode indicated"
}

test_dry_run_full() {
  echo -e "\n${PURPLE}--- Dry-Run Full Pipeline ---${NC}"

  local output
  output=$(bash "$VALIDATOR" full --dry-run --target=staging 2>&1) || true

  assert_output_contains "$output" "PRE-DEPLOY VALIDATION" "Pre-deploy phase shown"
  assert_output_contains "$output" "POST-DEPLOY VALIDATION" "Post-deploy phase shown"
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 3: URL resolution
# ═══════════════════════════════════════════════════════════════════════════════

test_url_resolution() {
  echo -e "\n${PURPLE}--- URL Resolution ---${NC}"

  local output

  output=$(bash "$VALIDATOR" smoke --dry-run --target=production 2>&1) || true
  assert_output_contains "$output" "prismatic-prod.fly.dev" "Production URL resolved"

  output=$(bash "$VALIDATOR" smoke --dry-run --target=staging 2>&1) || true
  assert_output_contains "$output" "prismatic-staging.fly.dev" "Staging URL resolved"

  output=$(bash "$VALIDATOR" smoke --dry-run --target=local 2>&1) || true
  assert_output_contains "$output" "localhost:4000" "Local URL resolved"

  output=$(bash "$VALIDATOR" smoke --dry-run --url=https://custom.example.com 2>&1) || true
  assert_output_contains "$output" "custom.example.com" "Custom URL accepted"
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 4: Invalid input handling
# ═══════════════════════════════════════════════════════════════════════════════

test_invalid_phase() {
  echo -e "\n${PURPLE}--- Invalid Input Handling ---${NC}"

  local output
  output=$(bash "$VALIDATOR" invalid_phase 2>&1) || true
  local exit_code=$?

  assert_output_contains "$output" "Unknown phase" "Unknown phase detected"
}

test_invalid_target() {
  echo -e "\n${PURPLE}--- Invalid Target Handling ---${NC}"

  local output
  output=$(bash "$VALIDATOR" smoke --target=nonexistent 2>&1) || true
  local exit_code=$?

  assert_output_contains "$output" "Unknown target" "Unknown target detected"
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 5: Pre-deploy local validation
# ═══════════════════════════════════════════════════════════════════════════════

test_pre_deploy_local_checks() {
  echo -e "\n${PURPLE}--- Pre-Deploy Local Checks ---${NC}"

  local output
  output=$(bash "$VALIDATOR" pre --dry-run 2>&1) || true

  # Dry-run should still check local files (Dockerfile, fly.toml, release config)
  assert_output_contains "$output" "Dockerfile" "Dockerfile check included"
  assert_output_contains "$output" "Fly.io" "Fly.io config check included"
  assert_output_contains "$output" "release configuration" "Release config check included"
  assert_output_contains "$output" "secrets" "Secrets check included"
  assert_output_contains "$output" "git status" "Git status check included"
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 6: Production smoke test (live endpoint validation)
# ═══════════════════════════════════════════════════════════════════════════════

test_production_smoke() {
  echo -e "\n${PURPLE}--- Production Smoke Test (Live) ---${NC}"

  local output
  output=$(bash "$VALIDATOR" smoke --target=production 2>&1) || true
  local exit_code=$?

  assert_output_contains "$output" "Liveness" "Liveness check executed"
  assert_output_contains "$output" "Readiness" "Readiness check executed"
  assert_output_contains "$output" "API Health" "API health check executed"
  assert_output_contains "$output" "Homepage" "Homepage check executed"
  assert_output_contains "$output" "PRODUCTION VALIDATION" "Results section shown"

  # Check that at least some endpoints pass (production should be up)
  local pass_count
  pass_count=$(echo "$output" | grep -c "PASS" || echo "0")
  TESTS_RUN=$((TESTS_RUN + 1))
  if [[ "$pass_count" -ge 2 ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "  ${GREEN}PASS${NC} At least 2 endpoints passing ($pass_count total)"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo -e "  ${RED}FAIL${NC} Expected at least 2 PASS results, got $pass_count"
  fi
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 7: Production post-deploy validation (live)
# ═══════════════════════════════════════════════════════════════════════════════

test_production_post_deploy() {
  echo -e "\n${PURPLE}--- Production Post-Deploy Validation (Live) ---${NC}"

  local output
  output=$(bash "$VALIDATOR" post --target=production 2>&1) || true

  assert_output_contains "$output" "liveness" "Liveness check label present"
  assert_output_contains "$output" "readiness" "Readiness check label present"
  assert_output_contains "$output" "API health" "API health check label present"
  assert_output_contains "$output" "homepage" "Homepage check label present"
  assert_output_contains "$output" "TLS" "TLS check label present"
  assert_output_contains "$output" "response times" "Response time check label present"
  assert_output_contains "$output" "Fly.io" "Fly.io machine status check present"

  # Validate response time reporting
  assert_output_contains "$output" "ms" "Response times reported in milliseconds"
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 8: Results report format
# ═══════════════════════════════════════════════════════════════════════════════

test_results_report_format() {
  echo -e "\n${PURPLE}--- Results Report Format ---${NC}"

  local output
  output=$(bash "$VALIDATOR" smoke --target=production 2>&1) || true

  assert_output_contains "$output" "Passed:" "Pass count shown"
  assert_output_contains "$output" "Failed:" "Fail count shown"
  assert_output_contains "$output" "Warned:" "Warn count shown"
  assert_output_contains "$output" "Total:" "Total count shown"
  assert_output_contains "$output" "Target:" "Target shown in results"
  assert_output_contains "$output" "Phase:" "Phase shown in results"
  assert_output_contains "$output" "Timestamp:" "Timestamp shown in results"
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 9: Timeout and error handling
# ═══════════════════════════════════════════════════════════════════════════════

test_unreachable_target() {
  echo -e "\n${PURPLE}--- Unreachable Target Handling ---${NC}"

  local output
  output=$(bash "$VALIDATOR" smoke --url=https://nonexistent-host-12345.invalid 2>&1) || true

  # Should report timeout/unreachable, not crash
  assert_output_contains "$output" "SMOKE TEST" "Smoke test header shown even on failure"
  assert_output_contains "$output" "PRODUCTION VALIDATION" "Results section shown even on failure"

  # Should have warnings or failures, not crashes
  local result_count
  result_count=$(echo "$output" | grep -cE "PASS|FAIL|WARN" || echo "0")
  TESTS_RUN=$((TESTS_RUN + 1))
  if [[ "$result_count" -ge 1 ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "  ${GREEN}PASS${NC} Script handles unreachable host gracefully ($result_count results)"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo -e "  ${RED}FAIL${NC} Script may have crashed on unreachable host"
  fi
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 10: Justfile integration
# ═══════════════════════════════════════════════════════════════════════════════

test_justfile_commands() {
  echo -e "\n${PURPLE}--- Justfile Command Integration ---${NC}"

  local commands=(
    "pre-deploy-validate"
    "post-deploy-validate"
    "smoke-test"
    "deploy-validate"
    "deploy-production"
    "production-status"
    "production-recover"
    "deploy-dry-run"
  )

  for cmd in "${commands[@]}"; do
    TESTS_RUN=$((TESTS_RUN + 1))
    if grep -q "^${cmd}" "$PROJECT_ROOT/justfile" 2>/dev/null; then
      TESTS_PASSED=$((TESTS_PASSED + 1))
      echo -e "  ${GREEN}PASS${NC} just $cmd registered"
    else
      TESTS_FAILED=$((TESTS_FAILED + 1))
      echo -e "  ${RED}FAIL${NC} just $cmd not found in justfile"
    fi
  done
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 11: Doctrine and policy files
# ═══════════════════════════════════════════════════════════════════════════════

test_doctrine_files() {
  echo -e "\n${PURPLE}--- Doctrine & Policy Files ---${NC}"

  local files=(
    ".aiad/policies/production-validation-doctrine.policy.md"
    ".aiad/policies/ultimate-best-practices-enforcement.policy.md"
    "docs/development/ULTIMATE_BEST_PRACTICES_GUIDE.md"
    "docs/development/DEPLOYMENT_SUMMARY.md"
    "scripts/validate-production.sh"
    "scripts/validate-ultimate-best-practices.sh"
  )

  for f in "${files[@]}"; do
    TESTS_RUN=$((TESTS_RUN + 1))
    if [[ -f "$PROJECT_ROOT/$f" ]]; then
      TESTS_PASSED=$((TESTS_PASSED + 1))
      echo -e "  ${GREEN}PASS${NC} $f exists"
    else
      TESTS_FAILED=$((TESTS_FAILED + 1))
      echo -e "  ${RED}FAIL${NC} $f missing"
    fi
  done

  # Verify doctrine content
  local doctrine="$PROJECT_ROOT/.aiad/policies/production-validation-doctrine.policy.md"
  assert_output_contains "$(cat "$doctrine")" "Three-Phase" "Doctrine describes three-phase pipeline"
  assert_output_contains "$(cat "$doctrine")" "Pre-Deploy" "Doctrine covers pre-deploy phase"
  assert_output_contains "$(cat "$doctrine")" "Post-Deploy" "Doctrine covers post-deploy phase"
  assert_output_contains "$(cat "$doctrine")" "health" "Doctrine includes health checks"
}

# ═══════════════════════════════════════════════════════════════════════════════
# TEST GROUP 12: Best practices validation script
# ═══════════════════════════════════════════════════════════════════════════════

test_best_practices_script() {
  echo -e "\n${PURPLE}--- Best Practices Validation Script ---${NC}"

  TESTS_RUN=$((TESTS_RUN + 1))
  if [[ -x "$PROJECT_ROOT/scripts/validate-ultimate-best-practices.sh" ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "  ${GREEN}PASS${NC} validate-ultimate-best-practices.sh is executable"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo -e "  ${RED}FAIL${NC} validate-ultimate-best-practices.sh is not executable"
  fi

  # Verify script has expected structure (quick check, full run is too slow for CI)
  local script_content
  script_content=$(cat "$PROJECT_ROOT/scripts/validate-ultimate-best-practices.sh")

  assert_output_contains "$script_content" "validate_nmnd" "NMND validation function present"
  assert_output_contains "$script_content" "validate_nwb" "NWB validation function present"
  assert_output_contains "$script_content" "validate_elixir" "Elixir validation function present"

  # Verify script size (should be substantial)
  local line_count
  line_count=$(wc -l < "$PROJECT_ROOT/scripts/validate-ultimate-best-practices.sh")
  TESTS_RUN=$((TESTS_RUN + 1))
  if [[ "$line_count" -gt 500 ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo -e "  ${GREEN}PASS${NC} Script has $line_count lines (comprehensive)"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo -e "  ${RED}FAIL${NC} Script only has $line_count lines (expected 500+)"
  fi
}

# ═══════════════════════════════════════════════════════════════════════════════
# MAIN
# ═══════════════════════════════════════════════════════════════════════════════

main() {
  echo -e "${PURPLE}═══════════════════════════════════════════════════════════════${NC}"
  echo -e "${PURPLE}  PRODUCTION VALIDATION - INTEGRATION TEST SUITE${NC}"
  echo -e "${PURPLE}═══════════════════════════════════════════════════════════════${NC}"

  # Group 1: Script existence
  test_script_exists || { echo "CRITICAL: Script not found, aborting"; exit 1; }

  # Group 2: Dry-run mode
  test_dry_run_pre
  test_dry_run_post
  test_dry_run_smoke
  test_dry_run_full

  # Group 3: URL resolution
  test_url_resolution

  # Group 4: Invalid input
  test_invalid_phase
  test_invalid_target

  # Group 5: Pre-deploy local checks
  test_pre_deploy_local_checks

  # Group 6: Live production smoke test
  test_production_smoke

  # Group 7: Live production post-deploy
  test_production_post_deploy

  # Group 8: Results format
  test_results_report_format

  # Group 9: Error handling
  test_unreachable_target

  # Group 10: Justfile integration
  test_justfile_commands

  # Group 11: Doctrine files
  test_doctrine_files

  # Group 12: Best practices script
  test_best_practices_script

  # Report
  echo
  echo -e "${PURPLE}═══════════════════════════════════════════════════════════════${NC}"
  echo -e "${PURPLE}  TEST RESULTS${NC}"
  echo -e "${PURPLE}═══════════════════════════════════════════════════════════════${NC}"
  echo
  echo -e "  ${GREEN}Passed:${NC}  $TESTS_PASSED"
  echo -e "  ${RED}Failed:${NC}  $TESTS_FAILED"
  echo -e "  ${BLUE}Total:${NC}   $TESTS_RUN"
  echo

  if [[ $TESTS_FAILED -eq 0 ]]; then
    echo -e "  ${GREEN}ALL TESTS PASSED${NC}"
  else
    echo -e "  ${RED}$TESTS_FAILED TESTS FAILED${NC}"
  fi

  echo -e "${PURPLE}═══════════════════════════════════════════════════════════════${NC}"

  [[ $TESTS_FAILED -eq 0 ]]
}

main "$@"
