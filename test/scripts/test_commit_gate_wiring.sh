#!/usr/bin/env bash
#
# Regression test: the AIAD gate marker producer and consumer must stay in sync.
#
# 🇨🇿 Proč tento test existuje:
#   Marker `AIAD-Gate` má jediného výrobce — pre-commit hook `03-ai-review-gate`,
#   který volá kanonickou bránu `scripts/hooks/aiad-commit-gate.sh` a zapisuje záznam
#   do `.aiad/audit/commit-gate-passed.jsonl`. A má jediného spotřebitele —
#   `.githooks/pre-push-aiad-gate-marker`, který marker na každém pushovaném commitu
#   VYŽADUJE a bez něj push zablokuje (contract §4.5, bez env bypassu).
#
#   Od MR !19 do 2026-07-26 byl výrobce zakomentovaný v `.githooks/pre-commit`,
#   zatímco spotřebitel běžel. Repozitář se tím zamkl sám proti sobě: žádný commit
#   nemohl marker získat, takže žádná větev nešla pushnout. Ledger měl za celou dobu
#   3 záznamy a audit log se plnil `push_blocked_no_marker` od května 2026.
#
# The invariant this test enforces: if the push-side sentinel is wired, the
# commit-side gate MUST be wired too. Breaking that pair deadlocks every push.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

PRE_COMMIT="$PROJECT_ROOT/.githooks/pre-commit"
PRE_PUSH="$PROJECT_ROOT/.githooks/pre-push"
GATE_HOOK="$PROJECT_ROOT/.githooks/pre-commit.d/03-ai-review-gate"
GATE_RUNNER="$PROJECT_ROOT/scripts/hooks/aiad-commit-gate.sh"

failures=0

pass() { printf '  ✅ %s\n' "$1"; }

fail() {
  printf '  ❌ %s\n' "$1" >&2
  failures=$((failures + 1))
}

# Is a dispatch line present and NOT commented out?
dispatches_gate() {
  grep -qE '^[[:space:]]*bash[[:space:]]+"?\.githooks/pre-commit\.d/03-ai-review-gate"?' "$PRE_COMMIT"
}

sentinel_wired() {
  grep -qE '\|[[:space:]]*"\$MARKER_HOOK"' "$PRE_PUSH"
}

printf '\n== AIAD commit gate wiring ==\n'

for f in "$PRE_COMMIT" "$PRE_PUSH" "$GATE_HOOK" "$GATE_RUNNER"; do
  [[ -f "$f" ]] || fail "missing file: ${f#"$PROJECT_ROOT"/}"
done

if [[ "$failures" -gt 0 ]]; then
  printf '\n❌ commit gate wiring: %d file(s) missing\n\n' "$failures"
  exit 1
fi

# 1. Both gate artefacts must be executable, otherwise the hook fails closed on
#    every commit (exit 12, EXIT_MISSING_ARTIFACT).
if [[ -x "$GATE_HOOK" ]]; then
  pass "pre-commit.d/03-ai-review-gate is executable"
else
  fail "pre-commit.d/03-ai-review-gate is not executable — gate would fail closed"
fi

if [[ -x "$GATE_RUNNER" ]]; then
  pass "scripts/hooks/aiad-commit-gate.sh is executable"
else
  fail "scripts/hooks/aiad-commit-gate.sh is not executable — gate would fail closed"
fi

# 2. The core invariant: consumer wired => producer wired.
if sentinel_wired; then
  pass "push-side gate marker sentinel is wired (markers are required)"

  if dispatches_gate; then
    pass "pre-commit dispatches the AI review gate (markers are produced)"
  else
    fail "DEADLOCK: push demands AIAD-Gate markers but pre-commit never produces them"
  fi
else
  pass "push-side sentinel is not wired — commit gate is not required to be wired"
fi

# 3. Pre-commit must review the staged index, never HEAD. Reviewing HEAD there
#    inspects the PREVIOUS commit, so a finding on it blocks every later commit —
#    including the one that fixes the finding.
if grep -qE '^\s*--staged\)' "$PROJECT_ROOT/scripts/ai_review.sh"; then
  pass "ai_review.sh supports --staged"
else
  fail "ai_review.sh has no --staged mode — pre-commit cannot review what it is committing"
fi

if grep -qE 'review_target=\(--staged\)' "$PROJECT_ROOT/scripts/hooks/aiad-commit-gate.sh"; then
  pass "commit gate reviews the staged index in pre-commit mode"
else
  fail "commit gate does not select --staged for pre-commit — it would review the previous commit"
fi

if grep -qE '"\$AI_REVIEW_SCRIPT" --commit HEAD' "$PROJECT_ROOT/scripts/hooks/aiad-commit-gate.sh"; then
  fail "commit gate still hard-codes --commit HEAD for every phase"
