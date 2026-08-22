#!/usr/bin/env bash
#
# Regression suite for scripts/ai_review_advisory.sh — the ADVISORY,
# non-blocking second-opinion layer for OpenAI/Gemini/Claude.
#
# This is NOT the commit gate (scripts/ai_review.sh + aiad-commit-gate.sh,
# covered by test/hooks/aiad_commit_gate_test.sh and
# test/scripts/test_ai_review_invocation.sh). The one invariant every test
# here exists to prove is:
#
#   scripts/ai_review_advisory.sh ALWAYS exits 0 (except on a bad CLI flag),
#   regardless of what any provider does.
#
# Every provider failure mode is simulated with a fake `curl`/`claude` binary
# placed first on PATH — no real network calls, no real credentials required.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
ADVISORY="$PROJECT_ROOT/scripts/ai_review_advisory.sh"

failures=0
pass() { printf '  \xe2\x9c\x85 %s\n' "$1"; }
fail() { printf '  \xe2\x9d\x8c %s\n' "$1" >&2; failures=$((failures + 1)); }

printf '\n== AI review advisory layer (non-blocking, multi-provider) ==\n'

[[ -x "$ADVISORY" ]] || {
  printf '  \xe2\x9d\x8c missing or non-executable: %s\n' "${ADVISORY#"$PROJECT_ROOT"/}" >&2
  exit 1
}

# ---------------------------------------------------------------------------
# Sandbox: an isolated git repo with one staged change, so every scenario
# below reviews real diff content without touching the real repository.
# ---------------------------------------------------------------------------

sandbox="$(mktemp -d)"
fakebin="$(mktemp -d)"
trap 'rm -rf "$sandbox" "$fakebin"' EXIT

git -C "$sandbox" init -q
git -C "$sandbox" config user.email "test@example.com"
git -C "$sandbox" config user.name "Test"
echo "initial" > "$sandbox/file.txt"
git -C "$sandbox" add file.txt
git -C "$sandbox" commit -q -m "initial"
echo "changed" >> "$sandbox/file.txt"
git -C "$sandbox" add file.txt

run_advisory() {
  (
    cd "$sandbox" || exit 99
    PATH="$fakebin:$PATH" "$ADVISORY" "$@"
  )
}

# A fake curl that inspects its own argv for a `-o <file>` target, writes a
# canned HTTP status + body pair, matching the two-file convention
# ai_review_advisory.sh's provider_openai_call/provider_gemini_call use
# (${resp_file} for the deadline-watched process's stdout+stderr via
# run_with_deadline, ${resp_file}.body for curl's own -o target).
write_fake_curl() {
  local http_code="$1" body="$2"
  cat > "$fakebin/curl" <<EOF
#!/usr/bin/env bash
outfile=""
prev=""
for a in "\$@"; do
  if [[ "\$prev" == "-o" ]]; then outfile="\$a"; fi
  prev="\$a"
done
cat > "\$outfile" <<'BODY'
$body
BODY
printf '%s' "$http_code"
EOF
  chmod +x "$fakebin/curl"
}

write_fake_curl_hang() {
  cat > "$fakebin/curl" <<'EOF'
#!/usr/bin/env bash
sleep 100
EOF
  chmod +x "$fakebin/curl"
}

write_fake_curl_network_fail() {
  cat > "$fakebin/curl" <<'EOF'
#!/usr/bin/env bash
exit 6
EOF
  chmod +x "$fakebin/curl"
}

rm -f "$fakebin/curl"

# ---------------------------------------------------------------------------
# A. No credentials at all — every configured provider must be "unavailable",
#    the script must still exit 0.
# ---------------------------------------------------------------------------

out=$(unset OPENAI_API_KEY GEMINI_API_KEY ANTHROPIC_API_KEY
  run_advisory --providers openai,gemini --staged 2>/dev/null)
rc=$?

if [[ $rc -eq 0 ]]; then
  pass "no credentials: exits 0"
else
  fail "no credentials: expected exit 0, got $rc"
fi

