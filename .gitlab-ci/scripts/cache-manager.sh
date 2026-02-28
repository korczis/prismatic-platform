#!/bin/bash
# =============================================================================
# ARCHER SUPREME Cache Management v6
# =============================================================================
# Smart cache invalidation and purging system
# - Automatic stale cache detection
# - Branch-based cache cleanup
# - Performance monitoring
# - Zero-downtime cache warming
#
# Authority: ARCHER SUPREME Infrastructure
# Doctrine: NO MERCY, NO DOUBTS
# =============================================================================

set -euo pipefail

# Colors and utilities
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
echo_info() { echo -e "${BLUE}[CACHE]${NC} $1"; }
echo_success() { echo -e "${GREEN}[CACHE]${NC} $1"; }
echo_warn() { echo -e "${YELLOW}[CACHE]${NC} $1"; }
echo_error() { echo -e "${RED}[CACHE]${NC} $1"; }

# Configuration
ACTION="${1:-status}"
CACHE_MAX_AGE="${CACHE_MAX_AGE:-7}"  # days
CACHE_SIZE_LIMIT="${CACHE_SIZE_LIMIT:-2048}"  # MB

echo_info "=== ARCHER SUPREME CACHE MANAGER v6 ==="
echo_info "Action: $ACTION"
echo_info "Max Age: $CACHE_MAX_AGE days"
echo_info "Size Limit: $CACHE_SIZE_LIMIT MB"
echo ""

# =============================================================================
# Cache Analysis Functions
# =============================================================================

analyze_cache() {
    echo_info "Analyzing cache effectiveness..."

    # Check cache sizes
    local cache_dirs=("deps" "_build" "priv/plts")
    local total_size=0

    echo_info "Cache directory sizes:"
    for dir in "${cache_dirs[@]}"; do
        if [ -d "$dir" ]; then
            local size=$(du -sm "$dir" 2>/dev/null | cut -f1 || echo "0")
            echo_info "  $dir: ${size}MB"
            total_size=$((total_size + size))
        else
            echo_info "  $dir: missing"
        fi
    done

    echo_info "Total cache size: ${total_size}MB"

    # Check cache freshness
    echo_info "Cache freshness:"
    if [ -f "mix.lock" ]; then
        local mix_lock_age=$(stat -c %Y mix.lock 2>/dev/null || stat -f %m mix.lock)
        local current_time=$(date +%s)
        local age_hours=$(( (current_time - mix_lock_age) / 3600 ))
        echo_info "  mix.lock age: ${age_hours}h"

        for dir in "${cache_dirs[@]}"; do
            if [ -d "$dir" ]; then
                local dir_age=$(find "$dir" -name "*" -type f -exec stat -c %Y {} \; 2>/dev/null | sort -n | tail -1 || echo "$mix_lock_age")
                local cache_age_hours=$(( (current_time - dir_age) / 3600 ))
                echo_info "  $dir age: ${cache_age_hours}h"

                if [ $cache_age_hours -gt $((CACHE_MAX_AGE * 24)) ]; then
                    echo_warn "  $dir is stale (>${CACHE_MAX_AGE} days old)"
                fi
            fi
        done
    fi

    # Check for cache anomalies
    echo_info "Cache integrity check:"
    if [ -d "deps" ] && [ ! -f "deps/.cached" ]; then
        echo_warn "  deps/ exists but no .cached marker"
        touch deps/.cached
    fi

    if [ -d "_build" ] && [ ! -d "_build/test" ]; then
        echo_warn "  _build/ exists but no test environment"
    fi

    echo_success "Cache analysis complete"
}

warm_cache() {
    echo_info "Starting intelligent cache warming..."

    # Pre-warm hex and rebar
    if ! mix local.hex --if-missing >/dev/null 2>&1; then
        echo_info "Installing hex..."
        mix local.hex --force
    fi

    if ! mix local.rebar --if-missing >/dev/null 2>&1; then
        echo_info "Installing rebar..."
        mix local.rebar --force
    fi

    # Check if deps need updating
    if [ ! -d "deps" ] || [ "mix.lock" -nt "deps/.cached" ]; then
        echo_info "Warming dependency cache..."
        time mix deps.get
        touch deps/.cached
        echo_success "Dependencies cached"
    else
        echo_info "Dependency cache is warm"
    fi

    # Compile in background if needed
    if [ ! -d "_build/test" ] || [ "mix.lock" -nt "_build/test" ]; then
        echo_info "Warming build cache..."
        time mix deps.compile >/dev/null 2>&1 &
        COMPILE_PID=$!
        echo_info "Background compilation started (PID: $COMPILE_PID)"
    else
        echo_info "Build cache is warm"
    fi

    # PLT warming
    if [ ! -f "priv/plts/dialyzer.plt" ] || [ "mix.lock" -nt "priv/plts/dialyzer.plt" ]; then
        echo_info "Warming PLT cache (background)..."
        mkdir -p priv/plts
        (time mix dialyzer --plt >/dev/null 2>&1 && echo_success "PLT cache warmed") &
        PLT_PID=$!
        echo_info "PLT build started (PID: $PLT_PID)"
    else
        echo_info "PLT cache is warm"
    fi

    # Wait for background processes if they exist
    if [ -n "${COMPILE_PID:-}" ]; then
        echo_info "Waiting for compilation to complete..."
        wait $COMPILE_PID && echo_success "Build cache warmed"
    fi

    if [ -n "${PLT_PID:-}" ]; then
        echo_info "PLT build running in background..."
        echo_info "Use 'wait $PLT_PID' to wait for completion"
    fi

    echo_success "Cache warming complete"
}

