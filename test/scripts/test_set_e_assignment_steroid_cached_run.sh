#!/usr/bin/env bash
# Regression (GitLab #2109): scripts/lib/steroid.sh sets `set -euo pipefail` in
# every script that sources it. steroid_cached_run did
#
#     result=$("$@")
#     local exit_code=$?
#
# so a failing command aborted the caller at the assignment: the command's
# output was never echoed and the "do not cache a failure" branch was dead.
# A successful run must still be cached and replayed.
#
# steroid_retry in the same library read `$?` after `if cmd; then return 0; fi`,
# where it is 0, so a command that failed every attempt returned success.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
LIB="$PROJECT_ROOT/scripts/lib/steroid.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
mkdir -p "$SANDBOX/bin"

# The "command" under test: prints its output, then fails or succeeds.
cat > "$SANDBOX/bin/flaky-tool" <<'EOF'
#!/usr/bin/env bash
echo "tool output: $1"
[[ "$1" == "ok" ]] && exit 0
exit 3
EOF
chmod +x "$SANDBOX/bin/flaky-tool"

# Each scenario runs in a fresh bash that sources the library like a real
# caller (so `set -e` is on), with the cache inside the sandbox.
run_caller() {
  env STEROID_CACHE_DIR="$SANDBOX/cache" STEROID_LOG_DIR="$SANDBOX/logs" \
    PATH="$SANDBOX/bin:$PATH" LIB="$LIB" \
    bash -c 'source "$LIB"; '"$1" 2>&1
}

printf '\nset -e assignment: steroid_cached_run\n\n'

# ── 1. A failing command: output echoed, exit code returned, not cached ─────
printf 'Failing command\n'
out="$(run_caller 'rc=0; steroid_cached_run flaky-tool fail || rc=$?; echo "rc=$rc"')"

if [[ "$out" == *"tool output: fail"* ]]; then
  pass "the failing command's output is echoed"
else
  fail "output of the failing command was lost; got: $out"
fi
# The caller consumes the status with `||`, which suspends `set -e` in the
# function body. The defect shows when the caller does not.
out_plain="$(run_caller 'steroid_cached_run flaky-tool fail; echo unreachable')" \
  && rc_plain=0 || rc_plain=$?
if [[ "$out_plain" == *"tool output: fail"* && "$rc_plain" -eq 3 ]]; then
  pass "a plain call echoes the output and exits with the command's code (3)"
else
  fail "plain call: rc=$rc_plain, output='$out_plain'"
fi
if [[ ! -d "$SANDBOX/cache" ]] || [[ -z "$(ls -A "$SANDBOX/cache")" ]]; then
  pass "a failure is not cached"
else
  fail "a failed result was cached"
fi

# ── 2. Positive control: success is cached and replayed ─────────────────────
printf 'Successful command\n'
out="$(run_caller 'steroid_cached_run flaky-tool ok; echo "rc=$?"')"
if [[ "$out" == *"tool output: ok"* && "$out" == *"rc=0"* ]]; then
  pass "success returns the output and 0"
else
  fail "success path broken: $out"
fi
rm -f "$SANDBOX/bin/flaky-tool"
out="$(run_caller 'steroid_cached_run flaky-tool ok; echo "rc=$?"')"
if [[ "$out" == *"tool output: ok"* && "$out" == *"rc=0"* ]]; then
  pass "a cached success is replayed without running the command"
else
  fail "cache replay broken: $out"
fi

# ── 3. steroid_retry returns the command's status once attempts run out ────
printf 'steroid_retry exhausted\n'
out="$(run_caller 'rc=0; steroid_retry 2 0 "" bash -c "exit 3" || rc=$?; echo "rc=$rc"')"
if [[ "$out" == *"rc=3"* ]]; then
  pass "an exhausted retry returns the command's exit code (3)"
else
  fail "an exhausted retry read as success; got: $(tail -1 <<<"$out")"
fi
out="$(run_caller 'rc=0; steroid_retry 2 0 "" true || rc=$?; echo "rc=$rc"')"
if [[ "$out" == *"rc=0"* ]]; then
  pass "a succeeding command returns 0"
else
  fail "steroid_retry success path broken: $(tail -1 <<<"$out")"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