if jq -e '.providers[] | select(.provider=="openai") | select(.status=="unavailable") | select(.error_class=="missing_api_key")' <<<"$out" >/dev/null 2>&1; then
  pass "no credentials: openai reported unavailable/missing_api_key"
else
  fail "no credentials: openai did not report missing_api_key — got: $out"
fi

if jq -e '.providers[] | select(.provider=="gemini") | select(.status=="unavailable") | select(.error_class=="missing_api_key")' <<<"$out" >/dev/null 2>&1; then
  pass "no credentials: gemini reported unavailable/missing_api_key"
else
  fail "no credentials: gemini did not report missing_api_key — got: $out"
fi

# Distinguishing "unavailable" from "no issues found" is the epistemic
# invariant the mission is built on: an inert provider must never be
# indistinguishable from one that reviewed and found nothing.
if jq -e '.providers[] | select(.provider=="openai") | .findings == []' <<<"$out" >/dev/null 2>&1 \
  && ! jq -e '.providers[] | select(.provider=="openai") | select(.status=="ok")' <<<"$out" >/dev/null 2>&1; then
  pass "no credentials: openai NOT reported as a completed clean review"
else
  fail "no credentials: openai's unavailability was not distinguished from a clean review"
fi

# ---------------------------------------------------------------------------
# B. Successful structured response — normalizes into canonical findings with
#    correct provenance.
# ---------------------------------------------------------------------------

write_fake_curl "200" '{"choices":[{"message":{"content":"{\"review_status\":\"WARNING\",\"summary\":\"looks ok\",\"findings\":[{\"severity\":\"P2\",\"category\":\"maintainability\",\"file\":\"file.txt\",\"line\":1,\"message\":\"minor\",\"suggestion\":\"n/a\"}],\"decision\":{\"allow_merge\":true,\"requires_override\":false,\"reasoning\":\"advisory\"}}"}}]}'

out=$(OPENAI_API_KEY=test-key run_advisory --providers openai --staged 2>/dev/null)

if jq -e '.providers[0].status == "ok"' <<<"$out" >/dev/null 2>&1; then
  pass "successful response: status=ok"
else
  fail "successful response: expected status=ok — got: $out"
fi

if jq -e '.providers[0].findings[0].provider == "openai"' <<<"$out" >/dev/null 2>&1; then
  pass "successful response: finding carries provider provenance"
else
  fail "successful response: finding missing provider provenance — got: $out"
fi

if jq -e '.providers[0].findings[0].severity == "P2"' <<<"$out" >/dev/null 2>&1; then
  pass "successful response: severity normalized correctly"
else
  fail "successful response: severity not normalized — got: $out"
fi

# ---------------------------------------------------------------------------
# C. Quota exhausted — MANDATORY. Zero retries, exit 0, explicit outcome.
#
# The retry count is asserted DIRECTLY (a call-count file the fake curl
# increments), not inferred from elapsed time: a retried call against a
# fake curl that returns instantly is just as fast as one call, so a timing
# assertion alone cannot distinguish "0 retries" from "1 retry" here. This
# caught a real mutation during development (moving quota_exhausted into the
# retryable-error branch) that an elapsed-time-only check let straight through.
# ---------------------------------------------------------------------------

call_count_file="$fakebin/call_count"
rm -f "$call_count_file"
cat > "$fakebin/curl" <<EOF
#!/usr/bin/env bash
echo x >> "$call_count_file"
outfile=""
prev=""
for a in "\$@"; do
  if [[ "\$prev" == "-o" ]]; then outfile="\$a"; fi
  prev="\$a"
done
cat > "\$outfile" <<'BODY'
{"error":{"type":"insufficient_quota","code":"insufficient_quota","message":"exceeded quota"}}
BODY
printf '429'
EOF
chmod +x "$fakebin/curl"

out=$(OPENAI_API_KEY=test-key run_advisory --providers openai --staged 2>/dev/null)
rc=$?
call_count=$(wc -l < "$call_count_file" 2>/dev/null | tr -d ' ')

if [[ $rc -eq 0 ]]; then
  pass "quota exhausted: exits 0"
else
  fail "quota exhausted: expected exit 0, got $rc"