purge_stale() {
    echo_info "Purging stale cache entries..."

    local current_time=$(date +%s)
    local cutoff_time=$((current_time - CACHE_MAX_AGE * 86400))

    # Find and remove stale build artifacts
    if [ -d "_build" ]; then
        local stale_files=$(find _build -type f -not -newermt "@$cutoff_time" 2>/dev/null | wc -l)
        if [ "$stale_files" -gt 0 ]; then
            echo_info "Removing $stale_files stale build files..."
            find _build -type f -not -newermt "@$cutoff_time" -delete 2>/dev/null || true
            echo_success "Stale build files removed"
        fi
    fi

    # Clean up empty directories
    find _build -type d -empty -delete 2>/dev/null || true

    # PLT cleanup for old versions
    if [ -d "priv/plts" ]; then
        local old_plts=$(find priv/plts -name "*.plt" -not -newermt "@$cutoff_time" 2>/dev/null)
        if [ -n "$old_plts" ]; then
            echo_info "Removing old PLT files..."
            echo "$old_plts" | xargs rm -f
            echo_success "Old PLT files removed"
        fi
    fi

    echo_success "Cache purge complete"
}

cleanup_size() {
    echo_info "Enforcing cache size limits..."

    local current_size=$(du -sm deps _build priv/plts 2>/dev/null | awk '{sum += $1} END {print sum}' || echo "0")

    if [ "$current_size" -gt "$CACHE_SIZE_LIMIT" ]; then
        echo_warn "Cache size ${current_size}MB exceeds limit ${CACHE_SIZE_LIMIT}MB"

        # Remove least recently used compiled modules
        if [ -d "_build" ]; then
            echo_info "Cleaning LRU build artifacts..."
            find _build -name "*.beam" -type f -exec ls -1t {} \; | tail -n +1000 | xargs rm -f 2>/dev/null || true
        fi

        # Clean up source files in deps (keep only necessary files)
        if [ -d "deps" ]; then
            echo_info "Cleaning dependency source files..."
            find deps -name "src" -type d -exec rm -rf {} + 2>/dev/null || true
            find deps -name ".git" -type d -exec rm -rf {} + 2>/dev/null || true
            find deps -name "test" -type d -exec rm -rf {} + 2>/dev/null || true
        fi

        local new_size=$(du -sm deps _build priv/plts 2>/dev/null | awk '{sum += $1} END {print sum}' || echo "0")
        echo_success "Cache size reduced: ${current_size}MB → ${new_size}MB"
    else
        echo_info "Cache size ${current_size}MB is within limit"
    fi
}

monitor_performance() {
    echo_info "Monitoring cache performance..."

    # Create performance metrics
    local metrics_file="cache_performance.json"
    cat > "$metrics_file" << EOF
{
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "pipeline_id": "${CI_PIPELINE_ID:-local}",
  "commit_sha": "${CI_COMMIT_SHA:-local}",
  "cache_analysis": {
    "total_size_mb": $(du -sm deps _build priv/plts 2>/dev/null | awk '{sum += $1} END {print sum}' || echo "0"),
    "deps_size_mb": $(du -sm deps 2>/dev/null | cut -f1 || echo "0"),
    "build_size_mb": $(du -sm _build 2>/dev/null | cut -f1 || echo "0"),
    "plt_size_mb": $(du -sm priv/plts 2>/dev/null | cut -f1 || echo "0")
  },
  "cache_status": {
    "deps_cached": $([ -f "deps/.cached" ] && echo "true" || echo "false"),
    "build_cached": $([ -d "_build/test" ] && echo "true" || echo "false"),
    "plt_cached": $([ -f "priv/plts/dialyzer.plt" ] && echo "true" || echo "false")
  }
}
EOF

    echo_info "Performance metrics: $metrics_file"
    cat "$metrics_file"
}

# =============================================================================
# Main Execution
# =============================================================================

case "$ACTION" in
    "status"|"analyze")
        analyze_cache
        ;;
    "warm")
        warm_cache
        ;;
    "purge")
        purge_stale
        cleanup_size
        ;;
    "monitor")
        monitor_performance
        ;;
    "full")
        analyze_cache
        purge_stale
        cleanup_size
        warm_cache
        monitor_performance
        ;;
    *)
        echo_error "Unknown action: $ACTION"
        echo_info "Available actions: status, warm, purge, monitor, full"
        exit 1
        ;;
esac

echo_success "Cache management complete: $ACTION"