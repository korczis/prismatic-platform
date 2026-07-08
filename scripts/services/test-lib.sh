#!/usr/bin/env bash
# Prismatic Platform Service — Shell Library Test Suite (TACH coverage)
#
# CI-safe: no service install, no destructive operations, no real network deps.
# Validates pure library functions and locks in regression coverage for the
# pre-push AI-review findings that shaped these foundations.
#
# Usage:
#   scripts/services/test-lib.sh          # run all tests
#   scripts/services/test-lib.sh -v       # verbose (show each assertion)
#
# Exit code: 0 = all passed, 1 = one or more failures.

set -uo pipefail

# ----------------------------------------------------------------------------
# Test harness
# ----------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB_DIR="$SCRIPT_DIR/lib"

VERBOSE=false
[[ "${1:-}" == "-v" ]] && VERBOSE=true

TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0
FAILED_NAMES=()

pass() {
    TESTS_RUN=$((TESTS_RUN + 1))
    TESTS_PASSED=$((TESTS_PASSED + 1))
    $VERBOSE && echo "  ✓ $1"
}

fail() {
    TESTS_RUN=$((TESTS_RUN + 1))
    TESTS_FAILED=$((TESTS_FAILED + 1))
    FAILED_NAMES+=("$1")
    echo "  ✗ $1"
    [[ -n "${2:-}" ]] && echo "      $2"
}

# assert_true "name" command...
assert_true() {
    local name="$1"; shift
    if "$@" >/dev/null 2>&1; then
        pass "$name"
    else
        fail "$name" "expected success, got exit $?"
    fi
}

# assert_false "name" command...
assert_false() {
    local name="$1"; shift
    if "$@" >/dev/null 2>&1; then
        fail "$name" "expected failure, got success"
    else
        pass "$name"
    fi
}

# assert_eq "name" expected actual
assert_eq() {
    local name="$1" expected="$2" actual="$3"
    if [[ "$expected" == "$actual" ]]; then
        pass "$name"
    else
        fail "$name" "expected '$expected', got '$actual'"
    fi
}

# assert_contains "name" haystack needle
assert_contains() {
    local name="$1" haystack="$2" needle="$3"
    if [[ "$haystack" == *"$needle"* ]]; then
        pass "$name"
    else
        fail "$name" "'$haystack' does not contain '$needle'"
    fi
}

# assert_not_contains "name" haystack needle
assert_not_contains() {
    local name="$1" haystack="$2" needle="$3"
    if [[ "$haystack" != *"$needle"* ]]; then
        pass "$name"
    else
        fail "$name" "'$haystack' unexpectedly contains '$needle'"
    fi
}

# ----------------------------------------------------------------------------
# Source libraries (suppress info output)
# ----------------------------------------------------------------------------
# shellcheck source=lib/common.sh
source "$LIB_DIR/common.sh" 2>/dev/null
# shellcheck source=lib/os.sh
source "$LIB_DIR/os.sh" 2>/dev/null
# shellcheck source=lib/ports.sh
source "$LIB_DIR/ports.sh" 2>/dev/null
# shellcheck source=lib/deps.sh
source "$LIB_DIR/deps.sh" 2>/dev/null

# ----------------------------------------------------------------------------
# REGRESSION: sourced libraries must NOT enable errexit in the caller
# (AI-review P1: set -euo pipefail in a sourced lib mutates caller options)
# ----------------------------------------------------------------------------
echo "[libraries-do-not-force-errexit]"
case "$-" in
    *e*) fail "sourcing libs left errexit OFF in caller" "errexit is set after sourcing" ;;
    *)   pass "sourcing libs left errexit OFF in caller" ;;
esac

# ----------------------------------------------------------------------------
# common.sh — validation helpers
# ----------------------------------------------------------------------------
echo "[common.sh: validation]"
assert_true  "is_integer accepts 4100"            is_integer "4100"
assert_false "is_integer rejects 41a0"            is_integer "41a0"
assert_false "is_integer rejects empty"           is_integer ""
assert_true  "is_valid_port accepts 4100"         is_valid_port "4100"
assert_true  "is_valid_port accepts 1"            is_valid_port "1"
assert_true  "is_valid_port accepts 65535"        is_valid_port "65535"
assert_false "is_valid_port rejects 0"            is_valid_port "0"
assert_false "is_valid_port rejects 65536"        is_valid_port "65536"
assert_false "is_valid_port rejects words"        is_valid_port "abc"
assert_true  "is_valid_url accepts http"          is_valid_url "http://127.0.0.1:4100"
assert_true  "is_valid_url accepts https"         is_valid_url "https://example.com"
assert_false "is_valid_url rejects bare host"     is_valid_url "127.0.0.1"
assert_true  "command_exists finds bash"          command_exists bash
assert_false "command_exists rejects nonsense"    command_exists definitely_not_a_real_cmd_xyz

