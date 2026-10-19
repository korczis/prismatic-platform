#!/usr/bin/env bash
# scripts/test/wt/run.sh — Run all worktree OS test suites.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

GREEN=$'\033[0;32m'
RED=$'\033[0;31m'
CYAN=$'\033[0;36m'
NC=$'\033[0m'

failed=0
passed=0

run_suite() {
    local name="$1" path="$2"
    printf '%s━━━ %s ━━━%s\n' "$CYAN" "$name" "$NC"
    if bash "$path"; then
        printf '%s✓ %s passed%s\n\n' "$GREEN" "$name" "$NC"
        passed=$((passed + 1))
    else
        printf '%s✗ %s FAILED%s\n\n' "$RED" "$name" "$NC"
        failed=$((failed + 1))
    fi
}

run_suite "unit"        "$SCRIPT_DIR/test_unit.sh"
run_suite "build-root"  "$SCRIPT_DIR/test_build_root.sh"
run_suite "integration" "$SCRIPT_DIR/test_integration.sh"
run_suite "env-delegation" "$SCRIPT_DIR/test_env_delegation.sh"
run_suite "lifecycle"   "$SCRIPT_DIR/test_lifecycle.sh"

printf '%s━━━ summary ━━━%s\n' "$CYAN" "$NC"
printf 'passed: %d / %d\n' "$passed" "$((passed + failed))"

[[ "$failed" == "0" ]]
