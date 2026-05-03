#!/usr/bin/env bash
# NLLB ratchet — promo content broken host-absolute refs
#
# Counts broken `[text](/section/slug/)` refs in promo markdown content where
# `section` is a known content directory but the target file does not exist.
# Compares to baseline at .aiad/baselines/promo-broken-refs.count and FAILS
# if the count has increased. Allows lowering the baseline when refs are
# fixed (forces ratchet — count can only go down).
#
# Why this exists: Zola treats host-absolute /glossary/foo/ as literal —
# does not prefix base_url at build time. Under a subpath deploy
# (https://host/prismatic-promo/...) those URLs 404. The gate is supposed
# to be `mix promo.fix_links --check --staged` (Check 7 of pre-commit),
# but pre-commit only sees STAGED diffs; existing committed refs slip
# through. This ratchet runs full content scan and is meant for CI / pre-push.
#
# Usage:
#   scripts/validate-promo-broken-refs.sh           # check current vs baseline
#   scripts/validate-promo-broken-refs.sh --update  # update baseline to current count
#   scripts/validate-promo-broken-refs.sh --report  # dump full broken refs list
#
# === LOAD-BEARING INVARIANTS (verified by test/scripts/test-validate-promo-broken-refs.sh) ===
#
# Eight invariants are pinned by the test suite. Refactoring this script MUST
# preserve them OR update the tests AND bump the baseline schema (currently:
# two plain integer files at .aiad/baselines/promo-broken-refs{,-unique}.count).
#
#   1. `check` exits 1 when current occurrences OR unique > baseline
#   2. `check` exits 0 when both current <= their baseline
#   3. `--update` writes current counts to BOTH baseline files
#   4. `--report` outputs "Distribution by section" + "most-referenced" + targets
#   5. Path-anchoring via `git rev-parse --show-toplevel` works from ANY CWD
#      (mix cmd umbrella context invokes from per-app CWD)
#   6. Code-fence stripping ignores refs inside ``` and ~~~ blocks
#   7. NLLB:ABS_OK marker (anywhere in file) exempts the entire file
#   8. Section discovery via `ls $CONTENT` is dynamic — new section dirs
#      auto-include without script change
#
# Run the test suite locally:  bash test/scripts/test-validate-promo-broken-refs.sh
# CI: .github/workflows/ci.yml job `nllb-ratchet-test` (~10s, runs before quality)

set -uo pipefail

# `mix cmd` (used in mix.exs check.precommit/check.ci aliases) runs this in
# EACH umbrella app's CWD, where the relative paths below (apps/.../content,
# .aiad/baselines/) don't resolve. Anchor to project root so the script
# works regardless of who invokes it from where.
PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
if [[ -n "$PROJECT_ROOT" && -d "$PROJECT_ROOT" ]]; then
  cd "$PROJECT_ROOT"
fi

readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

CONTENT="apps/prismatic_web/priv/content"
BASELINE_FILE=".aiad/baselines/promo-broken-refs.count"
BASELINE_UNIQUE_FILE=".aiad/baselines/promo-broken-refs-unique.count"
MODE="${1:-check}"

if [[ ! -d "$CONTENT" ]]; then
  echo -e "${RED}[FAIL]${NC} Content dir missing: $CONTENT"
  exit 1
fi

SECTIONS=$(ls -1 "$CONTENT" 2>/dev/null | grep -vE '^\.' | tr '\n' '|' | sed 's/|$//')

OCCURRENCES_FILE=$(mktemp)
TARGETS_FILE=$(mktemp)
trap 'rm -f "$OCCURRENCES_FILE" "$TARGETS_FILE"' EXIT

while IFS= read -r file; do
  grep -q "NLLB:ABS_OK" "$file" 2>/dev/null && continue

  awk '
    BEGIN { in_fence = 0; fence = "" }
    /^[[:space:]]*```/ {
        if (in_fence == 0) { in_fence = 1; fence = "```"; next }
        if (fence == "```") { in_fence = 0; fence = ""; next }
    }
    /^[[:space:]]*~~~/ {
        if (in_fence == 0) { in_fence = 1; fence = "~~~"; next }
        if (fence == "~~~") { in_fence = 0; fence = ""; next }
    }
    { if (in_fence == 0) print }
  ' "$file" \
    | grep -oE '\]\(/[a-z][a-z0-9_/-]*/?\)' \
    | sort -u \
    | while read raw; do
        path="${raw#](}"
        path="${path%)}"
        path_no_slash="${path%/}"
        first_seg="${path_no_slash#/}"
        first_seg="${first_seg%%/*}"

        echo "|$SECTIONS|" | grep -q "|${first_seg}|" || continue

        rel="${path_no_slash#/}"
        if [ -f "$CONTENT/${rel}.md" ] || [ -f "$CONTENT/${rel}/_index.md" ]; then
          continue
        fi

        echo "$file|$path" >> "$OCCURRENCES_FILE"
        echo "$path" >> "$TARGETS_FILE"
      done