# ----------------------------------------------------------------------------
# common.sh — secret redaction (AI-review SEAL: no secret leakage in logs)
# ----------------------------------------------------------------------------
echo "[common.sh: secret redaction]"
redacted=$(redact_secrets "SECRET_KEY_BASE=supersecret123")
assert_not_contains "redacts SECRET_KEY_BASE value" "$redacted" "supersecret123"
assert_contains     "redaction marker present"      "$redacted" "REDACTED"

redacted_url=$(redact_secrets "DATABASE_URL=ecto://user:hunter2@localhost/db")
assert_not_contains "redacts DB password in URL"    "$redacted_url" "hunter2"

redacted_jwt=$(redact_secrets "JWT_SECRET=abc.def.ghi")
assert_not_contains "redacts JWT_SECRET value"      "$redacted_jwt" "abc.def.ghi"

# ----------------------------------------------------------------------------
# common.sh — env loading precedence
# (AI-review P1: load_env must layer example defaults then local overrides)
# ----------------------------------------------------------------------------
echo "[common.sh: load_env precedence]"
ENV_TMP=$(mktemp -d)
printf 'PRISMATIC_SERVICE_PORT=4100\nPRISMATIC_SERVICE_NAME=default-name\n' > "$ENV_TMP/.env.service.example"
printf 'PRISMATIC_SERVICE_NAME=local-override\n' > "$ENV_TMP/.env.service.local"
# Capture the loaded values from a child shell (so loaded vars don't pollute the
# runner) but run the assertions in the PARENT scope, or the counters incremented
# inside a (…) subshell would be discarded.
load_result=$(
    cd "$ENV_TMP" || exit 1
    source "$LIB_DIR/common.sh" 2>/dev/null
    load_env >/dev/null 2>&1
    echo "${PRISMATIC_SERVICE_PORT:-MISSING}|${PRISMATIC_SERVICE_NAME:-MISSING}"
)
rm -rf "$ENV_TMP"
load_port="${load_result%%|*}"
load_name="${load_result##*|}"
assert_eq "default port inherited from .example" "4100" "$load_port"
assert_eq ".local overrides .example name"        "local-override" "$load_name"