fi

if jq -e '.providers[0].status == "unavailable" and .providers[0].error_class == "quota_exhausted"' <<<"$out" >/dev/null 2>&1; then
  pass "quota exhausted: classified correctly"
else
  fail "quota exhausted: not classified as quota_exhausted — got: $out"
fi

if [[ "${call_count:-0}" -eq 1 ]]; then
  pass "quota exhausted: exactly 1 call made (0 retries)"
else
  fail "quota exhausted: expected exactly 1 call, got ${call_count:-0} — retry policy violated"
fi

rm -f "$call_count_file"

# ---------------------------------------------------------------------------
# D. Rate limited (429, not quota) — bounded retry, no infinite loop.
# ---------------------------------------------------------------------------

write_fake_curl "429" '{"error":{"type":"rate_limit_exceeded"}}'

out=$(OPENAI_API_KEY=test-key run_advisory --providers openai --staged 2>/dev/null)
rc=$?

if [[ $rc -eq 0 ]]; then
  pass "rate limited: exits 0"
else
  fail "rate limited: expected exit 0, got $rc"
fi

if jq -e '.providers[0].status == "unavailable" and .providers[0].error_class == "rate_limited"' <<<"$out" >/dev/null 2>&1; then
  pass "rate limited: classified correctly"
else
  fail "rate limited: not classified as rate_limited — got: $out"
fi

# ---------------------------------------------------------------------------
# E. Timeout — bounded runtime, advisory fallback.
# ---------------------------------------------------------------------------

write_fake_curl_hang

start=$(date +%s 2>/dev/null || echo 0)
out=$(OPENAI_API_KEY=test-key PRISMATIC_AI_REVIEW_ADVISORY_TIMEOUT=2 run_advisory --providers openai --staged 2>/dev/null)
rc=$?
end=$(date +%s 2>/dev/null || echo 0)
elapsed=$((end - start))

if [[ $rc -eq 0 ]]; then
  pass "timeout: exits 0"
else
  fail "timeout: expected exit 0, got $rc"
fi

if jq -e '.providers[0].status == "unavailable" and .providers[0].error_class == "timeout"' <<<"$out" >/dev/null 2>&1; then
  pass "timeout: classified correctly"
else
  fail "timeout: not classified as timeout — got: $out"
fi

# 2 attempts x 2s timeout + process overhead should be well under 15s; the
# hang is 100s, so any leak of the real deadline would blow this budget hard.
if [[ "$elapsed" -le 15 ]]; then
  pass "timeout: bounded runtime (${elapsed}s for 2 attempts x 2s budget)"
else
  fail "timeout: took ${elapsed}s — deadline enforcement is not bounding the call"
fi

# ---------------------------------------------------------------------------
# F. Authentication failure — exit 0, workflow continues.
# ---------------------------------------------------------------------------

write_fake_curl "401" '{"error":{"type":"invalid_api_key"}}'

out=$(OPENAI_API_KEY=bad-key run_advisory --providers openai --staged 2>/dev/null)
rc=$?

if [[ $rc -eq 0 ]]; then
  pass "auth failure: exits 0"
else
  fail "auth failure: expected exit 0, got $rc"
fi

if jq -e '.providers[0].status == "unavailable" and .providers[0].error_class == "authentication_error"' <<<"$out" >/dev/null 2>&1; then
  pass "auth failure: classified correctly"
else
  fail "auth failure: not classified as authentication_error — got: $out"
fi

# ---------------------------------------------------------------------------
# G. Server failure (5xx) — exit 0, workflow continues.
# ---------------------------------------------------------------------------

write_fake_curl "503" '{"error":{"message":"service unavailable"}}'

out=$(OPENAI_API_KEY=test-key run_advisory --providers openai --staged 2>/dev/null)
rc=$?

if [[ $rc -eq 0 ]]; then
  pass "server failure: exits 0"
else
  fail "server failure: expected exit 0, got $rc"
fi

if jq -e '.providers[0].status == "unavailable" and .providers[0].error_class == "server_error"' <<<"$out" >/dev/null 2>&1; then
  pass "server failure: classified correctly"
