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

# 7. Gate-pass records: staged at pre-commit, promoted at post-commit (#2099).
#
# `_record_pass` in aiad-commit-gate.sh runs in the pre-commit phase, before
# the commit exists and before commit-msg can still refuse it. It stages the
# pass in this worktree's `git rev-parse --git-path aiad/gate-pending.jsonl`
# with `"resulting_commit":"pending"`; post-commit-ai-review promotes the record
# whose tree and parent bind to the new commit into the tracked ledger; the
# pre-push sentinel accepts an exact ledger row, a tree+parent-bound record
# (ledger or staged), or, for pre-GC-2 rows only, the old time window.
# This section asserts the wiring between the three files, and 7c drives the
# real post-commit-ai-review against hand-written staged records.
printf '\n== gate-pass records: staged, promoted, tree-bound (#2099) ==\n'

POST_COMMIT_AI_REVIEW="$PROJECT_ROOT/.githooks/post-commit-ai-review"
PRE_PUSH_MARKER_HOOK="$PROJECT_ROOT/.githooks/pre-push-aiad-gate-marker"

if grep -qE '^    resulting="pending"$' "$GATE_RUNNER"; then
  pass "commit gate marks a pre-commit pass pending (never guesses the future SHA)"
else
  fail "commit gate no longer marks a pre-commit pass pending"
fi

if grep -qE '"parent_at_gate_time"' "$GATE_RUNNER"; then
  pass "commit gate labels the pre-commit-time SHA honestly (parent_at_gate_time)"
else
  fail "commit gate dropped the honest parent_at_gate_time label"
fi

# The three files must name the same staged-pass file, or the producer writes
# where neither consumer looks and every push blocks.
for f in "$GATE_RUNNER" "$POST_COMMIT_AI_REVIEW" "$PRE_PUSH_MARKER_HOOK"; do
  if grep -qF -- '--git-path aiad/gate-pending.jsonl' "$f"; then
    pass "${f#"$PROJECT_ROOT"/} resolves the staged-pass file via --git-path aiad/gate-pending.jsonl"
  else
    fail "${f#"$PROJECT_ROOT"/} does not use --git-path aiad/gate-pending.jsonl — producer and consumers disagree"
  fi
done

if [[ -x "$POST_COMMIT_AI_REVIEW" ]]; then
  pass "post-commit-ai-review is executable (promotion can run)"
else
  fail "post-commit-ai-review is not executable — staged passes would never be promoted"
fi

# Promotion only happens if the post-commit dispatcher still runs the hook.
# A broken dispatch fails late: pushes keep passing through staged records
# until they age out, then every older unpushed commit blocks at once.
POST_COMMIT_DISPATCH="$PROJECT_ROOT/.githooks/post-commit"
if grep -qF 'AI_REVIEW_HOOK="$(dirname "$0")/post-commit-ai-review"' "$POST_COMMIT_DISPATCH" \
  && grep -qE '^[[:space:]]+"\$AI_REVIEW_HOOK" \|\| \{' "$POST_COMMIT_DISPATCH"; then
  pass ".githooks/post-commit dispatches post-commit-ai-review"
else
  fail ".githooks/post-commit no longer runs post-commit-ai-review — no pass would be promoted"
fi

for fn in promote_gate_record sweep_pending; do
  if grep -qE "^${fn}\(\) \{" "$POST_COMMIT_AI_REVIEW"; then
    pass "post-commit-ai-review defines ${fn}"
  else
    fail "post-commit-ai-review has no ${fn}"
  fi
done

# The sweep is unconditional: it must run before the merge and empty-commit
# early exits, not only when a record is promoted.
sweep_line="$(grep -nE '^if ! sweep_pending; then' "$POST_COMMIT_AI_REVIEW" | head -1 | cut -d: -f1)"
merge_line="$(grep -nE 'is a merge: pre-commit never gates a merge' "$POST_COMMIT_AI_REVIEW" | head -1 | cut -d: -f1)"
promote_line="$(grep -nE '^promote_gate_record "\$commit_tree"' "$POST_COMMIT_AI_REVIEW" | head -1 | cut -d: -f1)"
if [[ -n "$sweep_line" && -n "$merge_line" && -n "$promote_line" ]] \
  && (( sweep_line < merge_line && merge_line < promote_line )); then
  pass "post-commit sweeps staged passes before any early exit, then promotes"
