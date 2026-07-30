#!/usr/bin/env bash
#
# AIAD Commit Gate — canonical runner
# Contract: docs/ai-review/ENFORCEMENT_CONTRACT.md
#
# Job: PERMIT or BLOCK a commit before the commit object exists.
# Never creates, amends, resets, or mutates commits.
# Fails closed on every uncertain path. No `|| true`, no `set +e` around gates.
#
# Exit codes (see contract §3):
#    0  PASS
#   10  EXIT_AI_REVIEW_FAILED
#   11  EXIT_DOCTRINE_FAILED
#   12  EXIT_MISSING_ARTIFACT
#   13  EXIT_HOOK_INTERNAL_ERROR
#   14  EXIT_TIMEOUT
#   15  EXIT_OVERRIDE_REJECTED
#   16  EXIT_NO_VERIFY_SUSPECTED
#   17  EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN
#

set -Eeuo pipefail

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

readonly EXIT_PASS=0
readonly EXIT_AI_REVIEW_FAILED=10
readonly EXIT_DOCTRINE_FAILED=11
readonly EXIT_MISSING_ARTIFACT=12
readonly EXIT_HOOK_INTERNAL_ERROR=13
readonly EXIT_TIMEOUT=14
readonly EXIT_OVERRIDE_REJECTED=15
readonly EXIT_NO_VERIFY_SUSPECTED=16
readonly EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN=17

readonly GATE_VERSION="1.0.0"
readonly CONTRACT_PATH="docs/ai-review/ENFORCEMENT_CONTRACT.md"

# Time budgets (seconds). Configurable via env, fail-closed if unset would cause silent skip.
#
# 90 was below what a real review costs: a 16 KB staged diff measured 132 s, so
# every non-trivial commit hit the ceiling. Measure before lowering this again.
readonly AI_REVIEW_BUDGET="${AIAD_GATE_AI_TIMEOUT:-300}"

# ai_review.sh enforces its own AI_REVIEW_TIMEOUT and defaults it to 120. That
# default is what actually applied here, because this budget was never exported
# to the child - so raising AIAD_GATE_AI_TIMEOUT appeared to do nothing, and a
# review that needed more than 120 s came back as a config error (exit 3) rather
# than a timeout. The budget is now exported at the call site so both agree, and
# the outer `timeout` runs with a grace margin as a backstop for the case where
# the child wedges before arming its own alarm.
readonly AI_REVIEW_GRACE_S="${AIAD_GATE_AI_GRACE:-20}"

# Retry is for infrastructure flakiness only - see run_ai_review().
readonly AI_REVIEW_ATTEMPTS="${AIAD_GATE_AI_ATTEMPTS:-3}"
readonly AI_REVIEW_RETRY_DELAY_S="${AIAD_GATE_AI_RETRY_DELAY:-5}"

# Ceiling on total time spent across ALL attempts, not per attempt.
#
# ai_review.sh returns 3 both for a fast configuration failure and for its own
# timeout, so the gate cannot tell "the CLI died in 200 ms" from "this review
# needs more than the budget" by exit code alone. Retrying is still right - a
# real run passed on its third attempt after two budget-length failures, so
# review duration varies with load rather than being a fixed property of the
# diff - but attempts * (budget + grace) alone would let a commit sit for 16
# minutes. The deadline bounds that: no attempt is started that cannot finish
# inside it, so the worst case is one grace margin over this value.
readonly AI_REVIEW_DEADLINE_S="${AIAD_GATE_AI_DEADLINE:-660}"

readonly DOCTRINE_TIMEOUT="${AIAD_GATE_DOCTRINE_TIMEOUT:-180}"

# ---------------------------------------------------------------------------
# Path resolution
# ---------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR

# Resolve project root: prefer git toplevel, fall back to script's grandparent.
# Use explicit if/else to avoid shell operator-precedence pitfalls with || / &&.
if PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" && [[ -n "$PROJECT_ROOT" ]]; then
  :
else
  PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
fi
readonly PROJECT_ROOT

readonly REPORT_DIR="$PROJECT_ROOT/.aiad/reports/commit-gate"
readonly REPORT_JSON="$REPORT_DIR/latest.json"
readonly REPORT_MD="$REPORT_DIR/latest.md"
readonly AUDIT_PASSED="$PROJECT_ROOT/.aiad/audit/commit-gate-passed.jsonl"
readonly OVERRIDE_POLICY="$SCRIPT_DIR/aiad-override-policy.sh"
readonly AI_REVIEW_SCRIPT="$PROJECT_ROOT/scripts/ai_review.sh"