else
  fail "server failure: not classified as server_error — got: $out"
fi

# ---------------------------------------------------------------------------
# H. Malformed response — safe classification, no crash.
# ---------------------------------------------------------------------------

write_fake_curl "200" '{"choices":[{"message":{"content":"Sure! Here'"'"'s my thinking on this, no JSON at all."}}]}'

out=$(OPENAI_API_KEY=test-key run_advisory --providers openai --staged 2>/dev/null)
rc=$?

if [[ $rc -eq 0 ]]; then
  pass "malformed response: exits 0"
else
  fail "malformed response: expected exit 0, got $rc"
fi

if jq -e '.providers[0].status == "unavailable" and .providers[0].error_class == "malformed_response"' <<<"$out" >/dev/null 2>&1; then
  pass "malformed response: classified correctly"
else
  fail "malformed response: not classified as malformed_response — got: $out"
fi

# ---------------------------------------------------------------------------
# H2. Empty content (OpenAI 200 but no message content) — same class.
# ---------------------------------------------------------------------------

write_fake_curl "200" '{"choices":[{"message":{"content":""}}]}'

out=$(OPENAI_API_KEY=test-key run_advisory --providers openai --staged 2>/dev/null)
if jq -e '.providers[0].status == "unavailable" and .providers[0].error_class == "malformed_response"' <<<"$out" >/dev/null 2>&1; then
  pass "empty content: classified as malformed_response"
else
  fail "empty content: not classified correctly — got: $out"
fi

# ---------------------------------------------------------------------------
# I. Network/DNS failure — exit 0, workflow continues.
# ---------------------------------------------------------------------------

write_fake_curl_network_fail

out=$(OPENAI_API_KEY=test-key run_advisory --providers openai --staged 2>/dev/null)
rc=$?

if [[ $rc -eq 0 ]]; then
  pass "network failure: exits 0"
else
  fail "network failure: expected exit 0, got $rc"
fi

if jq -e '.providers[0].status == "unavailable" and .providers[0].error_class == "network_error"' <<<"$out" >/dev/null 2>&1; then
  pass "network failure: classified correctly"
else
  fail "network failure: not classified as network_error — got: $out"
fi

rm -f "$fakebin/curl"

# ---------------------------------------------------------------------------
# J. Gemini — independent smoke test of its own error classification (not a
#    re-derivation of every case above; the shared run_provider/normalize
#    path is already covered via OpenAI).
# ---------------------------------------------------------------------------

write_fake_curl "429" '{"error":{"code":429,"status":"RESOURCE_EXHAUSTED","message":"quota"}}'
out=$(GEMINI_API_KEY=test-key run_advisory --providers gemini --staged 2>/dev/null)
if jq -e '.providers[0].provider == "gemini" and .providers[0].status == "unavailable" and .providers[0].error_class == "quota_exhausted"' <<<"$out" >/dev/null 2>&1; then
  pass "gemini: quota_exhausted classified correctly"
else
  fail "gemini: quota_exhausted not classified — got: $out"
fi

write_fake_curl "200" '{"candidates":[{"content":{"parts":[{"text":"{\"review_status\":\"PASS\",\"summary\":\"ok\",\"findings\":[],\"decision\":{\"allow_merge\":true,\"requires_override\":false,\"reasoning\":\"advisory\"}}"}]}}]}'
out=$(GEMINI_API_KEY=test-key run_advisory --providers gemini --staged 2>/dev/null)
if jq -e '.providers[0].provider == "gemini" and .providers[0].status == "ok"' <<<"$out" >/dev/null 2>&1; then
  pass "gemini: successful response normalizes correctly"
else
  fail "gemini: successful response not normalized — got: $out"
fi

rm -f "$fakebin/curl"

# ---------------------------------------------------------------------------
# J2. Claude — provider_claude_call shells out to a `claude` binary on PATH,
#     exactly like the blocking gate's own reviewer. Faked here the same way
#     curl is faked above: no real CLI or network call.
# ---------------------------------------------------------------------------

