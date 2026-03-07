#!/bin/bash
set -euo pipefail
# Prismatic Platform Maintenance Monitor
# Handles: Disk space, Health checks, Meilisearch
# Usage: ./scripts/maintenance-monitor.sh [check|cleanup|meilisearch|all]

set -Eeuo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

DISK_THRESHOLD=95
MEILISEARCH_PORT=7700

log_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# 1. DISK SPACE MONITORING
check_disk_space() {
    log_info "Checking disk space..."
    USAGE=$(df -h . | awk 'NR==2 {gsub(/%/,""); print $5}')

    if [ "$USAGE" -ge "$DISK_THRESHOLD" ]; then
        log_error "Disk usage CRITICAL: ${USAGE}% (threshold: ${DISK_THRESHOLD}%)"
        return 1
    elif [ "$USAGE" -ge 90 ]; then
        log_warn "Disk usage HIGH: ${USAGE}%"
        return 0
    else
        log_info "Disk usage OK: ${USAGE}%"
        return 0
    fi
}

cleanup_build_artifacts() {
    log_info "Cleaning build artifacts..."

    # Clean development build
    if [ -d "_build/dev" ]; then
        rm -rf _build/dev
        log_info "Cleaned _build/dev"
    fi

    # Clean test build
    if [ -d "_build/test" ]; then
        rm -rf _build/test
        log_info "Cleaned _build/test"
    fi

    # Clean PLT files (regeneratable)
    if [ -d "priv/plts" ]; then
        rm -f priv/plts/*.plt
        log_info "Cleaned PLT cache"
    fi

    # Clean tmp directory (keep structure)
    if [ -d "tmp" ]; then
        find tmp -type f -mtime +7 -delete 2>/dev/null || true
        log_info "Cleaned tmp files older than 7 days"
    fi

    log_info "Cleanup complete"
}

# 2. HEALTH CHECK
run_health_check() {
    log_info "Running platform health check..."
    mix doctor --fast
}

# 3. MEILISEARCH SERVICE
check_meilisearch() {
    log_info "Checking Meilisearch..."

    if curl -s "http://127.0.0.1:${MEILISEARCH_PORT}/health" | grep -q "available"; then
        log_info "Meilisearch: RUNNING"
        return 0
    else
        log_warn "Meilisearch: NOT RUNNING"
        return 1
    fi
}

start_meilisearch() {
    log_info "Starting Meilisearch..."

    if check_meilisearch 2>/dev/null; then
        log_info "Meilisearch already running"
        return 0
    fi

    mkdir -p data/meilisearch
    nohup meilisearch --http-addr "127.0.0.1:${MEILISEARCH_PORT}" \
                      --db-path ./data/meilisearch \
                      > /tmp/meilisearch.log 2>&1 &

    sleep 2

    if check_meilisearch; then
        log_info "Meilisearch started successfully"
        return 0
    else
        log_error "Failed to start Meilisearch"
        return 1
    fi
}

# MAIN
case "${1:-all}" in
    check)
        check_disk_space
        check_meilisearch
        ;;
    cleanup)
        check_disk_space || cleanup_build_artifacts
        ;;
    meilisearch)
        start_meilisearch
        ;;
    health)
        run_health_check
        ;;
    all)
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo "  PRISMATIC MAINTENANCE MONITOR"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo ""

        # Check disk
        if ! check_disk_space; then
            log_warn "Auto-cleanup triggered..."
            cleanup_build_artifacts
        fi
        echo ""

        # Check/start Meilisearch
        if ! check_meilisearch 2>/dev/null; then
            start_meilisearch
        fi
        echo ""

        # Health check
        run_health_check
        ;;
    *)
        echo "Usage: $0 [check|cleanup|meilisearch|health|all]"
        exit 1
        ;;
esac
