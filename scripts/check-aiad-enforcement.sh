#!/usr/bin/env bash
#
# scripts/check-aiad-enforcement.sh
#
# Static scanner for the AIAD Commit Gate enforcement contract.
# Contract: docs/ai-review/ENFORCEMENT_CONTRACT.md §9.
#
# Fails (exit 1) if it finds:
#   - any forbidden phrase from §9 outside its allow-listed locations
#   - `|| true` adjacent to a gate command
#   - `|| exit 0` after a gate invocation
#   - obsolete fail-open patterns in AI-review hooks
#   - post-commit hooks recommending --amend / follow-up as remediation
#
# Allow-listed locations (the phrases legitimately appear there):
#   - docs/ai-review/ENFORCEMENT_CONTRACT.md         (the contract itself)
#   - docs/ai-review/ENFORCEMENT_FIX_REPORT.md       (the historical record)
#   - test/hooks/aiad_commit_gate_test.sh            (regression test fixtures)
#   - scripts/check-aiad-enforcement.sh              (this scanner)
#   - any path matching .aiad/audit/*.jsonl          (audit ledgers)

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" && [[ -n "$PROJECT_ROOT" ]]; then
  :
else
  PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
fi
cd "$PROJECT_ROOT"

if [[ -t 1 ]]; then
  RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; YELLOW=$'\033[1;33m'; NC=$'\033[0m'
else
  RED=''; GREEN=''; YELLOW=''; NC=''
fi

violations=0
violations_log=()

record() {
  violations=$((violations + 1))
  violations_log+=("$1")
}

# Glob of files we never scan.
SKIP_PATHS=(
  './.git/*'
  './node_modules/*'
  './deps/*'
  './_build/*'
  './tmp/*'
  './.aiad/audit/*'
  './.elixir_ls/*'
  './priv/static/*'
  './apps/*/deps/*'
  './apps/*/_build/*'
  './apps/*/priv/static/*'
  './.cache/*'
  './garden/*'
  './data/reference/*'
)

# Compose the find-skip clause once.
find_skip() {
  local clause=()
  for p in "${SKIP_PATHS[@]}"; do
    clause+=( -path "$p" -prune -o )
  done
  printf '%s\n' "${clause[@]}"
}