else
  fail "post-commit sweep/promote order broken (sweep=${sweep_line:-none} merge=${merge_line:-none} promote=${promote_line:-none})"
fi

if grep -qE 'resolve_pending_marker|mv [^|]*"\$AUDIT_PASSED"' "$POST_COMMIT_AI_REVIEW"; then
  fail "post-commit-ai-review still rewrites the tracked ledger in place"
else
  pass "post-commit-ai-review only appends to the tracked ledger"
fi

ttl_post="$(sed -n 's/^readonly PENDING_TTL_S=\([0-9]*\)$/\1/p' "$POST_COMMIT_AI_REVIEW")"
ttl_push="$(sed -n 's/^readonly PENDING_TTL_S=\([0-9]*\)$/\1/p' "$PRE_PUSH_MARKER_HOOK")"
if [[ -n "$ttl_post" && "$ttl_post" == "$ttl_push" ]]; then
  pass "staged-pass TTL is the same constant in post-commit and pre-push (${ttl_post}s)"
else
  fail "staged-pass TTL differs: post-commit='${ttl_post:-unset}' pre-push='${ttl_push:-unset}'"
fi

# The record helpers are copied into both hooks (not sourced: push-gate suites
# copy the sentinel alone into sandboxes). A drift between the copies would make
# post-commit promote what pre-push refuses, or the reverse.
extract_fn() { # <file> <name>
  awk -v n="$2" '$0 ~ "^"n"\\(\\) \\{" {f=1} f {print} f && /^\}$/ {exit}' "$1"
}
for fn in _gate_field _gate_epoch _gate_staged_fresh _gate_commit_parent \
  _gate_commit_directly_gated _gate_commit_accounted _gate_parent_binds _gate_record_binds \
  _gate_file_binds; do
  a="$(extract_fn "$POST_COMMIT_AI_REVIEW" "$fn")"
  b="$(extract_fn "$PRE_PUSH_MARKER_HOOK" "$fn")"
  if [[ -n "$a" && "$a" == "$b" ]]; then
    pass "$fn is byte-identical in post-commit and pre-push"
  else
    fail "$fn differs between post-commit-ai-review and pre-push-aiad-gate-marker (or is missing)"
  fi
done

if grep -qE 'has_exact_ledger_marker' "$PRE_PUSH_MARKER_HOOK"; then
  pass "pre-push sentinel checks resulting_commit for an exact match first"
else
  fail "pre-push sentinel has no exact-match path"
fi

if awk '/^is_marker_bearing\(\) \{/{f=1} f{print} f && /^\}$/{exit}' "$PRE_PUSH_MARKER_HOOK" \
  | grep -qE '^  has_tree_bound_marker "\$sha" && return 0$'; then
  pass "pre-push sentinel consults tree-bound records"
else
  fail "is_marker_bearing does not call has_tree_bound_marker — pending rows from before #2099 would be unpushable"
fi

# 7a1. The time window is for pre-GC-2 rows only. A row that carries
#      resulting_commit ("pending" included) must not match by time: that is how
#      an abandoned attempt authorised an unrelated commit. Driven against this
#      repository's HEAD so `git show -s --format=%ct` has a real commit.
run_time_window_probe() { # <row-kind: legacy|pending> -> rc of has_ledger_marker
  local kind="$1" tmp_ledger tmp_script head_sha head_ct ts
  head_sha="$(git -C "$PROJECT_ROOT" rev-parse HEAD)"
  head_ct="$(git -C "$PROJECT_ROOT" show -s --format=%ct HEAD)"
  ts="$(date -u -r "$head_ct" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$head_ct" +%Y-%m-%dT%H:%M:%SZ)"
  tmp_ledger="$(mktemp)"
  tmp_script="$(mktemp)"
  if [[ "$kind" == "legacy" ]]; then
    printf '{"ts":"%s","type":"gate_passed","staged_for_commit":"x","branch":"main"}\n' "$ts" > "$tmp_ledger"
  else
    printf '{"ts":"%s","type":"gate_passed","parent_at_gate_time":"x","resulting_commit":"pending","branch":"main"}\n' "$ts" > "$tmp_ledger"
  fi
  {
    printf '#!/usr/bin/env bash\nset -uo pipefail\nAUDIT_PASSED=%q\nWINDOW_S=1800\n' "$tmp_ledger"
    awk '/^has_ledger_marker\(\) \{/{flag=1} flag{print} /^\}$/{if(flag){exit}}' "$PRE_PUSH_MARKER_HOOK"
    printf '\nhas_ledger_marker %q\n' "$head_sha"
  } > "$tmp_script"
  (cd "$PROJECT_ROOT" && bash "$tmp_script" >/dev/null 2>&1)
  local rc=$?
  rm -f "$tmp_ledger" "$tmp_script"
  return "$rc"
}

