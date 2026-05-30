#!/bin/bash
# WOS Compliance Monitoring Script
# Monitors worktree registry health and build isolation

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$PROJECT_ROOT"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log() {
    echo -e "${GREEN}[WOS-MONITOR]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[WOS-WARNING]${NC} $1"
}

error() {
    echo -e "${RED}[WOS-ERROR]${NC} $1"
}

# Check registry health
check_registry_health() {
    log "Checking worktree registry health..."

    local doctor_output
    if doctor_output=$(just wt-doctor 2>&1); then
        local total_wt=$(just wt-list | grep -c "claude-" || echo "0")
        log "Registry health: ✅ CLEAN (${total_wt} active worktrees)"
        return 0
    else
        error "Registry violations detected:"
        echo "$doctor_output"
        return 1
    fi
}

# Check build isolation
check_build_isolation() {
    log "Checking build isolation..."

    local shared_beam_count
    shared_beam_count=$(find _build -name "*.beam" 2>/dev/null | wc -l | tr -d ' ')

    if [ "$shared_beam_count" -lt 100 ]; then
        log "Build isolation: ✅ CLEAN (${shared_beam_count} shared artifacts)"
        return 0
    else
        warn "Build isolation degraded: ${shared_beam_count} shared artifacts detected"
        return 1
    fi
}

# Check for path overlaps
check_path_conflicts() {
    log "Checking path conflicts..."

    local conflicts_output
    if conflicts_output=$(just wt-open-conflicts 2>&1); then
        log "Path conflicts: ✅ NONE"
        return 0
    else
        error "Path conflicts detected:"
        echo "$conflicts_output"
        return 1
    fi
}

# Main monitoring function
main() {
    log "Starting WOS compliance monitoring..."

    local health_score=0
    local total_checks=3

    if check_registry_health; then
        ((health_score++))
    fi

    if check_build_isolation; then
        ((health_score++))
    fi

    if check_path_conflicts; then
        ((health_score++))
    fi

    local health_percentage=$((health_score * 100 / total_checks))

    log "=== WOS HEALTH SUMMARY ==="
    log "Health Score: ${health_score}/${total_checks} (${health_percentage}%)"

    if [ "$health_score" -eq "$total_checks" ]; then
        log "Status: ✅ FULLY COMPLIANT"
        exit 0
    elif [ "$health_score" -ge $((total_checks * 2 / 3)) ]; then
        warn "Status: ⚠️  NEEDS ATTENTION"
        exit 1
    else
        error "Status: ❌ CRITICAL VIOLATIONS"
        exit 2
    fi
}

# Run with --auto-fix flag
if [ "${1:-}" = "--auto-fix" ]; then
    log "Auto-fix mode enabled"
    if ! check_registry_health; then
        log "Executing registry cleanup..."
        WT_ASSUME_YES=1 just wt-clean --force
    fi

    if ! check_build_isolation; then
        log "Executing build cleanup..."
        find _build -name "*.beam" -delete 2>/dev/null || true
        find _build -name "*.app" -delete 2>/dev/null || true
        find _build -name "*.chunk" -delete 2>/dev/null || true
    fi

    log "Auto-fix completed. Re-running checks..."
fi

main