is_allowed_location() {
  local f="$1"
  case "$f" in
    *docs/ai-review/ENFORCEMENT_CONTRACT.md) return 0 ;;
    *docs/ai-review/ENFORCEMENT_FIX_REPORT.md) return 0 ;;
    *test/hooks/aiad_commit_gate_test.sh) return 0 ;;
    *test/hooks/git_no_verify_guard_test.sh) return 0 ;;
    *scripts/check-aiad-enforcement.sh) return 0 ;;
    *.aiad/audit/*) return 0 ;;
    *.git/*) return 0 ;;
    *_build/*) return 0 ;;
    *deps/*) return 0 ;;
    *node_modules/*) return 0 ;;
    *.elixir_ls/*) return 0 ;;
  esac
  return 1
}

# Build a single ripgrep-style search file list (text only, < 5 MB)
mapfile -t ALL_FILES < <(find . \
  \( -path ./.git -o \
     -path ./node_modules -o \
     -path ./deps -o \
     -path ./_build -o \
     -path ./tmp -o \
     -path ./.aiad/audit -o \
     -path ./.elixir_ls -o \
     -path ./priv/static -o \
     -path ./.cache -o \
     -path ./garden -o \
     -path ./data/reference \
  \) -prune -o -type f -size -5M -print 2>/dev/null)

# ---------------------------------------------------------------------------
# Check 1: Forbidden phrases
# ---------------------------------------------------------------------------

FORBIDDEN_PHRASES=(
  'AI Review failed but commit is already created'
  'Consider running: git commit --amend'
  'Consider running git commit --amend'
  'create a follow-up commit to address issues'
  'Or create a follow-up commit to address issues'
  'Use override mechanism if you have valid justification'
)

# "Override possible" is allowed when it appears within 2 lines of a policy citation.
SOFT_PHRASE='Override possible'

printf '%s[check-aiad-enforcement]%s scanning %d files for forbidden phrases…\n' \
  "$YELLOW" "$NC" "${#ALL_FILES[@]}"

for phrase in "${FORBIDDEN_PHRASES[@]}"; do
  while IFS=: read -r file line _; do
    [[ -z "$file" ]] && continue
    is_allowed_location "$file" && continue
    record "FORBIDDEN_PHRASE [$phrase] $file:$line"
  done < <(grep -RnF --binary-files=without-match "$phrase" "${ALL_FILES[@]}" 2>/dev/null || true)
done

# Soft phrase check (must have adjacent policy citation in surrounding 3 lines)
while IFS=: read -r file line _; do
  [[ -z "$file" ]] && continue
  is_allowed_location "$file" && continue
  # look at lines (line-3 .. line+3) for a policy citation token
  start=$(( line - 3 )); (( start < 1 )) && start=1
  end=$(( line + 3 ))
  if ! sed -n "${start},${end}p" "$file" 2>/dev/null \
    | grep -qE 'ENFORCEMENT_CONTRACT|policy|§|contract|forbidden|deprecated'; then
    record "SOFT_PHRASE_NO_POLICY_CONTEXT [Override possible] $file:$line"
  fi
done < <(grep -RnF --binary-files=without-match "$SOFT_PHRASE" "${ALL_FILES[@]}" 2>/dev/null || true)

# ---------------------------------------------------------------------------
# Check 2: `|| true` near gate command in hook scripts
# ---------------------------------------------------------------------------

printf '%s[check-aiad-enforcement]%s scanning hook scripts for fail-open patterns…\n' \
  "$YELLOW" "$NC"

GATE_KEYWORDS='(ai_review|check\.precommit|check\.doctrines|quality\.gates|aiad-commit-gate|aiad-override-policy|pre-push-aiad-gate-marker)'

# Limit to files that are actually shell hook scripts under .githooks/ + scripts/hooks/.
mapfile -t HOOK_FILES < <(find .githooks scripts/hooks scripts/git-hooks 2>/dev/null -type f \
  ! -path '*/legacy/*' 2>/dev/null || true)

for f in "${HOOK_FILES[@]}"; do
  [[ -f "$f" ]] || continue
  is_allowed_location "$f" && continue
  # Search for lines that invoke a gate keyword AND have `|| true` on the same line
  while IFS=: read -r line _; do
    [[ -z "$line" ]] && continue
    record "FAIL_OPEN_OR_TRUE [$f:$line] gate command followed by '|| true'"
  done < <(grep -nE "${GATE_KEYWORDS}.*\|\|[[:space:]]*true" "$f" 2>/dev/null || true)

  # Lines that pipe-then-exit-0 a gate
  while IFS=: read -r line _; do
    [[ -z "$line" ]] && continue
    record "FAIL_OPEN_OR_EXIT0 [$f:$line] gate command followed by '|| exit 0'"
  done < <(grep -nE "${GATE_KEYWORDS}.*\|\|[[:space:]]*exit[[:space:]]+0" "$f" 2>/dev/null || true)
done

# ---------------------------------------------------------------------------
# Check 3: Post-commit primary-enforcement wording
# ---------------------------------------------------------------------------

# Any post-commit hook that returns non-zero on an AI-review failure as a way of
# blocking the commit is misusing the phase. Detect 'exit 1' coupled with
# ai_review terms in a post-commit hook file.
for f in .githooks/post-commit*; do
  [[ -f "$f" ]] || continue
  is_allowed_location "$f" && continue
  if grep -qE "ai_review|aiad-commit-gate" "$f" 2>/dev/null \
    && grep -qE '^[[:space:]]*exit[[:space:]]+[1-9]' "$f" 2>/dev/null; then
    record "POST_COMMIT_PRIMARY_ENFORCEMENT [$f] post-commit hook exits non-zero around AI review (must be sentinel-only, contract §4.4)"
  fi
done

# ---------------------------------------------------------------------------
# Check 4: Deprecated bypass surfaces appearing as documented "ways to skip"
# ---------------------------------------------------------------------------

DEPRECATED_SURFACES=(
  'SKIP_AI_REVIEW=1 git push'
  'AI_REVIEW_BYPASS=1 git push'
  'EMERGENCY_PUSH=1 git push'
  '\[skip-ai-review\]'
)

for s in "${DEPRECATED_SURFACES[@]}"; do
  while IFS=: read -r file line _; do
    [[ -z "$file" ]] && continue
    is_allowed_location "$file" && continue
    # Allow inside .githooks/pre-push-ai-review where we deprecate them with a warning
    case "$file" in
      ./.githooks/pre-push-ai-review|.githooks/pre-push-ai-review|*pre-push-ai-review) continue ;;
      ./.githooks/post-commit-ai-review|*post-commit-ai-review) continue ;;
    esac
    record "DEPRECATED_BYPASS_DOCUMENTED [$s] $file:$line"
  done < <(grep -RnE --binary-files=without-match "$s" "${ALL_FILES[@]}" 2>/dev/null || true)
done

# ---------------------------------------------------------------------------
# Reporting
# ---------------------------------------------------------------------------

if (( violations == 0 )); then
  printf '\n%s[check-aiad-enforcement] PASS — no enforcement-contract violations found%s\n' "$GREEN" "$NC"
  exit 0
fi

printf '\n%s[check-aiad-enforcement] FAIL — %d violation(s):%s\n' "$RED" "$violations" "$NC"
for v in "${violations_log[@]}"; do
  printf '  %s•%s %s\n' "$RED" "$NC" "$v"
done
printf '\nContract: docs/ai-review/ENFORCEMENT_CONTRACT.md\n'
exit 1
