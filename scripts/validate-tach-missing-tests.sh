#!/usr/bin/env bash
# TACH missing-test ratchet — Total Assurance Comprehensive Hardened tracker
#
# Counts `apps/<app>/lib/**/*.ex` modules that LACK a corresponding
# `apps/<app>/test/<rel>_test.exs` file. Mirrors the structural promise that
# every production module ships with a unit test file at the symmetric path.
#
# Compares to baseline at .aiad/baselines/tach-missing-tests.count and
# FAILS if the count has INCREASED. Allows lowering when authors add the
# missing test file (forces ratchet — count can only go down).
#
# Why this exists alongside the per-file TACH checker:
#
#   - The TACH mix task (apps/prismatic/lib/mix/tasks/check/doctrines/tach.ex)
#     fires per-file on staged diffs in pre-commit and BLOCKS commits that
#     ADD new lib modules without an accompanying test file. Prevents NEW
#     un-tested modules from entering the tree.
#
#   - This ratchet runs the FULL TREE in CI/pre-push and tracks REMEDIATION
#     progress on the existing ~2,500 module backlog. As authors land
#     `*_test.exs` files for legacy modules (or annotate boundary modules
#     with `# TACH:EXEMPT`), the baseline ratchets down. Regressions caught
#     before merge.
#
# The two enforcement layers are complementary: hook blocks new dirt, ratchet
# measures + ratchets down existing dirt.
#
# Exemption markers (mirroring tach.ex semantics):
#
#   - File-scoped: `# TACH:EXEMPT` anywhere in the file -> entire module
#     skipped from the count. Use for legitimate test-exempt modules:
#     application bootstraps, supervisors registered elsewhere, behaviour
#     mocks, generated code, third-party adapters under integration test.
#
# Path skips (boilerplate that customarily lacks unit tests):
#   - `apps/<app>/lib/<app>/application.ex` — OTP application start
#   - `apps/<app>/lib/<app>/*_supervisor.ex` — supervision-tree wiring
#   - `apps/<app>/lib/mix/tasks/**/*.ex` — mix tasks tested via integration
#   - any file whose basename ends in `_application` or `_supervisor`
#
# Usage:
#   scripts/validate-tach-missing-tests.sh           # check current vs baseline
#   scripts/validate-tach-missing-tests.sh --update  # update baseline to current count
#   scripts/validate-tach-missing-tests.sh --report  # dump top 30 apps + per-module sample

set -uo pipefail

# Anchor to project root regardless of CWD (mix cmd umbrella context fix).
PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
if [[ -n "$PROJECT_ROOT" && -d "$PROJECT_ROOT" ]]; then
  cd "$PROJECT_ROOT"
fi

readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

BASELINE_FILE=".aiad/baselines/tach-missing-tests.count"
MODE="${1:-check}"

# Self-exclusions: files that legitimately cannot have a 1:1 test pair.
# Pattern matched against full path; exclude paths matching ANY pattern.
SELF_EXCLUSIONS_REGEX='/mix/tasks/|/application\.ex$|_supervisor\.ex$|_application\.ex$'

MISSING_FILE=$(mktemp)
TRACKED_TESTS_FILE=$(mktemp)
CANDIDATES_FILE=$(mktemp)
trap 'rm -f "$MISSING_FILE" "$TRACKED_TESTS_FILE" "$CANDIDATES_FILE"' EXIT

# Both halves of this check read the repository, not the working directory.
# Enumerating lib modules with `find` counted untracked and gitignored .ex files
# (stray nested umbrella copies, gitignored sources), and testing for the paired
# test with `[[ -f ]]` let an untracked local test file mask a gap that CI would
# still see. Either way the count differed per machine and the baseline became
# unreachable locally. See GitLab #1919 for the same defect in the ZERO ratchet.
# Note: `**/` in a git pathspec requires at least one intervening directory, so
# it silently drops files sitting directly in lib/ or test/. Enumerate the whole
# tree and filter with grep instead, mirroring the previous `find` semantics
# exactly (`-name '*.ex' -path '*/lib/*'`).
git ls-files -- apps \
  | grep -E '/test/.*_test\.exs$' \
  | sort -u > "$TRACKED_TESTS_FILE"