# Missing CLI: provider_claude_available() also accepts ANTHROPIC_API_KEY as
# an alternative, but provider_claude_call() itself only implements the CLI
# path — no `claude` on PATH means the call itself reports missing_api_key
# even if the key is set, which is the actual behavior worth locking in.
#
# Prepending $fakebin alone is not enough here: this suite runs on the same
# machine that has the real `claude` CLI installed (it's the tool this test
# is written for), so plain PATH="$fakebin:$PATH" would still find it further
# down the search path and the call would hit the real CLI instead of being
# absent. Rather than guess every coreutil ai_review_advisory.sh transitively
# needs, keep the real PATH intact and drop only the specific directories
# that actually contain a `claude` binary.
noclaude_path=""
while IFS= read -r dir; do
  [[ -n "$dir" ]] || continue
  [[ -x "$dir/claude" ]] && continue
  noclaude_path="${noclaude_path:+$noclaude_path:}$dir"
done <<< "$(tr ':' '\n' <<< "$PATH")"

out=$(unset ANTHROPIC_API_KEY
  (cd "$sandbox" && PATH="$noclaude_path" "$ADVISORY" --providers claude --staged 2>/dev/null))
if jq -e '.providers[0].provider == "claude" and .providers[0].status == "unavailable" and .providers[0].error_class == "missing_api_key"' <<<"$out" >/dev/null 2>&1; then
  pass "claude: missing CLI classified as missing_api_key"
else
  fail "claude: missing CLI not classified correctly — got: $out"
fi

# Successful call.
cat > "$fakebin/claude" <<'EOF'
#!/usr/bin/env bash
cat <<'JSON'
{"review_status":"PASS","summary":"looks fine","findings":[],"decision":{"allow_merge":true,"requires_override":false,"reasoning":"advisory"}}
JSON
EOF
chmod +x "$fakebin/claude"

out=$(run_advisory --providers claude --staged 2>/dev/null)
if jq -e '.providers[0].provider == "claude" and .providers[0].status == "ok"' <<<"$out" >/dev/null 2>&1; then
  pass "claude: successful response normalizes correctly"
else
  fail "claude: successful response not normalized — got: $out"
fi

# Timeout: a `claude` that hangs past the deadline.
cat > "$fakebin/claude" <<'EOF'
#!/usr/bin/env bash
sleep 100
EOF
chmod +x "$fakebin/claude"

start=$(date +%s 2>/dev/null || echo 0)
out=$(PRISMATIC_AI_REVIEW_ADVISORY_TIMEOUT=2 run_advisory --providers claude --staged 2>/dev/null)
rc=$?
end=$(date +%s 2>/dev/null || echo 0)
elapsed=$((end - start))

if [[ $rc -eq 0 ]]; then
  pass "claude: timeout exits 0"
else
  fail "claude: timeout expected exit 0, got $rc"
fi

if jq -e '.providers[0].provider == "claude" and .providers[0].status == "unavailable" and .providers[0].error_class == "timeout"' <<<"$out" >/dev/null 2>&1; then
  pass "claude: timeout classified correctly"
else
  fail "claude: timeout not classified — got: $out"
fi

if [[ "$elapsed" -le 15 ]]; then
  pass "claude: bounded runtime on timeout (${elapsed}s)"
else
  fail "claude: took ${elapsed}s — deadline enforcement not bounding the claude CLI call"
fi

rm -f "$fakebin/claude"

# ---------------------------------------------------------------------------
# K. Multiple providers in one run — each classified independently; one
#    provider's failure must not affect another's result.
# ---------------------------------------------------------------------------

# openai has no key at all; gemini gets a real (fake) success.
write_fake_curl "200" '{"candidates":[{"content":{"parts":[{"text":"{\"review_status\":\"PASS\",\"summary\":\"ok\",\"findings\":[],\"decision\":{\"allow_merge\":true,\"requires_override\":false,\"reasoning\":\"advisory\"}}"}]}}]}'
out=$(unset OPENAI_API_KEY
  export GEMINI_API_KEY=test-key
  run_advisory --providers openai,gemini --staged 2>/dev/null)