# ---------------------------------------------------------------------------
# Colors (only when stderr is a tty)
# ---------------------------------------------------------------------------

if [[ -t 2 ]]; then
  RED=$'\033[0;31m'
  GREEN=$'\033[0;32m'
  YELLOW=$'\033[1;33m'
  BLUE=$'\033[0;34m'
  NC=$'\033[0m'
else
  RED=''; GREEN=''; YELLOW=''; BLUE=''; NC=''
fi

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------

_log() {
  local level="$1"; shift
  printf '[%s] [aiad-commit-gate] [%s] %s\n' \
    "$(date -u +%FT%TZ)" "$level" "$*" >&2
}
info()  { _log INFO  "$@"; }
warn()  { _log WARN  "$@"; }
error() { _log ERROR "$@"; }

# Hard-fail wrapper. Used inside the gate to fail closed on any unexpected error.
on_err() {
  local exit_code=$?
  local line_no=$1
  error "internal error at line $line_no (exit=$exit_code)"
  _write_report "ERROR" "$EXIT_HOOK_INTERNAL_ERROR" "internal hook error at line $line_no (exit=$exit_code)" ""
  exit "$EXIT_HOOK_INTERNAL_ERROR"
}
trap 'on_err $LINENO' ERR

# ---------------------------------------------------------------------------
# Report writers
# ---------------------------------------------------------------------------

mkdir -p "$REPORT_DIR" "$(dirname "$AUDIT_PASSED")"

_write_report() {
  local verdict="$1"
  local exit_code="$2"
  local summary="$3"
  local details_json="${4:-}"

  local branch commit_to user host
  branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")"
  commit_to="$(git rev-parse HEAD 2>/dev/null || echo "pre-initial")"
  user="${USER:-$(id -un 2>/dev/null || echo unknown)}"
  host="$(hostname 2>/dev/null || echo unknown)"

  local ts
  ts="$(date -u +%FT%TZ)"

  # Build details fragment (default to empty object if not provided)
  local details
  if [[ -z "$details_json" ]]; then
    details='{}'
  else
    details="$details_json"
  fi

  # JSON (single-line)
  printf '{"version":"%s","ts":"%s","verdict":"%s","exit_code":%d,"summary":%s,"branch":"%s","commit_at_invocation":"%s","user":"%s","hostname":"%s","details":%s}\n' \
    "$GATE_VERSION" "$ts" "$verdict" "$exit_code" "$(_json_string "$summary")" \
    "$branch" "$commit_to" "$user" "$host" "$details" > "$REPORT_JSON"

  # Markdown (human). Format strings that begin with `-` need `printf --` to
  # avoid having `-` parsed as an option flag.
  {
    printf '# AIAD Commit Gate — %s\n\n' "$verdict"
    printf -- '- **Timestamp**: `%s`\n' "$ts"
    printf -- '- **Branch**: `%s`\n' "$branch"
    printf -- '- **User**: `%s@%s`\n' "$user" "$host"
    printf -- '- **Exit code**: `%d`\n' "$exit_code"
    printf -- '- **Contract**: [%s](../../%s)\n\n' "$CONTRACT_PATH" "$CONTRACT_PATH"
    printf '## Summary\n\n%s\n\n' "$summary"
    if [[ -n "$details_json" && "$details_json" != '{}' ]]; then
      printf '## Details (raw)\n\n```json\n%s\n```\n' "$details_json"
    fi
  } > "$REPORT_MD"
}

# Minimal JSON string escaper (handles backslash, quote, newline, tab)
_json_string() {
  local s="${1:-}"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\n'/\\n}"
  s="${s//$'\t'/\\t}"
  s="${s//$'\r'/\\r}"
  printf '"%s"' "$s"
}

# Append a record to the gate-passed audit ledger
_record_pass() {
  local sha="${1:-pre-initial}"
  local branch user host ts
  branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
  user="${USER:-$(id -un 2>/dev/null || echo unknown)}"
  host="$(hostname 2>/dev/null || echo unknown)"
  ts="$(date -u +%FT%TZ)"
  printf '{"ts":"%s","type":"gate_passed","staged_for_commit":"%s","branch":"%s","user":"%s","hostname":"%s"}\n' \
    "$ts" "$sha" "$branch" "$user" "$host" >> "$AUDIT_PASSED"
}

