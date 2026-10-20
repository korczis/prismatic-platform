#!/bin/bash
set -euo pipefail
# =============================================================================
# AIAD SIX SIGMA PSYCHO MODE - Git --no-verify Guard
# =============================================================================
#
# ABSOLUTE PROHIBITION: --no-verify is FORBIDDEN
#
# This script wraps git commands to intercept and block --no-verify usage.
# Install by adding to PATH or creating a git alias.
#
# Authority: ARCHER SUPREME ABSOLUTE
# Doctrine: NO MERCY, NO DOUBTS
# Classification: PSYCHO MODE SECURITY ENFORCEMENT
#
# =============================================================================

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Audit log location
AUDIT_LOG=".aiad/audit/no_verify_attempts.jsonl"

# =============================================================================
# Functions
# =============================================================================

log_audit() {
    local attempt_type="$1"
    local command="$2"

    mkdir -p "$(dirname "$AUDIT_LOG")" 2>/dev/null || true

    echo "{\"timestamp\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\",\"type\":\"$attempt_type\",\"user\":\"$(whoami)\",\"hostname\":\"$(hostname)\",\"command\":\"$command\",\"blocked\":true}" >> "$AUDIT_LOG" 2>/dev/null || true
}

block_operation() {
    local reason="$1"
    local command="$2"

    echo ""
    echo -e "${RED}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${RED}🚨 SECURITY VIOLATION: --no-verify is ABSOLUTELY PROHIBITED${NC}"
    echo -e "${RED}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    echo -e "${RED}Attempted Command: $command${NC}"
    echo -e "${RED}Reason: $reason${NC}"
    echo ""
    echo -e "${YELLOW}The --no-verify flag bypasses quality gates and is FORBIDDEN.${NC}"
    echo -e "${YELLOW}Quality gates exist to maintain platform integrity.${NC}"
    echo ""
    echo -e "${CYAN}If your commit fails quality checks:${NC}"
    echo -e "${CYAN}  1. Fix the quality issues in your code${NC}"
    echo -e "${CYAN}  2. Run: mix quality.gates${NC}"
    echo -e "${CYAN}  3. Run: mix credo --strict${NC}"
    echo -e "${CYAN}  4. Then commit normally${NC}"
    echo ""
    echo -e "${YELLOW}Doctrine: NO MERCY, NO DOUBTS${NC}"
    echo -e "${YELLOW}Authority: ARCHER SUPREME ABSOLUTE${NC}"
    echo ""
    echo -e "${RED}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""

    log_audit "no_verify_blocked" "$command"
    exit 1
}

# =============================================================================
# Main Logic
# =============================================================================

# Capture the full command for logging
FULL_COMMAND="git $*"

# Check for --no-verify in any form
for arg in "$@"; do
    case "$arg" in
        --no-verify|-n)
            block_operation "--no-verify flag detected" "$FULL_COMMAND"
            ;;
        -*)
            # Check for combined short flags like -an, -nm, etc.
            if [[ "$arg" == *"n"* ]] && [[ "$1" == "commit" || "$1" == "push" || "$1" == "merge" || "$1" == "cherry-pick" || "$1" == "revert" || "$1" == "am" ]]; then
                # The -n flag for commit means --no-verify
                if [[ "$1" == "commit" && "$arg" =~ n ]]; then
                    block_operation "-n (--no-verify) flag detected in commit" "$FULL_COMMAND"
                fi
            fi
            ;;
    esac
done

# Also check for environment variable that might bypass.
# `${VAR:-}`: under `set -u` a bare "$GIT_SKIP_HOOKS" aborted the wrapper
# whenever the variable was unset, so no git command ever got past this point.
if [ -n "${GIT_SKIP_HOOKS:-}" ]; then
    log_audit "git_skip_hooks_env" "$FULL_COMMAND"
    block_operation "GIT_SKIP_HOOKS environment variable detected" "$FULL_COMMAND"
fi

# Check for HUSKY_SKIP_HOOKS (common in Node.js projects)
if [ -n "${HUSKY_SKIP_HOOKS:-}" ]; then
    log_audit "husky_skip_hooks_env" "$FULL_COMMAND"
    block_operation "HUSKY_SKIP_HOOKS environment variable detected" "$FULL_COMMAND"
fi

# Check for PRE_COMMIT_ALLOW_NO_CONFIG
if [ -n "${PRE_COMMIT_ALLOW_NO_CONFIG:-}" ]; then
    log_audit "pre_commit_allow_no_config_env" "$FULL_COMMAND"
    block_operation "PRE_COMMIT_ALLOW_NO_CONFIG environment variable detected" "$FULL_COMMAND"
fi

# If we get here, the command is safe - execute real git
# Find the real git binary (not this wrapper)
# When every `git` on PATH is this wrapper, `grep -v` selects nothing and exits
# 1; under `set -e` + pipefail that aborted the wrapper silently, so the
# /usr/bin/git fallback below was unreachable (GitLab #2109). awk selects the
# first git outside this directory (a literal match, not a regex) and does not
# fail on zero matches; a failing `which` leaves REAL_GIT empty.
REAL_GIT=$(which -a git 2>/dev/null \
    | awk -v self_dir="$(dirname "$0")" 'index($0, self_dir) == 0 && !found { print; found = 1 }') \
    || REAL_GIT=""

if [ -z "$REAL_GIT" ]; then
    REAL_GIT="/usr/bin/git"
fi

exec "$REAL_GIT" "$@"