if jq -e '.providers | length == 2' <<<"$out" >/dev/null 2>&1; then
  pass "multi-provider: both providers reported"
else
  fail "multi-provider: expected 2 provider entries — got: $out"
fi

if jq -e '.providers[] | select(.provider=="openai") | .status == "unavailable"' <<<"$out" >/dev/null 2>&1 \
  && jq -e '.providers[] | select(.provider=="gemini") | .status == "ok"' <<<"$out" >/dev/null 2>&1; then
  pass "multi-provider: one unavailable provider did not affect the other's success"
else
  fail "multi-provider: provider isolation broken — got: $out"
fi

rm -f "$fakebin/curl"

# ---------------------------------------------------------------------------
# L. Gate continuity — the blocking commit gate must be completely unaffected
#    by anything the advisory layer does. Prove aiad-commit-gate.sh never
#    references the advisory script.
# ---------------------------------------------------------------------------

if grep -q "ai_review_advisory" "$PROJECT_ROOT/scripts/hooks/aiad-commit-gate.sh" 2>/dev/null; then
  fail "gate continuity: aiad-commit-gate.sh references the advisory script — blocking gate must stay independent"
else
  pass "gate continuity: blocking commit gate does not reference the advisory layer"
fi

if grep -q "ai_review_advisory" "$PROJECT_ROOT/scripts/ai_review.sh" 2>/dev/null; then
  fail "gate continuity: ai_review.sh references the advisory script — Claude's blocking path must stay independent"
else
  pass "gate continuity: Claude's blocking review path does not reference the advisory layer"
fi

# ---------------------------------------------------------------------------
# M. Usage error — the only path that may exit non-zero.
# ---------------------------------------------------------------------------

out=$(run_advisory --this-flag-does-not-exist 2>/dev/null)
rc=$?
if [[ $rc -ne 0 ]]; then
  pass "usage error: unknown flag exits non-zero (64)"
else
  fail "usage error: unknown flag should not exit 0"
fi

# ---------------------------------------------------------------------------
# N. Secrets never appear in cache/report artifacts.
# ---------------------------------------------------------------------------

write_fake_curl "401" '{"error":{"type":"invalid_api_key"}}'
secret="sk-test-super-secret-marker-zzz"
OPENAI_API_KEY="$secret" run_advisory --providers openai --staged >/dev/null 2>/dev/null

if grep -rq "$secret" "$sandbox/.cache" "$sandbox/.aiad" 2>/dev/null; then
  fail "secret leak: API key found in cache/report artifacts"
else
  pass "no secret leak in cache/report artifacts"
fi

# Raw provider response bodies must not outlive the process: if a provider
# ever echoed request metadata back in an error body, this is the only thing
# standing between that and an indefinite on-disk copy.
if [[ -e "$sandbox/.cache/ai_review_advisory/openai_response.json" \
   || -e "$sandbox/.cache/ai_review_advisory/openai_response.json.body" ]]; then
  fail "raw response cache file survived past the run — should be cleaned on exit"
else
  pass "raw response cache files cleaned up after the run"
fi

rm -f "$fakebin/curl"

# ---------------------------------------------------------------------------
# O. Empty diff — nothing to review, still exits 0 with an explicit status.
# ---------------------------------------------------------------------------

git -C "$sandbox" commit -q -m "commit the pending change"
out=$(unset OPENAI_API_KEY GEMINI_API_KEY
  run_advisory --providers openai,gemini --staged 2>/dev/null)
rc=$?

if [[ $rc -eq 0 ]] && jq -e '.status == "skipped"' <<<"$out" >/dev/null 2>&1; then
  pass "empty diff: explicit skipped status, exit 0"
else
  fail "empty diff: expected skipped status and exit 0 — got rc=$rc, out: $out"
fi

# ---------------------------------------------------------------------------
printf '\n'
if [[ $failures -eq 0 ]]; then
  printf 'All advisory-layer checks passed.\n'
  exit 0
else
  printf '%d advisory-layer check(s) failed.\n' "$failures" >&2
  exit 1
fi