# ---------------------------------------------------------------------------
# Block helper (uniform stderr message + report write + exit)
# ---------------------------------------------------------------------------

block() {
  local exit_code="$1"
  local verdict="$2"
  local summary="$3"
  local details_json="${4:-}"

  _write_report "$verdict" "$exit_code" "$summary" "$details_json"

  printf '\n%s════════════════════════════════════════════════════════════%s\n' "$RED" "$NC" >&2
  printf '%sCOMMIT BLOCKED.%s\n' "$RED" "$NC" >&2
  printf '%sReason: %s%s\n' "$RED" "$summary" "$NC" >&2
  printf '%sReport: %s%s\n' "$YELLOW" "$REPORT_MD" "$NC" >&2
  printf '%sContract: %s%s\n' "$YELLOW" "$PROJECT_ROOT/$CONTRACT_PATH" "$NC" >&2
  printf '%sFix the violation, then retry the commit.%s\n' "$RED" "$NC" >&2
  printf '%s════════════════════════════════════════════════════════════%s\n\n' "$RED" "$NC" >&2

  exit "$exit_code"
}

# ---------------------------------------------------------------------------
# Subgates
# ---------------------------------------------------------------------------

# Detect prior `--no-verify` use in this invocation chain (best-effort).
# Looks for sentinel files or env markers left by the wrapper.
detect_no_verify() {
  if [[ "${GIT_REFLOG_ACTION:-}" == *"--no-verify"* ]]; then
    return 0
  fi
  if [[ -n "${AIAD_NO_VERIFY_SUSPECTED:-}" ]]; then
    return 0
  fi
  return 1
}

