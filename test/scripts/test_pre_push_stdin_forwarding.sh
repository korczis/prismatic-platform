#!/usr/bin/env bash
#
# Regression test: pre-push must forward git's ref list to BOTH push gates.
#
# 🇨🇿 Proč tento test existuje:
#   Git posílá pre-push hooku seznam pushovaných refů na stdin ve tvaru
#   "<local_ref> <local_sha> <remote_ref> <remote_sha>" a přečíst ho lze JEN JEDNOU.
#   Dřívější verze `.githooks/pre-push` spolkla celý stdin do `MARKER_STDIN` pro gate
#   marker sentinel a AI review pak volala bez stdin. Review hook tím viděl prázdný
#   `local_ref`, `git rev-list "origin/main..$local_ref"` se degradovalo na
#   `origin/main..HEAD` a hook recenzoval HEAD pushujícího worktree místo pushovaných
#   commitů — tiché porušení ENFORCEMENT_CONTRACT.md §4.5 ("MUST inspect every commit
#   being pushed"). Dvě různé dávky větví tak obě skončily rozborem téhož commitu.
#
# This test is static (greps the hook source) and guards the wiring only. The
# behaviour is exercised by the sandbox suites that run the real hook through a
# real `git push` with a fake mix and stub sibling hooks
# (test_pre_push_empty_stdin.sh, test_merge_result_validates_pushed_ref.sh,
# test_pre_push_gate_fails_closed.sh and siblings).

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HOOK="$PROJECT_ROOT/.githooks/pre-push"

failures=0

pass() { printf '  ✅ %s\n' "$1"; }

fail() {
  printf '  ❌ %s\n' "$1" >&2
  failures=$((failures + 1))
}

printf '\n== pre-push stdin forwarding ==\n'

if [[ ! -f "$HOOK" ]]; then
  fail "hook not found: $HOOK"
  exit 1
fi

# 1. The hook must still be valid bash.
if bash -n "$HOOK" 2>/dev/null; then
  pass "hook parses as bash"
else
  fail "hook has a syntax error"
fi

# 2. stdin must be drained exactly once. More than one `cat` into a variable means a
#    second gate would read an already-empty stdin.
stdin_reads="$(grep -cE '="\$\(cat( 2>/dev/null \|\| true)?\)"' "$HOOK")"
if [[ "$stdin_reads" == "1" ]]; then
  pass "stdin is captured exactly once (found $stdin_reads capture)"
else
  fail "expected exactly 1 stdin capture, found $stdin_reads — a second gate would see empty stdin"
fi

# 3. The captured ref list must be piped into the gate marker sentinel.
if grep -qE 'printf .*\$(\{)?(PUSH_REFS_STDIN|MARKER_STDIN)(\})?" \| "\$MARKER_HOOK"' "$HOOK"; then
  pass "gate marker sentinel receives the captured ref list"
else
  fail "gate marker sentinel is not fed the captured ref list"
fi

# 4. The captured ref list must ALSO be piped into the AI review gate. This is the
#    exact regression: the AI review hook was invoked bare.
if grep -qE 'printf .*\$(\{)?(PUSH_REFS_STDIN|MARKER_STDIN)(\})?" \| "\$AI_REVIEW_HOOK"' "$HOOK"; then
  pass "AI review gate receives the captured ref list"
else
  fail "AI review gate is invoked without the ref list — it would fall back to reviewing HEAD"
fi

# 5. Guard against the bare invocation coming back.
if grep -qE '^[[:space:]]*"\$AI_REVIEW_HOOK" "\$remote_name"' "$HOOK"; then
  fail "AI review gate is still invoked bare (no stdin) somewhere in the hook"
else
  pass "no bare AI review invocation remains"
fi

# 5b. The merge-result gate must be told which commit is pushed (#2074). It was
#     called bare and validated this worktree's HEAD, so `git push origin
#     other:other` validated the wrong tree. Behaviour is covered by
#     test_merge_result_validates_pushed_ref.sh; these guard the wiring.
if grep -qE 'done <<< "\$PUSH_REFS_STDIN"' "$HOOK" \
   && grep -qE 'MERGE_RESULT_SHA="\$\{MR_SHAS\[\$mr_i\]\}"' "$HOOK"; then
  pass "merge-result gate is dispatched per pushed commit from the captured ref list"
else
  fail "merge-result gate is not fed the pushed commits from PUSH_REFS_STDIN"
fi

if grep -qE 'bash "\$MERGE_RESULT_SCRIPT" </dev/null' "$HOOK"; then
  pass "each merge-result run has stdin closed, so it cannot swallow ref lines"
else
  fail "merge-result runs inherit stdin — a child could swallow the remaining ref lines"
fi

if grep -qE '^[[:space:]]*if ! SKIP_TESTS="\$\{SKIP_MERGE_RESULT_TESTS:-0\}" bash "\$MERGE_RESULT_SCRIPT"' "$HOOK"; then
  fail "the bare merge-result invocation (validates HEAD, not the pushed ref) is back"
else
  pass "no bare merge-result invocation remains"
fi

# 6. The review hook must scope to the ref being pushed, never to this worktree's
#    HEAD. Reviewing HEAD meant pushing N new branches inspected the same
#    unrelated commit N times instead of each branch's own commits (§4.5).
REVIEW_HOOK="$PROJECT_ROOT/.githooks/pre-push-ai-review"
if [[ -f "$REVIEW_HOOK" ]]; then
  # Match code only — a comment explaining the old defect must not trip the guard.
  if grep -vE '^[[:space:]]*#' "$REVIEW_HOOK" | grep -qE 'git rev-parse HEAD'; then
    fail "pre-push-ai-review still falls back to 'git rev-parse HEAD' instead of the pushed ref"
  else
    pass "pre-push-ai-review scopes to the pushed ref, not this worktree's HEAD"
  fi

  if grep -qE 'git rev-list "\$local_ref" --not --remotes' "$REVIEW_HOOK"; then
    pass "new branches review commits unique to the pushed ref"
  else
    fail "new-branch path does not enumerate commits unique to the pushed ref"
  fi
else
  fail "pre-push-ai-review not found"
fi

printf '\n'
if [[ "$failures" -eq 0 ]]; then
  printf '✅ pre-push stdin forwarding: all checks passed\n\n'
  exit 0
fi

printf '❌ pre-push stdin forwarding: %d check(s) failed\n\n' "$failures"
exit 1