done < <(find "$CONTENT" -name "*.md" -type f 2>/dev/null)

CURRENT_OCC=$(wc -l < "$OCCURRENCES_FILE" | tr -d ' ')
CURRENT_UNIQUE=$(sort -u "$TARGETS_FILE" | wc -l | tr -d ' ')

case "$MODE" in
  --report)
    echo -e "${CYAN}=== Broken Promo Refs Full Report ===${NC}"
    echo "Occurrences: $CURRENT_OCC"
    echo "Unique:      $CURRENT_UNIQUE"
    echo ""
    echo "=== Top 30 most-referenced broken targets ==="
    sort "$TARGETS_FILE" | uniq -c | sort -rn | head -30
    echo ""
    echo "=== Distribution by section ==="
    sort -u "$TARGETS_FILE" | sed -E 's|^/([^/]+).*|\1|' | sort | uniq -c | sort -rn
    exit 0
    ;;
  --update)
    echo "$CURRENT_OCC" > "$BASELINE_FILE"
    echo "$CURRENT_UNIQUE" > "$BASELINE_UNIQUE_FILE"
    echo -e "${GREEN}[OK]${NC} Baseline updated: $CURRENT_OCC occurrences ($CURRENT_UNIQUE unique targets)"
    exit 0
    ;;
  check|"")
    BASELINE_OCC=$(cat "$BASELINE_FILE" 2>/dev/null || echo "0")
    BASELINE_UNIQUE=$(cat "$BASELINE_UNIQUE_FILE" 2>/dev/null || echo "0")

    echo -e "${CYAN}NLLB Promo Broken-Refs Ratchet${NC}"
    echo "  Baseline:  $BASELINE_OCC occurrences ($BASELINE_UNIQUE unique targets)"
    echo "  Current:   $CURRENT_OCC occurrences ($CURRENT_UNIQUE unique targets)"

    if [[ $CURRENT_OCC -gt $BASELINE_OCC ]] || [[ $CURRENT_UNIQUE -gt $BASELINE_UNIQUE ]]; then
      DELTA_OCC=$((CURRENT_OCC - BASELINE_OCC))
      DELTA_UNIQUE=$((CURRENT_UNIQUE - BASELINE_UNIQUE))
      echo ""
      echo -e "${RED}🚨 NLLB RATCHET FAILED — broken refs INCREASED${NC}"
      echo -e "${RED}   +$DELTA_OCC occurrences, +$DELTA_UNIQUE unique targets${NC}"
      echo ""
      echo "Recent broken refs (sample):"
      sort -u "$OCCURRENCES_FILE" | tail -20
      echo ""
      echo "Fix options:"
      echo "  1. Resolve refs:     mix promo.fix_links --staged"
      echo "  2. Mark file exempt: add <!-- NLLB:ABS_OK --> to file header"
      echo "  3. Update baseline:  scripts/validate-promo-broken-refs.sh --update"
      echo "                       (only if intentional regression — RARE)"
      exit 1
    elif [[ $CURRENT_OCC -lt $BASELINE_OCC ]] || [[ $CURRENT_UNIQUE -lt $BASELINE_UNIQUE ]]; then
      DELTA_OCC=$((BASELINE_OCC - CURRENT_OCC))
      DELTA_UNIQUE=$((BASELINE_UNIQUE - CURRENT_UNIQUE))
      echo -e "${YELLOW}⬇  Broken refs DECREASED (-$DELTA_OCC occ, -$DELTA_UNIQUE unique)${NC}"
      echo -e "${YELLOW}   Update baseline: scripts/validate-promo-broken-refs.sh --update${NC}"
      exit 0
    else
      echo -e "${GREEN}[OK]${NC} Broken-refs count at baseline (no regression)"
      exit 0
    fi
    ;;
  *)
    echo "Usage: $0 [check|--update|--report]"
    exit 2
    ;;
esac