else
  pass "commit gate no longer hard-codes --commit HEAD"
fi

# 3b. Functional check: the --staged path must actually read the index. The greps
#     above would happily pass on a broken implementation that returns an empty
#     diff. A throwaway GIT_INDEX_FILE keeps the developer's real index untouched.
run_staged_probe() {
  local tmp_index blob probe_path
  tmp_index="$(mktemp -u)"
  probe_path="test/scripts/.staged_probe_$$"
  blob="$(printf 'staged probe %s\n' "$$" | git -C "$PROJECT_ROOT" hash-object -w --stdin 2>/dev/null)"

  [[ -n "$blob" ]] || return 1

  GIT_INDEX_FILE="$tmp_index" git -C "$PROJECT_ROOT" read-tree HEAD 2>/dev/null || return 1
  GIT_INDEX_FILE="$tmp_index" git -C "$PROJECT_ROOT" update-index --add \
    --cacheinfo "100644,$blob,$probe_path" 2>/dev/null || return 1

  GIT_INDEX_FILE="$tmp_index" "$PROJECT_ROOT/scripts/ai_review.sh" --staged --dry-run 2>&1
  local rc=$?
  rm -f "$tmp_index"
  return $rc
}

probe_out="$(run_staged_probe)"

if [[ -z "$probe_out" ]]; then
  fail "could not run the --staged probe at all"
else
  probe_size="$(printf '%s' "$probe_out" | sed -n 's/^Diff size: \([0-9]*\) characters$/\1/p' | head -1)"
  probe_files="$(printf '%s' "$probe_out" | sed -n 's/^Files:[[:space:]]*\([0-9]*\) changed$/\1/p' | head -1)"

  if [[ "${probe_size:-0}" -gt 0 ]]; then
    pass "--staged reads a real staged diff (${probe_size} chars)"
  else
    fail "--staged produced an empty diff for a seeded index — it is not reading the index"
  fi

  if [[ "${probe_files:-0}" == "1" ]]; then
    pass "--staged lists exactly the one seeded file"
  else
    fail "--staged reported '${probe_files:-none}' changed files, expected 1"
  fi

  # describe_subject must not leak a stale COMMIT_EDITMSG subject into the review.
  if printf '%s' "$probe_out" | grep -q 'Message: (staged changes;'; then
    pass "--staged reports no commit message instead of a stale one"
  else
    fail "--staged did not report the no-message placeholder; it may be reading COMMIT_EDITMSG"
  fi
fi

# 4. The gate must hand its per-attempt budget down to ai_review.sh.
#
# The two scripts each carry their own timeout. When the gate only wraps the run
# in an outer `timeout` and leaves ai_review.sh on its own default, the smaller
# of the two wins silently: every reviewer call is killed early, the review is
# reported as unreachable, and the gate blocks a commit nobody ever judged. That
# is what happened on 2026-07-28 with an outer 270s over an inner 120s.
GATE_SCRIPT="$PROJECT_ROOT/scripts/hooks/aiad-commit-gate.sh"

# Asserted by running the gate, not by grepping it. The first version of this
# check matched the source text and passed while the handoff was in fact broken:
# AI_REVIEW_TIMEOUT is readonly inside the gate, so a `VAR=… cmd` prefix aborted
# the assignment and the child kept its own default. Only the child's own report
# of its effective budget can tell the two situations apart.
# The gate captures the reviewer's output and prints only its own verdict, so
# the child's log file is where its side of the story survives.
budget_cache="$(mktemp -d)"
budget_probe="$(AI_REVIEW_PROVIDER=mock AI_REVIEW_MOCK_RESULT=pass \
  AI_REVIEW_CACHE_DIR="$budget_cache" \
  AIAD_GATE_AI_ATTEMPT_TIMEOUT=37 AI_REVIEW_MAX_ATTEMPTS=2 \
  timeout 120 "$GATE_SCRIPT" pre-commit 2>&1 || true)"

budget_line="$(grep -h 'Reviewer budget:' "$budget_cache/review.log" 2>/dev/null | tail -1)"
rm -rf "$budget_cache"

if [[ "$budget_line" == *"Reviewer budget: 37s per attempt"* ]]; then
  pass "gate's per-attempt budget reaches ai_review.sh (37s observed)"
elif [[ -n "$budget_line" ]]; then
  fail "gate set 37s but the reviewer ran on a different budget — ${budget_line#*INFO] }"
else
  fail "reviewer never reported its budget; the gate may not have reached ai_review.sh"
fi

if printf '%s' "$budget_probe" | grep -q 'readonly variable'; then
  fail "gate hit a readonly-variable error while handing budgets down"
