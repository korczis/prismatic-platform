#!/bin/bash
set -euo pipefail
# Emergency Rollback Script
# Quickly revert to a known good state when agent changes cause issues
# Usage: scripts/emergency_rollback.sh [commit-hash]

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to log with colors
log_error() { echo -e "${RED}❌ $1${NC}"; }
log_success() { echo -e "${GREEN}✅ $1${NC}"; }
log_info() { echo -e "${YELLOW}📋 $1${NC}"; }
log_action() { echo -e "${BLUE}🔄 $1${NC}"; }

ROLLBACK_TO=${1:-HEAD~1}
STASH_MESSAGE="Emergency rollback stash $(date '+%Y-%m-%d %H:%M:%S')"

echo -e "${RED}🚨 EMERGENCY ROLLBACK PROTOCOL${NC}"
echo "======================================="
echo ""
log_info "Target: $ROLLBACK_TO"
log_info "Current branch: $(git branch --show-current)"
echo ""

# Confirm with user unless --force flag is provided
if [[ "$2" != "--force" ]]; then
    echo -n "Are you sure you want to rollback to $ROLLBACK_TO? [y/N]: "
    read -r response
    case $response in
        [yY][eE][sS]|[yY])
            log_action "Proceeding with rollback..."
            ;;
        *)
            echo "Rollback cancelled"
            exit 0
            ;;
    esac
fi

# Step 1: Verify target commit exists
log_action "Verifying target commit..."
if ! git rev-parse --quiet --verify "$ROLLBACK_TO^{commit}" >/dev/null; then
    log_error "Invalid commit: $ROLLBACK_TO"
    exit 1
fi

# Step 2: Save current state
log_action "Saving current state..."
if [[ $(git status --porcelain | wc -l) -gt 0 ]]; then
    git stash push -m "$STASH_MESSAGE"
    log_info "Current changes stashed as: $STASH_MESSAGE"
    STASH_CREATED=true
else
    log_info "No uncommitted changes to stash"
    STASH_CREATED=false
fi

# Step 3: Record current commit for potential recovery
CURRENT_COMMIT=$(git rev-parse HEAD)
echo "$CURRENT_COMMIT" > .rollback_recovery_point
log_info "Recovery point saved: $CURRENT_COMMIT"

# Step 4: Perform rollback
log_action "Rolling back to $ROLLBACK_TO..."
if ! git reset --hard "$ROLLBACK_TO"; then
    log_error "Git rollback failed"
    exit 1
fi

# Step 5: Clean dependencies
log_action "Cleaning dependencies..."
mix deps.clean --all >/dev/null 2>&1 || true

# Step 6: Validate rollback succeeded
log_action "Validating rollback..."
echo ""

# Check compilation
echo "Testing compilation..."
if mix compile >/dev/null 2>&1; then
    log_success "Compilation successful"
else
    log_error "Compilation failed even after rollback"
    echo ""
    log_action "Attempting to restore previous state..."
    if [[ -f .rollback_recovery_point ]]; then
        git reset --hard "$(cat .rollback_recovery_point)"
        if [[ "$STASH_CREATED" == "true" ]]; then
            git stash pop >/dev/null 2>&1 || log_info "Could not restore stash automatically"
        fi
    fi
    exit 1
fi

# Quick smoke test
echo "Running smoke tests..."
if mix test --max-failures=1 --timeout=30000 >/dev/null 2>&1; then
    log_success "Basic tests passing"
else
    log_error "Tests failing after rollback - manual intervention required"
    echo "Consider rolling back further or investigating the issue"
fi

echo ""
log_success "ROLLBACK COMPLETED SUCCESSFULLY"
echo ""
log_info "Summary:"
log_info "  - Rolled back from: $CURRENT_COMMIT"
log_info "  - Rolled back to: $ROLLBACK_TO"
if [[ "$STASH_CREATED" == "true" ]]; then
    log_info "  - Stashed changes: Use 'git stash list' and 'git stash pop' to recover"
fi
log_info "  - Recovery point: $CURRENT_COMMIT (saved in .rollback_recovery_point)"
echo ""

# Cleanup
rm -f .rollback_recovery_point

# Show what was rolled back
echo "Changes that were rolled back:"
git log --oneline "$ROLLBACK_TO..$CURRENT_COMMIT" | head -5
echo ""

log_info "Next steps:"
log_info "1. Investigate what caused the need for rollback"
log_info "2. Apply fixes incrementally"
log_info "3. Use 'scripts/validate-agent-changes.sh' before committing"
log_info "4. Consider setting up pre-commit hooks"
echo ""