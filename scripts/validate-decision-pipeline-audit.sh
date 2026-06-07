#!/usr/bin/env bash
#
# Decision Pipeline Audit ratchet validator.
#
# Runs `mix prismatic.decision_pipeline.audit --json` and compares the
# resulting violation_count against the locked baseline at
# `.aiad/baselines/decision-pipeline-audit-violations.count`.
#
# Modes:
#   check    (default) — fails if current > baseline; succeeds otherwise
#   --update          — recomputes and overwrites baseline
#   --report          — prints current count without comparing
#
# Exit codes:
#   0  — within or below baseline
#   1  — above baseline (regression)
#   2  — invocation / dependency error
#
set -euo pipefail

# Anchor to repo root regardless of where the caller cd'd.
REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$REPO_ROOT"

BASELINE_FILE=".aiad/baselines/decision-pipeline-audit-violations.count"
MODE="${1:-check}"

if [[ "$MODE" != "check" && "$MODE" != "--update" && "$MODE" != "--report" ]]; then
  echo "Usage: $0 [check|--update|--report]" >&2
  exit 2
fi

# Ensure mix and the audit task are reachable.
if ! command -v mix >/dev/null 2>&1; then
  echo "ERROR: mix not on PATH" >&2
  exit 2
fi

# Run the audit in JSON mode and extract the violation count via jq if
# available, otherwise via grep+sed fallback.
RAW_OUT="$(mix prismatic.decision_pipeline.audit --json 2>/dev/null || true)"

if [[ -z "$RAW_OUT" ]]; then
  echo "ERROR: 'mix prismatic.decision_pipeline.audit --json' produced no output" >&2
  exit 2
fi

# Mix prepends compilation lines (e.g. "==> prismatic_claude") before the JSON
# body. Slice from the first line that begins a JSON object so jq receives valid
# JSON rather than choking on the preamble ("Invalid numeric literal").
JSON_OUT="$(echo "$RAW_OUT" | awk '/^{/,0' || true)"

if [[ -z "$JSON_OUT" ]]; then
  echo "ERROR: No valid JSON found in audit output" >&2
  exit 2
fi

if command -v jq >/dev/null 2>&1; then
  CURRENT="$(echo "$JSON_OUT" | jq -r '.violation_count')"
else
  CURRENT="$(echo "$JSON_OUT" | grep -m1 '"violation_count"' | sed -E 's/.*: *([0-9]+).*/\1/')"
fi

if ! [[ "$CURRENT" =~ ^[0-9]+$ ]]; then
  echo "ERROR: failed to parse violation_count from audit output" >&2
  exit 2
fi

case "$MODE" in
  --report)
    echo "$CURRENT"
    exit 0
    ;;

  --update)
    echo "$CURRENT" > "$BASELINE_FILE"
    echo "✅ Baseline updated: $BASELINE_FILE = $CURRENT"
    exit 0
    ;;

  check)
    if [[ ! -f "$BASELINE_FILE" ]]; then
      echo "ERROR: baseline file missing at $BASELINE_FILE — run with --update to create it" >&2
      exit 2
    fi

    BASELINE="$(tr -d '[:space:]' < "$BASELINE_FILE")"

    if ! [[ "$BASELINE" =~ ^[0-9]+$ ]]; then
      echo "ERROR: baseline value '$BASELINE' is not a number" >&2
      exit 2
    fi

    if [[ "$CURRENT" -gt "$BASELINE" ]]; then
      DELTA=$((CURRENT - BASELINE))
      echo "❌ REGRESSION: $CURRENT decision-pipeline violations (baseline $BASELINE, +$DELTA)" >&2
      echo "   Run 'mix prismatic.decision_pipeline.audit --group=app' to inspect new violations." >&2
      exit 1
    elif [[ "$CURRENT" -lt "$BASELINE" ]]; then
      DELTA=$((BASELINE - CURRENT))
      echo "✅ IMPROVED: $CURRENT violations ($DELTA below baseline $BASELINE)"
      echo "   Consider running '$0 --update' to lock in the lower count."
      exit 0
    else
      echo "✅ STABLE: $CURRENT violations at baseline"
      exit 0
    fi
    ;;
esac