else
  pass "budget handoff raises no readonly-variable error"
fi

# The outer budget has to cover every attempt, or a retry trips the gate's own
# timeout mid-flight and a formatting slip is reported as a TIMEOUT block.
gate_attempt="$(sed -n 's/^readonly AI_REVIEW_ATTEMPT_TIMEOUT="\${AIAD_GATE_AI_ATTEMPT_TIMEOUT:-\([0-9]*\)}"$/\1/p' "$GATE_SCRIPT" | head -1)"
gate_attempts="$(sed -n 's/^readonly AI_REVIEW_ATTEMPTS="\${AI_REVIEW_MAX_ATTEMPTS:-\([0-9]*\)}"$/\1/p' "$GATE_SCRIPT" | head -1)"

if [[ -z "$gate_attempt" || -z "$gate_attempts" ]]; then
  fail "could not read the gate's AI budget constants"
elif [[ "$gate_attempt" -lt 240 ]]; then
  # 212s was the measured cost of reviewing a real ~38 KB staged diff.
  fail "per-attempt budget ${gate_attempt}s is below a real review (~212s measured)"
else
  pass "per-attempt budget ${gate_attempt}s covers a real review"
fi

# 5. Every budget must be enforceable, not merely requested.
#
# `timeout` cannot enforce one here. It schedules SIGALRM, and in this hook chain
# that alarm never arrives: on 2026-07-28 a `timeout -k 15 600 claude -p` was
# still running after 45 minutes, while a TERM sent by hand killed the child
# instantly — the timer had simply never fired. `-k` does not help, because the
# follow-up KILL hangs off the same alarm. The same defect turned a 180s doctrine
# budget into a `mix check.precommit` that sat for half an hour.
#
# Long-running children must therefore go through the polling deadline helpers,
# which use sleep and kill -0 and depend on no signal being delivered.
naked_timeouts=0
for script in "$GATE_SCRIPT" "$PROJECT_ROOT/scripts/ai_review.sh"; do
  while IFS= read -r line; do
    naked_timeouts=$((naked_timeouts + 1))
    printf '     %s: %s\n' "${script#"$PROJECT_ROOT"/}" "${line:0:90}" >&2
    # Only `timeout` in command position counts: at the start of a line, or
    # after `$(`, `&&`, `||`, `;`. Prose mentioning the word ("a timeout is not
    # retried") and log strings that interpolate a budget ("(timeout ${N}s)")
    # both sit mid-string and are excluded, as are comment lines.
    #
    # The match runs against the line CONTENT — `grep -n` prepends `NNN:` only
    # to its output, so anchoring the search pattern on that prefix silently
    # matches nothing and the check passes for every input. The comment filter
    # below does run against the numbered output, and is anchored accordingly.
  done < <(grep -nE '^([[:space:]]*|.*(\$\(|&&|\|\||;)[[:space:]]*)timeout[[:space:]]+(-k[[:space:]]|[0-9]|"?\$)' "$script" |
    grep -vE '^[0-9]+:[[:space:]]*#')
done

if [[ "$naked_timeouts" -eq 0 ]]; then
  pass "no budget relies on timeout(1); deadlines are enforced by polling"
else
  fail "$naked_timeouts timeout(1) call(s) — its SIGALRM does not arrive in this hook chain"
fi

# And the helpers those call sites were replaced by must exist, or the check
# above passes simply because nothing enforces anything at all.
for pair in "$GATE_SCRIPT:_run_with_deadline" "$PROJECT_ROOT/scripts/ai_review.sh:run_with_deadline"; do
  helper_script="${pair%:*}"
  helper_name="${pair##*:}"

  if grep -qE "^${helper_name}\(\)" "$helper_script"; then
    pass "${helper_script##*/} defines ${helper_name}"
  else
    fail "${helper_script##*/} has no ${helper_name} — nothing enforces its budgets"
  fi
done

# 6. The dispatch must not be resurrected as a commented-out example only.
if grep -qE '^[[:space:]]*#[[:space:]]*bash[[:space:]]+\.githooks/pre-commit\.d/03-ai-review-gate' "$PRE_COMMIT" &&
  ! dispatches_gate; then
  fail "gate dispatch exists only as a comment — it is dormant"
fi

