#!/bin/bash
set -euo pipefail

#
# AI Review System - Local Loop Architecture
#
# Claude Code post-change hook with Codex review integration
# Implements production-ready review pipeline with deterministic decision making
#
# Architecture:
# Claude Code Change → Post-Change Hook → Codex Review → JSON Output → Gate Decision
#                                                                       ↓
#                                                           PASS: Continue
#                                                           FAIL: Fix or Override
#
# Author: Tomáš Korcak (korczis)
# Version: 1.0.0
# License: GHL
#

# ============================================================================
# CONFIGURATION
# ============================================================================

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Base directories — can be overridden via env for testing
REVIEW_CACHE_DIR="${AI_REVIEW_CACHE_DIR:-$PROJECT_ROOT/.cache/ai_review}"
REVIEW_LOG_FILE="$REVIEW_CACHE_DIR/review.log"
OVERRIDE_FILE="$REVIEW_CACHE_DIR/override.json"

# Timeouts and limits — can be overridden via env
# Budget for ONE reviewer call, not for the whole review. Measured, not guessed:
# the same staged diff reviewed in 154s, 229s and over 300s on 2026-07-28, so the
# figure is set for the slow tail rather than the median. The former 120s killed
# every attempt on a normal-sized commit mid-answer, and the result surfaced as an
# unreachable reviewer. Exceeding this ends the run — see the retry loop for why a
# timeout is not worth another attempt. The commit gate overrides this with its
# own per-attempt figure.
AI_REVIEW_TIMEOUT="${AI_REVIEW_TIMEOUT:-600}"
AI_REVIEW_MAX_DIFF_SIZE="${AI_REVIEW_MAX_DIFF_SIZE:-102400}"

# Prompt file path — can be overridden via env
REVIEW_PROMPT_FILE="${AI_REVIEW_PROMPT_FILE:-$PROJECT_ROOT/.claude/prompts/codex_review.md}"

# Model identifiers, one per transport. Named constants so the commit gate can
# ask for them (`--print-model`) and key its verdict cache on the model that
# will actually review; a cached PASS from one model must never stand in for a
# review by another.
readonly AI_REVIEW_CLI_MODEL="sonnet"
readonly AI_REVIEW_API_MODEL="claude-sonnet-4-6"

# Sentinel used in place of a commit-ish when reviewing the staged index.
#
# Pre-commit has no commit object to review. The gate previously fell back to HEAD,
# which meant it inspected the PREVIOUS commit: a finding there blocked every
# subsequent commit, including the one that fixed it.
#
# Note this is NOT an inert string to git: `:<path>` is valid rev-parse syntax for
# stage 0 of the index, so `git rev-parse ":staged"` would resolve if a path named
# `staged` were ever tracked at the repo root. Nothing may therefore rely on it
# failing to parse — code that must not run in staged mode compares against this
# constant explicitly instead.
readonly STAGED_REF=":staged"

# Colors for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m' # No Color

# ============================================================================
# LOGGING & ERROR HANDLING
# ============================================================================

log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    echo "[${timestamp}] [${level}] ${message}" | tee -a "$REVIEW_LOG_FILE" >&2
}

info() { log "INFO" "$@"; }
warn() { log "WARN" "$@"; }
error() { log "ERROR" "$@"; }
debug() { [[ "${DEBUG:-}" == "1" ]] && log "DEBUG" "$@" || true; }

# 3, not 1. Exit 1 is this script's REVIEW FAIL — "I read the diff and it must
# not merge". Every die() site is a configuration or usage error: git missing,
# jq missing, prompt file absent, unknown argument. Exiting 1 for those blames
# the commit for the operator's environment, and the commit gate reports it as a
# blocking review finding the author cannot act on.
#
# The intent was already expressed at the call site — `setup_environment || exit 3`
# — but `die` exits directly, so that guard never ran.
die() {
    error "$@"
    exit 3
}

# Resolve the model id the review WOULD use, without running anything.
#
# Mirrors the transport selection in setup_environment exactly; the two must not
# drift, or the commit gate's verdict cache would be keyed on a model that is
# not the one reviewing. Prints nothing and returns 3 when no reviewer is
# configured — the caller must treat that as "unknown", never as a usable id.
resolve_model_id() {
    if [[ "${AI_REVIEW_PROVIDER:-}" == "mock" ]]; then
        echo "mock"
        return 0
    fi
    if command -v claude >/dev/null 2>&1; then
        echo "claude-cli:${AI_REVIEW_CLI_MODEL}"
        return 0
    fi
    if [[ -n "${ANTHROPIC_API_KEY:-}" ]]; then
        echo "anthropic-api:${AI_REVIEW_API_MODEL}"
        return 0
    fi
    return 3
}

setup_environment() {
    mkdir -p "$REVIEW_CACHE_DIR"
    touch "$REVIEW_LOG_FILE"

    # Ensure required tools are available
    command -v git >/dev/null 2>&1 || die "Git is required"
    command -v jq >/dev/null 2>&1 || die "jq is required for JSON processing"

    # Verify prompt file exists (critical contract)
    if [[ ! -f "$REVIEW_PROMPT_FILE" ]]; then
        die "CRITICAL: AI review prompt file not found: $REVIEW_PROMPT_FILE"
    fi

    # Check for mock provider (for deterministic testing).
    #
    # Selecting it here is NOT the same as being allowed to use it: the mock is
    # refused before it can judge the index a commit is being made from. See
    # mock_provider_is_forbidden() for the containment rule and why it exists.
    if [[ "${AI_REVIEW_PROVIDER:-}" == "mock" ]]; then
        CLAUDE_CLI="mock"
        info "Mock provider enabled (AI_REVIEW_PROVIDER=mock) — not valid for the index under commit"
        return 0
    fi

    # Check for Claude Code CLI (if available)
    if command -v claude >/dev/null 2>&1; then
        CLAUDE_CLI="claude"
    elif [[ -n "${ANTHROPIC_API_KEY:-}" ]]; then
        CLAUDE_CLI="curl"
    else
        warn "No Claude CLI or API key found - review will be skipped"
        CLAUDE_CLI=""
    fi
}

