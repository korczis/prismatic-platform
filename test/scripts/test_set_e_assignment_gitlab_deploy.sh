#!/usr/bin/env bash
# Regression (GitLab #2109): scripts/gitlab-deploy.sh runs under
# `set -Eeuo pipefail`. deploy() did
#
#     pipeline_id=$(trigger_pipeline ...)
#     if [ $? -ne 0 ]; then log_error ...; fi
#
# so a failed trigger aborted the script at the assignment and the check was
# unreachable. And because the log helpers wrote to stdout, trigger_pipeline's
# own error message was captured into pipeline_id (never shown), and on success
# the id handed to monitor_pipeline carried the log lines with it.
#
# show_status and the monitor/retry/cancel actions had the same bare
# `pipeline_id=$(get_latest_pipeline ...)`: an API error body (curl -s exits 0
# on a 401) made get_latest_pipeline's python fail, and the script died with a
# traceback instead of reporting the cause; "No pipeline found" was unreachable.
#
# curl and sleep are stubs on PATH; no request leaves the machine.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/gitlab-deploy.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
mkdir -p "$SANDBOX/bin"

printf '#!/usr/bin/env bash\nexit 0\n' > "$SANDBOX/bin/sleep"
# curl stub: answers by method and URL (the last argument).
cat > "$SANDBOX/bin/curl" <<'EOF'
#!/usr/bin/env bash
method=GET
for a in "$@"; do [[ "$a" == "POST" ]] && method=POST; done
url="${!#}"
case "$method $url" in
  "POST "*/pipeline)          printf '%s' "$POST_RESPONSE" ;;
  "GET "*'/pipelines?ref='*)  printf '%s' "${LIST_RESPONSE:-[]}" ;;
  "GET "*/pipelines/4242)     printf '{"id":4242,"status":"success"}' ;;
  "GET "*/jobs)               printf '[]' ;;
  "GET "*/pipelines/*)        printf '{"status":"failed"}' ;;
  "GET "*/projects/*)         printf '{"name_with_namespace":"stub / project"}' ;;
  *)                          printf '{}' ;;
esac
exit 0
EOF
chmod +x "$SANDBOX/bin/"*

printf '\nset -e assignment: gitlab-deploy.sh\n\n'

run_deploy() {
  env POST_RESPONSE="$1" GITLAB_API_TOKEN=stub-token GITLAB_PROJECT_ID=1 \
    GITLAB_API_URL=https://gitlab.invalid/api/v4 PATH="$SANDBOX/bin:$PATH" \
    bash "$TARGET" staging deploy 2>&1
}

# ── 1. Trigger rejected by the API ──────────────────────────────────────────
printf 'Trigger rejected\n'
out="$(run_deploy '{"message":"403 Forbidden"}')" && rc=0 || rc=$?

if [[ "$out" == *"Failed to trigger pipeline"* && "$out" == *"403 Forbidden"* ]]; then
  pass "trigger_pipeline's error and the API response are shown"
else
  fail "trigger error was swallowed; tail: $(tail -2 <<<"$out")"
fi
if [[ "$out" == *"Failed to trigger deployment pipeline"* ]]; then
  pass "deploy() reaches its error branch"
else
  fail "deploy() error branch unreachable (aborted at the assignment)"
fi
if [[ "$rc" -ne 0 ]]; then pass "non-zero exit"; else fail "expected non-zero exit"; fi

# ── 2. Trigger accepted: the bare id reaches monitor_pipeline ───────────────
printf 'Trigger accepted\n'
out="$(run_deploy '{"id":4242}')" && rc=0 || rc=$?

if [[ "$out" == *"Monitoring pipeline #4242..."* \
   && "$out" == *"Pipeline #4242 completed successfully"* ]]; then
  pass "monitor_pipeline receives the bare pipeline id"
else
  fail "pipeline id was polluted by log lines; tail: $(tail -3 <<<"$out")"
fi
if [[ "$rc" -eq 0 && "$out" == *"Deployment to staging completed successfully"* ]]; then
  pass "successful deploy exits 0"
else
  fail "expected a successful deploy, got rc=$rc"
fi

run_action() {
  local list="$1"
  shift
  env LIST_RESPONSE="$list" POST_RESPONSE='{}' GITLAB_API_TOKEN=stub-token \
    GITLAB_PROJECT_ID=1 GITLAB_API_URL=https://gitlab.invalid/api/v4 \
    PATH="$SANDBOX/bin:$PATH" bash "$TARGET" "$@" 2>&1
}

# ── 3. status: API error and empty list ────────────────────────────────────
printf 'status with an API error\n'
out="$(run_action '{"message":"401 Unauthorized"}' production status)" && rc=0 || rc=$?
if [[ "$rc" -ne 0 && "$out" == *"401 Unauthorized"* \
   && "$out" == *"Could not read the latest pipeline for branch: main"* ]]; then
  pass "status reports the API error and fails"
else
  fail "status API error: rc=$rc tail: $(tail -2 <<<"$out")"
fi
printf 'status with no pipeline\n'
out="$(run_action '[]' production status)" && rc=0 || rc=$?
if [[ "$rc" -ne 0 && "$out" == *"No pipeline found for branch: main"* ]]; then
  pass "status reaches the no-pipeline warning"
else
  fail "no-pipeline warning unreachable: rc=$rc tail: $(tail -2 <<<"$out")"
fi

# ── 4. monitor without an id: API error ────────────────────────────────────
printf 'monitor with an API error\n'
out="$(run_action '{"message":"401 Unauthorized"}' staging monitor)" && rc=0 || rc=$?
if [[ "$rc" -ne 0 && "$out" == *"Could not read the latest pipeline for branch: staging"* \
   && "$out" != *"Monitoring pipeline #"* ]]; then
  pass "monitor stops on the API error before polling"
else
  fail "monitor API error: rc=$rc tail: $(tail -2 <<<"$out")"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