# 7. Gate-marker sentinel timing bug (root-fix regression).
#
# `_record_pass` in aiad-commit-gate.sh runs from the `pre-commit` phase,
# strictly BEFORE `git commit` creates the commit object being gated — `git
# rev-parse HEAD` at that point can only ever return the PARENT of that
# commit. A prior revision of this function wrote that parent SHA straight
# into `staged_for_commit` with no indication it was not the gated commit's
# own SHA, which forced the pre-push consumer onto a fuzzy time-window match
# (documented there as a "KNOWN APPROXIMATION") instead of an exact one.
#
# The fix: the producer now labels the pre-commit-time value honestly
# (`parent_at_gate_time`) and marks the field a consumer actually needs
# (`resulting_commit`) as `"pending"`; `post-commit-ai-review` — which runs
# AFTER the commit exists and therefore has the real SHA in hand — resolves
# that pending record in place. This section asserts each piece of that
# chain is present, without invoking real git hooks (fast, no side effects).
printf '\n== gate-marker sentinel timing (GC-2/GC-3) ==\n'

if grep -qE '"resulting_commit":"pending"' "$GATE_RUNNER"; then
  pass "commit gate writes resulting_commit as pending (never guesses the future SHA)"
else
  fail "commit gate no longer marks resulting_commit pending — may have regressed to writing a guessed SHA"
fi

if grep -qE '"parent_at_gate_time"' "$GATE_RUNNER"; then
  pass "commit gate labels the pre-commit-time SHA honestly (parent_at_gate_time)"
else
  fail "commit gate dropped the honest parent_at_gate_time label"
fi

POST_COMMIT_AI_REVIEW="$PROJECT_ROOT/.githooks/post-commit-ai-review"
if [[ -x "$POST_COMMIT_AI_REVIEW" ]]; then
  pass "post-commit-ai-review is executable (resolver can run)"
else
  fail "post-commit-ai-review is not executable — pending markers would never resolve"
fi

if grep -qE '^resolve_pending_marker\(\)' "$POST_COMMIT_AI_REVIEW"; then
  pass "post-commit-ai-review defines resolve_pending_marker"
else
  fail "post-commit-ai-review has no resolve_pending_marker — pending records stay pending forever"
fi

if grep -qE '^\s*resolve_pending_marker\s*$' "$POST_COMMIT_AI_REVIEW"; then
  pass "post-commit-ai-review actually calls resolve_pending_marker"
else
  fail "resolve_pending_marker is defined but never called"
fi

PRE_PUSH_MARKER_HOOK="$PROJECT_ROOT/.githooks/pre-push-aiad-gate-marker"
if grep -qE 'has_exact_ledger_marker' "$PRE_PUSH_MARKER_HOOK"; then
  pass "pre-push sentinel checks resulting_commit for an exact match before falling back to the time window"
else
  fail "pre-push sentinel has no exact-match path — still relies solely on the time-window approximation"
fi

# 7a2. Functional check: has_exact_ledger_marker must reject a short/abbreviated
#      SHA even when it is a substring prefix of a real ledger entry — a plain
#      `grep -F "\"resulting_commit\":\"${sha}\""` has no length anchor, so an
#      abbreviated SHA would substring-match a longer one that merely starts
#      with it, turning "exact proof" into a false pass (AI-review P1 finding).
run_exact_marker_probe() {
  local query_sha="$1" want_rc="$2"
  local tmp_ledger tmp_script
  tmp_ledger="$(mktemp)"
  tmp_script="$(mktemp)"

  printf '{"ts":"2026-01-01T00:00:00Z","type":"gate_passed","resulting_commit":"abc1234def000000000000000000000000000000","branch":"main"}\n' >> "$tmp_ledger"

  {
    printf '#!/usr/bin/env bash\nset -uo pipefail\nAUDIT_PASSED=%q\n' "$tmp_ledger"
    awk '/^has_exact_ledger_marker\(\) \{/{flag=1} flag{print} /^\}$/{if(flag){exit}}' "$PRE_PUSH_MARKER_HOOK"
    printf '\nhas_exact_ledger_marker %q\n' "$query_sha"
  } > "$tmp_script"

  bash "$tmp_script" >/dev/null 2>&1
  local rc=$?
  rm -f "$tmp_ledger" "$tmp_script"
  [[ "$rc" -eq "$want_rc" ]]
}

if run_exact_marker_probe "abc1234" 1; then
  pass "has_exact_ledger_marker rejects a short SHA that is a substring prefix of a real entry"
else
  fail "has_exact_ledger_marker accepted a short/abbreviated SHA as an exact match (false-pass risk)"
fi

if run_exact_marker_probe "abc1234def000000000000000000000000000000" 0; then
  pass "has_exact_ledger_marker accepts the genuine full 40-char SHA"
else
  fail "has_exact_ledger_marker rejected the correct full-length SHA"
fi