# ============================================================================
# MOCK PROVIDER CONTAINMENT
# ============================================================================
#
# AI_REVIEW_PROVIDER=mock synthesises a verdict without a reviewer. With the
# default AI_REVIEW_MOCK_RESULT=pass that verdict is
# {"review_status":"PASS", ..., "decision":{"allow_merge":true}} and this script
# exits 0 — which the commit gate turns into a genuine `gate_passed` record in
# the audit ledger. Until this guard existed, the only thing standing between
# `AI_REVIEW_PROVIDER=mock git commit` and a passed canonical gate was a comment
# reading "for deterministic testing": a one-variable authorization bypass
# available to anyone, leaving an audit trail indistinguishable from a review
# that actually happened.
#
# The mock cannot simply be removed — the regression suites depend on it to
# drive the retry, timeout, transport-failure and schema paths deterministically
# with no network (scripts/tests/test_ai_review_system.sh,
# test/scripts/test_ai_review_invocation.sh, test/scripts/test_commit_gate_wiring.sh,
# and the `just ai-review-mock-*` recipes).
#
# What separates those callers from a commit is not an env var they set — it is
# WHICH INDEX is under review. A real `git commit` reviews the index git is about
# to turn into a commit. Every staged-mode test instead builds a throwaway index
# with `mktemp` + `read-tree` + `update-index` precisely so the developer's real
# index stays untouched (seed_throwaway_index / run_staged_probe).
#
# Hence the rule: in --staged mode the mock may only judge an index that is NOT
# the one git commits from. That means GIT_INDEX_FILE must be set AND point
# outside the git directory. Unset (the normal commit case) is refused, and so is
# anything resolving inside $GIT_DIR — git's own `next-index-*` temporaries live
# there, which is what `git commit -a` and partial commits hand to the hook.
#
# Commit-ish reviews (`--commit <sha>`) are not gated: they judge history that
# already exists, and they are how the suites and the `just` recipes exercise the
# mock. They are also the only mock surface left, so the log line above marks it.
#
# Residual, stated rather than hidden: someone who builds their own index outside
# $GIT_DIR and points both GIT_INDEX_FILE and `git commit` at it can still pair it
# with the mock. That is a deliberate index-forging manoeuvre with two conspiring
# variables — not the single flag this closes — and unlike that flag it leaves
# GIT_INDEX_FILE in the environment for an audit to find.

