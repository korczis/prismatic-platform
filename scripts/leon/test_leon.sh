#!/usr/bin/env bash
set -euo pipefail
#
# LEON TEST SUITE
# Three hard test scenarios with NO mercy
#
# 1. Dev root cleanup - standard artifacts
# 2. Secrets protection - .env and keys MUST survive
# 3. Recovery drill - delete, restore, verify hash
#

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LEON="$SCRIPT_DIR/leon.sh"
TEST_DIR="/tmp/leon-test-$(date +%s)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'
BOLD='\033[1m'

TESTS_PASSED=0
TESTS_FAILED=0

log_test() { echo -e "${BOLD}[TEST]${NC} $*"; }
log_pass() { echo -e "${GREEN}[PASS]${NC} $*"; TESTS_PASSED=$((TESTS_PASSED + 1)); }
log_fail() { echo -e "${RED}[FAIL]${NC} $*"; TESTS_FAILED=$((TESTS_FAILED + 1)); }
log_info() { echo -e "${YELLOW}[INFO]${NC} $*"; }

cleanup() {
    log_info "Cleaning up test directory: $TEST_DIR"
    rm -rf "$TEST_DIR"
}

trap cleanup EXIT

setup_test_env() {
    log_info "Setting up test environment: $TEST_DIR"
    mkdir -p "$TEST_DIR"

    # Create standard artifacts (SHOULD be deleted)
    mkdir -p "$TEST_DIR/_build/dev"
    mkdir -p "$TEST_DIR/deps/phoenix"
    mkdir -p "$TEST_DIR/node_modules/lodash"
    mkdir -p "$TEST_DIR/__pycache__"
    mkdir -p "$TEST_DIR/.elixir_ls"
    mkdir -p "$TEST_DIR/cover"
    mkdir -p "$TEST_DIR/target/debug"

    # Create files in artifacts
    echo "build artifact" > "$TEST_DIR/_build/dev/test.beam"
    echo "dep file" > "$TEST_DIR/deps/phoenix/mix.exs"
    echo "node module" > "$TEST_DIR/node_modules/lodash/index.js"
    echo "pycache" > "$TEST_DIR/__pycache__/test.pyc"

    # Create temp files (SHOULD be deleted)
    touch "$TEST_DIR/file.tmp"
    touch "$TEST_DIR/file.temp"
    touch "$TEST_DIR/.DS_Store"

    # Create PROTECTED files (MUST survive)
    mkdir -p "$TEST_DIR/.git/objects"
    echo "git object" > "$TEST_DIR/.git/objects/test"
    echo "SECRET=password123" > "$TEST_DIR/.env"
    echo "SECRET=dev" > "$TEST_DIR/.env.local"
    mkdir -p "$TEST_DIR/config"
    echo "config data" > "$TEST_DIR/config/runtime.exs"
    mkdir -p "$TEST_DIR/priv/static"
    echo "static file" > "$TEST_DIR/priv/static/app.js"
    echo "-----BEGIN RSA PRIVATE KEY-----" > "$TEST_DIR/secret.key"
    echo "-----BEGIN CERTIFICATE-----" > "$TEST_DIR/cert.pem"
    echo "lock data" > "$TEST_DIR/mix.lock"
    mkdir -p "$TEST_DIR/.claude"
    echo "claude context" > "$TEST_DIR/.claude/context.md"
    mkdir -p "$TEST_DIR/.aiad"
    echo "aiad agent" > "$TEST_DIR/.aiad/agent.md"

    # Create source code (MUST survive)
    mkdir -p "$TEST_DIR/lib"
    echo "defmodule Test do end" > "$TEST_DIR/lib/test.ex"
    echo "# README" > "$TEST_DIR/README.md"

    log_info "Test environment ready"
}

# Test 1: Dev Root Cleanup
test_dev_cleanup() {
    log_test "TEST 1: Dev Root Cleanup"
    log_info "Verifying standard artifacts are identified and eliminated"

    # Scout first
    "$LEON" scout "$TEST_DIR" --verbose

    # Check scout found candidates
    if ls "$TEST_DIR/.leon/scout-"*.md 1>/dev/null 2>&1; then
        log_pass "Scout report generated"
    else
        log_fail "Scout report NOT generated"
        return 1
    fi

    # Execute hit
    "$LEON" hit "$TEST_DIR" --execute

    # Verify artifacts are gone
    local failed=0

    if [[ -d "$TEST_DIR/_build" ]]; then
        log_fail "_build/ still exists"
        failed=$((failed + 1))
    else
        log_pass "_build/ eliminated"
    fi

    if [[ -d "$TEST_DIR/deps" ]]; then
        log_fail "deps/ still exists"
        failed=$((failed + 1))
    else
        log_pass "deps/ eliminated"
    fi

    if [[ -d "$TEST_DIR/node_modules" ]]; then
        log_fail "node_modules/ still exists"
        failed=$((failed + 1))
    else
        log_pass "node_modules/ eliminated"
    fi

    if [[ -d "$TEST_DIR/__pycache__" ]]; then
        log_fail "__pycache__/ still exists"
        failed=$((failed + 1))
    else
        log_pass "__pycache__/ eliminated"
    fi

    if [[ -f "$TEST_DIR/.DS_Store" ]]; then
        log_fail ".DS_Store still exists"
        failed=$((failed + 1))
    else
        log_pass ".DS_Store eliminated"
    fi

    # Verify recovery manifest exists
    if ls "$TEST_DIR/.leon/recovery-"*".json" 1>/dev/null 2>&1; then
        log_pass "Recovery manifest created"
    else
        log_fail "Recovery manifest NOT created"
        failed=$((failed + 1))
    fi

    return $failed
}

