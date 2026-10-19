#!/usr/bin/env bash
# Locks the commit-gate AI-review verdict cache (EPIC 7 §56):
#   - the first review of a staged diff calls the reviewer and records the verdict
#   - an identical staged diff reuses the PASS without calling the reviewer,
#     and the staged gate-pass row carries "reused_from"
#   - a one-byte change to the staged diff calls the reviewer again
#   - AIAD_REVIEW_NO_CACHE=1 forces a fresh review (cache bypass, not gate bypass)
#   - a cached FAIL is never reused
#   - an expired record is not reused
#   - a record from a different model_id or prompt_sha is not reused
#   - mutation proof: with the cache lookup disabled in the gate, the
#     "identical diff -> no call" scenario calls the reviewer again, so the
#     reuse assertion is demonstrably non-vacuous
#
# EPIC 7 §4.6 SECURITY FIX (forgery + TTL clock-skew): every cache record now
# carries an HMAC-SHA256 proving the LOCAL gate itself wrote it, keyed by a
# secret file outside the repository tree (AIAD_REVIEW_HMAC_KEY_FILE). This
# suite additionally locks:
#   - a hand-crafted record with correct diff_sha/prompt_sha/model_id but NO
#     HMAC is rejected — the reviewer is still called (reproduces and proves
#     fixed the exact forgery from the security report)
#   - a hand-crafted record signed with a WRONG (guessed/attacker) key is
#     rejected the same way
#   - a record signed with the CORRECT current key IS reused (positive
#     control — proves the mechanism still works for the legitimate case)
#   - a record with created_epoch far in the future is rejected, not
#     immortal (TTL clock-skew fix)
#   - mutation proof: with HMAC verification stubbed out in a copy of the
#     gate, the forged record from the first bullet IS wrongly accepted —
#     proving this suite's forgery-rejection assertion actually exercises
#     the verification code, not just a code path that happens to exist
set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
GATE="$REPO_ROOT/scripts/hooks/aiad-commit-gate.sh"

PASS=0
FAIL=0
ok()  { echo "  OK   $*"; PASS=$((PASS + 1)); }
bad() { echo "  BAD  $*"; FAIL=$((FAIL + 1)); }
check_eq() { # desc expected actual
  if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 (expected [$2], got [$3])"; fi
}

TMP="$(mktemp -d -t aiad-review-cache.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

[ -x "$GATE" ] || { echo "FATAL: gate runner missing at $GATE"; exit 2; }

# ---------------------------------------------------------------------------
# Fixture repo. Plumbing commits (write-tree + commit-tree + update-ref) so no
# environment-level hook chain can capture the fixture, mirroring
# test/hooks/aiad_commit_gate_test.sh.
# ---------------------------------------------------------------------------
REPO="$TMP/repo"
mkdir -p "$REPO"
(
  cd "$REPO"
  /usr/bin/git init -q -b main
  /usr/bin/git config user.email "test@example.com"
  /usr/bin/git config user.name "Tester"
  /usr/bin/git config commit.gpgsign false
  echo "hello" > a.txt
  /usr/bin/git add a.txt
  tree="$(/usr/bin/git write-tree)"
  commit="$(printf 'init\n' | /usr/bin/git commit-tree "$tree")"
  /usr/bin/git update-ref HEAD "$commit"
)

# Stub reviewer. The gate locates the reviewer through AIAD_REVIEWER_BIN
# (default: scripts/ai_review.sh) and asks it --print-model to key the cache.
# Every real review call is appended to calls.log; --print-model is not a
# review and is deliberately not logged.
STUB="$TMP/stub-reviewer.sh"
CALLS="$TMP/calls.log"
cat > "$STUB" <<EOF
#!/usr/bin/env bash
if [ "\${1:-}" = "--print-model" ]; then
  echo "\${STUB_MODEL:-stub-model-1}"
  exit 0
fi
echo "call \$*" >> "$CALLS"
exit "\${STUB_RC:-0}"
EOF
chmod +x "$STUB"