# 7a2b. AI-review P1 (round 4): the type-check grep and the resulting_commit
#       grep were two INDEPENDENT whole-file scans — a ledger with
#       "type":"gate_passed" on one line and "resulting_commit":"$sha" on a
#       DIFFERENT, unrelated line (never both true of the same JSON record)
#       must NOT satisfy has_exact_ledger_marker. Seed a ledger where the
#       target sha only ever appears on a line that carries some OTHER
#       type, plus a separate genuine gate_passed line for an unrelated sha
#       — this ledger is exactly what a corrupted/crafted/coincidental file
#       would look like, and the "genuine proof" claim only holds if this
#       case is rejected.
run_exact_marker_cross_line_probe() {
  # Both SHAs must be genuinely valid 40-char lowercase hex, or the
  # length/charset anchor added earlier in this same round of fixes
  # rejects them before the same-line logic under test is ever reached —
  # this exact mistake (a 38-char, non-hex placeholder string) shipped in
  # an earlier revision of this very probe and made it pass for the wrong
  # reason against BOTH the fixed and the pre-fix (mutated, independent
  # greps) implementation, silently testing nothing.
  local target_sha="ca9e700000000000000000000000000000000000"
  local other_sha="ab9e700000000000000000000000000000000000"
  local tmp_ledger tmp_script
  tmp_ledger="$(mktemp)"
  tmp_script="$(mktemp)"

  # Line 1: a real gate_passed record, but for a DIFFERENT sha.
  printf '{"ts":"2026-01-01T00:00:00Z","type":"gate_passed","resulting_commit":"%s","branch":"main"}\n' "$other_sha" >> "$tmp_ledger"
  # Line 2: the target sha appears, but attached to an unrelated record type
  # — this is the shape a same-line-unaware match would wrongly accept,
  # since "type":"gate_passed" (from line 1) and "resulting_commit":"target..."
  # (from line 2) both appear SOMEWHERE in the tailed window.
  printf '{"ts":"2026-01-01T00:00:01Z","type":"some_other_event","resulting_commit":"%s","branch":"main"}\n' "$target_sha" >> "$tmp_ledger"

  {
    printf '#!/usr/bin/env bash\nset -uo pipefail\nAUDIT_PASSED=%q\n' "$tmp_ledger"
    awk '/^has_exact_ledger_marker\(\) \{/{flag=1} flag{print} /^\}$/{if(flag){exit}}' "$PRE_PUSH_MARKER_HOOK"
    printf '\nhas_exact_ledger_marker %q\n' "$target_sha"
  } > "$tmp_script"

  bash "$tmp_script" >/dev/null 2>&1
  local rc=$?
  rm -f "$tmp_ledger" "$tmp_script"
  [[ "$rc" -eq 1 ]]
}

if run_exact_marker_cross_line_probe; then
  pass "has_exact_ledger_marker rejects type and resulting_commit matching on DIFFERENT lines"
else
  fail "has_exact_ledger_marker accepted a cross-line match — type and resulting_commit from unrelated records both satisfied it"
fi

# 7a3. TOCTOU coverage (AI-review P1, pre-push pass round 2): `git push` can
#      run in the window between the pre-commit gate writing "pending" and
#      post-commit-ai-review resolving it with the real SHA — e.g. a
#      scripted commit-then-push, or a slow post-commit AI review (this
#      repo's own gate economics measure that step at up to ~25 minutes).
#      The documented, intended behavior is graceful degradation: the exact
#      match finds nothing for a still-pending record and the caller
#      (is_marker_bearing) falls back to the old time-window heuristic —
#      never a false pass, never a hard failure. Assert that directly
#      against a ledger whose only record for this SHA is still "pending",
#      rather than only asserting it in a comment.
run_pending_marker_probe() {
  local tmp_ledger tmp_script
  tmp_ledger="$(mktemp)"
  tmp_script="$(mktemp)"

  # This commit's own pre-commit pass landed, but the post-commit resolver
  # has not run yet (or has not finished) — the record for OUR sha is
  # still "pending", same as the moment `git push` fires in the race.
  printf '{"ts":"2026-01-01T00:00:00Z","type":"gate_passed","parent_at_gate_time":"parent-sha","resulting_commit":"pending","branch":"main"}\n' >> "$tmp_ledger"

  {
    printf '#!/usr/bin/env bash\nset -uo pipefail\nAUDIT_PASSED=%q\n' "$tmp_ledger"
    awk '/^has_exact_ledger_marker\(\) \{/{flag=1} flag{print} /^\}$/{if(flag){exit}}' "$PRE_PUSH_MARKER_HOOK"
    printf '\nhas_exact_ledger_marker %q\n' "the-real-commit-sha-000000000000000000"
  } > "$tmp_script"

  bash "$tmp_script" >/dev/null 2>&1
  local rc=$?
  rm -f "$tmp_ledger" "$tmp_script"
  # Correct degraded behavior is "not found via exact match" (rc=1), NOT a
  # crash and NOT a false rc=0 — a still-"pending" record must never be
  # mistaken for proof that OUR sha specifically passed the gate.
  [[ "$rc" -eq 1 ]]
}

