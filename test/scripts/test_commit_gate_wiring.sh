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

printf '\n'
if [[ "$failures" -eq 0 ]]; then
  printf '✅ commit gate wiring: all checks passed\n\n'
  exit 0
fi

printf '❌ commit gate wiring: %d check(s) failed\n\n' "$failures"
exit 1
