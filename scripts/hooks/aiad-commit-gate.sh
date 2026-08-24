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
# Two distinct budgets, two distinct names.
#
# AIAD_GATE_AI_ATTEMPT_TIMEOUT bounds ONE reviewer call. AIAD_GATE_AI_TIMEOUT
# bounds the whole review, which is what its name has always suggested to anyone
# setting it. They were previously the same variable, silently multiplied by the
# attempt count — so an operator or CI job that set it to bound the entire review
# got a budget several times larger than intended, and there was no way to express
# "cap the whole thing at N seconds" at all.
#
# The per-attempt figure is sized from real commits, not a guess. The same staged
# diff was reviewed three times on 2026-07-28 in 154s, 229s and over 300s — the
# reviewer's latency varies by more than 2x on identical input, so the budget is
# set for the slow tail, not the median. The earlier 90s and 300s both left
# attempts killed mid-answer, which the gate reported as a TIMEOUT block: a gate
# that cannot pass a passing commit.
#
# ai_review.sh must be told the per-attempt figure (it defaults to its own cap
# otherwise) or the two disagree and the smaller one wins silently.
readonly AI_REVIEW_ATTEMPT_TIMEOUT="${AIAD_GATE_AI_ATTEMPT_TIMEOUT:-600}"
readonly AI_REVIEW_ATTEMPTS="${AI_REVIEW_MAX_ATTEMPTS:-2}"
# Whole-review budget. An explicit AIAD_GATE_AI_TIMEOUT is honoured verbatim —
# it means what it says, and an operator who caps the review at N seconds gets N.
# The derived default is the attempts plus a proportional margin: without the
# margin the outer timeout fires exactly as the last attempt would finish, so a
# run that used its full allowance is always reported as a gate TIMEOUT rather
# than on its merits. Proportional rather than a fixed constant, so it does not
# swamp the small budgets the retry tests configure.
#
# The derived ceiling (~22 min, plus the doctrine layer) is deliberate for the
# pre-commit path and does sit in tension with the FAST loop-speed pillar. It is
# kept because the alternative is worse and was tried twice: at 90s and again at
# 300s per attempt, every review on a normal-sized commit was cut off mid-answer
# and the gate blocked commits it had never actually judged. A gate that cannot
# pass a passing commit costs more loop speed than a slow one.
#
# What reaches the ceiling matters more than its size: a timeout ends the run
# immediately (ai_review.sh does not retry one), so a stalled reviewer costs one
# attempt, not all of them, and an unparseable answer comes back in roughly the
# time a normal review takes. Attempts are held at 2 for the same reason — a
# reviewer that ignores the schema twice is rarely persuaded by a third ask.
#
# Contexts that genuinely need a different shape set AIAD_GATE_AI_ATTEMPT_TIMEOUT
# (per call) or AIAD_GATE_AI_TIMEOUT (whole review); both are honoured verbatim.
readonly AI_REVIEW_TIMEOUT="${AIAD_GATE_AI_TIMEOUT:-$((AI_REVIEW_ATTEMPT_TIMEOUT * AI_REVIEW_ATTEMPTS * 11 / 10 + 5))}"

# A total smaller than a single attempt cannot produce a verdict: the outer
# timeout fires mid-answer every time and the commit is blocked as a gate TIMEOUT
# no matter what the reviewer would have said. Say so rather than failing that way
# repeatedly — the operator asked for something the two budgets cannot both honour.
#
# Written straight to stderr: the logging helpers are defined further down, and
# moving this check below them would put it after path resolution, which is
# already too late to be the first thing an operator sees.
if [[ "$AI_REVIEW_TIMEOUT" -lt "$AI_REVIEW_ATTEMPT_TIMEOUT" ]]; then
  printf '[aiad-commit-gate] [WARN] AIAD_GATE_AI_TIMEOUT=%ss is below the %ss per-attempt budget; every review will be cut off mid-answer. Lower AIAD_GATE_AI_ATTEMPT_TIMEOUT to match.\n' \
    "$AI_REVIEW_TIMEOUT" "$AI_REVIEW_ATTEMPT_TIMEOUT" >&2
fi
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

