#!/usr/bin/env bash
#
# Guard against `((var++))` under `set -e`.
#
# WHY THIS EXISTS
#
# `((expr))` exits non-zero when the expression evaluates to 0. Post-increment
# evaluates to the value *before* the increment, so the very first `((count++))`
# on a counter initialised to 0 returns 0, which under `set -e` aborts the
# script. Silently: the shell exits where the author expected a counter bump.
#
#     set -euo pipefail
#     count=0
#     ((count++))      # <- exit status 1, script dies here
#     echo "never printed"
#
# This has bitten the repository four separate times, each in enforcement
# infrastructure, each time disabling the thing that was supposed to be
# enforcing:
#
#   1. scripts/emergency/*.sh          - counters aborted the emergency scripts
#   2. the prismatic-dx plugin         - `prismatic-evidence search` died on the
#                                        first match it found
#   3. .githooks/pre-push-ai-review    - aborted after the first commit counted,
#                                        so the fail-closed logic it guards was
#                                        unreachable for every push of >1 commit
#   4. scripts/ai_review_parser.sh     - died while printing the FIRST review
#                                        finding, truncating the gate's output
#
# The safe forms are `count=$((count + 1))` and `((count++)) || true`. This
# check requires the first: `|| true` also swallows genuine arithmetic errors.
#
# Reasoning about the initial value ("this one starts at 1, so it's fine") is
# what failed four times. The rule here is unconditional.
#
# RATCHET
#
# The pattern is widespread in older scripts. Rather than rewrite ~90 files
# blind, the count is baselined: existing occurrences are tolerated, new ones
# block. Lower the baseline as files are cleaned up; it can never rise.
#
# SCOPE
#
# Every tracked shell script in the repository, not just scripts/ and
# .githooks/. The first draft of this checker walked those two directories and
# would have reported a clean tree while .gitlab-ci/scripts/ alone carried a
# hundred occurrences of the same footgun — a ratchet that measures a subset is
# worse than none, because it reads as coverage.
#
# git ls-files is the source of truth, so submodules (garden/, data/reference)
# and build output are excluded by construction rather than by an exclude list
# that has to be maintained.
#
# Usage:
#   scripts/validate-set-e-arithmetic.sh            # check against baseline
#   scripts/validate-set-e-arithmetic.sh check      # same (ratchet convention)
#   scripts/validate-set-e-arithmetic.sh --list     # show every occurrence
#   scripts/validate-set-e-arithmetic.sh --update   # lower the baseline

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASELINE_FILE="$PROJECT_ROOT/.aiad/baselines/set-e-arithmetic.count"

# `((var++))` / `((var--))` in STATEMENT position: at the start of a line, after
# a `;`, after a `{`, or after then/do/else — and ending the statement.
#
# Anchoring this to whole lines (`^\s*((n++))\s*$`) was the first version and it
# was too narrow. The single-line helper is the most common shape of all:
#
#     log_success() { echo -e "${GREEN}✓${NC} $1"; ((TESTS_PASSED++)); }
#
# scripts/test-cli-integration.sh dies on its first log_success — 11 lines of
# output, not one ✓ — and the whole-line pattern did not see it.
#
# Occurrences inside `if`/`while`/`until` conditions or in `&&`/`||` chains are
# still not matched: there the exit status is consumed and `set -e` does not
# fire, so flagging them would be noise and noise gets the ratchet switched off.
readonly PATTERN='(^|[;{]|\bthen\b|\bdo\b|\belse\b)[[:space:]]*\(\([a-zA-Z_][a-zA-Z0-9_]*(\+\+|--)\)\)[[:space:]]*($|[;}])'

find_shell_scripts() {
    # Tracked files only. Extension-based, plus the extensionless hooks in
    # .githooks/ that are shell scripts by convention.
    {
        git -C "$PROJECT_ROOT" ls-files -z -- '*.sh' '*.bash' '.githooks/*' |
            tr '\0' '\n'
    } 2>/dev/null | while IFS= read -r rel; do
        [[ -n "$rel" ]] || continue
        local abs="$PROJECT_ROOT/$rel"
        [[ -f "$abs" ]] || continue
        # .githooks/* sweeps in READMEs and fixtures; keep only real shell.
        if [[ "$rel" != *.sh && "$rel" != *.bash ]]; then
            head -n1 "$abs" 2>/dev/null | grep -qE '^#!.*(bash|sh)\b' || continue
        fi
        printf '%s\n' "$abs"
    done | sort -u
}

# This checker's own regression test embeds the bad pattern inside heredocs as
# fixture data. Counting it would pin a permanent phantom occurrence and, worse,
# make a real one there invisible.
readonly SELF_TEST='test/scripts/test_set_e_arithmetic.sh'

# Only files that actually enable errexit can be killed by this.
uses_errexit() {
    grep -qE '^[[:space:]]*set[[:space:]]+-[a-z]*e' "$1" 2>/dev/null
}

collect() {
    local file
    while IFS= read -r file; do
        [[ "${file#"$PROJECT_ROOT"/}" == "$SELF_TEST" ]] && continue
        uses_errexit "$file" || continue
        grep -nE "$PATTERN" "$file" 2>/dev/null |
            while IFS= read -r hit; do
                printf '%s:%s\n' "${file#"$PROJECT_ROOT"/}" "$hit"
            done
    done < <(find_shell_scripts)
}

main() {
    local mode="${1:-check}"
    local hits count baseline

    hits="$(collect || true)"
    if [[ -z "$hits" ]]; then
        count=0
    else
        count="$(printf '%s\n' "$hits" | wc -l | tr -d ' ')"
    fi

    case "$mode" in
        check)
            : # the default; accepted so the call reads like the other ratchets
            ;;
        --list)
            printf '%s\n' "$hits"
            printf '\n%s occurrence(s)\n' "$count"
            return 0
            ;;
        --update)
            mkdir -p "$(dirname "$BASELINE_FILE")"
            printf '%s\n' "$count" > "$BASELINE_FILE"
            printf 'Baseline updated to %s\n' "$count"
            return 0
            ;;
    esac

    if [[ ! -f "$BASELINE_FILE" ]]; then
        printf 'No baseline at %s — run with --update to create one.\n' \
            "$BASELINE_FILE" >&2
        return 1
    fi

    baseline="$(tr -d '[:space:]' < "$BASELINE_FILE")"

    printf 'set -e arithmetic ratchet\n'
    printf '  Baseline: %s occurrences\n' "$baseline"
    printf '  Current:  %s occurrences\n' "$count"

    if (( count > baseline )); then
        printf '\nREGRESSION: %s new occurrence(s) of ((var++)) under set -e.\n' \
            "$(( count - baseline ))" >&2
        printf 'Use var=$((var + 1)) instead. See the header of %s.\n' \
            "${BASH_SOURCE[0]#"$PROJECT_ROOT"/}" >&2
        printf 'Run with --list to see every occurrence.\n' >&2
        return 1
    fi

    if (( count < baseline )); then
        printf '\nCount DECREASED (-%s). Lower the baseline:\n' \
            "$(( baseline - count ))"
        printf '  scripts/validate-set-e-arithmetic.sh --update\n'
        return 0
    fi

    printf '  At baseline, no regression.\n'
    return 0
}

main "$@"