# Run the AI review (scripts/ai_review.sh) against staged diff or HEAD.
# Fails closed: missing script -> MISSING; timeout -> TIMEOUT; non-zero -> FAIL.
run_ai_review() {
  if [[ ! -x "$AI_REVIEW_SCRIPT" ]]; then
    block "$EXIT_MISSING_ARTIFACT" "MISSING" \
      "ai_review.sh not found or not executable at $AI_REVIEW_SCRIPT" \
      "{\"missing\":\"$AI_REVIEW_SCRIPT\"}"
  fi

  info "running AI review (budget ${AI_REVIEW_BUDGET}s, up to ${AI_REVIEW_ATTEMPTS} attempt(s))…"

  # Pre-commit has no commit object yet. Reviewing HEAD there inspected the
  # PREVIOUS commit, so a finding on it blocked every later commit — including
  # the one that fixed the finding. Review the staged index instead: that is what
  # is actually about to become a commit (contract §4.1).
  local review_target=(--commit HEAD)
  [[ "${GATE_MODE:-pre-commit}" == "pre-commit" ]] && review_target=(--staged)

  local rc=0
  local attempt=1
  local out=''
  local gate_start=$SECONDS
  local spent=0
  # Comma-separated exit codes of the attempts that failed transiently, so the
  # report shows what was retried instead of hiding it. Kept as a string, not an
  # array: macOS ships bash 3.2, where `${arr[@]}` on an empty array trips set -u.
  local retry_log=''

  while :; do
    # Capture exit code without firing ERR trap. We disable errtrace before the
    # call and restore both options after — `set +e` alone is not enough because
    # `set -E` propagates ERR into command substitutions in some bash versions.
    trap - ERR
    set +e
    # No --preserve-status: we WANT timeout's distinct exit 124 to detect
    # timeouts, and we WANT to convert that into a deterministic TIMEOUT verdict.
    out="$(AI_REVIEW_TIMEOUT="$AI_REVIEW_BUDGET" \
      timeout "$((AI_REVIEW_BUDGET + AI_REVIEW_GRACE_S))" \
      "$AI_REVIEW_SCRIPT" "${review_target[@]}" 2>&1)"
    rc=$?
    set -e
    trap 'on_err $LINENO' ERR

    # Retry infrastructure failures ONLY: a wedged or timed-out CLI (124/137)
    # and ai_review.sh's own setup/CLI failure (3). A FAIL verdict (1|2) is the
    # review working as intended — re-rolling it until it passes would be a
    # bypass with extra steps, so it breaks out on the first attempt. Anything
    # unrecognised also breaks out rather than being retried blind.
    case "$rc" in
      124|137|3) ;;
      *) break ;;
    esac

    retry_log="${retry_log:+$retry_log,}$rc"

    if [[ $attempt -ge $AI_REVIEW_ATTEMPTS ]]; then
      break
    fi

    # Stop before starting an attempt that cannot finish inside the deadline,
    # rather than after burning it. Keeps a slow-but-legitimate review from
    # holding the commit for the full attempts * budget product.
    spent=$((SECONDS - gate_start))
    if [[ $((AI_REVIEW_DEADLINE_S - spent)) -lt $AI_REVIEW_BUDGET ]]; then
      warn "AI review deadline reached (${spent}s of ${AI_REVIEW_DEADLINE_S}s); not starting attempt $((attempt + 1))"
      break
    fi

    warn "AI review attempt ${attempt}/${AI_REVIEW_ATTEMPTS} failed transiently (exit=${rc}); retrying in ${AI_REVIEW_RETRY_DELAY_S}s"
    sleep "$AI_REVIEW_RETRY_DELAY_S"
    attempt=$((attempt + 1))
  done

  spent=$((SECONDS - gate_start))
  local attempt_json="\"attempts\":${attempt},\"transient_exits\":[${retry_log}],\"elapsed_s\":${spent},\"deadline_s\":${AI_REVIEW_DEADLINE_S}"

  # Surface the review's own output when it did not pass. Without this the
  # report carries only the exit code, so an exhausted retry looks identical to
  # a verdict and the developer has to re-run ai_review.sh by hand to find out
  # which it was.
  if [[ $rc -ne 0 && -n "$out" ]]; then
    printf '%s\n' "$out" >&2
  fi

  if [[ $rc -eq 124 || $rc -eq 137 ]]; then
    block "$EXIT_TIMEOUT" "TIMEOUT" \
      "AI review exceeded ${AI_REVIEW_BUDGET}s budget on ${attempt} attempt(s)" \
      "{\"budget_s\":${AI_REVIEW_BUDGET},${attempt_json}}"
  fi

  case "$rc" in
    0)
      if [[ -n "$retry_log" ]]; then
        info "AI review PASS (after ${attempt} attempt(s); transient exits: ${retry_log})"
      else
        info "AI review PASS"
      fi
      return 0
      ;;
    1|2)
      block "$EXIT_AI_REVIEW_FAILED" "FAIL" \
        "AI review reported blocking issues (exit=$rc)" \
        "{\"ai_review_exit\":$rc,${attempt_json}}"
      ;;
    3)
      # Configuration error, still failing after every retry. Contract §3 says
      # fail closed.
      block "$EXIT_MISSING_ARTIFACT" "ERROR" \
        "AI review configuration error (exit=3) on ${attempt} attempt(s); contract §3 mandates fail-closed" \
        "{\"ai_review_exit\":3,${attempt_json}}"
      ;;
    *)
      block "$EXIT_AI_REVIEW_FAILED" "ERROR" \
        "AI review returned unexpected exit code $rc" \
        "{\"ai_review_exit\":$rc,${attempt_json}}"
      ;;
  esac
}

# Doctrine / quality gate — uses `mix check.precommit` when available, but in
# the canonical-runner we only return a verdict; we DO NOT re-execute the full
# mix chain here (the existing `.githooks/pre-commit` already does that). This
# function exists as the integration seam; if AIAD_GATE_DOCTRINE=mix is set,
# we execute the mix layer explicitly.
run_doctrine_check() {
  if [[ "${AIAD_GATE_DOCTRINE:-}" != "mix" ]]; then
    info "doctrine layer delegated to existing pre-commit chain (mix check.precommit)"
    return 0
  fi

  if ! command -v mix >/dev/null 2>&1; then
    block "$EXIT_MISSING_ARTIFACT" "MISSING" \
      "mix binary not on PATH but AIAD_GATE_DOCTRINE=mix requested" \
      "{\"missing\":\"mix\"}"
  fi

  info "running doctrine layer (timeout ${DOCTRINE_TIMEOUT}s)…"

  local rc=0
  trap - ERR
  set +e
  local out
  out="$(timeout "${DOCTRINE_TIMEOUT}" mix check.precommit 2>&1)"
  rc=$?
  set -e
  trap 'on_err $LINENO' ERR

  if [[ $rc -eq 124 || $rc -eq 137 ]]; then
    block "$EXIT_TIMEOUT" "TIMEOUT" \
      "doctrine check exceeded ${DOCTRINE_TIMEOUT}s budget" \
      "{\"timeout_s\":${DOCTRINE_TIMEOUT}}"
  fi

  if [[ $rc -ne 0 ]]; then
    block "$EXIT_DOCTRINE_FAILED" "FAIL" \
      "mix check.precommit failed (exit=$rc)" \
      "{\"mix_exit\":$rc}"
  fi

  info "doctrine layer PASS"
}

