#!/usr/bin/env bash
# NLLB Broken-Image-Asset ratchet — promo content broken image refs.
#
# Counts markdown `![alt](path)` and frontmatter `image = "..."` refs whose
# target asset does not exist in any static root (sites/promo/static,
# apps/prismatic_web/priv/static). Delegates counting to the
# BrokenImageAssetLink pass (single source of truth for detection logic).
#
# Compares to baseline at .aiad/baselines/promo-broken-images.count and
# FAILS if the count INCREASED (ratchet — count can only go down).
#
# Why this exists alongside the pass:
#
#   - The pass (mix promo.fix_links --passes=broken_image_asset_link)
#     KNOWS how to detect every kind of broken image ref correctly
#     (code-fence stripping, frontmatter parsing, multi-root resolution,
#     query/fragment stripping, exemption marker semantics).
#
#   - This ratchet WRAPS the pass to provide monotonic-decrease
#     enforcement: the absolute count can only go down. Regressions
#     caught before merge; remediation progress measured.
#
#   - The pass is currently NOT in @default_passes because the initial
#     baseline is 161. Once this ratchet is wired, the pass can run on
#     every CI build via this script — the baseline guards CI from
#     breaking on the existing 161.
#
# Per-file exemption: <!-- NLLB:IMG_OK --> (handled inside the pass).
#
# Usage:
#   scripts/validate-promo-broken-images.sh           # check vs baseline
#   scripts/validate-promo-broken-images.sh check     # same as default
#   scripts/validate-promo-broken-images.sh --update  # write current to baseline
#   scripts/validate-promo-broken-images.sh --report  # full violation dump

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

BASELINE_FILE=".aiad/baselines/promo-broken-images.count"
MODE="${1:-check}"
PASS_CMD=(mix promo.fix_links --check --passes=broken_image_asset_link --quiet)

# Run the pass; capture combined output. Pass exits non-zero on
# violations via Mix.raise (`** (Mix) NLLB violations: N`).
run_pass() {
  "${PASS_CMD[@]}" 2>&1 || true
}

# Parse `** (Mix) NLLB violations: N` from output; default 0 if absent
# (= clean tree, pass exited 0).
count_violations() {
  local out
  out="$(run_pass)"
  local n
  n="$(printf '%s\n' "$out" | grep -oE '\*\* \(Mix\) NLLB violations: [0-9]+' \
        | grep -oE '[0-9]+' | tail -1)"
  echo "${n:-0}"
}

case "$MODE" in
  --report|report)
    echo -e "${CYAN}=== NLLB Broken-Image-Asset Full Report ===${NC}"
    run_pass
    exit 0
    ;;
  --update|update)
    mkdir -p "$(dirname "$BASELINE_FILE")"
    CURRENT=$(count_violations)
    echo "$CURRENT" > "$BASELINE_FILE"
    echo -e "${GREEN}[OK]${NC} Baseline updated: $CURRENT broken image refs"

    # Sidecar enriched baseline — sorted violation list + grouped summary.
    # Keeps .count and .json in sync. Failure here is advisory: .count is
    # the load-bearing ratchet; .json is a human-review aid.
    JSON_FILE="${BASELINE_FILE%.count}.json"
    if mix promo.baseline_images_json --output "$JSON_FILE" 2>/dev/null; then
      echo -e "${GREEN}[OK]${NC} JSON sidecar regenerated: $JSON_FILE"
    else
      echo -e "${YELLOW}[WARN]${NC} JSON sidecar NOT regenerated (run \`mix promo.baseline_images_json\` manually)"
    fi
    exit 0
    ;;
  check|"")
    CURRENT=$(count_violations)
    BASELINE=$(cat "$BASELINE_FILE" 2>/dev/null || echo "")

    echo -e "${CYAN}NLLB Broken-Image-Asset Ratchet${NC}"
    if [[ -z "$BASELINE" ]]; then
      echo -e "${YELLOW}  Baseline: <not set>${NC}"
      echo -e "${YELLOW}  Current:  $CURRENT broken image refs${NC}"
      echo -e "${YELLOW}  First run — set baseline with: scripts/validate-promo-broken-images.sh --update${NC}"
      exit 0
    fi

    echo "  Baseline: $BASELINE broken image refs"
    echo "  Current:  $CURRENT broken image refs"

    if (( CURRENT > BASELINE )); then
      DELTA=$((CURRENT - BASELINE))
      echo ""
      echo -e "${RED}NLLB IMAGE RATCHET FAILED — broken image refs INCREASED${NC}"
      echo -e "${RED}   +${DELTA} broken image ref(s) since baseline${NC}"
      echo ""
      echo "Sample violations (top 20):"
      run_pass | grep -E 'Broken image asset' | head -20
      echo ""
      echo "Fix options:"
      echo "  1. Add the missing asset under sites/promo/static/ or apps/prismatic_web/priv/static/"
      echo "  2. Correct the path to point at an existing asset"
      echo "  3. Remove the broken ref"
      echo "  4. Mark file exempt: add <!-- NLLB:IMG_OK --> with one-line justification"
      echo "  5. Update baseline:  scripts/validate-promo-broken-images.sh --update"
      echo "                       (only if intentional regression — RARE)"
      exit 1
    elif (( CURRENT < BASELINE )); then
      DELTA=$((BASELINE - CURRENT))
      echo -e "${YELLOW}Broken-image count DECREASED (-${DELTA})${NC}"
      echo -e "${YELLOW}   Update baseline: scripts/validate-promo-broken-images.sh --update${NC}"
      exit 0
    else
      echo -e "${GREEN}[OK]${NC} Broken-image count at baseline (no regression)"
      exit 0
    fi
    ;;
  *)
    echo "Usage: $0 [check|--update|--report]"
    exit 2
    ;;
esac
