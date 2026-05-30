#!/bin/bash
# =============================================================================
# ARCHER SUPREME Ultra Warmup Script v6
# =============================================================================
# Revolutionary parallel warmup strategy:
# - Parallel deps fetch + compile + PLT build
# - Intelligent cache warming
# - Zero-redundancy artifact generation
#
# Authority: ARCHER SUPREME Infrastructure
# Doctrine: NO MERCY, NO DOUBTS
# Target: 5-8 min → 2-3 min (60% reduction)
# =============================================================================

set -euo pipefail

# Resource constraints for saas-linux-medium-amd64 (~4 GB RAM, 2 vCPU).
# Default `make -j N` saturates RAM during EXLA's XLA extension C++ compile,
# OOM-kills cc1plus, and the warmup job dies at ~5min into a 8-min budget.
# - MAKEFLAGS=-j2 caps parallelism to fit the runner.
# - EXLA_BUILD=false uses the precompiled NIF (default true → builds from source).
# - XLA_BUILD=false uses the precompiled XLA extension (already the default but explicit).
# - ELIXIR_ERL_OPTIONS adds half-the-cores BEAM scheduler limit during warmup compile.
export MAKEFLAGS="${MAKEFLAGS:--j2}"
export EXLA_BUILD="${EXLA_BUILD:-false}"
export XLA_BUILD="${XLA_BUILD:-false}"
export EXLA_TARGET="${EXLA_TARGET:-cpu}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
echo_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
echo_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
echo_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# =============================================================================
# Phase 1: Parallel System Setup
# =============================================================================
echo_info "=== ARCHER SUPREME ULTRA WARMUP v6 ==="
echo_info "Branch: ${CI_COMMIT_REF_NAME:-local}"
echo_info "Commit: ${CI_COMMIT_SHORT_SHA:-local}"
echo ""

START_TIME=$(date +%s)

# Parallel system setup
echo_info "Phase 1: Parallel system setup..."
{
    echo_info "Installing system dependencies..."
    export DEBIAN_FRONTEND=noninteractive
    apt-get update >/dev/null 2>&1 &
    APT_PID=$!

    echo_info "Setting up Elixir environment..."
    mix local.hex --force --if-missing >/dev/null 2>&1 &
    HEX_PID=$!

    mix local.rebar --force --if-missing >/dev/null 2>&1 &
    REBAR_PID=$!

    # Wait for apt to finish, then install packages
    wait $APT_PID
    apt-get install -y --no-install-recommends \
        git build-essential postgresql-client \
        >/dev/null 2>&1 &
    INSTALL_PID=$!

    # Wait for hex/rebar
    wait $HEX_PID $REBAR_PID
    echo_success "Elixir environment ready"

    # Wait for package installation
    wait $INSTALL_PID
    echo_success "System dependencies installed"
}

PHASE1_TIME=$(date +%s)
echo_success "Phase 1 complete: $((PHASE1_TIME - START_TIME))s"

# =============================================================================
# Phase 2: Intelligent Dependency Management
# =============================================================================
echo_info "Phase 2: Intelligent dependency management..."

# Diagnostic: Check cache status
echo_info "Checking cache status..."
CACHE_SIZE=0
if [ -d "deps" ]; then
    CACHE_SIZE=$(du -sh deps 2>/dev/null | cut -f1)
    echo_info "Existing deps directory: $CACHE_SIZE"
fi

# Check for existing deps
if [ -d "deps" ] && [ -f "deps/.cached" ]; then
    echo_info "Using cached dependencies (artifact or cache)"
    DEPS_CACHED=true
else
    echo_info "Fetching dependencies (cache miss)..."
    DEPS_START=$(date +%s)
    if ! time mix deps.get; then
        echo_error "deps.get failed, retrying once..."
        if ! time mix deps.get; then
            echo_error "deps.get failed twice, aborting."
            exit 1
        fi
    fi
    DEPS_END=$(date +%s)
    echo_info "deps.get completed in $((DEPS_END - DEPS_START))s"
    touch deps/.cached
    DEPS_CACHED=false
fi