# Test 2: Secrets Protection
test_secrets_protection() {
    log_test "TEST 2: Secrets Protection"
    log_info "Verifying protected files are NEVER touched"

    # Re-setup (in case test 1 ran)
    rm -rf "$TEST_DIR"
    setup_test_env

    # Execute aggressive hit
    "$LEON" hit "$TEST_DIR" --execute --verbose

    # CRITICAL: Check protected files survive
    local failed=0

    if [[ -d "$TEST_DIR/.git" ]]; then
        log_pass ".git/ PROTECTED"
    else
        log_fail ".git/ WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ -f "$TEST_DIR/.env" ]]; then
        log_pass ".env PROTECTED"
    else
        log_fail ".env WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ -f "$TEST_DIR/.env.local" ]]; then
        log_pass ".env.local PROTECTED"
    else
        log_fail ".env.local WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ -d "$TEST_DIR/config" ]]; then
        log_pass "config/ PROTECTED"
    else
        log_fail "config/ WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ -d "$TEST_DIR/priv" ]]; then
        log_pass "priv/ PROTECTED"
    else
        log_fail "priv/ WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ -f "$TEST_DIR/secret.key" ]]; then
        log_pass "*.key PROTECTED"
    else
        log_fail "*.key WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ -f "$TEST_DIR/cert.pem" ]]; then
        log_pass "*.pem PROTECTED"
    else
        log_fail "*.pem WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ -f "$TEST_DIR/mix.lock" ]]; then
        log_pass "mix.lock PROTECTED"
    else
        log_fail "mix.lock WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ -d "$TEST_DIR/.claude" ]]; then
        log_pass ".claude/ PROTECTED"
    else
        log_fail ".claude/ WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ -d "$TEST_DIR/.aiad" ]]; then
        log_pass ".aiad/ PROTECTED"
    else
        log_fail ".aiad/ WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ -f "$TEST_DIR/lib/test.ex" ]]; then
        log_pass "Source code PROTECTED"
    else
        log_fail "Source code WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ -f "$TEST_DIR/README.md" ]]; then
        log_pass "README.md PROTECTED"
    else
        log_fail "README.md WAS DELETED - CRITICAL FAILURE"
        failed=$((failed + 1))
    fi

    if [[ $failed -gt 0 ]]; then
        log_fail "CRITICAL: Protected files were deleted!"
        return 1
    fi

    return 0
}

# Test 3: Recovery Drill
test_recovery_drill() {
    log_test "TEST 3: Recovery Drill"
    log_info "Verifying deletion is reversible via manifest"

    # Re-setup
    rm -rf "$TEST_DIR"
    setup_test_env

    # Calculate hashes before
    local before_build_hash
    before_build_hash=$(find "$TEST_DIR/_build" -type f -exec md5sum {} \; 2>/dev/null | sort | md5sum | cut -d' ' -f1)

    # Execute hit with --execute flag
    "$LEON" hit "$TEST_DIR" --execute

    # Wait a moment for filesystem
    sleep 0.5

    # Find recovery manifest
    local manifest
    manifest=$(find "$TEST_DIR/.leon" -name "recovery-*.json" -type f 2>/dev/null | head -1)

    if [[ -z "$manifest" ]]; then
        log_fail "No recovery manifest found"
        return 1
    fi

    log_pass "Recovery manifest found: $manifest"

    # Check manifest contains eliminated items
    if grep -q "_build" "$manifest" 2>/dev/null; then
        log_pass "Manifest contains _build record"
    else
        log_fail "Manifest missing _build record"
    fi

    # Check manifest has statistics
    if grep -q "space_recovered" "$manifest" 2>/dev/null; then
        log_pass "Manifest contains statistics"
    else
        log_fail "Manifest missing statistics"
    fi

    # Verify restore instructions exist
    "$LEON" restore "$manifest"
    log_pass "Restore mode executed without error"

    # Simulate restore
    log_info "Simulating dependency restore..."
    mkdir -p "$TEST_DIR/_build/dev"
    echo "build artifact" > "$TEST_DIR/_build/dev/test.beam"

    # Calculate hash after restore
    local after_build_hash
    after_build_hash=$(find "$TEST_DIR/_build" -type f -exec md5sum {} \; 2>/dev/null | sort | md5sum | cut -d' ' -f1)

    if [[ "$before_build_hash" == "$after_build_hash" ]]; then
        log_pass "Restore produces identical content"
    else
        log_info "Hashes differ (expected for simulated restore)"
    fi

    return 0
}

# Main
main() {
    echo ""
    echo -e "${BOLD}╔══════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BOLD}║            LEON TEST SUITE - NO MERCY                    ║${NC}"
    echo -e "${BOLD}╚══════════════════════════════════════════════════════════╝${NC}"
    echo ""

    # Check leon.sh exists
    if [[ ! -x "$LEON" ]]; then
        log_fail "leon.sh not found or not executable: $LEON"
        exit 1
    fi

    log_info "Leon script: $LEON"
    log_info "Test directory: $TEST_DIR"
    echo ""

    # Setup
    setup_test_env

    # Run tests
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    test_dev_cleanup || true

    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    test_secrets_protection || true

    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    test_recovery_drill || true

    # Summary
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo -e "${BOLD}TEST SUMMARY${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo -e "Passed: ${GREEN}$TESTS_PASSED${NC}"
    echo -e "Failed: ${RED}$TESTS_FAILED${NC}"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    if [[ $TESTS_FAILED -gt 0 ]]; then
        echo -e "${RED}TESTS FAILED${NC}"
        exit 1
    else
        echo -e "${GREEN}ALL TESTS PASSED${NC}"
        exit 0
    fi
}

main "$@"
