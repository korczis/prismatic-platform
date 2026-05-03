#!/usr/bin/env bash
# Dialyzer baseline ratchet — monotonic-decrease enforcement
# Part of the 95-app systematic dialyzer cleanup campaign (started 2026-05-03).
#
# Counts visible Dialyzer warnings (those NOT silenced by .dialyzer_ignore.exs)
# and compares against the locked baseline. Fails if the count grew.
#
# Modes:
#   check         — verify current ≤ baseline (default; CI mode)
#   --update      — overwrite baseline with current count (after fixes land)
#   --report      — print human-readable report and exit 0
#
# Exit codes:
#   0 — current ≤ baseline
#   1 — current > baseline (regression — REJECT)
#   2 — invalid invocation / missing tooling
set -euo pipefail

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

BASELINE_FILE=".aiad/baselines/dialyzer-warnings.count"
SUPPRESSED_FILE=".aiad/baselines/dialyzer-suppressed.count"
TOTAL_FILE=".aiad/baselines/dialyzer-total.count"
LOG_FILE="${TMPDIR:-/tmp}/dialyzer-validate-$$.log"

mode="${1:-check}"

if [ ! -f "$BASELINE_FILE" ]; then
  echo "ERROR: baseline missing: $BASELINE_FILE" >&2
  exit 2
fi

baseline_visible=$(<"$BASELINE_FILE")

echo "Running mix dialyzer (this may take ~5 minutes; PLT cached)..."
# `--no-check` skips PLT rebuild for speed; assumes PLT is current.
# Output captured to log for parsing; exit code ignored (warnings ≠ failure here).
mix dialyzer --format dialyxir --no-check >"$LOG_FILE" 2>&1 || true

current_visible=$(grep -c '^Legacy warning:' "$LOG_FILE" || echo 0)

# Parse "Total errors: N, Skipped: M, Unnecessary Skips: K" from dialyxir summary
if grep -qE '^Total errors:' "$LOG_FILE"; then
  current_total=$(grep -E '^Total errors:' "$LOG_FILE" | tail -1 | sed -E 's/.*Total errors: ([0-9]+).*/\1/')
  current_suppressed=$(grep -E '^Total errors:' "$LOG_FILE" | tail -1 | sed -E 's/.*Skipped: ([0-9]+).*/\1/')
  current_unnecessary=$(grep -E '^Total errors:' "$LOG_FILE" | tail -1 | sed -E 's/.*Unnecessary Skips: ([0-9]+).*/\1/')
else
  current_total=$current_visible
  current_suppressed=0
  current_unnecessary=0
fi

case "$mode" in
  --update)
    echo "$current_visible" > "$BASELINE_FILE"
    echo "$current_suppressed" > "$SUPPRESSED_FILE"
    echo "$current_total" > "$TOTAL_FILE"
    echo "Baseline updated:"
    echo "  visible:    $current_visible"
    echo "  suppressed: $current_suppressed"
    echo "  total:      $current_total"
    echo "  unnecessary skips: $current_unnecessary"
    rm -f "$LOG_FILE"
    exit 0
    ;;
  --report)
    echo "=== Dialyzer Baseline Report ==="
    echo "Visible warnings:    $current_visible (baseline: $baseline_visible)"
    echo "Suppressed warnings: $current_suppressed"
    echo "Total errors:        $current_total"
    echo "Unnecessary skips:   $current_unnecessary"
    echo ""
    if [ "$current_visible" -gt "$baseline_visible" ]; then
      echo "STATUS: REGRESSION (visible count grew by $((current_visible - baseline_visible)))"
    elif [ "$current_visible" -lt "$baseline_visible" ]; then
      echo "STATUS: IMPROVEMENT (visible count dropped by $((baseline_visible - current_visible))) — run with --update to lock"
    else
      echo "STATUS: PASS (at baseline)"
    fi
    rm -f "$LOG_FILE"
    exit 0
    ;;
  check|"")
    if [ "$current_visible" -gt "$baseline_visible" ]; then
      echo "FAIL: dialyzer warnings increased: $baseline_visible → $current_visible (+$((current_visible - baseline_visible)))" >&2
      echo "" >&2
      echo "New warnings appeared. Either:" >&2
      echo "  1. Fix the new warnings (preferred — see docs/architecture/dialyzer_cleanup_campaign.md)" >&2
      echo "  2. Run \`scripts/validate-dialyzer-baseline.sh --update\` to lock the new (higher) baseline (DISCOURAGED)" >&2
      echo "" >&2
      echo "Full log: $LOG_FILE" >&2
      exit 1
    fi
    echo "PASS: dialyzer visible warnings $current_visible ≤ baseline $baseline_visible"
    rm -f "$LOG_FILE"
    exit 0
    ;;
  *)
    echo "ERROR: unknown mode: $mode (use check, --update, or --report)" >&2
    exit 2
    ;;
esac
