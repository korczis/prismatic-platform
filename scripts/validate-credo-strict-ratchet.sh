#!/usr/bin/env bash
# Credo --strict count ratchet (GitLab #1643)
#
# Counts the issues an umbrella-wide `mix credo --strict` reports and compares
# the count to the baseline at .aiad/baselines/credo-strict.count. The count may
# only fall: a rise blocks, a fall is recorded with --update.
#
# Credo exits non-zero whenever it finds issues, so its exit code says nothing
# about whether the run produced a usable report. The verdict comes from the
# parsed issue count alone, and a run that yields no usable count has NO VERDICT
# (exit 2, with a named reason). It is never read as zero issues: a timeout used
# to read as "no issues" in the NMND gate (c366b057bc), and this script follows
# that fix (`run_credo` in .gitlab-ci/scripts/credo-nmnd-enforcement.sh).
#
# Usage:
#   scripts/validate-credo-strict-ratchet.sh            # check (default)
#   scripts/validate-credo-strict-ratchet.sh --update   # lower the baseline to current
#   scripts/validate-credo-strict-ratchet.sh --init     # write the first baseline
#   scripts/validate-credo-strict-ratchet.sh --report   # counts by category and check
#
# Exit codes:
#   0  check: current <= baseline; --update/--init/--report: done
#   1  check: current > baseline; --update: refused because current > baseline;
#      --init: refused because a baseline already exists
#   2  NO VERDICT: credo timed out, wrote no report or an unparseable one,
#      excluded source files it could not parse (or not parse in time), or the
#      baseline is missing or not a plain non-negative integer
#   64 usage error
#
# Environment:
#   CREDO_STRICT_TIMEOUT_SECONDS  budget for the credo run (default 900)
#   CREDO_STRICT_KILL_AFTER       seconds between SIGTERM and SIGKILL (default 15)
#   CREDO_STRICT_NICE             nice level for the credo run (default 10)
#   CREDO_STRICT_BASELINE         baseline file (default .aiad/baselines/credo-strict.count
#                                 under the repository root)
#   CREDO_STRICT_JSON             read this prepared credo output instead of running
#                                 mix (test seam); it goes through the same parsing
#
# A partial run is not a measurement. Credo drops every source file whose parse
# fails or exceeds parse_timeout (.credo.exs) and still prints a well-formed
# report, saying so only on stderr. That report counts fewer issues than the
# tree holds, so it would hide a rise in check mode and write a baseline below
# the real count with --update. Either stderr notice is therefore NO VERDICT.

set -uo pipefail