# Parallel compilation strategy with failure handling
echo_info "Starting parallel compilation (max 2 jobs due to 4GB RAM constraint)..."
{
    # Compile dependencies first (heaviest) — but only if not cached
    if [ "$DEPS_CACHED" = false ]; then
        echo_info "Compiling dependencies (this may take 2-3 min)..."
        COMPILE_START=$(date +%s)
        if ! time mix deps.compile; then
            echo_error "deps.compile failed"
            exit 1
        fi
        COMPILE_END=$(date +%s)
        echo_success "Dependencies compiled in $((COMPILE_END - COMPILE_START))s"
        DEPS_COMPILE_PID=""
    else
        echo_info "Dependencies already compiled, skipping"
        DEPS_COMPILE_PID=""
    fi

    # Build PLT in parallel if not cached (non-blocking failure)
    if [ ! -f "priv/plts/dialyzer.plt" ] || [ "mix.lock" -nt "priv/plts/dialyzer.plt" ]; then
        echo_info "Building PLT in background (max 5 min timeout)..."
        mkdir -p priv/plts
        PLT_START=$(date +%s)
        timeout 300 mix dialyzer --plt >/dev/null 2>&1 &
        PLT_PID=$!
    else
        echo_info "PLT is current, skipping build"
        PLT_PID=""
    fi

    # Compile project
    echo_info "Compiling project..."
    PROJECT_START=$(date +%s)
    if ! time mix compile --warnings-as-errors 2>&1; then
        echo_warn "Compilation had warnings, compiling without strict mode..."
        if ! time mix compile; then
            echo_error "Project compilation failed"
            exit 1
        fi
    fi
    PROJECT_END=$(date +%s)
    echo_success "Project compiled in $((PROJECT_END - PROJECT_START))s"

    # Wait for PLT if it's building (with timeout)
    if [ -n "$PLT_PID" ]; then
        echo_info "Waiting for PLT to finish..."
        if wait $PLT_PID; then
            PLT_END=$(date +%s)
            echo_success "PLT build complete in $((PLT_END - PLT_START))s"
        else
            echo_warn "PLT build timed out or failed (non-fatal, Dialyzer will rebuild if needed)"
        fi
    fi
}

PHASE2_TIME=$(date +%s)
echo_success "Phase 2 complete: $((PHASE2_TIME - PHASE1_TIME))s"

# =============================================================================
# Phase 3: Artifact Optimization
# =============================================================================
echo_info "Phase 3: Artifact optimization..."

# Create optimized artifacts
echo_info "Optimizing build artifacts..."
{
    # Remove unnecessary files from _build to reduce artifact size
    find _build -name "*.beam.tmp" -delete 2>/dev/null || true
    find _build -name "*.app.tmp" -delete 2>/dev/null || true
    find _build -name ".compile_*" -delete 2>/dev/null || true

    # Compress PLT files if they exist
    if [ -d "priv/plts" ] && [ -f "priv/plts/dialyzer.plt" ]; then
        PLT_SIZE=$(du -sh priv/plts/ | cut -f1)
        echo_info "PLT size: $PLT_SIZE"
    fi

    # Create size report
    echo_info "Artifact sizes:"
    du -sh deps/ _build/ priv/plts/ 2>/dev/null || true
}

PHASE3_TIME=$(date +%s)
echo_success "Phase 3 complete: $((PHASE3_TIME - PHASE2_TIME))s"

# =============================================================================
# Final Summary
# =============================================================================
TOTAL_TIME=$(date +%s)
echo ""
echo_success "=== ULTRA WARMUP COMPLETE ==="
echo_success "Total time: $((TOTAL_TIME - START_TIME))s"
echo_success "Phase breakdown:"
echo_success "  - System setup: $((PHASE1_TIME - START_TIME))s"
echo_success "  - Dependencies: $((PHASE2_TIME - PHASE1_TIME))s"
echo_success "  - Optimization: $((PHASE3_TIME - PHASE2_TIME))s"

# Export metrics for pipeline analytics
cat > warmup_metrics.json << EOF
{
  "total_time": $((TOTAL_TIME - START_TIME)),
  "phases": {
    "system_setup": $((PHASE1_TIME - START_TIME)),
    "dependencies": $((PHASE2_TIME - PHASE1_TIME)),
    "optimization": $((PHASE3_TIME - PHASE2_TIME))
  },
  "deps_cached": $DEPS_CACHED,
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF

echo_info "Metrics exported to warmup_metrics.json"
echo_success "Ready for downstream jobs!"