# ----------------------------------------------------------------------------
# common.sh — get_recent_logs (normal + awk fallback)
# (AI-review P1: fallback branch must not invoke missing 'tail')
# ----------------------------------------------------------------------------
echo "[common.sh: get_recent_logs]"
LOG_TMP=$(mktemp)
printf 'line1\nline2\nline3\nline4\nline5\n' > "$LOG_TMP"
recent=$(get_recent_logs "$LOG_TMP" 2 2>/dev/null)
assert_eq "get_recent_logs returns last 2 lines" "line4
line5" "$recent"
# Force the awk fallback: build a PATH dir containing only awk (no tail), so
# command_exists tail is false but awk is available. Proves the fallback path
# bounds output without invoking the missing 'tail'.
AWK_BIN=$(command -v awk)
if [[ -n "$AWK_BIN" ]]; then
    TMPBIN=$(mktemp -d)
    ln -s "$AWK_BIN" "$TMPBIN/awk"
    # Restrict PATH INSIDE the shell (not for the bash invocation itself, or bash
    # would not be on PATH). Source first, then drop PATH to the awk-only dir.
    awk_recent=$(bash -c "
        source '$LIB_DIR/common.sh' 2>/dev/null
        PATH='$TMPBIN'
        get_recent_logs '$LOG_TMP' 2 2>/dev/null
    " 2>/dev/null)
    assert_eq "get_recent_logs awk fallback bounds to 2 lines" "line4
line5" "$awk_recent"
    rm -rf "$TMPBIN"
else
    pass "get_recent_logs awk fallback (skipped: awk unavailable)"
fi
rm -f "$LOG_TMP"

# ----------------------------------------------------------------------------
# os.sh — detection + path safety
# ----------------------------------------------------------------------------
echo "[os.sh: detection]"
os=$(detect_os)
assert_contains "detect_os returns known platform" "macos linux windows unknown" "$os"
arch=$(detect_arch)
assert_true "detect_arch returns non-empty" test -n "$arch"
# Build the tilde input from its octal code (\176 = '~') so there is no literal
# tilde in a quoted word (which shellcheck flags as non-expanding). expand_tilde
# must turn a leading ~ into $HOME.
tilde_input="$(printf '\176')/x"
assert_eq "expand_tilde expands leading ~" "$HOME/x" "$(expand_tilde "$tilde_input")"

# AI-review P0: absolute_path must not allow injection via a quote in the path
echo "[os.sh: absolute_path injection-safe]"
INJECT_DIR=$(mktemp -d)              # fresh dir that EXISTS for the duration of the test
INJECT_MARKER="$INJECT_DIR/pwned_$$"
rm -f "$INJECT_MARKER" 2>/dev/null
# A path containing a single quote + python breakout attempt must be treated
# as a literal path, never executed. The marker dir exists, so a successful
# injection WOULD create the file — only injection-safety keeps it absent.
evil="/tmp/x'; import os; os.system('touch $INJECT_MARKER'); '"
absolute_path "$evil" >/dev/null 2>&1 || true
assert_false "absolute_path did not execute injected code" test -e "$INJECT_MARKER"
rm -rf "$INJECT_DIR"

# ----------------------------------------------------------------------------
# ports.sh — availability + multi-port (no nameref, set -e safe)
# ----------------------------------------------------------------------------
echo "[ports.sh: availability]"
# Find a free high port to exercise the logic deterministically
free_port=$(find_available_port 49050 50 2>/dev/null)
assert_true  "find_available_port returns a port"  test -n "$free_port"
assert_true  "found port is valid"                 is_valid_port "$free_port"
assert_true  "found port is actually available"    is_port_available "$free_port"

# AI-review P0: find_available_port must not die under set -e on first busy port.
# Run it inside a strict subshell to prove it survives increments.
strict_result=$(bash -c "set -euo pipefail; source '$LIB_DIR/common.sh'; source '$LIB_DIR/os.sh'; source '$LIB_DIR/ports.sh'; find_available_port 49100 20" 2>/dev/null)
assert_true "find_available_port survives set -e" test -n "$strict_result"

# AI-review P0+P1: check_ports uses positional args (no bash-4.3 nameref) and
# must not abort under set -e. All three high ports should be free → 0 conflicts.
echo "[ports.sh: check_ports positional, set -e safe]"
conflict_exit=$(bash -c "set -euo pipefail; source '$LIB_DIR/common.sh'; source '$LIB_DIR/os.sh'; source '$LIB_DIR/ports.sh'; check_ports 49120 49121 49122 >/dev/null 2>&1; echo \$?")
assert_eq "check_ports returns 0 conflicts for free ports" "0" "$conflict_exit"

# ----------------------------------------------------------------------------
# deps.sh — doctor does not die on missing deps (set -e safe)
# (AI-review P0: ((exit_code++)) trap aborted the scan mid-way)
# ----------------------------------------------------------------------------
echo "[deps.sh: dependency_doctor set -e safe]"
# Point at a definitely-dead DB/search so checks fail, then assert the doctor
# still RUNS to completion (returns non-zero) instead of crashing the shell.
doctor_exit=$(bash -c "
    set -euo pipefail
    source '$LIB_DIR/common.sh'; source '$LIB_DIR/os.sh'; source '$LIB_DIR/deps.sh'
    export DB_HOST=127.0.0.1 DB_PORT=1 DB_USER=nobody DB_NAME=nope DB_PASSWORD=
    export MEILISEARCH_URL=http://127.0.0.1:1 REDIS_HOST=127.0.0.1 REDIS_PORT=1
    # Conditional context disables set -e for the call itself; the point is that
    # dependency_doctor ran to completion internally (no mid-scan abort) and
    # returned a clean non-zero status rather than crashing the subshell.
    if dependency_doctor >/dev/null 2>&1; then echo 0; else echo \$?; fi
" 2>/dev/null)
# Must produce a numeric exit (ran to completion), and it must be non-zero.
assert_true "dependency_doctor completed (numeric exit)" is_integer "$doctor_exit"
assert_true "dependency_doctor reported failure (non-zero)" test "$doctor_exit" -ne 0

# AI-review P1: is_redis_reachable must reflect the real probe, not return 0.
echo "[deps.sh: is_redis_reachable honest result]"
assert_false "is_redis_reachable false for dead port" is_redis_reachable 127.0.0.1 1

# ----------------------------------------------------------------------------
# Summary
# ----------------------------------------------------------------------------
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Tests run: $TESTS_RUN | passed: $TESTS_PASSED | failed: $TESTS_FAILED"
if [[ $TESTS_FAILED -gt 0 ]]; then
    echo "FAILED:"
    for n in "${FAILED_NAMES[@]}"; do echo "  - $n"; done
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    exit 1
fi
echo "ALL TESTS PASSED ✓"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
exit 0