if run_pending_marker_probe; then
  pass "has_exact_ledger_marker degrades gracefully (no false match) when the record is still \"pending\" (commit-vs-push race)"
else
  fail "has_exact_ledger_marker mishandled a still-pending record — either crashed or false-matched under the commit-vs-push race"
fi

# 7b. Functional check: the resolver's own line-number arithmetic, exercised
#     against a REAL short ledger (<=50 lines) and a REAL long one (>50
#     lines) in an isolated temp file — this is the exact bug class that
#     shipped once already (tail-relative vs. absolute line number silently
#     underflowing to <=0 and aborting resolution on any short ledger, which
#     is the common case for a fresh or just-rotated ledger).
run_resolver_probe() {
  local total_lines="$1" pending_at="$2"
  local tmp_ledger tmp_script
  tmp_ledger="$(mktemp)"
  tmp_script="$(mktemp)"

  # The resolver only resolves records inside a 10-minute freshness window
  # (same budget has_marker uses) — a fixed past timestamp would make every
  # candidate stale and the resolver would correctly no-op, which this probe
  # must not mistake for a bug. Use "now" so the pending record is always
  # inside the window regardless of when the test suite runs.
  local now_ts
  now_ts="$(date -u +%FT%TZ)"

  local i
  for ((i = 1; i <= total_lines; i++)); do
    if [[ "$i" -eq "$pending_at" ]]; then
      printf '{"ts":"%s","type":"gate_passed","parent_at_gate_time":"parent-sha","resulting_commit":"pending","branch":"main"}\n' "$now_ts" >> "$tmp_ledger"
    else
      printf '{"ts":"2026-01-01T00:00:00Z","type":"gate_passed","resulting_commit":"resolved-%d","branch":"main"}\n' "$i" >> "$tmp_ledger"
    fi
  done

  # Extract just the resolver function body and drive it standalone against
  # the temp ledger — no real git commit or hook invocation needed.
  {
    printf '#!/usr/bin/env bash\nset -uo pipefail\nAUDIT_PASSED=%q\ncommit_sha=%q\n' "$tmp_ledger" "resolved-target-sha"
    # resolve_pending_marker now depends on the _gate_marker_lock_* helpers
    # and $_GATE_MARKER_LOCK (AI-review P1: TOCTOU + lost-update fix) —
    # extract that whole block too, not just the function body, or the
    # probe fails with "command not found" the moment resolve_pending_marker
    # calls _gate_marker_lock_acquire.
    awk '/^_GATE_MARKER_LOCK=/{flag=1} /^resolve_pending_marker\(\) \{/{infn=1} flag{print} infn && /^\}$/{exit}' "$POST_COMMIT_AI_REVIEW"
    printf '\nresolve_pending_marker\n'
  } > "$tmp_script"

  bash "$tmp_script" >/dev/null 2>&1
  local rc=$?
  local result
  result="$(cat "$tmp_ledger")"
  rm -f "$tmp_ledger" "$tmp_script"
  [[ $rc -eq 0 ]] || return 1
  printf '%s' "$result" | grep -qF '"resulting_commit":"resolved-target-sha"'
}

if run_resolver_probe 1 1; then
  pass "resolver resolves the pending line on a 1-line ledger (short-file line-number math)"
else
  fail "resolver failed to resolve a pending line on a short (1-line) ledger"
fi

if run_resolver_probe 61 56; then
  pass "resolver resolves the pending line on a 61-line ledger (windowed line-number math)"
else
  fail "resolver failed to resolve a pending line on a long (61-line) ledger"
fi