ORIGINAL_PWD="$PWD"
abs_path() {
  case "$1" in
    /*) printf '%s' "$1" ;;
    *) printf '%s/%s' "$ORIGINAL_PWD" "$1" ;;
  esac
}

PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)"
if [[ -n "$PROJECT_ROOT" && -d "$PROJECT_ROOT" ]]; then
  cd "$PROJECT_ROOT" || exit 2
fi

# An explicit override is relative to where the caller stands; the default
# baseline belongs to the repository root, wherever the script is run from.
if [[ -n "${CREDO_STRICT_BASELINE:-}" ]]; then
  BASELINE_FILE="$(abs_path "$CREDO_STRICT_BASELINE")"
else
  BASELINE_FILE="$PWD/.aiad/baselines/credo-strict.count"
fi
PREPARED_JSON=""
if [[ -n "${CREDO_STRICT_JSON:-}" ]]; then
  PREPARED_JSON="$(abs_path "$CREDO_STRICT_JSON")"
fi
TIMEOUT_SECONDS="${CREDO_STRICT_TIMEOUT_SECONDS:-900}"
KILL_AFTER="${CREDO_STRICT_KILL_AFTER:-15}"
NICE_LEVEL="${CREDO_STRICT_NICE:-10}"
MODE="${1:-check}"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
REPORT="$WORK_DIR/credo-strict.json"

no_verdict() {
  echo "Credo --strict ratchet: NO VERDICT ($1)" >&2
  echo "  This is not a pass and not zero issues; re-run when the cause is fixed." >&2
  exit 2
}

# A count is a plain non-negative integer without leading zeros: bash
# arithmetic would read "08" as invalid octal and "010" as eight.
is_count() { [[ "$1" =~ ^(0|[1-9][0-9]*)$ ]]; }

# Stops with NO VERDICT when credo's stderr says it left source files out of
# the analysis (Credo.CLI.Output.complain_about_invalid_source_files and
# complain_about_timed_out_source_files); the excluded files are listed.
reject_partial_run() {
  local stderr_log="$1" reason=""
  [[ -s "$stderr_log" ]] || return 0
  if grep -qF 'could not be parsed correctly and are excluded' "$stderr_log"; then
    reason="credo excluded source files it could not parse"
  elif grep -qF 'were not parsed in the time allotted' "$stderr_log"; then
    reason="credo excluded source files that exceeded parse_timeout"
  fi
  if [[ -n "$reason" ]]; then
    tail -20 "$stderr_log" >&2
    no_verdict "$reason; the report counts only part of the tree"
  fi
}

# Fills $REPORT with a credo JSON report whose .issues is an array, or stops
# with NO VERDICT. The raw output goes to a file of this run alone, so a BEAM
# still shutting down after the timeout signal never writes into what is read.
measure() {
  local raw="$WORK_DIR/raw.out" rc=0 timeout_bin
  command -v jq >/dev/null 2>&1 || no_verdict "jq is not installed"

  if [[ -n "$PREPARED_JSON" ]]; then
    [[ -f "$PREPARED_JSON" ]] || no_verdict "CREDO_STRICT_JSON file not found: $PREPARED_JSON"
    # Said on every run, so a seam leaked into a gate environment is visible.
    echo "Credo --strict ratchet: reading prepared report $PREPARED_JSON (CREDO_STRICT_JSON)," \
      "not running mix credo" >&2
    cp "$PREPARED_JSON" "$raw"
  else
    timeout_bin="$(command -v timeout || command -v gtimeout || true)"
    [[ -n "$timeout_bin" ]] || no_verdict "neither timeout nor gtimeout is installed"
    NO_COLOR=1 nice -n "$NICE_LEVEL" "$timeout_bin" --kill-after="${KILL_AFTER}s" \
      "${TIMEOUT_SECONDS}s" mix credo --strict --format json \
      > "$raw" 2> "$WORK_DIR/stderr.log" || rc=$?
    if [[ "$rc" -eq 124 || "$rc" -eq 137 ]]; then
      no_verdict "mix credo --strict did not finish in ${TIMEOUT_SECONDS}s (exit $rc)"
    fi
    reject_partial_run "$WORK_DIR/stderr.log"
  fi

  # Compilation output or notices can precede the report; it starts at the
  # first line beginning with "{". Anything after it must still parse.
  sed -n '/^{/,$p' "$raw" > "$REPORT"
  if [[ ! -s "$REPORT" ]]; then
    [[ -s "$WORK_DIR/stderr.log" ]] && tail -5 "$WORK_DIR/stderr.log" >&2
    no_verdict "credo produced no JSON report (credo exit $rc)"
  fi
  if ! jq -e '.issues | type == "array"' "$REPORT" >/dev/null 2>&1; then
    no_verdict "credo report is not parseable JSON with an issues array (credo exit $rc)"
  fi
}

current_count() {
  local n
  n="$(jq '.issues | length' "$REPORT" 2>/dev/null)"
  is_count "$n" || no_verdict "could not read the issue count from the report"
  printf '%s' "$n"
}

read_baseline() {
  local b
  [[ -f "$BASELINE_FILE" ]] || no_verdict "baseline file missing: $BASELINE_FILE"
  b="$(cat "$BASELINE_FILE")"
  is_count "$b" || no_verdict "baseline is not a plain non-negative integer: $BASELINE_FILE"
  printf '%s' "$b"
}

case "$MODE" in
  check)
    BASELINE="$(read_baseline)" || exit $?
    measure
    CURRENT="$(current_count)" || exit $?
    echo "Credo --strict ratchet"
    echo "  Baseline: $BASELINE issues"
    echo "  Current:  $CURRENT issues"
    if [[ "$CURRENT" -gt "$BASELINE" ]]; then
      echo "FAILED: credo --strict issues rose by $((CURRENT - BASELINE)) (see --report)"
      exit 1
    elif [[ "$CURRENT" -lt "$BASELINE" ]]; then
      echo "OK: count fell by $((BASELINE - CURRENT)); record it with --update"
    else
      echo "OK: count at baseline"
    fi
    exit 0
    ;;
  --update)
    BASELINE="$(read_baseline)" || exit $?
    measure
    CURRENT="$(current_count)" || exit $?
    echo "  Baseline: $BASELINE issues"
    echo "  Current:  $CURRENT issues"
    if [[ "$CURRENT" -gt "$BASELINE" ]]; then
      echo "REFUSED: current $CURRENT exceeds baseline $BASELINE; the baseline only falls" >&2
      exit 1
    fi
    if [[ "$CURRENT" -lt "$BASELINE" ]]; then
      printf '%s\n' "$CURRENT" > "$BASELINE_FILE"
      echo "Baseline lowered: $BASELINE -> $CURRENT"
    else
      echo "Baseline unchanged: $CURRENT"
    fi
    exit 0
    ;;
  --init)
    if [[ -e "$BASELINE_FILE" ]]; then
      echo "REFUSED: baseline already exists: $BASELINE_FILE (use --update)" >&2
      exit 1
    fi
    measure
    CURRENT="$(current_count)" || exit $?
    mkdir -p "$(dirname "$BASELINE_FILE")"
    printf '%s\n' "$CURRENT" > "$BASELINE_FILE"
    echo "  Current:  $CURRENT issues"
    echo "Baseline written: $CURRENT ($BASELINE_FILE)"
    exit 0
    ;;
  --report)
    measure
    CURRENT="$(current_count)" || exit $?
    echo "Credo --strict report"
    echo "  Current:  $CURRENT issues"
    echo ""
    echo "By category:"
    jq -r '.issues | group_by(.category) | map("\(length)\t\(.[0].category // "unknown")")
      | .[]' "$REPORT" | sort -rn | awk -F'\t' '{ printf "  %6s  %s\n", $1, $2 }'
    echo ""
    echo "Top 20 checks:"
    jq -r '.issues | group_by(.check) | map("\(length)\t\(.[0].check // "unknown")")
      | .[]' "$REPORT" | sort -rn | head -20 | awk -F'\t' '{ printf "  %6s  %s\n", $1, $2 }'
    exit 0
    ;;
  *)
    echo "Usage: $0 [check|--update|--init|--report]" >&2
    exit 64
    ;;
esac