# Run a command under a deadline, without relying on `timeout`.
#
# 🇨🇿 GNU `timeout` staví na SIGALRM, a ten se v tomhle řetězu git hooků nedoručí:
# 2026-07-28 běžel `timeout -k 15 600 claude -p` 45 minut, zatímco ručně poslaný
# TERM potomka zabil okamžitě — budík tedy nikdy nevystřelil a rozpočet nikdy
# neplatil. `-k` to neřeší, protože vychází ze stejného budíku. Blokovaný SIGALRM
# se dědí v masce signálů a instalace handleru ho neodblokuje.
#
# Combined stdout+stderr goes to $1. Returns the command's exit code, or 124 on
# expiry — the same code `timeout` uses, so callers keep their contract.
#
# Signalling only the direct child is not enough. ai_review.sh runs a reviewer of
# its own, and killing the wrapper leaves that grandchild alive holding the
# inherited stdout — the gate returns TIMEOUT while the hook that called it waits
# on a pipe nobody will close, so the commit stays open anyway. Observed
# 2026-07-28: the gate reported TIMEOUT and reviewer processes were still running
# 20 minutes later. Descendants are therefore killed depth-first.
_kill_tree() {
  local pid="$1" sig="${2:-TERM}" child
  for child in $(pgrep -P "$pid" 2>/dev/null); do
    _kill_tree "$child" "$sig"
  done
  kill "-${sig}" "$pid" 2>/dev/null || true
}

_run_with_deadline() {
  local out_file="$1" seconds="$2"
  shift 2

  "$@" > "$out_file" 2>&1 &
  local child=$!

  local waited=0
  while kill -0 "$child" 2>/dev/null; do
    if [[ $waited -ge $seconds ]]; then
      _kill_tree "$child" TERM

      # Grace, then force. KILL cannot be caught, so this terminates even a
      # child that ignores TERM — the case `timeout` alone cannot handle.
      local grace=0
      while kill -0 "$child" 2>/dev/null && [[ $grace -lt 15 ]]; do
        sleep 1
        grace=$((grace + 1))
      done
      _kill_tree "$child" KILL

      wait "$child" 2>/dev/null || true
      return 124
    fi

    sleep 2
    waited=$((waited + 2))
  done

  local child_rc=0
  wait "$child" || child_rc=$?
  return $child_rc
}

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