call_count() { [ -f "$CALLS" ] && wc -l < "$CALLS" | tr -d ' ' || echo 0; }

# Isolated HMAC key file for this whole suite run — never the real
# ${XDG_CACHE_HOME:-$HOME/.cache}/prismatic/ai-review-hmac-key. Keeps the
# suite from depending on (or polluting) a developer's real key, and lets
# section 10 below swap in a KNOWN-WRONG key file to simulate an attacker
# without access to this machine's real secret.
HMAC_KEY_FILE="$TMP/hmac-key"

run_gate() { # [extra VAR=val ...] -> rc in $GATE_RC, stderr in $TMP/gate.log
  GATE_RC=0
  (cd "$REPO" && env AIAD_REVIEWER_BIN="$STUB" AIAD_REVIEW_HMAC_KEY_FILE="$HMAC_KEY_FILE" "$@" "$GATE" pre-commit) \
    2> "$TMP/gate.log" || GATE_RC=$?
}

stage_change() { # text
  (cd "$REPO" && echo "$1" >> a.txt && /usr/bin/git add a.txt)
}

CACHE_DIR="$REPO/.aiad/cache/ai-review"
# A pre-commit pass is staged in the git directory until post-commit promotes it
# into the tracked ledger (#2099). This suite runs the gate alone, never a
# commit, so its rows stay staged and the tracked ledger must stay untouched.
LEDGER="$(git -C "$REPO" rev-parse --path-format=absolute --git-path aiad/gate-pending.jsonl)"
TRACKED_LEDGER="$REPO/.aiad/audit/commit-gate-passed.jsonl"

echo "== aiad commit-gate verdict cache =="