# 7c. Ambiguity is a documented, deliberate no-op — but it must not be a
#     SILENT one (AI-review P1 finding: two commits landing back-to-back
#     inside the same freshness window left both pending forever with
#     nothing in the output to say so). Two fresh pending candidates must
#     leave BOTH records untouched AND print a diagnostic to stderr.
run_ambiguous_resolver_probe() {
  local tmp_ledger tmp_script
  tmp_ledger="$(mktemp)"
  tmp_script="$(mktemp)"
  local now_ts
  now_ts="$(date -u +%FT%TZ)"

  printf '{"ts":"%s","type":"gate_passed","resulting_commit":"pending","branch":"main"}\n' "$now_ts" >> "$tmp_ledger"
  printf '{"ts":"%s","type":"gate_passed","resulting_commit":"pending","branch":"main"}\n' "$now_ts" >> "$tmp_ledger"

  {
    printf '#!/usr/bin/env bash\nset -uo pipefail\nAUDIT_PASSED=%q\ncommit_sha=%q\n' "$tmp_ledger" "resolved-target-sha"
    # resolve_pending_marker now depends on the _gate_marker_lock_* helpers
    # and $_GATE_MARKER_LOCK (AI-review P1: TOCTOU + lost-update fix) —
    # extract that whole block too, not just the function body, or the
    # probe fails with "command not found" the moment resolve_pending_marker
    # calls _gate_marker_lock_acquire.
    awk '/^_GATE_MARKER_LOCK=/{flag=1} /^resolve_pending_marker\(\) \{/{infn=1} flag{print} infn && /^\}$/{exit}' "$POST_COMMIT_AI_REVIEW"
    printf '\nresolve_pending_marker\n'
  } > "$tmp_script"

  local stderr_out
  stderr_out="$(bash "$tmp_script" 2>&1 1>/dev/null)"
  local result
  result="$(cat "$tmp_ledger")"
  rm -f "$tmp_ledger" "$tmp_script"

  # Both lines must remain "pending" (no guessed resolution)...
  [[ "$(printf '%s' "$result" | grep -cF '"resulting_commit":"pending"')" -eq 2 ]] || return 1
  # ...and the ambiguity must be visible on stderr, not swallowed.
  printf '%s' "$stderr_out" | grep -qi 'pending'
}

if run_ambiguous_resolver_probe; then
  pass "resolver leaves both records pending AND logs the ambiguity when 2 fresh candidates exist"
else
  fail "resolver's multi-pending no-op is silent or resolved something it shouldn't have"
fi