# Append a record to the gate-passed audit ledger.
#
# GC-2/GC-3 root-fix (issue: gate-marker sentinel timing bug): this function
# runs from the `pre-commit` hook, BEFORE `git commit` creates the commit
# object it is gating. `git rev-parse HEAD` at that point is necessarily the
# PARENT of the commit-to-be, never the commit itself — there is no git
# operation that can predict the resulting SHA ahead of time (it depends on
# the tree, parent, message and both timestamps, none of which are final
# until `git commit` actually runs). Writing that parent SHA into
# `staged_for_commit` and letting a consumer treat it as "the commit this
# passed for" is what forced `.githooks/pre-push-aiad-gate-marker` onto a
# fuzzy time-window match instead of an exact one (see its own header
# comment, "KNOWN APPROXIMATION").
#
# The honest fix: record what IS knowable at pre-commit time under its own
# name (`parent_at_gate_time`), and mark the field that consumers actually
# need (`resulting_commit`) as `"pending"`. `post-commit-ai-review` — which
# already runs unconditionally after every commit and already computes the
# real `HEAD` correctly — resolves this by rewriting the pending line in
# place with the real SHA once it exists (see that hook for the resolver).
# A record that is never resolved (post-commit hook missing, disabled, or
# the process was killed between the two hooks) stays `"pending"` forever,
# which is honestly what it is — not silently wrong, just incomplete —
# and the pre-push time-window fallback still covers that case exactly as
# before. This function does not change its own fail-closed behavior: a
# failed `git rev-parse` still degrades to a literal string, never to a
# guess.
_record_pass() {
  local parent_sha="${1:-pre-initial}"
  local branch user host ts
  branch="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
  user="${USER:-$(id -un 2>/dev/null || echo unknown)}"
  host="$(hostname 2>/dev/null || echo unknown)"
  ts="$(date -u +%FT%TZ)"
  printf '{"ts":"%s","type":"gate_passed","parent_at_gate_time":"%s","resulting_commit":"pending","staged_for_commit":"%s","branch":"%s","user":"%s","hostname":"%s"}\n' \
    "$ts" "$parent_sha" "$parent_sha" "$branch" "$user" "$host" >> "$AUDIT_PASSED"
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

  info "running AI review (timeout ${AI_REVIEW_TIMEOUT}s)…"

  # Capture exit code without firing ERR trap. We disable errtrace before the
  # call and restore both options after — `set +e` alone is not enough because
  # `set -E` propagates ERR into command substitutions in some bash versions.
  local rc=0
  trap - ERR
  set +e
  local out
  # No --preserve-status: we WANT timeout's distinct exit 124 to detect
  # timeouts, and we WANT to convert that into a deterministic TIMEOUT verdict.
  # Pre-commit has no commit object yet. Reviewing HEAD there inspected the
  # PREVIOUS commit, so a finding on it blocked every later commit — including
  # the one that fixed the finding. Review the staged index instead: that is what
  # is actually about to become a commit (contract §4.1).
  local review_target=(--commit HEAD)
  [[ "${GATE_MODE:-pre-commit}" == "pre-commit" ]] && review_target=(--staged)

  # Hand the inner script the same per-attempt figure. ai_review.sh otherwise
  # applies its own default, and if that is smaller every attempt is killed
  # early while the outer budget still has time left — the gate then blocks a
  # commit that the reviewer never actually got to judge.
  #
  # `env` rather than a `VAR=… cmd` prefix: AI_REVIEW_TIMEOUT is readonly in
  # this shell (it names the OUTER budget here), so the prefix form aborts the
  # assignment with "readonly variable" and the child silently keeps its own
  # default. That failure is invisible — the review still runs, just not on the
  # budget the gate believes it set.
  local deadline_out
  deadline_out="$(mktemp)"

  _run_with_deadline "$deadline_out" "$AI_REVIEW_TIMEOUT" \
    env \
      AI_REVIEW_TIMEOUT="${AI_REVIEW_ATTEMPT_TIMEOUT}" \
      AI_REVIEW_MAX_ATTEMPTS="${AI_REVIEW_ATTEMPTS}" \
      "$AI_REVIEW_SCRIPT" "${review_target[@]}" || rc=$?

  out="$(cat "$deadline_out" 2>/dev/null || true)"
  rm -f "$deadline_out"
  set -e
  trap 'on_err $LINENO' ERR

  if [[ $rc -eq 124 || $rc -eq 137 ]]; then
    block "$EXIT_TIMEOUT" "TIMEOUT" \
      "AI review exceeded ${AI_REVIEW_TIMEOUT}s budget" \
      "{\"timeout_s\":${AI_REVIEW_TIMEOUT}}"
  fi

  case "$rc" in
    0)
      info "AI review PASS"
      return 0
      ;;
    1|2)
      block "$EXIT_AI_REVIEW_FAILED" "FAIL" \
        "AI review reported blocking issues (exit=$rc)" \
        "{\"ai_review_exit\":$rc}"
      ;;
    3)
      # The reviewer was never reached: transport, auth, a missing CLI, or a call
      # that exceeded its per-attempt budget. Contract §3 says fail closed.
      #
      # Deliberately NOT called a configuration error. Exit 3 covers timeouts and
      # unreachable reviewers as well as genuine misconfiguration, and labelling
      # all of them "configuration" reproduces one level up the exact misdiagnosis
      # the retry work removed inside ai_review.sh — people go hunting for broken
      # config while the reviewer was simply slow or unreachable.
      block "$EXIT_MISSING_ARTIFACT" "ERROR" \
        "AI review could not be completed (exit=3): the reviewer was unreachable or exceeded its ${AI_REVIEW_ATTEMPT_TIMEOUT}s per-attempt budget — see .cache/ai_review/review.log and claude_stderr.log" \
        "{\"ai_review_exit\":3,\"attempt_timeout_s\":${AI_REVIEW_ATTEMPT_TIMEOUT}}"
      ;;
    4)
      # The reviewer answered, but never in the required schema — after retries.
      # Still fail closed (an unparseable answer is not a verdict), but say so
      # plainly: reporting this as a configuration error sent people looking for
      # broken config while the real cause sat in the response itself.
      block "$EXIT_AI_REVIEW_FAILED" "ERROR" \
        "AI review produced no parseable verdict after retries (exit=4); the reviewer did not follow the response schema — see .cache/ai_review/last_raw_response.*.txt" \
        "{\"ai_review_exit\":4}"
      ;;
    *)
      block "$EXIT_AI_REVIEW_FAILED" "ERROR" \
        "AI review returned unexpected exit code $rc" \
        "{\"ai_review_exit\":$rc}"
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
  local out doctrine_out
  doctrine_out="$(mktemp)"
  # Same deadline mechanism as the AI layer, and for the same reason: a bare
  # `timeout` here never fired either, which is how a 180s doctrine budget turned
  # into a `mix check.precommit` that sat for half an hour.
  _run_with_deadline "$doctrine_out" "$DOCTRINE_TIMEOUT" mix check.precommit
  rc=$?
  out="$(cat "$doctrine_out" 2>/dev/null || true)"
  rm -f "$doctrine_out"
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

  # NOTE: do NOT re-enable `set -e`/the ERR trap before the `case` below.
  # `return 2` on the accepted path is an intentional non-zero signal to the
  # caller (main(), which is itself invoking this function as a bare
  # statement under `set +e`) — but `set -e`/`set +e` are global shell
  # flags, not function-scoped, so turning errexit back on here would make
  # that `return 2` trip errexit immediately, aborting the whole script
  # before main() ever sees the return value (and before it can run
  # _record_pass for the accepted override). main() already restores both
  # `set -e` and the ERR trap itself right after capturing this function's
  # return code, so it's redundant (and actively harmful) to do it here too.
  # The `block()` calls below exit directly and don't depend on this state.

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
