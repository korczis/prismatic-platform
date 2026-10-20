#!/usr/bin/env bash
# Regression (GitLab #2109): scripts/monitor-production-health.sh runs under
# `set -euo pipefail`.
#   - check_health_endpoint did `local result=$(curl ...)` then `exit_code=$?`;
#     `$?` was the status of `local`, so every curl failure read HTTP_SUCCESS
#     and the timeout/error branches were unreachable.
#   - `CURRENT_MACHINES=$(get_machine_states)` failed whenever `fly status`
#     failed or listed no machine (grep exits 1, pipefail), aborting the monitor
#     before it logged a single line.
# Once those states are reachable they must not read as healthy:
#   - curl exits 0 on any HTTP response, so a 503 is HTTP_STATUS:503, not
#     HTTP_SUCCESS;
#   - FLY_STATUS_UNAVAILABLE is not reported as "VERSION ALIGNMENT".
#
# fly, curl and sleep are stubs on PATH. The sleep stub exits 1 once
# SLEEP_ALLOW successful calls are used up (default 0), which ends the monitor's
# endless loop under `set -e`.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/monitor-production-health.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
mkdir -p "$SANDBOX/bin"

cat > "$SANDBOX/bin/sleep" <<'EOF'
#!/usr/bin/env bash
n=$(cat "$STUB_STATE/sleeps" 2>/dev/null || echo 0)
echo $((n + 1)) > "$STUB_STATE/sleeps"
[[ "$n" -lt "${SLEEP_ALLOW:-0}" ]] || exit 1
EOF
# Prints the status code curl's -w would print, then exits like curl.
printf '#!/usr/bin/env bash\nprintf %%s "${CURL_CODE:-200}"\nexit "${CURL_EXIT:-0}"\n' \
  > "$SANDBOX/bin/curl"
cat > "$SANDBOX/bin/fly" <<'EOF'
#!/usr/bin/env bash
# FLY_FAILS=1 fails every call; FLY_FAILS=after-first fails all but the first.
n=$(cat "$STUB_STATE/flys" 2>/dev/null || echo 0)
echo $((n + 1)) > "$STUB_STATE/flys"
[[ "${FLY_FAILS:-0}" == "1" ]] && exit 1
[[ "${FLY_FAILS:-0}" == "after-first" && "$n" -gt 0 ]] && exit 1
echo "PROCESS ID       VERSION REGION STATE   ROLE CHECKS LAST UPDATED"
echo "app     1781e0a  42      ams    started      1 total, 1 passing 2026-10-19"
EOF
chmod +x "$SANDBOX/bin/"*

printf '\nset -e assignment: monitor-production-health.sh\n\n'

run_monitor() {
  rm -rf "$SANDBOX/stub-state"
  mkdir -p "$SANDBOX/stub-state"
  env "$@" PATH="$SANDBOX/bin:$PATH" STUB_STATE="$SANDBOX/stub-state" \
    PRISMATIC_MONITOR_LOGFILE="$SANDBOX/monitor.log" \
    PRISMATIC_MONITOR_STATE_FILE="$SANDBOX/state.txt" \
    bash "$TARGET" 2>&1
}

# ── 1. curl timeout is reported as a timeout ────────────────────────────────
printf 'curl timeout (exit 28)\n'
out="$(run_monitor CURL_EXIT=28)"
if [[ "$out" == *"Health endpoint: HTTP_TIMEOUT"* ]]; then
  pass "a curl timeout reads HTTP_TIMEOUT"
else
  fail "curl timeout misreported; got: $(grep 'Health endpoint' <<<"$out")"
fi

printf 'curl connection error (exit 7)\n'
out="$(run_monitor CURL_EXIT=7)"
if [[ "$out" == *"Health endpoint: HTTP_ERROR:7"* ]]; then
  pass "a curl error reads HTTP_ERROR:7"
else
  fail "curl error misreported; got: $(grep 'Health endpoint' <<<"$out")"
fi

# ── 2. fly status failing does not kill the monitor ─────────────────────────
printf 'fly status failing\n'
out="$(run_monitor FLY_FAILS=1 CURL_EXIT=0)"
if [[ "$out" == *"Machines: FLY_STATUS_UNAVAILABLE"* \
   && "$out" == *"Health endpoint: HTTP_SUCCESS"* ]]; then
  pass "the monitor logs the initial state when fly status fails"
else
  fail "monitor aborted before logging; got: $(tail -2 <<<"$out")"
fi

# ── 3. Positive control ─────────────────────────────────────────────────────
printf 'healthy\n'
out="$(run_monitor CURL_EXIT=0)"
if [[ "$out" == *"Machines: 1781e0a:42:started:1 total, 1 passing"* \
   && "$out" == *"Health endpoint: HTTP_SUCCESS"* ]]; then
  pass "machine rows and a healthy endpoint are reported"
else
  fail "healthy run misreported; got: $(tail -2 <<<"$out")"
fi
if [[ "$(cat "$SANDBOX/state.txt" 2>/dev/null)" == *"|HTTP_SUCCESS" ]]; then
  pass "the state file is written where it was pointed"
else
  fail "state file missing from the sandbox"
fi

# ── 4. HTTP error responses are not success ────────────────────────────────
printf 'HTTP 503\n'
out="$(run_monitor CURL_EXIT=0 CURL_CODE=503)"
if [[ "$out" == *"Health endpoint: HTTP_STATUS:503"* ]]; then
  pass "a 503 response reads HTTP_STATUS:503"
else
  fail "a 503 response misreported; got: $(grep 'Health endpoint' <<<"$out")"
fi

# ── 5. Lost fly status is not reported as aligned ──────────────────────────
printf 'fly status lost after start\n'
out="$(run_monitor FLY_FAILS=after-first SLEEP_ALLOW=1)"
if [[ "$out" == *"New machines: FLY_STATUS_UNAVAILABLE"* \
   && "$out" == *"MACHINE STATE UNKNOWN"* \
   && "$out" != *"VERSION ALIGNMENT"* ]]; then
  pass "an unobserved machine state is not reported as aligned"
else
  fail "unobserved state misreported; got: $(grep -E 'ALIGNMENT|UNKNOWN|New machines' <<<"$out")"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