# 7d. Concurrency: the mkdir-based lock (AI-review P1, pre-push pass round
#     3) must genuinely serialize concurrent resolve_pending_marker calls,
#     not just exist as inert code. This is a narrower claim than "no lost
#     update": extensive manual probing (documented in the commit message)
#     found the resolver's own final write step (`awk ... "$AUDIT_PASSED" >
#     "$tmp"`) re-reads the ledger fresh at write time, so a plain append
#     landing between a resolver's read and its `mv` is NOT silently
#     discarded in THIS implementation even without any lock — the awk pass
#     picks it up naturally, verified by trying and failing to reproduce a
#     dropped line across several deliberately adversarial timing
#     constructions. What the lock actually closes is narrower: the TOCTOU
#     on `target_lineno`, computed from a `tail`/`wc -l` pair taken at
#     slightly different times, which — without serialization — could
#     compute a stale line number for a genuinely concurrent second
#     resolver (the existing content recheck before writing already turns
#     that into a safe no-op rather than a wrong edit, covered above). What
#     is verified here is narrower still, and directly testable: that the
#     lock provides real mutual exclusion, measured from actual wall-clock
#     timestamps, not merely present as code that might or might not do
#     anything.
run_lock_mutual_exclusion_probe() {
  local resolver_block
  resolver_block="$(awk '/^_GATE_MARKER_LOCK=/{flag=1} /^resolve_pending_marker\(\) \{/{infn=1} flag{print} infn && /^\}$/{exit}' "$POST_COMMIT_AI_REVIEW")"

  # NOTE: the search pattern must go through a variable first — a literal
  # `{` written directly inside `${var/pattern/repl}` undergoes bash's
  # brace-expansion pass before the parameter expansion runs and silently
  # fails to match (confirmed in isolation: `${v/foo() {/X}` never matches
  # even when the line is byte-identical, `${v/$pat/X}` with pat='foo() {'
  # set first works correctly). An earlier revision of this probe had this
  # exact bug — the injected instrumentation silently never ran, and the
  # probe passed 100% of the time regardless of whether the lock was
  # present, which defeats the entire point of a regression test.
  local tmp_ledger timing_log
  tmp_ledger="$(mktemp)"
  timing_log="$(mktemp)"
  local timing_log_q
  timing_log_q="$(printf '%q' "$timing_log")"

  # Injected AFTER `trap _gate_marker_lock_release RETURN`, not at the
  # function's opening brace: the lock is acquired by the line immediately
  # before the trap, so instrumenting from the very top of the function
  # measures the time BEFORE the lock is even taken, not the critical
  # section it protects — that was a real bug in an earlier revision of
  # this probe (confirmed: with it, all 3 workers' "enter" events landed
  # within 5ms of each other even against the genuinely-fixed hook, because
  # nothing about the instrumentation point was actually gated by the
  # lock). Anchoring on the trap line is deliberately more coupled to the
  # implementation than the opening-brace anchor used elsewhere in this
  # file, but there is no lock-independent anchor available: the whole
  # point is to measure time spent HOLDING the lock, which by definition
  # requires anchoring to a point after it is acquired.
  #
  # Built line-by-line via mapfile + an array, NOT via `${var/pattern/repl}`
  # string substitution: an earlier revision used substitution with the
  # replacement text embedding single-quoted printf format strings, and for
  # reasons not fully root-caused (isolated reproductions of the same
  # substitution in a standalone script preserved the quotes correctly; the
  # identical text inside this actual function silently lost them every
  # time, observed directly via `bash -x`), the injected printf calls ended
  # up unquoted (`printf %s enter %s\n ...` instead of `printf '%s enter
  # %s\n' ...`), which changes printf's argument parsing enough that the
  # timing log stayed empty and the probe passed unconditionally — the
  # exact "test that can never fail" trap this suite's own commit history
  # (see the file's header) is written to guard against. Array-based
  # insertion below avoids the whole class of shell requoting entirely: no
  # string is re-parsed by bash as it moves from source to generated file.
  # Matched with a leading-whitespace-tolerant glob, not exact equality: the
  # real line inside the function body is indented ("  trap ... RETURN"),
  # not bare — an earlier revision compared against the unindented literal
  # and the comparison silently never matched anything, which is exactly
  # the same "test that can never fail" failure mode this whole probe
  # exists to avoid, just relocated one step earlier (anchor_found stuck at
  # 0 instead of the injected printf calls losing their quotes).
  local anchor='trap _gate_marker_lock_release RETURN'
  local anchor_found=0
  local instrumented_lines=()
  local line
  while IFS= read -r line; do
    instrumented_lines+=("$line")
    if [[ "$line" == *"$anchor" ]]; then
      anchor_found=1
      instrumented_lines+=("printf '%s enter %s\\n' \"\$(date +%s.%N)\" \"\$commit_sha\" >> $timing_log_q")
      instrumented_lines+=("sleep 0.1")
      instrumented_lines+=("printf '%s exit  %s\\n' \"\$(date +%s.%N)\" \"\$commit_sha\" >> $timing_log_q")
    fi
  done <<< "$resolver_block"
  # If the anchor line is gone (lock removed or refactored away in some
  # future edit), nothing above ever appended the instrumentation lines —
  # fail loudly here instead of running a probe that can no longer measure
  # anything real.
  if [[ "$anchor_found" -ne 1 ]]; then
    rm -f "$tmp_ledger" "$timing_log"
    return 1
  fi

  local pids=() i
  for i in 1 2 3; do
    local tmp_script sha
    tmp_script="$(mktemp)"
    sha="sha-resolver-${i}-0000000000000000000000000000000"
    {
      printf '#!/usr/bin/env bash\nset -uo pipefail\nAUDIT_PASSED=%q\ncommit_sha=%q\n' "$tmp_ledger" "$sha"
      printf '%s\n' "${instrumented_lines[@]}"
      printf 'resolve_pending_marker\n'
    } > "$tmp_script"
    ( bash "$tmp_script" >/dev/null 2>&1; rm -f "$tmp_script" ) &
    pids+=("$!")
  done
  wait "${pids[@]}" 2>/dev/null

  local enter_count exit_count
  enter_count="$(grep -c ' enter ' "$timing_log")"
  exit_count="$(grep -c ' exit  ' "$timing_log")"

  # All 3 must have actually run (sanity — a crash would undercount both).
  if [[ "$enter_count" -ne 3 || "$exit_count" -ne 3 ]]; then
    rm -f "$tmp_ledger" "$timing_log"
    return 1
  fi

  # Mutual exclusion, checked directly from the timing log: sort all
  # enter/exit events by timestamp and walk them — a second "enter" must
  # never appear before the preceding "enter"'s matching "exit". That is
  # exactly what "no two critical sections overlap" means, verified from
  # real wall-clock timestamps rather than assumed from launch order.
  local verdict
  verdict="$(python3 -c "
events = []
with open('$timing_log') as f:
    for line in f:
        ts, kind, sha = line.split()
        events.append((float(ts), kind, sha))
events.sort()
inside = False
for ts, kind, sha in events:
    if kind == 'enter':
        if inside:
            print('OVERLAP')
            raise SystemExit
        inside = True
    else:
        inside = False
print('OK')
" 2>/dev/null)"
  rm -f "$tmp_ledger" "$timing_log"
  [[ "$verdict" == "OK" ]]
}

if run_lock_mutual_exclusion_probe; then
  pass "gate-marker lock provides real mutual exclusion across concurrent resolver calls"
else
  fail "gate-marker lock failed to serialize concurrent resolver calls (overlap detected or crash)"
fi

printf '\n'
if [[ "$failures" -eq 0 ]]; then
  printf '✅ commit gate wiring: all checks passed\n\n'
  exit 0
fi

printf '❌ commit gate wiring: %d check(s) failed\n\n' "$failures"
exit 1
