#!/usr/bin/env bash
# FLLM-FOUC ratchet — Alpine.js Flash Of Unstyled Content tracker
#
# Counts promo template files that ADD x-show but contain ZERO x-cloak
# anywhere. These are FOUC-vulnerable: every page load shows the
# x-show element unstyled until Alpine init runs (~50-200ms).
#
# Compares to baseline at .aiad/baselines/fllm-fouc.count and FAILS
# if the count has INCREASED. Allows lowering when files get fixed
# (forces ratchet — count can only go down).
#
# Why this exists alongside the pre-commit FLLM hook:
#
#   - Pre-commit hook (.githooks/pre-commit.d/10-fllm-compliance) fires
#     on STAGED files only and BLOCKS commits that ADD new x-show in
#     unprotected files. That prevents NEW violations.
#
#   - This ratchet runs on the FULL TREE in CI and tracks REMEDIATION
#     progress. As the team adds x-cloak to existing offenders, the
#     baseline ratchets down. Regressions caught before merge.
#
# The two enforcement layers are complementary: hook blocks new dirt,
# ratchet measures + ratchets down existing dirt.
#
# Usage:
#   scripts/validate-fllm-fouc.sh           # check current vs baseline
#   scripts/validate-fllm-fouc.sh --update  # update baseline to current count
#   scripts/validate-fllm-fouc.sh --report  # dump per-file violation list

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

TEMPLATES="sites/promo/templates"
BASELINE_FILE=".aiad/baselines/fllm-fouc.count"
MODE="${1:-check}"

if [[ ! -d "$TEMPLATES" ]]; then
  echo -e "${RED}[FAIL]${NC} Templates dir missing: $TEMPLATES"
  exit 1
fi

# Find all HTML templates that have x-show but no x-cloak anywhere.
# Skip files with FLLM:FOUC_OK marker (legitimate exemptions for
# initially-visible-only x-show usage).
VIOLATIONS_FILE=$(mktemp)
trap 'rm -f "$VIOLATIONS_FILE"' EXIT

while IFS= read -r file; do
  # Exemption marker
  if grep -q "FLLM:FOUC_OK" "$file" 2>/dev/null; then
    continue
  fi

  XSHOW=$(grep -cE 'x-show=' "$file" 2>/dev/null || echo "0")
  XCLOAK=$(grep -cE 'x-cloak' "$file" 2>/dev/null || echo "0")

  # Strip whitespace/newlines from grep -c output
  XSHOW="${XSHOW//[[:space:]]/}"
  XCLOAK="${XCLOAK//[[:space:]]/}"

  if [[ "$XSHOW" -gt 0 && "$XCLOAK" -eq 0 ]]; then
    echo "$file|$XSHOW" >> "$VIOLATIONS_FILE"
  fi
done < <(find "$TEMPLATES" -name "*.html" -type f 2>/dev/null)

CURRENT_COUNT=$(wc -l < "$VIOLATIONS_FILE" | tr -d ' ')

case "$MODE" in
  --report)
    echo -e "${CYAN}=== FLLM-FOUC Full Report ===${NC}"
    echo "Files with x-show and zero x-cloak: $CURRENT_COUNT"
    echo ""
    echo "=== Per-file (sorted by x-show count, descending) ==="
    sort -t'|' -k2 -rn "$VIOLATIONS_FILE" | head -30 | while IFS='|' read -r f n; do
      printf "  %3s  %s\n" "$n" "${f#sites/promo/templates/}"
    done
    echo ""
    echo "=== Distribution by section ==="
    awk -F'|' '{ split($1, a, "/"); print a[4] }' "$VIOLATIONS_FILE" | sort | uniq -c | sort -rn
    exit 0
    ;;
  --update)
    echo "$CURRENT_COUNT" > "$BASELINE_FILE"
    echo -e "${GREEN}[OK]${NC} Baseline updated: $CURRENT_COUNT FOUC-vulnerable files"
    exit 0
    ;;
  check|"")
    BASELINE=$(cat "$BASELINE_FILE" 2>/dev/null || echo "")

    echo -e "${CYAN}FLLM-FOUC Ratchet${NC}"
    if [[ -z "$BASELINE" ]]; then
      echo -e "${YELLOW}  Baseline: <not set>${NC}"
      echo -e "${YELLOW}  Current:  $CURRENT_COUNT FOUC-vulnerable files${NC}"
      echo -e "${YELLOW}  ⬆  First run — set baseline with: scripts/validate-fllm-fouc.sh --update${NC}"
      exit 0
    fi

    echo "  Baseline: $BASELINE FOUC-vulnerable files"
    echo "  Current:  $CURRENT_COUNT FOUC-vulnerable files"

    if [[ $CURRENT_COUNT -gt $BASELINE ]]; then
      DELTA=$((CURRENT_COUNT - BASELINE))
      echo ""
      echo -e "${RED}🚨 FLLM-FOUC RATCHET FAILED — vulnerable files INCREASED${NC}"
      echo -e "${RED}   +$DELTA file(s) now have x-show without any x-cloak${NC}"
      echo ""
      echo "Recent vulnerable files (sample):"
      sort -t'|' -k2 -rn "$VIOLATIONS_FILE" | head -10 | while IFS='|' read -r f n; do
        printf "  %3s x-show  %s\n" "$n" "${f#sites/promo/templates/}"
      done
      echo ""
      echo "Fix options:"
      echo "  1. Add x-cloak to top-level x-data scope of the offending file(s)"
      echo "     Pattern:  <section x-data=\"foo()\" x-cloak> ... </section>"
      echo "  2. Mark file exempt: add <!-- FLLM:FOUC_OK --> if x-show is only on"
      echo "     initially-visible elements that don't flicker"
      echo "  3. Update baseline (only if intentional regression — RARE):"
      echo "     scripts/validate-fllm-fouc.sh --update"
      exit 1
    elif [[ $CURRENT_COUNT -lt $BASELINE ]]; then
      DELTA=$((BASELINE - CURRENT_COUNT))
      echo -e "${YELLOW}⬇  FOUC-vulnerable count DECREASED (-$DELTA file(s))${NC}"
      echo -e "${YELLOW}   Update baseline: scripts/validate-fllm-fouc.sh --update${NC}"
      exit 0
    else
      echo -e "${GREEN}[OK]${NC} FOUC-vulnerable count at baseline (no regression)"
      exit 0
    fi
    ;;
  *)
    echo "Usage: $0 [check|--update|--report]"
    exit 2
    ;;
esac
