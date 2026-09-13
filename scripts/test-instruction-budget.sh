#!/usr/bin/env bash
# Instruction-file budget + pointer integrity gate.
#
# CLAUDE.md and AGENTS.md are loaded into every session — their size is a
# permanent per-session context tax, and a budget without a failing check is
# a wish (ported from hzs_radar scripts/test-instruction-budget; see
# docs/development/hzs-radar-transfer.md and docs/adrs/ADR-0113).
#
# Wired into the `check.common` mix alias (root mix.exs), which runs on every
# commit via .githooks/pre-commit Layer 2 (`mix check.precommit`) and in CI
# via `check.ci`.
#
# Usage: test-instruction-budget.sh [check|--report]
set -uo pipefail

cd "$(git rev-parse --show-toplevel)" || exit 1

mode="${1:-check}"
fail=0

check_budget() {
  file="$1"
  max_lines="$2"
  max_bytes="$3"
  if [ ! -f "$file" ]; then
    echo "test-instruction-budget: $file is missing" >&2
    fail=1
    return
  fi
  lines=$(wc -l <"$file" | tr -d ' ')
  bytes=$(wc -c <"$file" | tr -d ' ')
  if [ "$mode" = "--report" ]; then
    echo "test-instruction-budget: $file $lines lines / $bytes bytes (budget $max_lines / $max_bytes)"
  fi
  if [ "$lines" -gt "$max_lines" ] || [ "$bytes" -gt "$max_bytes" ]; then
    echo "test-instruction-budget: $file is $lines lines / $bytes bytes (budget $max_lines lines / $max_bytes bytes)" >&2
    echo "  move detail behind an on-demand pointer (.claude/skills, .claude/rules, docs/)" >&2
    fail=1
  fi
}

# Budgets: modest headroom above current size; they bite on regrowth, not today.
# AGENTS.md carries a generated Majordomus region (~40 lines / ~2 KB, ADR-0114) on
# top of the hand-written catalog; its budget grew by that and no more.
check_budget CLAUDE.md 150 9000
check_budget AGENTS.md 360 19000

# Every repo-relative .md reference in either hub must resolve, or the hub is
# decoration. Covers backticked paths and markdown link targets; skips URLs.
# Known limitation: single-line references only — a multi-line markdown link
# or a link with a query string is not extracted (misses read as "resolved").
for hub in CLAUDE.md AGENTS.md; do
  [ -f "$hub" ] || continue
  refs=$(
    {
      # shellcheck disable=SC2016 # the backtick is a literal being matched, not an expansion
      grep -oE '`[A-Za-z0-9_.][A-Za-z0-9_./-]*\.md`' "$hub" | tr -d '`'
      grep -oE '\]\([A-Za-z0-9_.][A-Za-z0-9_./-]*\.md\)' "$hub" | sed 's/^](//; s/)$//'
    } | sort -u
  )
  for ref in $refs; do
    case "$ref" in
      http*) continue ;;
    esac
    if [ ! -f "$ref" ]; then
      echo "test-instruction-budget: $hub points at missing file $ref" >&2
      fail=1
    fi
  done
done

# Majordomus AI layer (docs/adrs/ADR-0114): the instruction hubs point at it, so
# its manifest and policy must exist. Deeper integrity is `majordomus doctor`,
# which this script deliberately does not require to be installed.
for f in .ai/manifest.yaml .ai/repo/policy.yaml; do
  if [ ! -f "$f" ]; then
    echo "test-instruction-budget: Majordomus layer file missing: $f" >&2
    fail=1
  fi
done
# The retired protocol must not come back through a stale branch.
for s in scripts/handover scripts/prompt-log scripts/ai-context; do
  if [ -e "$s" ]; then
    echo "test-instruction-budget: retired .ai/ protocol command reappeared: $s (ADR-0114)" >&2
    fail=1
  fi
done

[ "$fail" -eq 0 ] || exit 1
echo "test-instruction-budget: ok"