if run_time_window_probe legacy; then
  pass "a pre-GC-2 row (no resulting_commit) still matches by time"
else
  fail "the legacy time window stopped matching pre-GC-2 rows"
fi
if run_time_window_probe pending; then
  fail "a pending row matched by time alone — an abandoned attempt can authorise any commit (#2099)"
else
  pass "a pending row is never matched by time alone"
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
#       must NOT satisfy has_exact_ledger_marker.
run_exact_marker_cross_line_probe() {
  # Both SHAs must be genuinely valid 40-char lowercase hex, or the
  # length/charset anchor rejects them before the same-line logic under test
  # is ever reached, and the probe passes for the wrong reason.
  local target_sha="ca9e700000000000000000000000000000000000"
  local other_sha="ab9e700000000000000000000000000000000000"
  local tmp_ledger tmp_script
  tmp_ledger="$(mktemp)"
  tmp_script="$(mktemp)"

  # Line 1: a real gate_passed record, but for a DIFFERENT sha.
  printf '{"ts":"2026-01-01T00:00:00Z","type":"gate_passed","resulting_commit":"%s","branch":"main"}\n' "$other_sha" >> "$tmp_ledger"
  # Line 2: the target sha appears, but attached to an unrelated record type.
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

# 7a3. Commit-vs-push race: `git push` can run before post-commit promoted the
#      record (or after a promotion that could not take the lock). The exact
#      path must find nothing for a still-"pending" record, never a false
#      match; is_marker_bearing then matches the staged record by tree and
#      parent (has_tree_bound_marker).
run_pending_marker_probe() {
  # A valid 40-hex sha, so the probe passes the length guard and reaches the
  # ledger scan (a malformed sha returns 1 before reading anything, and the
  # probe would pass whatever the scan does). The pending row carries the sha
  # in a non-resulting_commit field, which a loose matcher would accept.
  local sha="eeee000000000000000000000000000000000001" tmp_ledger tmp_script
  tmp_ledger="$(mktemp)"
  tmp_script="$(mktemp)"

  printf '{"ts":"2026-01-01T00:00:00Z","type":"gate_passed","parent_at_gate_time":"%s","resulting_commit":"pending","branch":"main"}\n' "$sha" >> "$tmp_ledger"

  {
    printf '#!/usr/bin/env bash\nset -uo pipefail\nAUDIT_PASSED=%q\n' "$tmp_ledger"
    awk '/^has_exact_ledger_marker\(\) \{/{flag=1} flag{print} /^\}$/{if(flag){exit}}' "$PRE_PUSH_MARKER_HOOK"
    printf '\nhas_exact_ledger_marker %q\n' "$sha"
  } > "$tmp_script"

  bash "$tmp_script" >/dev/null 2>&1
  local rc=$?
  rm -f "$tmp_ledger" "$tmp_script"
  [[ "$rc" -eq 1 ]]
}

if run_pending_marker_probe; then
  pass "has_exact_ledger_marker never treats a still-pending record as an exact match"
else
  fail "has_exact_ledger_marker mishandled a still-pending record — either crashed or false-matched"
fi

# 7c. Promotion, sweep, breach and the skip outcomes, driven through the REAL
#     post-commit-ai-review in a throwaway repo (plumbing commits, no hooks,
#     no mix). Staged records are written by hand in the producer's format.
PC_REPO="$(mktemp -d -t gate-promote.XXXXXX)"
pc_git() { env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE git -C "$PC_REPO" "$@"; }
pc_iso() { # <seconds ago>
  local e=$(( $(date -u +%s) - $1 ))
  date -u -r "$e" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$e" +%Y-%m-%dT%H:%M:%SZ
}
pc_rec() { # <ts> <parent> <tree>
  printf '{"ts":"%s","type":"gate_passed","parent_at_gate_time":"%s","resulting_commit":"pending","staged_for_commit":"%s","branch":"main","user":"t","hostname":"h","diff_sha":"","tree_sha":"%s"}\n' \
    "$1" "$2" "$2" "$3"
}
pc_commit() { # <file> <content> -> new HEAD sha (plumbing, no hooks)
  local tree parent sha
  printf '%s\n' "$2" > "$PC_REPO/$1"
  pc_git add "$1"
  tree="$(pc_git write-tree)"
  parent="$(pc_git rev-parse HEAD)"
  sha="$(printf 'c\n' | pc_git commit-tree "$tree" -p "$parent")"
  pc_git update-ref HEAD "$sha"
  printf '%s' "$sha"
}
pc_run() { (cd "$PC_REPO" && env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE \
  "$POST_COMMIT_AI_REVIEW") > "$PC_REPO.log" 2>&1; }
pc_git init -q -b main
pc_git config user.email t@example.invalid
pc_git config user.name t
printf 'base\n' > "$PC_REPO/a.txt"; pc_git add a.txt
pc_git update-ref HEAD "$(printf 'base\n' | pc_git commit-tree "$(pc_git write-tree)")"
PC_STAGED="$(pc_git rev-parse --path-format=absolute --git-path aiad/gate-pending.jsonl)"
PC_LEDGER="$PC_REPO/.aiad/audit/commit-gate-passed.jsonl"
PC_BREACH="$PC_REPO/.aiad/audit/enforcement-breach.jsonl"
mkdir -p "$(dirname "$PC_STAGED")" "$PC_REPO/.aiad/audit"
pc_count() { if [[ -f "$1" ]]; then grep -c . "$1"; else echo 0; fi; }

pc_base="$(pc_git rev-parse HEAD)"
pc_x="$(pc_commit a.txt one)"
{
  pc_rec "$(pc_iso 691200)" "$pc_base" 1111111111111111111111111111111111111111
  pc_rec "$(pc_iso 60)" "$pc_base" 2222222222222222222222222222222222222222
  pc_rec "$(pc_iso 30)" "$pc_base" "$(pc_git rev-parse "${pc_x}^{tree}")"
} > "$PC_STAGED"
pc_run
if [[ "$(pc_count "$PC_LEDGER")" == "1" ]] \
  && grep -qF "\"resulting_commit\":\"$pc_x\"" "$PC_LEDGER" \
  && ! grep -qF "$(pc_git rev-parse "${pc_x}^{tree}")" "$PC_STAGED" \
  && [[ "$(pc_count "$PC_BREACH")" == "0" ]]; then
  pass "post-commit promotes the bound staged record into the ledger as HEAD and unstages it"
else
  fail "promotion of a bound staged record failed: $(cat "$PC_REPO.log")"
fi
if ! grep -q 1111111111111111111111111111111111111111 "$PC_STAGED" \
  && grep -q 2222222222222222222222222222222222222222 "$PC_STAGED"; then
  pass "post-commit sweeps the expired staged record and keeps an unexpired one"
else
  fail "TTL sweep wrong: $(cat "$PC_STAGED")"
fi

pc_y="$(pc_commit a.txt two)"
pc_run
if [[ "$(pc_count "$PC_BREACH")" == "1" ]] && grep -qF "\"commit\":\"$pc_y\"" "$PC_BREACH"; then
  pass "a commit no record binds to is recorded as a breach"
else
  fail "an ungated commit was not recorded as a breach: $(cat "$PC_REPO.log")"
fi

pc_e="$(printf 'empty\n' | pc_git commit-tree "$(pc_git rev-parse 'HEAD^{tree}')" -p "$pc_y")"
pc_git update-ref HEAD "$pc_e"
pc_b0="$(pc_count "$PC_BREACH")"
pc_run
[[ "$(pc_count "$PC_BREACH")" == "$pc_b0" ]] \
  && pass "an empty commit is not a breach" || fail "an empty commit was recorded as a breach"

# Amend of the empty commit with content: the record's parent is the empty
# commit, the new commit keeps the empty commit's parent.
printf 'amended\n' > "$PC_REPO/b.txt"; pc_git add b.txt
pc_t="$(pc_git write-tree)"
pc_rec "$(pc_iso 10)" "$pc_e" "$pc_t" >> "$PC_STAGED"
pc_a="$(printf 'amend\n' | pc_git commit-tree "$pc_t" -p "$pc_y")"
pc_git update-ref HEAD "$pc_a"
pc_b0="$(pc_count "$PC_BREACH")"
pc_run
if [[ "$(pc_count "$PC_BREACH")" == "$pc_b0" ]] && grep -qF "\"resulting_commit\":\"$pc_a\"" "$PC_LEDGER"; then
  pass "an amend of an empty commit binds through the amend rule and is promoted"
else
  fail "an amend of an empty commit was not promoted: $(cat "$PC_REPO.log")"
fi

pc_z="$(pc_commit a.txt three)"
pc_rec "$(pc_iso 10)" "$pc_a" "$(pc_git rev-parse "${pc_z}^{tree}")" >> "$PC_STAGED"
mkdir -p "${PC_STAGED}.lock"
pc_b0="$(pc_count "$PC_BREACH")"
pc_run
rmdir "${PC_STAGED}.lock"
if [[ "$(pc_count "$PC_BREACH")" == "$pc_b0" ]] && ! grep -qF "$pc_z" "$PC_LEDGER" \
  && grep -qF "$(pc_git rev-parse "${pc_z}^{tree}")" "$PC_STAGED" && grep -q deferred "$PC_REPO.log"; then
  pass "a held lock defers promotion: no breach, the record stays staged"
else
  fail "a lock timeout was handled as something else: $(cat "$PC_REPO.log")"
fi
# Amend shape over an UNGATED commit: the delta's pass must not vouch for it.
pc_u="$(pc_commit a.txt ungated)"
printf 'd\n' > "$PC_REPO/d.txt"; pc_git add d.txt; pc_t="$(pc_git write-tree)"
pc_rec "$(pc_iso 10)" "$pc_u" "$pc_t" >> "$PC_STAGED"
pc_git update-ref HEAD "$(printf 'x\n' | pc_git commit-tree "$pc_t" -p "${pc_u}^")"
pc_b0="$(pc_count "$PC_BREACH")"
pc_run
[[ "$(pc_count "$PC_BREACH")" == "$((pc_b0 + 1))" ]] \
  && pass "an amend-shaped commit over an ungated commit is a breach" \
  || fail "a reviewed delta vouched for an ungated amended commit: $(cat "$PC_REPO.log")"

# Override label "<parent>-override" binds like the parent; a merge is no breach.
pc_p="$(pc_git rev-parse HEAD)"
pc_o="$(pc_commit a.txt override)"
pc_rec "$(pc_iso 10)" "${pc_p}-override" "$(pc_git rev-parse "${pc_o}^{tree}")" >> "$PC_STAGED"
pc_b0="$(pc_count "$PC_BREACH")"
pc_run
[[ "$(pc_count "$PC_BREACH")" == "$pc_b0" ]] && grep -qF "\"resulting_commit\":\"$pc_o\"" "$PC_LEDGER" \
  && pass "an override-labelled record binds and is promoted" \
  || fail "an override-labelled record did not bind: $(cat "$PC_REPO.log")"
pc_m="$(printf 'm\n' | pc_git commit-tree "$(pc_git rev-parse 'HEAD^{tree}')" -p "$pc_o" -p "$pc_base")"
pc_git update-ref HEAD "$pc_m"
pc_run
[[ "$(pc_count "$PC_BREACH")" == "$pc_b0" ]] && pass "a merge commit is not a breach at post-commit" \
  || fail "a merge was recorded as a breach"

# HEAD-reviewed mode (`mix aiad.commit_gate --phase pre-push`) on the merge:
# the row names it, with a parent label that binds to no commit. Then the
# fail-closed write: an unwritable staged file blocks a pre-commit pass (13).
mkdir -p "$PC_REPO/scripts"
printf '#!/usr/bin/env bash\n[ "${1:-}" = --print-model ] && echo stub\nexit 0\n' > "$PC_REPO/scripts/ai_review.sh"
chmod +x "$PC_REPO/scripts/ai_review.sh"
pc_gate() { (cd "$PC_REPO" && env -u GIT_DIR -u GIT_INDEX_FILE -u GIT_WORK_TREE \
  AIAD_REVIEW_HMAC_KEY_FILE="$PC_REPO.key" AIAD_GATE_DOCTRINE=skip "$GATE_RUNNER" "$1") \
  > "$PC_REPO.log" 2>&1; }
if pc_gate pre-push && tail -1 "$PC_LEDGER" | grep -qF "\"resulting_commit\":\"$pc_m\"" \
  && tail -1 "$PC_LEDGER" | grep -qF '"parent_at_gate_time":"merge-commit"'; then
  pass "a HEAD-reviewed pass on a merge names it with an unbindable parent label"
else
  fail "HEAD-reviewed merge row wrong: $(tail -1 "$PC_LEDGER") $(tail -3 "$PC_REPO.log")"
fi
printf 'w\n' > "$PC_REPO/w.txt"; pc_git add w.txt
mv "$PC_STAGED" "$PC_STAGED.bak"; mkdir "$PC_STAGED"
pc_rc=0; pc_gate pre-commit || pc_rc=$?
rmdir "$PC_STAGED"; mv "$PC_STAGED.bak" "$PC_STAGED"
[[ "$pc_rc" == "13" ]] && grep -q 'could not be written' "$PC_REPO.log" \
  && pass "a pass that cannot be staged blocks the commit (rc=13) and says why" \
  || fail "an unwritable staged file gave rc=$pc_rc: $(tail -3 "$PC_REPO.log")"
rm -rf "$PC_REPO" "$PC_REPO.log" "$PC_REPO.key"

# 7b. The staged-pass lock must provide real mutual exclusion, measured from
#     wall-clock timestamps, not merely exist as code. Three workers run the
#     hook's own _gate_marker_lock_acquire/_release (extracted verbatim) around
#     a timed critical section; no two critical sections may overlap.
run_lock_mutual_exclusion_probe() {
  local lock_block tmp_dir timing_log
  lock_block="$(awk '/^_GATE_MARKER_LOCK=/{f=1} f{print} /^trap _gate_marker_lock_release EXIT$/{if(f){exit}}' "$POST_COMMIT_AI_REVIEW")"
  if [[ "$lock_block" != *'_gate_marker_lock_acquire() {'* || "$lock_block" != *'_gate_marker_lock_release() {'* ]]; then
    return 1
  fi
  tmp_dir="$(mktemp -d)"
  timing_log="$tmp_dir/timing.log"
  : > "$timing_log"

  local pids=() i
  for i in 1 2 3; do
    {
      printf '#!/usr/bin/env bash\nset -uo pipefail\nPENDING_FILE=%q\n' "$tmp_dir/gate-pending.jsonl"
      printf '%s\n' "$lock_block"
      printf '_gate_marker_lock_acquire || exit 3\n'
      printf 'printf "%%s enter %%s\\n" "$(date +%%s.%%N)" %q >> %q\n' "w$i" "$timing_log"
      printf 'sleep 0.2\n'
      printf 'printf "%%s exit  %%s\\n" "$(date +%%s.%%N)" %q >> %q\n' "w$i" "$timing_log"
      printf '_gate_marker_lock_release\n'
    } > "$tmp_dir/worker$i.sh"
    bash "$tmp_dir/worker$i.sh" >/dev/null 2>&1 &
    pids+=("$!")
  done
  wait "${pids[@]}" 2>/dev/null

  local enter_count exit_count
  enter_count="$(grep -c ' enter ' "$timing_log")"
  exit_count="$(grep -c ' exit  ' "$timing_log")"
  if [[ "$enter_count" -ne 3 || "$exit_count" -ne 3 ]]; then
    rm -rf "$tmp_dir"
    return 1
  fi

  local verdict
  verdict="$(python3 -c "
events = []
with open('$timing_log') as f:
    for line in f:
        ts, kind, who = line.split()
        events.append((float(ts), kind, who))
events.sort()
inside = False
for ts, kind, who in events:
    if kind == 'enter':
        if inside:
            print('OVERLAP')
            raise SystemExit
        inside = True
    else:
        inside = False
print('OK')
" 2>/dev/null)"
  rm -rf "$tmp_dir"
  [[ "$verdict" == "OK" ]]
}

if run_lock_mutual_exclusion_probe; then
  pass "staged-pass lock provides real mutual exclusion across concurrent holders"
else
  fail "staged-pass lock failed to serialize concurrent holders (overlap, crash, or lock block not found)"
fi

printf '\n'
if [[ "$failures" -eq 0 ]]; then
  printf '✅ commit gate wiring: all checks passed\n\n'
  exit 0
fi

printf '❌ commit gate wiring: %d check(s) failed\n\n' "$failures"
exit 1