# Run the override policy if override metadata is present.
# Returns:
#   0 = no override requested
#   2 = OVERRIDE_ACCEPTED (caller should set $OVERRIDE_ACCEPTED=1)
# Exits via block() on rejection.
run_override_policy() {
  if [[ -z "${AIAD_ALLOW_COMMIT_OVERRIDE:-}" ]]; then
    return 0
  fi

  if [[ ! -x "$OVERRIDE_POLICY" ]]; then
    block "$EXIT_MISSING_ARTIFACT" "MISSING" \
      "override policy script not executable at $OVERRIDE_POLICY but AIAD_ALLOW_COMMIT_OVERRIDE=1 set" \
      "{\"missing\":\"$OVERRIDE_POLICY\"}"
  fi

  info "override requested — invoking policy validator"

  local rc=0
  trap - ERR
  set +e
  "$OVERRIDE_POLICY" --context=pre-commit
  rc=$?
  set -e
  trap 'on_err $LINENO' ERR

  case "$rc" in
    0)
      info "OVERRIDE_ACCEPTED"
      return 2
      ;;
    "$EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN")
      block "$EXIT_PROTECTED_BRANCH_OVERRIDE_FORBIDDEN" "OVERRIDE_REJECTED" \
        "override attempted on protected branch (forbidden by contract §5.5)" \
        "{\"override_rc\":$rc}"
      ;;
    *)
      block "$EXIT_OVERRIDE_REJECTED" "OVERRIDE_REJECTED" \
        "override policy rejected the override (rc=$rc)" \
        "{\"override_rc\":$rc}"
      ;;
  esac
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

main() {
  local mode="${1:-pre-commit}"
  # Exported for run_ai_review, which picks the review target from the phase.
  GATE_MODE="$mode"

  cd "$PROJECT_ROOT"

  printf '%s🛡  AIAD Commit Gate v%s%s — %s\n' "$BLUE" "$GATE_VERSION" "$NC" "$mode" >&2

  # 1. No-verify sentinel (best-effort)
  if detect_no_verify; then
    block "$EXIT_NO_VERIFY_SUSPECTED" "FAIL" \
      "--no-verify use detected (contract §6.1)" \
      '{"detection":"env_or_reflog"}'
  fi

  # 2. Override policy (short-circuits if accepted)
  local override_accepted=0
  local override_rc=0
  trap - ERR
  set +e
  run_override_policy
  override_rc=$?
  set -e
  trap 'on_err $LINENO' ERR
  if [[ $override_rc -eq 2 ]]; then
    override_accepted=1
  fi

  if [[ $override_accepted -eq 1 ]]; then
    info "override accepted — skipping gate execution per policy"
    _write_report "OVERRIDE_ACCEPTED" 0 \
      "override accepted; gates bypassed per policy §5" \
      '{"override":"accepted"}'
    _record_pass "$(git rev-parse HEAD 2>/dev/null || echo pre-initial)-override"
    printf '%s✅ OVERRIDE ACCEPTED — commit may proceed.%s\n' "$GREEN" "$NC" >&2
    exit "$EXIT_PASS"
  fi

  # 3. AI review
  run_ai_review

  # 4. Doctrine (optional, opt-in)
  run_doctrine_check

  # 5. PASS
  _write_report "PASS" 0 "all required gates passed" '{}'
  _record_pass "$(git rev-parse HEAD 2>/dev/null || echo pre-initial)"
  printf '%s✅ AIAD Commit Gate: PASS%s\n' "$GREEN" "$NC" >&2
  exit "$EXIT_PASS"
}

main "$@"
