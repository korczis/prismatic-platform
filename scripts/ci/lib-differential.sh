#!/usr/bin/env bash
# Differential quality-gate comparison (#1930) — shared by
# quality-merge-result.sh and its tests.
#
# Contract: quality-full.sh writes one failed-step line per failure into
# QUALITY_STATUS_FILE, using the EXACT literal strings passed to its fail()
# helper. The baseline file holds the same literals (one per line; lines
# starting with '#' are comments). Because both sides originate from the same
# fail() literals in the same checkout, format drift between them is a code
# change, and test_differential_gate.sh locks the behavior.
#
# POLICY AUTHORITY: the differential semantics ("block regressions against
# main's known failure baseline, tolerate main's pre-existing debt") is an
# OWNER-APPROVED decision (2026-08-16, AskUserQuestion: "differential pre-push
# gate", issue #1930). The absolute gate made every push to main impossible —
# main itself fails 5 quality-full steps, which no branch can fix. This is a
# deliberate policy, not an accidental loosening; reverting to absolute mode
# is a one-line change (delete the baseline file).
#
# GRANULARITY (documented tradeoff): comparison is per-STEP, not per-test or
# per-violation. While "mix test — test failures" sits in the baseline, a new
# failing test inside that step is tolerated. Accepted deliberately: main
# currently fails 5 whole steps, so per-step is the coarsest unit that makes
# pushes possible at all; finer granularity (per-test diff) is follow-up work
# and the baseline is a ratchet that may only shrink.
#
# BASELINE REGENERATION: after main legitimately changes its failure set, run
#   QUALITY_STATUS_FILE=/tmp/qf.status scripts/ci/quality-full.sh || true
#   grep -v '^#' /tmp/qf.status  # inspect, then update
#   .aiad/baselines/quality-full-main-failures.txt (keep the header comments).
# Shrinking is routine; ADDING a line needs the same scrutiny as any ratchet
# loosening (see ZERO ratchet doctrine).

# differential_new_failures BASELINE_FILE STATUS_FILE
#   stdout: failed-step lines present in STATUS_FILE but not in BASELINE_FILE.
#   Baseline comment lines (^#) and blanks are ignored. Missing baseline file
#   means NOTHING is tolerated (absolute mode): every status line is new.
differential_new_failures() {
  local baseline_file="$1" status_file="$2"
  if [ ! -f "$status_file" ]; then
    return 0
  fi
  if [ -f "$baseline_file" ]; then
    comm -13 \
      <(grep -v '^#' "$baseline_file" | grep -v '^[[:space:]]*$' | sort) \
      <(grep -v '^[[:space:]]*$' "$status_file" | sort)
  else
    grep -v '^[[:space:]]*$' "$status_file"
  fi
}

# differential_verdict BASELINE_FILE STATUS_FILE
#   Like differential_new_failures, but treats a missing/EMPTY status file
#   after a quality-full FAILURE as abnormal: quality-full always writes the
#   file when QUALITY_STATUS_FILE is set, so emptiness means it crashed before
#   the summary. Fails closed with a synthetic marker line.
differential_verdict() {
  local baseline_file="$1" status_file="$2"
  if [ ! -s "$status_file" ]; then
    echo "unknown-failure (quality-full produced no status file)"
    return 0
  fi
  differential_new_failures "$baseline_file" "$status_file"
}
