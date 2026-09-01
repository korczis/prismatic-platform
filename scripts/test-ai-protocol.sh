#!/bin/sh
# Aggregator for the .ai/ session-continuity protocol tooling tests
# (ported from hzs_radar scripts/test-tooling; see docs/adrs/ADR-0113).
#
# Runs every protocol test script from the repository root, prints each
# test's output only on failure, and exits non-zero when any test fails.
# Wired into the `check.ci` mix alias (root mix.exs).
#
# Usage: test-ai-protocol.sh [filter-substring]
set -u

# Hooks running from linked worktrees leak these into throwaway-repo tests.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX

repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "test-ai-protocol: not inside a Git worktree" >&2
  exit 2
}
cd "$repo_root" || exit 2

filter="${1:-}"

tests="scripts/test-prompt-log.sh
scripts/test-claude-prompt-hook.sh
scripts/test-handover.sh
scripts/test-ai-context.sh
scripts/test-backup.sh
scripts/test-instruction-budget.sh"

total=0
failed=0
failed_names=""
matched=0

for t in $tests; do
  [ -e "$t" ] || continue
  case "$t" in
    *"$filter"*) ;;
    *) continue ;;
  esac
  matched=$((matched + 1))
  total=$((total + 1))
  if [ ! -x "$t" ]; then
    echo "test-ai-protocol: $t is not executable — chmod +x" >&2
    failed=$((failed + 1))
    failed_names="$failed_names $t"
    continue
  fi
  output=$("./$t" 2>&1)
  status=$?
  if [ "$status" -ne 0 ]; then
    failed=$((failed + 1))
    failed_names="$failed_names $t"
    echo "test-ai-protocol: FAIL $t (exit $status)" >&2
    printf '%s\n' "$output" | sed 's/^/    /' >&2
  fi
done

if [ -n "$filter" ] && [ "$matched" -eq 0 ]; then
  echo "test-ai-protocol: no test matches filter '$filter'" >&2
  exit 2
fi

if [ "$failed" -ne 0 ]; then
  echo "test-ai-protocol: $failed of $total failed:$failed_names" >&2
  exit 1
fi

echo "test-ai-protocol: $total tests passed"