# Walk all lib *.ex files, derive expected test path, record those without it.
# Output format: `app|libpath|testpath` for downstream sort/uniq/distribution.
while IFS= read -r libfile; do
  # File-scoped pillar exemption — matches tach.ex behaviour.
  if grep -q "TACH:EXEMPT" "$libfile" 2>/dev/null; then
    continue
  fi

  # Derive expected test path: apps/<app>/lib/<rest>.ex -> apps/<app>/test/<rest>_test.exs
  rel=${libfile#apps/}
  app=${rel%%/*}
  rest=${rel#*/lib/}
  testfile="apps/${app}/test/${rest%.ex}_test.exs"

  # Membership is resolved in one pass after the loop, not per file: a
  # `grep` against the tracked-test list here would spawn one subprocess per
  # lib module (~6.8k) and cost ~180x the whole previous runtime.
  printf '%s|%s|%s\n' "$testfile" "$app" "$libfile" >> "$CANDIDATES_FILE"
done < <(git ls-files -- apps 2>/dev/null \
            | grep -E '\.ex$' \
            | grep -E '/lib/' \
            | grep -vE '/(deps|_build|\.elixir_ls|node_modules)/' \
            | grep -vE '^apps/[^/]+/tmp/' \
            | grep -vE "$SELF_EXCLUSIONS_REGEX")

# Single set difference over the sorted candidate/tracked test paths, then
# re-emit the surviving rows in the `app|libpath|testpath` shape the report
# blocks below expect.
awk -F'|' 'NR == FNR { tracked[$0]; next } !($1 in tracked) { print $2 "|" $3 "|" $1 }' \
  "$TRACKED_TESTS_FILE" "$CANDIDATES_FILE" > "$MISSING_FILE"

CURRENT_COUNT=$(wc -l < "$MISSING_FILE" | tr -d ' ')
APPS_WITH_GAPS=$(awk -F'|' '{print $1}' "$MISSING_FILE" | sort -u | wc -l | tr -d ' ')

case "$MODE" in
  --report)
    echo -e "${CYAN}=== TACH Missing-Tests Full Report ===${NC}"
    echo "Total missing tests: $CURRENT_COUNT"
    echo "Apps with gaps:      $APPS_WITH_GAPS"
    echo ""
    echo "=== Top 30 apps (by missing-test count, descending) ==="
    awk -F'|' '{print $1}' "$MISSING_FILE" | sort | uniq -c | sort -rn | head -30 \
      | while read -r n app; do
          printf "  %5s  %s\n" "$n" "$app"
        done
    echo ""
    echo "=== Sample missing tests (first 20) ==="
    head -20 "$MISSING_FILE" | while IFS='|' read -r app lib test; do
      printf "  %s\n    expected: %s\n" "$lib" "$test"
    done
    exit 0
    ;;
  --update)
    mkdir -p "$(dirname "$BASELINE_FILE")"
    echo "$CURRENT_COUNT" > "$BASELINE_FILE"
    echo -e "${GREEN}[OK]${NC} Baseline updated: $CURRENT_COUNT missing tests across $APPS_WITH_GAPS apps"
    exit 0
    ;;
  check|"")
    BASELINE=$(cat "$BASELINE_FILE" 2>/dev/null || echo "")

    echo -e "${CYAN}TACH Missing-Tests Ratchet${NC}"
    if [[ -z "$BASELINE" ]]; then
      echo -e "${YELLOW}  Baseline: <not set>${NC}"
      echo -e "${YELLOW}  Current:  $CURRENT_COUNT missing tests across $APPS_WITH_GAPS apps${NC}"
      echo -e "${YELLOW}  First run — set baseline with: scripts/validate-tach-missing-tests.sh --update${NC}"
      exit 0
    fi

    echo "  Baseline: $BASELINE missing tests"
    echo "  Current:  $CURRENT_COUNT missing tests across $APPS_WITH_GAPS apps"

    if [[ $CURRENT_COUNT -gt $BASELINE ]]; then
      DELTA=$((CURRENT_COUNT - BASELINE))
      echo ""
      echo -e "${RED}TACH RATCHET FAILED — missing-test count INCREASED${NC}"
      echo -e "${RED}   +$DELTA new lib module(s) without matching _test.exs since baseline${NC}"
      echo ""
      echo "Top offending apps (sample):"
      awk -F'|' '{print $1}' "$MISSING_FILE" | sort | uniq -c | sort -rn | head -10 \
        | while read -r n app; do
            printf "  %5s missing  %s\n" "$n" "$app"
          done
      echo ""
      echo "Fix options:"
      echo "  1. Add the test:          touch apps/<app>/test/<rel>/<module>_test.exs"
      echo "                            then write defmodule with at least one assertion"
      echo "  2. Exempt the module:     # TACH:EXEMPT - <reason> (anywhere in file)"
      echo "                            (boundary adapters, generated code, mocks)"
      echo "  3. Update baseline:       scripts/validate-tach-missing-tests.sh --update"
      echo "                            (only if intentional regression — RARE)"
      exit 1
    elif [[ $CURRENT_COUNT -lt $BASELINE ]]; then
      DELTA=$((BASELINE - CURRENT_COUNT))
      echo -e "${YELLOW}Missing-test count DECREASED (-$DELTA)${NC}"
      echo -e "${YELLOW}   Update baseline: scripts/validate-tach-missing-tests.sh --update${NC}"
      exit 0
    else
      echo -e "${GREEN}[OK]${NC} Missing-test count at baseline (no regression)"
      exit 0
    fi
    ;;
  *)
    echo "Usage: $0 [check|--update|--report]"
    exit 2
    ;;
esac
