#!/bin/bash
# Integration Failure Monitor - Real-time integration health monitoring
# Usage: ./scripts/emergency/integration-failure-monitor.sh [--interval=30] [--alert-threshold=50]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLATFORM_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Configuration
INTERVAL=${1:-30}  # Check interval in seconds
ALERT_THRESHOLD=${2:-50}  # File count threshold for emergency
LOG_FILE="/tmp/integration-monitor-$(date +%Y%m%d).log"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

alert() {
    echo -e "${RED}🚨 INTEGRATION ALERT: $1${NC}" | tee -a "$LOG_FILE"
}

warn() {
    echo -e "${YELLOW}⚠️  WARNING: $1${NC}" | tee -a "$LOG_FILE"
}

info() {
    echo -e "${BLUE}ℹ️  INFO: $1${NC}" | tee -a "$LOG_FILE"
}

success() {
    echo -e "${GREEN}✅ SUCCESS: $1${NC}" | tee -a "$LOG_FILE"
}

check_integration_health() {
    cd "$PLATFORM_ROOT"

    local current_branch
    current_branch=$(git branch --show-current 2>/dev/null || echo "DETACHED")

    local unstaged_count
    unstaged_count=$(git status --porcelain 2>/dev/null | wc -l || echo "0")

    local untracked_count
    untracked_count=$(git ls-files --others --exclude-standard 2>/dev/null | wc -l || echo "0")

    local conflict_count
    conflict_count=$(git diff --name-only --diff-filter=U 2>/dev/null | wc -l || echo "0")

    local divergence_count
    local ahead behind
    if [[ "$current_branch" != "DETACHED" && "$current_branch" != "main" ]]; then
        ahead=$(git rev-list --count HEAD...origin/main 2>/dev/null | cut -d$'\t' -f1 || echo "0")
        behind=$(git rev-list --count origin/main...HEAD 2>/dev/null | cut -d$'\t' -f1 || echo "0")
        divergence_count=$((ahead + behind))
    else
        divergence_count=0
    fi

    local active_worktrees
    active_worktrees=$(find ../prismatic-worktrees -name ".git" 2>/dev/null | wc -l || echo "0")

    # Health score calculation
    local health_score
    if command -v mix >/dev/null 2>&1; then
        health_score=$(mix health.score 2>/dev/null | grep "Score:" | awk '{print $2}' | cut -d'/' -f1 || echo "0")
    else
        health_score="N/A"
    fi

    # Alert checks
    local total_files=$((unstaged_count + untracked_count))

    echo "=== INTEGRATION HEALTH CHECK ==="
    echo "Branch: $current_branch"
    echo "Unstaged: $unstaged_count"
    echo "Untracked: $untracked_count"
    echo "Conflicts: $conflict_count"
    echo "Divergence: $divergence_count commits"
    echo "Worktrees: $active_worktrees"
    echo "Health Score: $health_score"
    echo "================================"

    # Critical alerts
    if (( conflict_count > 0 )); then
        alert "Merge conflicts detected ($conflict_count files)"
        return 1
    fi

    if (( total_files > ALERT_THRESHOLD )); then
        alert "File count exceeds threshold ($total_files > $ALERT_THRESHOLD)"
        return 1
    fi

    if (( divergence_count > 20 )); then
        alert "Branch divergence critical ($divergence_count commits)"
        return 1
    fi

    # Warnings
    if (( unstaged_count > 10 )); then
        warn "High unstaged file count ($unstaged_count)"
    fi

    if (( active_worktrees > 5 )); then
        warn "High worktree count may indicate debt ($active_worktrees)"
    fi

    if [[ "$health_score" != "N/A" ]] && (( $(echo "$health_score < 85" | bc -l) )); then
        warn "Health score below emergency threshold ($health_score < 85)"
    fi

    success "Integration health check passed"
    return 0
}

trigger_emergency_backup() {
    cd "$PLATFORM_ROOT"

    local timestamp
    timestamp=$(date +%s)

    info "Creating emergency backup..."

    # Stash all changes
    git stash push -u -m "EMERGENCY_BACKUP_$timestamp" || true

    # Tag current state
    git tag "emergency-backup-$timestamp" HEAD || true

    # Document state
    {
        echo "EMERGENCY BACKUP CREATED: $(date)"
        echo "BRANCH: $(git branch --show-current)"
        echo "FILES AFFECTED: $(git status --porcelain | wc -l)"
        echo "CONFLICTS: $(git diff --name-only --diff-filter=U | wc -l)"
        echo "OPERATOR: $(whoami)"
        echo "HOST: $(hostname)"
    } >> "/tmp/emergency-backup-$timestamp.log"

    success "Emergency backup created with tag emergency-backup-$timestamp"
}

show_recovery_options() {
    cat << 'EOF'

🛡️  RECOVERY OPTIONS:

1. CREATE RESCUE BRANCH:
   git checkout -b emergency-rescue-$(date +%s)
   git reset --soft HEAD~1

2. WORKTREE EVACUATION:
   just wt-new emergency emergency-$(date +%s)

3. SELECTIVE INTEGRATION:
   git log --oneline main..HEAD > /tmp/commits-to-preserve.txt
   git checkout main
   git checkout -b selective-integration-$(date +%s)

4. FULL EMERGENCY PROCEDURES:
   cat docs/operations/EMERGENCY_RECOVERY_PROCEDURES.md

EOF
}

main() {
    if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
        echo "Usage: $0 [interval_seconds] [alert_threshold]"
        echo "  interval_seconds: Check frequency (default: 30)"
        echo "  alert_threshold: File count for emergency alert (default: 50)"
        exit 0
    fi

    log "Starting integration failure monitor (interval: ${INTERVAL}s, threshold: $ALERT_THRESHOLD files)"

    while true; do
        if ! check_integration_health; then
            # Critical failure detected
            trigger_emergency_backup
            show_recovery_options

            # Exit after first critical failure - require manual intervention
            alert "Critical integration failure detected. Manual intervention required."
            exit 1
        fi

        sleep "$INTERVAL"
    done
}

# Handle interrupts gracefully
trap 'log "Integration monitor stopped by user"; exit 0' INT TERM

main "$@"