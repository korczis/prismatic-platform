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
AI_REVIEW_TIMEOUT="${AI_REVIEW_TIMEOUT:-120}"
AI_REVIEW_MAX_DIFF_SIZE="${AI_REVIEW_MAX_DIFF_SIZE:-102400}"

# Prompt file path — can be overridden via env
REVIEW_PROMPT_FILE="${AI_REVIEW_PROMPT_FILE:-$PROJECT_ROOT/.claude/prompts/codex_review.md}"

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

die() {
    error "$@"
    exit 1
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

    # Check for mock provider (for deterministic testing)
    if [[ "${AI_REVIEW_PROVIDER:-}" == "mock" ]]; then
        CLAUDE_CLI="mock"
        info "Mock provider enabled (AI_REVIEW_PROVIDER=mock)"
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
# GIT DIFF ANALYSIS
# ============================================================================

get_recent_changes() {
    local commit_hash="${1:-HEAD}"
    local max_size="${2:-$AI_REVIEW_MAX_DIFF_SIZE}"

    debug "Getting changes for: $commit_hash"

    local diff_output
    if [[ "$commit_hash" == "$STAGED_REF" ]]; then
        # Pre-commit: the commit object does not exist yet, so the only thing that
        # can be reviewed is what is about to become it.
        diff_output=$(git diff --cached 2>/dev/null || {
            warn "Failed to get staged diff"
            return 1
        })
    else
        # Get the diff for the most recent commit
        diff_output=$(git show --format="" "$commit_hash" 2>/dev/null || {
            warn "Failed to get diff for commit $commit_hash"
            return 1
        })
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
            *)
                error "Invalid mock result: $mock_result (expected: pass|warning|fail)"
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
        timeout "$AI_REVIEW_TIMEOUT" claude -p --model sonnet < "$temp_file" 2>"$stderr_log" || {
            error "Claude CLI call failed or timed out"
            if [[ -s "$stderr_log" ]]; then
                error "Claude CLI stderr (first 500 chars):"
                head -c 500 "$stderr_log" | while IFS= read -r line; do
                    error "  $line"
                done
            fi
            return 1
        }
    elif [[ "$CLAUDE_CLI" == "curl" && -n "${ANTHROPIC_API_KEY:-}" ]]; then
        # Use API directly
        local payload
        payload=$(jq -n \
            --arg model "claude-sonnet-4-6" \
            --arg content "$prompt" \
            '{
                model: $model,
                max_tokens: 4000,
                messages: [{role: "user", content: $content}]
            }')

        timeout "$AI_REVIEW_TIMEOUT" curl -s \
            -H "Content-Type: application/json" \
            -H "x-api-key: $ANTHROPIC_API_KEY" \
            -H "anthropic-version: 2023-06-01" \
            -d "$payload" \
            "https://api.anthropic.com/v1/messages" | \
            jq -r '.content[0].text' 2>/dev/null || {
                error "Claude API call failed or timed out"
                return 1
            }
    else
        warn "No Claude CLI or API available - returning mock review"
        echo '{"review_status": "PASS", "summary": "Review skipped - no AI available", "findings": [], "decision": {"allow_merge": true, "requires_override": false, "reasoning": "No AI review service available"}}'
    fi

    rm -f "$temp_file"
}

perform_review() {
    local commit_hash="${1:-HEAD}"

    info "Starting AI review for commit: $commit_hash"

    # Get commit information
    local commit_message
    commit_message=$(describe_subject "$commit_hash")

    # Get changes
    local diff_content changed_files
    diff_content=$(get_recent_changes "$commit_hash")
    changed_files=$(get_changed_files "$commit_hash")

    if [[ -z "$diff_content" ]]; then
        warn "No changes found for commit $commit_hash"
        echo '{"review_status": "PASS", "summary": "No changes to review", "findings": [], "decision": {"allow_merge": true, "requires_override": false, "reasoning": "No changes detected"}}'
        return 0
    fi

    # Generate review prompt
    local prompt
    prompt=$(generate_review_prompt "$diff_content" "$changed_files" "$commit_message")

    # Call Claude for review
    local review_response
    review_response=$(call_claude_api "$prompt") || {
        error "Failed to get AI review"
        return 1
    }

    # 2026-05-04: Claude CLI wraps JSON in markdown code fences (```json ... ```)
    # by default. Strip them before jq validation. This was the actual root
    # cause of "Invalid JSON response" failures blocking gh remote pushes —
    # the AI review verdict was PASS, just unparseable as raw JSON.
    # Pattern matches any language tag (json, JSON, javascript, yaml, etc.) or
    # bare ``` fence; POSIX-compliant for macOS/Linux/BSD.
    review_response=$(printf '%s' "$review_response" | sed -E '/^[[:space:]]*```[a-zA-Z]*[[:space:]]*$/d')

    # Validate JSON response
    if ! echo "$review_response" | jq . >/dev/null 2>&1; then
        error "Invalid JSON response from AI review"
        # 2026-05-04: was `debug` (hidden by default), changed to `error` so
        # the actual response is visible in pre-push hook output. Truncated to
        # 500 chars to avoid leaking long error pages.
        error "Response (first 500 chars): ${review_response:0:500}"

        # Save raw response for diagnostics (never leak API key)
        echo "$review_response" > "$REVIEW_CACHE_DIR/last_raw_response.txt"
        return 1
    fi

    # Save both raw and parsed responses for diagnostics
    echo "$review_response" > "$REVIEW_CACHE_DIR/last_raw_response.txt"
    echo "$review_response" | jq . > "$REVIEW_CACHE_DIR/last_review.json"

    echo "$review_response"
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
    3 - Configuration or setup error

ENVIRONMENT VARIABLES:
    ANTHROPIC_API_KEY       API key for Claude
    DEBUG                   Enable debug logging (DEBUG=1)
    AI_REVIEW_TIMEOUT       Override review timeout in seconds (default: 120s)
    AI_REVIEW_MAX_DIFF_SIZE Override max diff size in chars (default: 102400)
    AI_REVIEW_CACHE_DIR     Override cache directory (default: .cache/ai_review)
    AI_REVIEW_PROMPT_FILE   Override prompt file path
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

    # Perform the review
    local review_result
    review_result=$(perform_review "$commit_hash") || {
        error "Review failed to complete"
        exit 3
    }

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