# ---------------------------------------------------------------------------
# 1. First run calls the reviewer and writes a PASS record
# ---------------------------------------------------------------------------
stage_change "change-1"
run_gate
check_eq "first run passes" "0" "$GATE_RC"
check_eq "first run calls the reviewer once" "1" "$(call_count)"
record_count="$(find "$CACHE_DIR" -name '*.json' 2>/dev/null | wc -l | tr -d ' ')"
check_eq "one cache record written" "1" "$record_count"
if grep -q '"verdict":"PASS"' "$CACHE_DIR"/*.json 2>/dev/null; then
  ok "record carries verdict PASS"
else
  bad "record does not carry verdict PASS"
fi
last_row="$(tail -1 "$LEDGER")"
case "$last_row" in
  *'"diff_sha":"'*'"tree_sha":"'*) ok "fresh ledger row carries diff_sha and tree_sha" ;;
  *) bad "fresh ledger row lacks diff_sha/tree_sha: $last_row" ;;
esac
case "$last_row" in
  *'"reused_from"'*) bad "fresh ledger row must not carry reused_from" ;;
  *) ok "fresh ledger row has no reused_from" ;;
esac
if [ -s "$TRACKED_LEDGER" ]; then
  bad "a pre-commit pass was written to the tracked ledger before any commit existed"
else
  ok "the tracked ledger is untouched until a commit is promoted"
fi

# ---------------------------------------------------------------------------
# 2. Identical staged diff reuses the verdict without calling the reviewer
# ---------------------------------------------------------------------------
run_gate
check_eq "second run passes" "0" "$GATE_RC"
check_eq "identical diff does NOT call the reviewer" "1" "$(call_count)"
if grep -q 'REUSED verdict from .* for identical staged diff' "$TMP/gate.log"; then
  ok "reuse message printed"
else
  bad "reuse message missing from gate output"
fi
last_row="$(tail -1 "$LEDGER")"
case "$last_row" in
  *'"type":"gate_passed"'*'"reused_from":"'*) ok "reused ledger row appended with reused_from" ;;
  *) bad "reused ledger row lacks reused_from: $last_row" ;;
esac

# ---------------------------------------------------------------------------
# 3. A one-byte change to the staged diff reviews again
# ---------------------------------------------------------------------------
stage_change "x"
run_gate
check_eq "changed diff passes" "0" "$GATE_RC"
check_eq "changed diff calls the reviewer again" "2" "$(call_count)"

# ---------------------------------------------------------------------------
# 4. AIAD_REVIEW_NO_CACHE=1 forces a fresh review on an identical diff
# ---------------------------------------------------------------------------
run_gate AIAD_REVIEW_NO_CACHE=1
check_eq "no-cache run passes" "0" "$GATE_RC"
check_eq "AIAD_REVIEW_NO_CACHE=1 calls the reviewer" "3" "$(call_count)"

# ---------------------------------------------------------------------------
# 5. A cached FAIL is never reused
# ---------------------------------------------------------------------------
stage_change "fail-me"
run_gate STUB_RC=1
check_eq "failing review blocks (exit 10)" "10" "$GATE_RC"
check_eq "failing review called the reviewer" "4" "$(call_count)"
if grep -rq '"verdict":"FAIL"' "$CACHE_DIR" 2>/dev/null; then
  ok "FAIL recorded for diagnostics"
else
  bad "FAIL was not recorded"
fi
if grep -rq '"verdict":"FAIL".*"reused":false' "$CACHE_DIR" 2>/dev/null; then
  ok "FAIL record carries reused:false"
else
  bad "FAIL record lacks reused:false"
fi
run_gate
check_eq "retry after FAIL passes once fixed" "0" "$GATE_RC"
check_eq "cached FAIL is not reused (reviewer called again)" "5" "$(call_count)"

# ---------------------------------------------------------------------------
# 6. An expired record is not reused
# ---------------------------------------------------------------------------
run_gate AIAD_REVIEW_CACHE_TTL_S=0
check_eq "expired-record run passes" "0" "$GATE_RC"
check_eq "expired record calls the reviewer again" "6" "$(call_count)"

# ---------------------------------------------------------------------------
# 7. A record from a different model_id is not reused
# ---------------------------------------------------------------------------
run_gate STUB_MODEL=stub-model-2
check_eq "different-model run passes" "0" "$GATE_RC"
check_eq "different model_id calls the reviewer again" "7" "$(call_count)"

# ---------------------------------------------------------------------------
# 8. A record from a different prompt_sha is not reused
# ---------------------------------------------------------------------------
# prompt_sha hashes the reviewer script (plus the prompt template when one
# exists); changing the stub's bytes changes the prompt identity.
echo "# prompt drift" >> "$STUB"
run_gate
check_eq "different-prompt run passes" "0" "$GATE_RC"
check_eq "different prompt_sha calls the reviewer again" "8" "$(call_count)"

# And with everything back in agreement, reuse works again (the model-2 write
# above is stale now; this run wrote a fresh matching record in step 8).
run_gate
check_eq "matching record reuses again" "8" "$(call_count)"

# ---------------------------------------------------------------------------
# 9. Mutation proof: disable the cache lookup in a copy of the gate; the
#    "identical diff -> no call" assertion must then fail (reviewer called).
#    This proves the reuse assertion in step 2 is capable of failing.
# ---------------------------------------------------------------------------
MUTANT="$TMP/gate-mutant.sh"
sed 's/&& cache_lookup; then/\&\& false; then/' "$GATE" > "$MUTANT"
chmod +x "$MUTANT"
if cmp -s "$GATE" "$MUTANT"; then
  bad "mutation did not apply (lookup call not found in gate)"
else
  before="$(call_count)"
  MUT_RC=0
  (cd "$REPO" && env AIAD_REVIEWER_BIN="$STUB" AIAD_REVIEW_HMAC_KEY_FILE="$HMAC_KEY_FILE" "$MUTANT" pre-commit) \
    2> "$TMP/mutant.log" || MUT_RC=$?
  check_eq "mutant gate still passes" "0" "$MUT_RC"
  after="$(call_count)"
  if [ "$after" -gt "$before" ]; then
    ok "mutant without lookup calls the reviewer on an identical diff (assertion is non-vacuous)"
  else
    bad "mutant without lookup did NOT call the reviewer — the reuse assertion could never fail"
  fi
fi

# ---------------------------------------------------------------------------
# 10. FORGERY (EPIC 7 §4.6 CRIT-1): a hand-crafted cache record with correct
#     diff_sha/prompt_sha/model_id but NO valid HMAC must NOT be reused. This
#     reproduces the exact live exploit from the security report: an
#     attacker with plain repo-write access can compute diff_sha (sha256 of
#     `git diff --cached`), prompt_sha (sha256 of the reviewer script), and
#     model_id (`--print-model` output) entirely offline, then hand-write a
#     `{"verdict":"PASS",...}` record — but cannot produce a valid HMAC
#     without the secret in $HMAC_KEY_FILE, which never touches the working
#     tree the attacker can write to.
# ---------------------------------------------------------------------------
echo "== forgery resistance (EPIC 7 CRIT-1) =="

stage_change "forgery-target-BACKDOOR-CODE"
run_gate
check_eq "baseline run for forgery section passes" "0" "$GATE_RC"
baseline_calls="$(call_count)"

# Compute the identity fields exactly as the gate does, offline, the way the
# security report's attacker would: sha256 of the staged diff, sha256 of the
# reviewer stub, and the stub's --print-model output.
forged_diff_bytes="$(cd "$REPO" && /usr/bin/git diff --cached --binary --no-color --no-ext-diff)"
forged_diff_sha="$(printf '%s' "$forged_diff_bytes" | shasum -a 256 | awk '{print $1}')"
forged_prompt_sha="$(shasum -a 256 < "$STUB" | awk '{print $1}')"
forged_model_id="$("$STUB" --print-model)"
CACHE_DIR_FORGERY="$REPO/.aiad/cache/ai-review"
mkdir -p "$CACHE_DIR_FORGERY"
forged_epoch="$(date +%s)"

# 10a. No hmac field at all (the exact record shape the security report
#      hand-wrote — a plain content-matching PASS with zero proof of
#      execution).
FORGED_REC="$CACHE_DIR_FORGERY/$forged_diff_sha.json"
printf '{"schema":2,"ts":"2026-08-20T00:00:00Z","created_epoch":%s,"verdict":"PASS","diff_sha":"%s","tree_sha":"deadbeef","prompt_sha":"%s","model_id":"%s","gate_version":"9.9.9","branch":"main","reused":false}\n' \
  "$forged_epoch" "$forged_diff_sha" "$forged_prompt_sha" "$forged_model_id" > "$FORGED_REC"

run_gate
check_eq "forged record (no hmac) still passes (via real review)" "0" "$GATE_RC"
if [ "$(call_count)" -gt "$baseline_calls" ]; then
  ok "forged record with NO hmac field is rejected — reviewer was called (forgery blocked)"
else
  bad "forged record with NO hmac field was REUSED — CRIT-1 forgery not blocked"
fi
if grep -q 'REUSED verdict' "$TMP/gate.log"; then
  bad "gate log claims a REUSED verdict for the unsigned forged record"
else
  ok "gate log shows no REUSED verdict for the unsigned forged record"
fi
baseline_calls="$(call_count)"

# 10b. hmac field present but computed with a WRONG (attacker-guessed) key —
#      simulates an attacker who read the record SHAPE (e.g. from this test
#      suite or the source) and tries to forge a plausible-looking hmac
#      without the real secret.
wrong_key_file="$TMP/attacker-key"
printf 'attacker-guessed-secret-not-the-real-one' > "$wrong_key_file"
wrong_hmac="$(printf '%s|%s|%s|PASS|%s' "$forged_diff_sha" "$forged_prompt_sha" "$forged_model_id" "$forged_epoch" \
  | openssl dgst -sha256 -hmac "$(cat "$wrong_key_file")" | awk '{print $NF}')"
printf '{"schema":2,"ts":"2026-08-20T00:00:01Z","created_epoch":%s,"verdict":"PASS","diff_sha":"%s","tree_sha":"deadbeef","prompt_sha":"%s","model_id":"%s","gate_version":"9.9.9","branch":"main","reused":false,"hmac":"%s"}\n' \
  "$forged_epoch" "$forged_diff_sha" "$forged_prompt_sha" "$forged_model_id" "$wrong_hmac" > "$FORGED_REC"

run_gate
check_eq "forged record (wrong-key hmac) still passes (via real review)" "0" "$GATE_RC"
if [ "$(call_count)" -gt "$baseline_calls" ]; then
  ok "forged record with a WRONG-KEY hmac is rejected — reviewer was called (forgery blocked)"
else
  bad "forged record with a WRONG-KEY hmac was REUSED — HMAC verification is not effective"
fi

# ---------------------------------------------------------------------------
# 11. POSITIVE CONTROL: a record signed with the CORRECT current key IS
#     reused. Proves section 10's rejections are because the HMAC is
#     invalid, not because the lookup is broken/always-miss.
# ---------------------------------------------------------------------------
echo "== positive control: correctly-signed record is honoured =="

stage_change "positive-control-diff"
run_gate
check_eq "positive-control baseline run passes" "0" "$GATE_RC"
after_first="$(call_count)"
run_gate
check_eq "positive-control second run still passes" "0" "$GATE_RC"
if [ "$(call_count)" -eq "$after_first" ]; then
  ok "correctly-signed record IS reused (legitimate cache path still works)"
else
  bad "correctly-signed record was NOT reused — HMAC signing/verification broke legitimate reuse"
fi

# ---------------------------------------------------------------------------
# 12. TTL clock-skew fix: a correctly-signed record with created_epoch far in
#     the future must NOT be treated as immortal. Reproduces the security
#     report's HIGH finding: `now - created` going negative under the old
#     code meant a future-dated record could never expire regardless of TTL.
# ---------------------------------------------------------------------------
echo "== TTL clock-skew rejection =="

stage_change "future-epoch-diff"
run_gate
check_eq "future-epoch baseline run passes" "0" "$GATE_RC"
future_calls="$(call_count)"

future_diff_bytes="$(cd "$REPO" && /usr/bin/git diff --cached --binary --no-color --no-ext-diff)"
future_diff_sha="$(printf '%s' "$future_diff_bytes" | shasum -a 256 | awk '{print $1}')"
future_prompt_sha="$(shasum -a 256 < "$STUB" | awk '{print $1}')"
future_model_id="$("$STUB" --print-model)"
future_epoch=$(( $(date +%s) + 999999999 ))  # ~31 years in the future
future_hmac="$(printf '%s|%s|%s|PASS|%s' "$future_diff_sha" "$future_prompt_sha" "$future_model_id" "$future_epoch" \
  | openssl dgst -sha256 -hmac "$(cat "$HMAC_KEY_FILE")" | awk '{print $NF}')"
FUTURE_REC="$CACHE_DIR_FORGERY/$future_diff_sha.json"
printf '{"schema":2,"ts":"2099-01-01T00:00:00Z","created_epoch":%s,"verdict":"PASS","diff_sha":"%s","tree_sha":"deadbeef","prompt_sha":"%s","model_id":"%s","gate_version":"9.9.9","branch":"main","reused":false,"hmac":"%s"}\n' \
  "$future_epoch" "$future_diff_sha" "$future_prompt_sha" "$future_model_id" "$future_hmac" > "$FUTURE_REC"

run_gate AIAD_REVIEW_CACHE_TTL_S=1
check_eq "future-epoch run passes (via real review)" "0" "$GATE_RC"
if [ "$(call_count)" -gt "$future_calls" ]; then
  ok "record with created_epoch far in the future is rejected — reviewer was called (TTL clock-skew fixed)"
else
  bad "record with created_epoch far in the future was REUSED — TTL clock-skew still exploitable"
fi
if grep -q 'REUSED verdict' "$TMP/gate.log"; then
  bad "gate log claims a REUSED verdict for the future-dated record"
else
  ok "gate log shows no REUSED verdict for the future-dated record"
fi

# ---------------------------------------------------------------------------
# 13. MUTATION PROOF for the forgery fix specifically: with HMAC
#     verification stubbed to always succeed, the UNSIGNED forged record
#     from section 10a IS wrongly accepted. This proves section 10's
#     assertions exercise the actual verification code — not a code path
#     that merely happens to exist and would pass even if verification were
#     silently disabled.
# ---------------------------------------------------------------------------
echo "== mutation proof: HMAC verification is load-bearing =="

HMAC_MUTANT="$TMP/gate-hmac-mutant.sh"
# Force cache_lookup's HMAC comparison to always succeed, simulating a
# regression where verification is present in source but never actually
# gates anything.
sed 's/\[\[ "\$rec_hmac" == "\$expected_hmac" \]\] || return 1/[[ -n "$rec_hmac" ]] || return 1  # MUTATED: HMAC compare bypassed/' \
  "$GATE" > "$HMAC_MUTANT"
chmod +x "$HMAC_MUTANT"

if cmp -s "$GATE" "$HMAC_MUTANT"; then
  bad "HMAC mutation did not apply (compare line not found in gate — mutation test is vacuous)"
else
  stage_change "mutation-proof-diff"
  MUT2_RC=0
  (cd "$REPO" && env AIAD_REVIEWER_BIN="$STUB" AIAD_REVIEW_HMAC_KEY_FILE="$HMAC_KEY_FILE" "$HMAC_MUTANT" pre-commit) \
    2> "$TMP/hmac-mutant-baseline.log" || MUT2_RC=$?
  check_eq "hmac-mutant baseline run passes" "0" "$MUT2_RC"
  mut_calls_before="$(call_count)"

  # Hand-craft the SAME kind of unsigned-content forged record as 10a, keyed
  # to whatever is now staged, then run the MUTATED gate against it.
  mut_diff_bytes="$(cd "$REPO" && /usr/bin/git diff --cached --binary --no-color --no-ext-diff)"
  mut_diff_sha="$(printf '%s' "$mut_diff_bytes" | shasum -a 256 | awk '{print $1}')"
  mut_prompt_sha="$(shasum -a 256 < "$STUB" | awk '{print $1}')"
  mut_model_id="$("$STUB" --print-model)"
  mut_epoch="$(date +%s)"
  MUT_FORGED_REC="$CACHE_DIR_FORGERY/$mut_diff_sha.json"
  printf '{"schema":2,"ts":"2026-08-20T00:00:02Z","created_epoch":%s,"verdict":"PASS","diff_sha":"%s","tree_sha":"deadbeef","prompt_sha":"%s","model_id":"%s","gate_version":"9.9.9","branch":"main","reused":false,"hmac":"forged-not-a-real-hmac"}\n' \
    "$mut_epoch" "$mut_diff_sha" "$mut_prompt_sha" "$mut_model_id" > "$MUT_FORGED_REC"

  MUT2_RC=0
  (cd "$REPO" && env AIAD_REVIEWER_BIN="$STUB" AIAD_REVIEW_HMAC_KEY_FILE="$HMAC_KEY_FILE" "$HMAC_MUTANT" pre-commit) \
    2> "$TMP/hmac-mutant-forged.log" || MUT2_RC=$?
  check_eq "hmac-mutant run against forged record still exits 0" "0" "$MUT2_RC"
  mut_calls_after="$(call_count)"

  if [ "$mut_calls_after" -eq "$mut_calls_before" ]; then
    ok "with HMAC verification bypassed, the forged record IS wrongly accepted (mutation proves section 10 is non-vacuous)"
  else
    bad "even with HMAC verification bypassed, the forged record was rejected — the mutation did not disable verification as intended"
  fi
fi

echo
echo "PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