# Absolute, symlink-resolved path. Kept dependency-free: `realpath` is not
# present on stock macOS, and the guard must not degrade to "allow" on a machine
# that lacks a coreutils binary.
_absolute_path() {
    local raw="${1:-}"
    [[ -n "$raw" ]] || return 1
    [[ "$raw" == /* ]] || raw="$PWD/$raw"

    local dir base resolved
    dir="$(dirname "$raw")"
    base="$(basename "$raw")"
    resolved="$(cd "$dir" 2>/dev/null && pwd -P)" || resolved=""

    if [[ -n "$resolved" ]]; then
        printf '%s/%s' "${resolved%/}" "$base"
    else
        printf '%s' "$raw"
    fi
}

# Returns 0 (true) when the mock must NOT be honoured for this review target.
#
# Fails closed at every step: if the index under review cannot be identified, it
# is treated as the real one.
mock_provider_is_forbidden() {
    local commit_hash="${1:-HEAD}"

    # Only staged mode authorizes a commit object that does not exist yet.
    [[ "$commit_hash" == "$STAGED_REF" ]] || return 1

    local index_file="${GIT_INDEX_FILE:-}"

    # Unset means git's default, $GIT_DIR/index — exactly what `git commit`
    # turns into a commit.
    [[ -n "$index_file" ]] || return 0

    local resolved_index
    resolved_index="$(_absolute_path "$index_file")" || return 0
    [[ -n "$resolved_index" ]] || return 0

    # Any index living inside the git directory (or, for worktrees, the common
    # dir) belongs to git itself: .git/index, and the next-index-* temporaries
    # that a partial or `-a` commit hands to the pre-commit hook.
    local dir_spec resolved_dir
    for dir_spec in "$(git rev-parse --absolute-git-dir 2>/dev/null || true)" \
                    "$(git rev-parse --git-common-dir 2>/dev/null || true)"; do
        [[ -n "$dir_spec" ]] || continue
        resolved_dir="$(_absolute_path "$dir_spec")" || continue
        [[ -n "$resolved_dir" ]] || continue
        if [[ "$resolved_index" == "$resolved_dir" || "$resolved_index" == "${resolved_dir%/}"/* ]]; then
            return 0
        fi
    done

    # Neither git directory could be resolved: no way to tell a throwaway index
    # from the real one, so refuse.
    if ! git rev-parse --absolute-git-dir >/dev/null 2>&1; then
        return 0
    fi

    return 1
}

# ============================================================================
# GIT DIFF ANALYSIS
# ============================================================================

get_recent_changes() {
    local commit_hash="${1:-HEAD}"
    local max_size="${2:-$AI_REVIEW_MAX_DIFF_SIZE}"

    debug "Getting changes for: $commit_hash"

    # The exit status is captured outside the command substitution.
    #
    # `x=$(cmd || { warn; return 1; })` does not do what it appears to: `return`
    # inside `$(...)` leaves only the subshell, so the function carried on with an
    # empty diff and reported success. Since perform_review reads an empty diff as
    # "no changes" and short-circuits to PASS, a git failure — index lock
    # contention, a corrupt index, an unreadable object — was indistinguishable
    # from a clean tree and waved the commit through. That is the opposite of the
    # fail-closed contract this gate exists to uphold.
    local diff_output diff_rc=0
    if [[ "$commit_hash" == "$STAGED_REF" ]]; then
        # Pre-commit: the commit object does not exist yet, so the only thing that
        # can be reviewed is what is about to become it.
        diff_output=$(git diff --cached 2>/dev/null) || diff_rc=$?

        if [[ $diff_rc -ne 0 ]]; then
            warn "Failed to read the staged diff (git exit ${diff_rc})"
            return 1
        fi
    else
        diff_output=$(git show --format="" "$commit_hash" 2>/dev/null) || diff_rc=$?

        if [[ $diff_rc -ne 0 ]]; then
            warn "Failed to read the diff for commit $commit_hash (git exit ${diff_rc})"
            return 1
        fi
    fi

    local diff_size=${#diff_output}
    if [[ $diff_size -gt $max_size ]]; then
        warn "Diff too large (${diff_size} chars > ${max_size} limit) - truncating"
        diff_output=$(echo "$diff_output" | head -c "$max_size")
        diff_output="$diff_output\n\n[TRUNCATED - diff too large]"
    fi

    echo "$diff_output"
}

# Human-readable subject for whatever is under review.
#
# In staged mode there is deliberately no subject. Git's hook contract states that
# pre-commit "is invoked before obtaining the proposed commit log message", so
# .git/COMMIT_EDITMSG still holds a stale message at that point — from a previous
# attempt, an amend, or a merge. Feeding that to the reviewer would describe the
# diff with someone else's message, which is the same review-stale-state bug the
# --staged mode exists to remove. Better to say plainly that there is no message.
describe_subject() {
    local commit_hash="${1:-HEAD}"

    if [[ "$commit_hash" == "$STAGED_REF" ]]; then
        echo "(staged changes; commit message not yet available at pre-commit)"
        return
    fi

    git log -1 --pretty=format:"%s" "$commit_hash" 2>/dev/null || echo "Unknown commit"
}

get_changed_files() {
    local commit_hash="${1:-HEAD}"

    if [[ "$commit_hash" == "$STAGED_REF" ]]; then
        git diff --cached --name-only 2>/dev/null || {
            warn "Failed to get staged file list"
            echo ""
        }
        return
    fi

    git diff-tree --no-commit-id --name-only -r "$commit_hash" 2>/dev/null || {
        warn "Failed to get changed files for commit $commit_hash"
        echo ""
    }
}

# ============================================================================
# CODEX REVIEW INTEGRATION
# ============================================================================

generate_review_prompt() {
    local diff_content="$1"
    local changed_files="$2"
    local commit_message="$3"

    cat << EOF
# Code Review Analysis Request

You are a senior software engineer performing a focused code review. Analyze the provided changes and return a JSON response with specific findings.

## Review Policy (NO BIKESHEDDING)
Focus ONLY on:
- Correctness issues
- Edge cases not handled
- Regression risks
- Test completeness gaps
- Contract breakage
- Security vulnerabilities
- Performance cliffs
- Scope creep

## Blocker Taxonomy
- P0: Correctness/Security (hard block)
- P1: Regression/Test gaps (hard block)
- P2: Maintainability (warning only)

## Changes to Review

**Commit Message:**
\`\`\`
$commit_message
\`\`\`

**Changed Files:**
\`\`\`
$changed_files
\`\`\`

**Diff:**
\`\`\`diff
$diff_content
\`\`\`

## Required JSON Response Format

Return ONLY a valid JSON object with this exact structure:

\`\`\`json
{
  "review_status": "PASS|FAIL|WARNING",
  "summary": "Brief summary of review findings",
  "findings": [
    {
      "severity": "P0|P1|P2",
      "category": "correctness|regression|security|performance|tests|maintainability",
      "file": "filename",
      "line": "line_number_or_null",
      "message": "Clear description of the issue",
      "suggestion": "Specific fix recommendation"
    }
  ],
  "decision": {
    "allow_merge": true|false,
    "requires_override": true|false,
    "reasoning": "Why this decision was made"
  }
}
\`\`\`

IMPORTANT:
- Return ONLY the JSON, no other text
- P0/P1 findings = "FAIL" status and allow_merge: false
- P2 findings only = "WARNING" status and allow_merge: true
- No findings = "PASS" status and allow_merge: true
- Be precise and actionable in findings
EOF
}

# Run a command under a deadline, without relying on `timeout`.
#
# 🇨🇿 Proč ne `timeout`: GNU `timeout` staví na SIGALRM, a v řetězu git hooků
# spuštěném uvnitř Claude Code session ten budík nikdy nedojde — 2026-07-28 běžel
# `timeout -k 15 600 claude -p` 45 minut, a potomek zemřel na TERM poslaný ručně
# okamžitě. Časovač tedy vůbec nevystřelil; ani `-k` na tom nic nezmění, protože
# ten se odvíjí od stejného budíku. Blokovaný SIGALRM se dědí v masce signálů a
# instalace handleru ho neodblokuje. Hlídač postavený na `sleep` a `kill -0`
# nezávisí na doručení signálu, takže rozpočet platí i tam.
#
# stdout of the command goes to $1; returns the command's exit code, or 124 on
# expiry — matching `timeout`, so callers keep their existing contract.
#
# Descendants are killed depth-first, not just the direct child: the reviewer CLI
# spawns its own processes, and leaving them alive keeps the inherited stdout open
# so whoever called this waits on a pipe nobody will close.
kill_tree() {
    local pid="$1" sig="${2:-TERM}" child
    for child in $(pgrep -P "$pid" 2>/dev/null); do
        kill_tree "$child" "$sig"
    done
    kill "-${sig}" "$pid" 2>/dev/null || true
}

run_with_deadline() {
    local out_file="$1" err_file="$2" seconds="$3" stdin_file="$4"
    shift 4

    "$@" < "$stdin_file" > "$out_file" 2> "$err_file" &
    local child=$!

    local waited=0
    while kill -0 "$child" 2>/dev/null; do
        if [[ $waited -ge $seconds ]]; then
            kill_tree "$child" TERM

            # Grace, then force. A KILL cannot be caught, so this terminates even
            # a child that ignores TERM — the case a bare `timeout` cannot handle.
            local grace=0
            while kill -0 "$child" 2>/dev/null && [[ $grace -lt 15 ]]; do
                sleep 1
                grace=$((grace + 1))
            done
            kill_tree "$child" KILL

            wait "$child" 2>/dev/null || true
            return 124
        fi

        sleep 1
        waited=$((waited + 1))
    done

    local rc=0
    wait "$child" || rc=$?
    return $rc
}

call_claude_api() {
    local prompt="$1"
    local temp_file="$REVIEW_CACHE_DIR/prompt.txt"

    echo "$prompt" > "$temp_file"

    if [[ "$CLAUDE_CLI" == "mock" ]]; then
        # Deterministic mock mode for testing — no network, no API key required
        local mock_result="${AI_REVIEW_MOCK_RESULT:-pass}"
        case "$mock_result" in
            pass)
                echo '{"review_status": "PASS", "summary": "Mock review: PASS", "findings": [], "decision": {"allow_merge": true, "requires_override": false, "reasoning": "Mock mode: auto-pass"}}'
                ;;
            warning)
                echo '{"review_status": "WARNING", "summary": "Mock review: WARNING", "findings": [{"level": "P2", "file": "test.ex", "issue": "Mock finding"}], "decision": {"allow_merge": true, "requires_override": false, "reasoning": "Mock mode: P2 only"}}'
                ;;
            fail)
                echo '{"review_status": "FAIL", "summary": "Mock review: FAIL", "findings": [{"level": "P0", "file": "test.ex", "issue": "Mock failure"}], "decision": {"allow_merge": false, "requires_override": true, "reasoning": "Mock mode: P0 issue"}}'
                ;;
            call_failure)
                # The call itself fails — no response at all. Distinct from a
                # malformed response and must be reported as such.
                local counter="${AI_REVIEW_MOCK_STATE:-$REVIEW_CACHE_DIR/mock_attempts}"
                local seen=0
                [[ -f "$counter" ]] && seen=$(cat "$counter" 2>/dev/null || echo 0)
                echo "$((seen + 1))" > "$counter"

                error "Mock: simulated reviewer transport failure"
                return 1
                ;;
            prose_then_call_failure)
                # Mixed sequence: the reviewer answers unparseably, then goes
                # away. The final cause is that it is unreachable, and a sticky
                # "we got a response once" flag reported it as a schema failure.
                local counter="${AI_REVIEW_MOCK_STATE:-$REVIEW_CACHE_DIR/mock_attempts}"
                local seen=0
                [[ -f "$counter" ]] && seen=$(cat "$counter" 2>/dev/null || echo 0)
                seen=$((seen + 1))
                echo "$seen" > "$counter"

                if [[ $seen -le 1 ]]; then
                    echo '**Review: PASS** — everything looks fine to me.'
                else
                    error "Mock: simulated reviewer transport failure"
                    return 1
                fi
                ;;
            call_timeout)
                # Exit 124 is what `timeout` reports. Retrying it costs another
                # full budget for the same answer, so the loop must stop here —
                # this mock exists to prove it does.
                local counter="${AI_REVIEW_MOCK_STATE:-$REVIEW_CACHE_DIR/mock_attempts}"
                local seen=0
                [[ -f "$counter" ]] && seen=$(cat "$counter" 2>/dev/null || echo 0)
                echo "$((seen + 1))" > "$counter"

                error "Mock: simulated reviewer timeout"
                return 124
                ;;
            slow_prose_then_json)
                # Slow AND unparseable on the first attempt, so the run really
                # spans two calls. A mock that returns a valid verdict on the
                # first call cannot exercise the budget across retries at all —
                # it never retries.
                local counter="${AI_REVIEW_MOCK_STATE:-$REVIEW_CACHE_DIR/mock_attempts}"
                local seen=0
                [[ -f "$counter" ]] && seen=$(cat "$counter" 2>/dev/null || echo 0)
                seen=$((seen + 1))
                echo "$seen" > "$counter"

                sleep "${AI_REVIEW_MOCK_SLEEP:-1}"

                if [[ $seen -le 1 ]]; then
                    echo '**Review: PASS** — slow, and no JSON this time.'
                else
                    echo '{"review_status": "PASS", "summary": "Mock review: slow, recovered on retry", "findings": [], "decision": {"allow_merge": true, "requires_override": false, "reasoning": "Mock mode: slow retry"}}'
                fi
                ;;
            prose)
                # A verdict stated in words only. Must NOT be honoured — reading
                # a decision out of prose is guessing, not enforcement.
                echo '**Review: PASS (with one P2 advisory).** Everything checks out; the arithmetic is correct and all tests pass locally.'
                ;;
            json_in_prose)
                echo 'Here is my review of the staged changes:'
                echo '{"review_status": "PASS", "summary": "Mock review: JSON wrapped in prose", "findings": [], "decision": {"allow_merge": true, "requires_override": false, "reasoning": "Mock mode: prose-wrapped"}}'
                echo 'Let me know if you want more detail.'
                ;;
            fenced)
                # Regression guard for the 2026-05-04 incident.
                echo '```json'
                echo '{"review_status": "PASS", "summary": "Mock review: fenced", "findings": [], "decision": {"allow_merge": true, "requires_override": false, "reasoning": "Mock mode: fenced"}}'
                echo '```'
                ;;
            prose_then_json)
                # Drives the retry path: prose first, valid JSON afterwards. The
                # counter file is per-invocation state, cleaned up by the caller.
                local counter="${AI_REVIEW_MOCK_STATE:-$REVIEW_CACHE_DIR/mock_attempts}"
                local seen=0
                [[ -f "$counter" ]] && seen=$(cat "$counter" 2>/dev/null || echo 0)
                seen=$((seen + 1))
                echo "$seen" > "$counter"

                if [[ $seen -le 1 ]]; then
                    echo '**Review: PASS** — no JSON this time.'
                else
                    echo '{"review_status": "PASS", "summary": "Mock review: recovered on retry", "findings": [], "decision": {"allow_merge": true, "requires_override": false, "reasoning": "Mock mode: retry"}}'
                fi
                ;;
            *)
                error "Invalid mock result: $mock_result (expected: pass|warning|fail|prose|json_in_prose|fenced|prose_then_json)"
                return 1
                ;;
        esac
    elif [[ "$CLAUDE_CLI" == "claude" ]]; then
        # Use Claude CLI if available. Model alias 'sonnet' resolves to current
        # Sonnet release (claude-sonnet-4-6 as of 2026-05-03); was hardcoded to
        # claude-3-sonnet-20240229 which reached EOL 2025-07-21 — every commit
        # was failing silently with "Claude CLI call failed or timed out" until
        # the 2>/dev/null swallowed the deprecation error.
        # 2026-05-04: stderr captured to log file (was 2>/dev/null) — silent
        # error swallowing was masking JSON validation failures and gh remote
        # push blocks. Errors now surface in $REVIEW_CACHE_DIR/claude_stderr.log.
        local stderr_log="$REVIEW_CACHE_DIR/claude_stderr.log"
        # Rotate stderr log if >200 lines (matches scripts/deployment-health-dashboard.sh pattern)
        if [[ -f "$stderr_log" && $(wc -l <"$stderr_log") -gt 200 ]]; then
            tail -n 200 "$stderr_log" > "${stderr_log}.tmp" && mv "${stderr_log}.tmp" "$stderr_log"
        fi
        # -p (print mode) is REQUIRED for non-interactive piped-stdin use;
        # without it the CLI waits for an interactive session and hangs until
        # the timeout, surfacing as "Claude CLI call failed or timed out"
        # with an empty stderr log.
        local cli_rc=0
        local cli_out="$REVIEW_CACHE_DIR/claude_stdout.txt"

        # run_with_deadline, not `timeout` — see its comment: the alarm `timeout`
        # depends on does not arrive in this hook chain, so the budget was never
        # enforced at all.
        #
        # --tools "" closes the agentic loop. `claude -p` is not one completion;
        # without this the reviewer treats the diff as a starting point and goes
        # off to read the repository. Measured on commit f871cad6f1: 13 turns and
        # 12 Bash calls against scripts/hooks/aiad-commit-gate.sh, 364s wall
        # clock. Prose-only diffs finished in ~25s because prose does not invite
        # verification — so the same push reviewed some commits and hung on
        # others, and it was never about diff size (the largest diff in that push
        # passed at 73 KB; the smallest failure was 6 KB).
        #
        # Two consequences beyond cost. A reviewer that reads worktree state
        # returns a verdict depending on files the commit does not contain — so
        # the verdict is not a function of what is being reviewed. And a tooled
        # session running in the repository working directory has Bash against
        # the very index it is reviewing, which is the capability class behind
        # #1935 and a live suspect in the observed staged-set corruption.
        #
        # --strict-mcp-config keeps ambient MCP servers out: their startup cost
        # and tool surface would otherwise leak into the gate.
        # --effort low bounds reasoning tokens, which alone measured 126s on a
        # code diff.
        run_with_deadline "$cli_out" "$stderr_log" "$AI_REVIEW_TIMEOUT" "$temp_file" \
            claude -p --model "$AI_REVIEW_CLI_MODEL" --tools "" --strict-mcp-config --effort low || cli_rc=$?

        [[ $cli_rc -eq 0 ]] && cat "$cli_out"

        if [[ $cli_rc -ne 0 ]]; then
            if [[ $cli_rc -eq 124 || $cli_rc -eq 137 ]]; then
                error "Claude CLI exceeded the ${AI_REVIEW_TIMEOUT}s per-attempt budget"
            else
                error "Claude CLI call failed (exit ${cli_rc})"
            fi

            if [[ -s "$stderr_log" ]]; then
                error "Claude CLI stderr (first 500 chars):"
                head -c 500 "$stderr_log" | while IFS= read -r line; do
                    error "  $line"
                done
            fi

            # Propagate 124 so the retry loop can tell a timeout apart from a
            # transient failure. Retrying a timeout costs another full budget to
            # learn the same thing, and three of those overrun the gate's outer
            # timeout — the run is then reported as a gate TIMEOUT rather than as
            # the reviewer being too slow.
            return "$cli_rc"
        fi
    elif [[ "$CLAUDE_CLI" == "curl" && -n "${ANTHROPIC_API_KEY:-}" ]]; then
        # Use API directly
        local payload
        payload=$(jq -n \
            --arg model "$AI_REVIEW_API_MODEL" \
            --arg content "$prompt" \
            '{
                model: $model,
                max_tokens: 4000,
                messages: [{role: "user", content: $content}]
            }')

        # Same deadline mechanism as the CLI path, and for the same reason.
        local api_out="$REVIEW_CACHE_DIR/api_stdout.json"
        local api_err="$REVIEW_CACHE_DIR/api_stderr.log"
        local api_rc=0

        run_with_deadline "$api_out" "$api_err" "$AI_REVIEW_TIMEOUT" /dev/null \
            curl -s \
                -H "Content-Type: application/json" \
                -H "x-api-key: $ANTHROPIC_API_KEY" \
                -H "anthropic-version: 2023-06-01" \
                -d "$payload" \
                "https://api.anthropic.com/v1/messages" || api_rc=$?

        if [[ $api_rc -ne 0 ]]; then
            if [[ $api_rc -eq 124 ]]; then
                error "Claude API exceeded the ${AI_REVIEW_TIMEOUT}s per-attempt budget"
            else
                error "Claude API call failed (exit ${api_rc})"
            fi
            # 124 is propagated for the same reason as the CLI path: the retry
            # loop must not spend another full budget on a timeout.
            return "$api_rc"
        fi

        jq -r '.content[0].text' < "$api_out" 2>/dev/null || {
            error "Claude API returned an unreadable payload"
            return 1
        }
    else
        # A machine with no reviewer must not pass every commit. This branch used
        # to synthesise {"review_status":"PASS", ..., "allow_merge":true} and
        # return 0, so a host without the claude CLI and without ANTHROPIC_API_KEY
        # silently approved everything it was asked to review — while printing a
        # green PASS that was indistinguishable from a real one.
        #
        # "Could not review" is not "reviewed and passed". 3 is this script's
        # configuration-error code, which the commit gate already reports as
        # "reviewer unreachable" rather than blaming the commit.
        error "No Claude CLI and no ANTHROPIC_API_KEY — cannot review"
        error "Install the claude CLI or set ANTHROPIC_API_KEY. A missing reviewer"
        error "is a configuration error, never an approval."
        rm -f "$temp_file"
        return 3
    fi

    rm -f "$temp_file"
}

perform_review() {
    local commit_hash="${1:-HEAD}"

    info "Starting AI review for commit: $commit_hash"

    # Refuse the mock before it can judge the index a commit is being made from.
    #
    # Enforced here rather than in setup_environment on purpose: the refusal must
    # not swallow the diagnostics the callers above it already emitted (the
    # effective reviewer budget in particular, which is the only observable proof
    # that the gate's per-attempt figure crossed the process boundary). It is
    # still ahead of every reviewer call, so no mock verdict is ever produced on
    # this path.
    #
    # Exit 3, this script's "the reviewer was never reached" code: nothing judged
    # the diff, so the run is not a review FAIL either. The commit gate maps 3 to
    # a blocking ERROR verdict, which is the fail-closed outcome required here.
    if [[ "${CLAUDE_CLI:-}" == "mock" ]] && mock_provider_is_forbidden "$commit_hash"; then
        error "REFUSED: AI_REVIEW_PROVIDER=mock cannot review the index this commit is made from"
        error "The mock fabricates a verdict with no reviewer behind it. Honouring it here would"
        error "record a genuine gate_passed entry in the audit ledger for a review that never ran."
        error "Unset AI_REVIEW_PROVIDER and let a real reviewer judge the staged changes."
        error "The mock remains available for --commit reviews and for --staged runs against a"
        error "throwaway GIT_INDEX_FILE outside the git directory (see the regression suites)."
        return 3
    fi

    # Get commit information
    local commit_message
    commit_message=$(describe_subject "$commit_hash")

    # Get changes. "Could not read the diff" and "there is no diff" must not
    # collapse into the same branch: the second is a legitimate PASS, the first is
    # a gate that does not know what it is judging and has to refuse.
    local diff_content changed_files diff_rc=0
    diff_content=$(get_recent_changes "$commit_hash") || diff_rc=$?

    if [[ $diff_rc -ne 0 ]]; then
        error "Could not read the changes under review — refusing to return a verdict"
        error "See the warning above; the review was not performed."
        return 3
    fi

    changed_files=$(get_changed_files "$commit_hash")

    if [[ -z "$diff_content" ]]; then
        warn "No changes found for commit $commit_hash"
        echo '{"review_status": "PASS", "summary": "No changes to review", "findings": [], "decision": {"allow_merge": true, "requires_override": false, "reasoning": "No changes detected"}}'
        return 0
    fi

    # Generate review prompt
    local prompt
    prompt=$(generate_review_prompt "$diff_content" "$changed_files" "$commit_message")

    # Call the reviewer, retrying when it answers with something that carries no
    # parseable verdict.
    #
    # A model that replies in prose ("**Review: PASS**, everything checks out")
    # is a formatting slip, not a verdict. Treating the first such reply as
    # terminal blocked commits that had actually passed, and reported it as an
    # "AI review configuration error" — sending people to hunt for broken config
    # instead of a disobedient response. Observed on 3 of 8 runs on 2026-07-27.
    #
    # Retrying does NOT soften the gate: the verdict still has to arrive as
    # structure, and after the last attempt this fails closed.
    local max_attempts="${AI_REVIEW_MAX_ATTEMPTS:-2}"
    local attempt=1
    local review_response extracted
    # Distinguishes "the reviewer answered badly" from "the reviewer never
    # answered". Reporting a transport or auth failure as a schema violation is
    # the same misdiagnosis this function exists to remove, just pointing the
    # other way.
    # Records how the MOST RECENT attempt failed, not whether any attempt ever
    # produced text. A sticky "we got a response once" flag misreports the mixed
    # sequence — an unparseable answer followed by the reviewer going away is a
    # reviewer that is now unreachable, not one that ignored the schema, and
    # sending people to read raw responses that are no longer the cause repeats
    # the misdiagnosis this loop exists to remove.
    local last_failure="none"

    while [[ $attempt -le $max_attempts ]]; do
        local attempt_prompt="$prompt"

        # Only correct the model when there was something to correct. After a
        # transport failure there was no previous answer at all, and telling the
        # reviewer its last reply was unparseable describes something that never
        # happened.
        if [[ $attempt -gt 1 && "$last_failure" == "unparseable" ]]; then
            attempt_prompt="$prompt

CRITICAL: the previous answer could not be parsed. Return ONLY the JSON object
described above — no prose before or after it, no markdown fences, no commentary."
        fi

        local call_rc=0
        review_response=$(call_claude_api "$attempt_prompt") || call_rc=$?

        if [[ $call_rc -ne 0 ]]; then
            # A timeout is not a formatting slip. Another attempt costs the same
            # budget to reach the same verdict, and the attempts together overrun
            # the caller's outer timeout — which then blames the gate rather than
            # naming the reviewer as too slow for the budget it was given.
            if [[ $call_rc -eq 124 || $call_rc -eq 137 ]]; then
                error "AI review timed out after ${AI_REVIEW_TIMEOUT}s on attempt ${attempt}/${max_attempts} — not retrying"
                error "Raise AI_REVIEW_TIMEOUT (or AIAD_GATE_AI_TIMEOUT for the commit gate) if this diff is genuinely large."
                return 3
            fi

            # A missing reviewer is not transient either. Retrying cannot install
            # a CLI or supply an API key, so the attempts only delay the same
            # answer while looking like a flaky network.
            if [[ $call_rc -eq 3 ]]; then
                return 3
            fi

            warn "AI review call failed (attempt ${attempt}/${max_attempts})"
            last_failure="unreachable"
            attempt=$((attempt + 1))
            continue
        fi

        # Keep every raw attempt: when this ends in a block, the responses are
        # the only evidence of why.
        printf '%s' "$review_response" > "$REVIEW_CACHE_DIR/last_raw_response.${attempt}.txt"

        if extracted=$("$SCRIPT_DIR/ai_review_parser.sh" extract-json <<< "$review_response"); then
            printf '%s' "$extracted" > "$REVIEW_CACHE_DIR/last_raw_response.txt"
            printf '%s' "$extracted" | jq . > "$REVIEW_CACHE_DIR/last_review.json"

            [[ $attempt -gt 1 ]] && info "Verdict parsed on attempt ${attempt}/${max_attempts}"

            printf '%s' "$extracted"
            return 0
        fi

        warn "No parseable verdict in response (attempt ${attempt}/${max_attempts})"
        warn "Response (first 300 chars): ${review_response:0:300}"
        last_failure="unparseable"
        attempt=$((attempt + 1))
    done

    if [[ "$last_failure" != "unparseable" ]]; then
        # Never got anything back at all: transport, auth or CLI failure. Saying
        # "did not follow the schema" here would point at the wrong thing.
        error "AI review could not be reached after ${max_attempts} attempt(s) — no response received"
        error "Check the reviewer CLI/credentials; stderr: ${REVIEW_CACHE_DIR}/claude_stderr.log"
        return 3
    fi

    error "AI review returned no parseable verdict after ${max_attempts} attempt(s)"
    error "The reviewer did not follow the required JSON schema — this is not a configuration error."
    error "Raw responses: ${REVIEW_CACHE_DIR}/last_raw_response.*.txt"
    return 4

}

# ============================================================================
# REVIEW RESULT PROCESSING
# ============================================================================

process_review_result() {
    local review_json="$1"
    local allow_override="${2:-false}"

    # Parse review result
    local status summary allow_merge requires_override
    status=$(echo "$review_json" | jq -r '.review_status')
    summary=$(echo "$review_json" | jq -r '.summary')
    allow_merge=$(echo "$review_json" | jq -r '.decision.allow_merge')
    requires_override=$(echo "$review_json" | jq -r '.decision.requires_override')

    info "Review Status: $status"
    info "Summary: $summary"

    # Process findings
    local findings_count p0_count p1_count p2_count
    findings_count=$(echo "$review_json" | jq '.findings | length')
    p0_count=$(echo "$review_json" | jq '[.findings[] | select(.severity == "P0")] | length')
    p1_count=$(echo "$review_json" | jq '[.findings[] | select(.severity == "P1")] | length')
    p2_count=$(echo "$review_json" | jq '[.findings[] | select(.severity == "P2")] | length')

    if [[ $findings_count -gt 0 ]]; then
        echo -e "\n${YELLOW}Review Findings:${NC}"
        echo "$review_json" | jq -r '.findings[] |
            "\(.severity) [\(.category)] \(.file):\(.line // "N/A") - \(.message)"' | \
            while read -r line; do
                if [[ $line == P0* ]]; then
                    echo -e "  ${RED}$line${NC}"
                elif [[ $line == P1* ]]; then
                    echo -e "  ${YELLOW}$line${NC}"
                else
                    echo -e "  ${BLUE}$line${NC}"
                fi
            done
    fi

    # Decision logic
    if [[ "$allow_merge" == "true" ]]; then
        if [[ $p2_count -gt 0 ]]; then
            echo -e "\n${YELLOW}⚠️  WARNING: Review passed with ${p2_count} P2 findings${NC}"
        else
            echo -e "\n${GREEN}✅ PASS: Review passed with no issues${NC}"
        fi
        return 0
    else
        echo -e "\n${RED}❌ FAIL: Review failed${NC}"
        echo -e "P0 blockers: ${p0_count}, P1 blockers: ${p1_count}"

        if [[ "$allow_override" == "true" && "$requires_override" == "true" ]]; then
            echo -e "\n${YELLOW}Override is possible with justification${NC}"
            return 2  # Special exit code for override scenario
        else
            return 1
        fi
    fi
}

# ============================================================================
# OVERRIDE MECHANISM
# ============================================================================

check_override() {
    local commit_hash="${1:-HEAD}"

    # The override file is keyed to a commit SHA (create_override_template writes
    # `git rev-parse HEAD`). In staged mode there is no such SHA yet, so no override
    # can be validated against what is being committed. Say so rather than relying
    # on a rev-parse failure to produce an accidental mismatch — the sentinel is not
    # guaranteed to fail parsing, and a silent non-match would hide the fact that
    # the override path is inert here. Pre-commit overrides go through the
    # AIAD-Override-* trailer system (aiad-override-policy.sh), not this file.
    if [[ "$commit_hash" == "$STAGED_REF" ]]; then
        if [[ -f "$OVERRIDE_FILE" ]]; then
            warn "Override file ignored in staged mode: it is keyed to a commit SHA that does not exist yet"
        fi

        return 1
    fi

    if [[ ! -f "$OVERRIDE_FILE" ]]; then
        return 1
    fi

    # Validate override file format
    if ! jq . < "$OVERRIDE_FILE" >/dev/null 2>&1; then
        warn "Invalid override file format — discarding"
        rm -f "$OVERRIDE_FILE"
        return 1
    fi

    # Check commit SHA match (critical contract)
    local override_commit expected_commit
    override_commit=$(jq -r '.commit // empty' < "$OVERRIDE_FILE" 2>/dev/null)
    expected_commit=$(git rev-parse "$commit_hash" 2>/dev/null || echo "")

    if [[ -z "$override_commit" ]]; then
        warn "Override file missing required 'commit' field — discarding"
        rm -f "$OVERRIDE_FILE"
        return 1
    fi

    if [[ "$override_commit" != "$expected_commit" ]]; then
        warn "Override commit mismatch: expected $expected_commit, got $override_commit — discarding"
        rm -f "$OVERRIDE_FILE"
        return 1
    fi

    # Check if override is recent (within last 5 minutes)
    local override_age
    override_age=$(( $(date +%s) - $(stat -f %m "$OVERRIDE_FILE" 2>/dev/null || stat -c %Y "$OVERRIDE_FILE" 2>/dev/null || echo 0) ))

    if [[ $override_age -gt 300 ]]; then
        debug "Override file is too old (${override_age}s) — discarding"
        rm -f "$OVERRIDE_FILE"
        return 1
    fi

    # Check required fields
    local override_reason override_reviewer
    override_reason=$(jq -r '.reason // empty' < "$OVERRIDE_FILE" 2>/dev/null)
    override_reviewer=$(jq -r '.reviewer // "Unknown"' < "$OVERRIDE_FILE" 2>/dev/null)

    if [[ -z "$override_reason" ]]; then
        warn "Override file missing required 'reason' field"
        return 1
    fi

    info "✅ Override validated: commit=$override_commit, reviewer=$override_reviewer"
    info "   Reason: $override_reason"
    rm -f "$OVERRIDE_FILE"  # Consume override file (one-time use)
    return 0
}

create_override_template() {
    local review_json="$1"

    cat > "$OVERRIDE_FILE.template" << EOF
{
  "reason": "REQUIRED: Provide explicit justification for overriding review failures",
  "reviewer": "$(git config user.name || echo 'Unknown')",
  "timestamp": "$(date -Iseconds)",
  "findings_acknowledged": $(echo "$review_json" | jq '.findings | length'),
  "commit": "$(git rev-parse HEAD 2>/dev/null || echo 'unknown')"
}
EOF

    echo -e "\n${YELLOW}To override this review failure:${NC}"
    echo -e "1. Edit: ${OVERRIDE_FILE}"
    echo -e "2. Template created at: ${OVERRIDE_FILE}.template"
    echo -e "3. Provide explicit justification in 'reason' field"
    echo -e "4. Re-run the review within 5 minutes"
}

# ============================================================================
# MAIN EXECUTION
# ============================================================================

show_help() {
    cat << EOF
AI Review System - Local Loop Architecture

USAGE:
    $0 [OPTIONS] [COMMIT_HASH]

OPTIONS:
    -h, --help              Show this help message
    -o, --allow-override    Allow override mechanism for failed reviews
    -v, --verbose           Enable verbose debug output
    -c, --commit HASH       Review specific commit (default: HEAD)
    --staged                Review the staged index instead of a commit. Use this
                            from pre-commit, where the commit object does not
                            exist yet and reviewing HEAD would inspect the
                            PREVIOUS commit.
    --dry-run              Show what would be reviewed without calling AI
    --print-model          Print the model id the review would use and exit
                           (exit 3 when no reviewer is configured). Used by
                           the commit gate to key its verdict cache.
    --skip-ai              Skip AI review and return PASS

EXAMPLES:
    $0                      # Review latest commit
    $0 -o HEAD~1            # Review previous commit with override allowed
    $0 --commit abc123      # Review specific commit
    $0 --dry-run            # Preview review without AI call

EXIT CODES:
    0 - Review passed
    1 - Review failed (hard block)
    2 - Review failed but override is possible
    3 - Setup error, or the reviewer could not be reached at all
    4 - The reviewer answered, but never in the required JSON schema

ENVIRONMENT VARIABLES:
    ANTHROPIC_API_KEY       API key for Claude
    DEBUG                   Enable debug logging (DEBUG=1)
    AI_REVIEW_TIMEOUT       Budget for ONE reviewer call, in seconds
                            (default: 600s). Exceeding it ends the run — a
                            timeout is not retried, since another attempt costs
                            the same budget to reach the same answer.
    AI_REVIEW_MAX_ATTEMPTS  Calls before giving up on an unparseable answer
                            (default: 2). Applies only to answers that arrived
                            but carried no verdict. The commit gate sizes its own
                            outer budget from this count and AIAD_GATE_AI_TIMEOUT.
    AI_REVIEW_MAX_DIFF_SIZE Override max diff size in chars (default: 102400)
    AI_REVIEW_CACHE_DIR     Override cache directory (default: .cache/ai_review)
    AI_REVIEW_PROMPT_FILE   Override prompt file path
    AI_REVIEW_PROVIDER      Set to "mock" for a deterministic, network-free
                            reviewer used by the regression suites. It CANNOT
                            authorize a commit: in --staged mode it is refused
                            (exit 3) unless GIT_INDEX_FILE points at a throwaway
                            index outside the git directory — see
                            mock_provider_is_forbidden().
    AI_REVIEW_MOCK_RESULT   Which canned mock answer to return (default: pass)
EOF
}

main() {
    local commit_hash="HEAD"
    local allow_override=false
    local dry_run=false
    local skip_ai=false

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -o|--allow-override)
                allow_override=true
                shift
                ;;
            -v|--verbose)
                export DEBUG=1
                shift
                ;;
            -c|--commit)
                commit_hash="$2"
                shift 2
                ;;
            --staged)
                commit_hash="$STAGED_REF"
                shift
                ;;
            --dry-run)
                dry_run=true
                shift
                ;;
            --print-model)
                resolve_model_id
                exit $?
                ;;
            --skip-ai)
                skip_ai=true
                shift
                ;;
            *)
                if [[ "$1" =~ ^[a-f0-9]{7,40}$ ]] || [[ "$1" == "HEAD" ]] || [[ "$1" == HEAD~* ]] || git rev-parse --verify "$1" >/dev/null 2>&1; then
                    commit_hash="$1"
                else
                    die "Unknown argument: $1"
                fi
                shift
                ;;
        esac
    done

    # Setup environment
    setup_environment || exit 3

    info "Starting AI review for commit: $commit_hash"
    info "Allow override: $allow_override"
    # Stated explicitly so the effective budget is observable from outside. The
    # commit gate sets this across a process boundary; when that handoff breaks
    # the review still runs, just on a different budget than the caller believes,
    # and nothing else in the output would reveal it.
    info "Reviewer budget: ${AI_REVIEW_TIMEOUT}s per attempt, max ${AI_REVIEW_MAX_ATTEMPTS:-2} attempt(s)"

    # Dry run mode
    if [[ "$dry_run" == "true" ]]; then
        info "DRY RUN MODE"
        local diff_content changed_files commit_message
        diff_content=$(get_recent_changes "$commit_hash")
        changed_files=$(get_changed_files "$commit_hash")
        commit_message=$(describe_subject "$commit_hash")

        echo -e "\n${BLUE}Would review:${NC}"
        echo "Commit: $commit_hash"
        echo "Message: $commit_message"
        echo "Files: $(echo "$changed_files" | wc -l) changed"
        echo "Diff size: ${#diff_content} characters"
        exit 0
    fi

    # Skip AI mode
    if [[ "$skip_ai" == "true" ]]; then
        info "Skipping AI review"
        echo -e "\n${GREEN}✅ PASS: AI review skipped${NC}"
        exit 0
    fi

    # Perform the review. Exit 4 is kept distinct from 3 so a reviewer that
    # never produced a parseable verdict is not reported as a broken
    # configuration — both block, but only one of them is worth debugging.
    # `|| review_rc=$?` is load-bearing: under `set -euo pipefail` a bare
    # `var=$(cmd)` assignment is NOT exempt from errexit, so the script would die
    # on the assignment line and every branch below - including the message this
    # exists to print - would be unreachable while the exit code still looked
    # right by accident.
    local review_result review_rc=0
    review_result=$(perform_review "$commit_hash") || review_rc=$?

    if [[ $review_rc -ne 0 ]]; then
        if [[ $review_rc -eq 4 ]]; then
            error "Blocking: no parseable verdict was produced (contract §3, fail closed)"
            exit 4
        fi

        error "Review failed to complete"
        exit 3
    fi

    # Check for existing override (pass commit hash for validation)
    if check_override "$commit_hash"; then
        info "Override detected and validated"
        echo -e "\n${GREEN}✅ OVERRIDE: Review requirements bypassed with justification${NC}"
        exit 0
    fi

    # Process review result
    local review_exit_code
    process_review_result "$review_result" "$allow_override"
    review_exit_code=$?

    # Handle override scenario
    if [[ $review_exit_code -eq 2 ]]; then
        create_override_template "$review_result"
    fi

    exit $review_exit_code
}

# Run main function with all arguments
main "$@"