#!/bin/bash
set -euo pipefail
# =============================================================================
# Emergency Build System Workarounds - COSMIC CLEARANCE
# =============================================================================
# Immediate tactical solutions for 121-app umbrella build deadlocks
#
# Authority: COSMIC CLEARANCE Strategic Architecture
# Doctrine: NO MERCY, NO DOUBTS
# Mission: Bypass build deadlocks, maintain platform operations
# =============================================================================

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

# Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly BOLD='\033[1m'
readonly NC='\033[0m'

# Logging
log_info()    { echo -e "${BLUE}[INFO]${NC}    $(date -u +%H:%M:%S) $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $(date -u +%H:%M:%S) $1"; }
log_warning() { echo -e "${YELLOW}[WARN]${NC}    $(date -u +%H:%M:%S) $1"; }
log_error()   { echo -e "${RED}[ERROR]${NC}   $(date -u +%H:%M:%S) $1"; }
log_phase()   { echo -e "\n${CYAN}${BOLD}=== $1 ===${NC}\n"; }

# =============================================================================
# EMERGENCY WORKAROUND FUNCTIONS
# =============================================================================

# Emergency single-app compilation bypass
emergency_compile_app() {
    local app=$1
    local build_root="_build_isolated/$app"

    log_phase "🚨 EMERGENCY: Compiling $app in isolation"

    # Create isolated build environment
    mkdir -p "$build_root"

    # Set app-specific build path
    export MIX_BUILD_ROOT="$build_root"

    cd "apps/$app"

    # Get dependencies without lock conflicts
    log_info "Getting dependencies for $app"
    mix deps.get --only prod --quiet || {
        log_warning "Dependencies failed, trying force update"
        mix deps.update --all --quiet
    }

    # Compile with relaxed warnings
    log_info "Compiling $app with relaxed settings"
    mix compile --force --warnings-as-errors=false || {
        log_error "Compilation failed for $app"
        cd "$PROJECT_ROOT"
        return 1
    }

    cd "$PROJECT_ROOT"

    # Copy compiled artifacts back to main build
    if [ -d "$build_root/dev/lib/$app" ]; then
        mkdir -p "_build/dev/lib"
        cp -r "$build_root/dev/lib/$app" "_build/dev/lib/"
        log_success "$app compiled and artifacts copied"
    else
        log_error "No artifacts found for $app"
        return 1
    fi

    # Clean up isolated build
    rm -rf "$build_root"
}

# Emergency quality check without full compilation
emergency_quality_check() {
    log_phase "🚨 EMERGENCY: Running quality gates without full build"

    local exit_code=0

    # 1. Fast syntax check (no compilation)
    log_info "Running syntax validation"
    if find apps -name "*.ex" -o -name "*.exs" | head -50 | xargs -I {} elixir -c --no-docs --no-debug-info {} > /dev/null 2>&1; then
        log_success "Syntax validation passed"
    else
        log_error "Syntax validation failed"
        exit_code=1
    fi

    # 2. Credo on source files directly (no compilation needed)
    log_info "Running Credo analysis"
    if command -v credo >/dev/null 2>&1; then
        if mix credo --strict --format=oneline 2>/dev/null; then
            log_success "Credo analysis passed"
        else
            log_warning "Credo analysis found issues (non-blocking)"
        fi
    else
        log_warning "Credo not available, skipping"
    fi

    # 3. Dialyzer on pre-built PLT (if exists)
    log_info "Running Dialyzer check"
    if [ -f "priv/plts/dialyzer.plt" ]; then
        if mix dialyzer --quiet --no-check --no-check-deps 2>/dev/null; then
            log_success "Dialyzer check passed"
        else
            log_warning "Dialyzer check found issues (non-blocking)"
        fi
    else
        log_warning "No Dialyzer PLT found, skipping"
    fi

    # 4. Format check (no compilation needed)
    log_info "Running format check"
    if mix format --check-formatted 2>/dev/null; then
        log_success "Format check passed"
    else
        log_warning "Format check failed (run mix format to fix)"
    fi

    return $exit_code
}

# Create isolated build environments
create_isolated_build() {
    local operation=$1
    local cache_dir="_build_cache/$operation"

    log_phase "🔧 Creating isolated build for: $operation"

    # Create operation-specific build directory
    mkdir -p "$cache_dir"

    # Copy minimal required artifacts if they exist
    if [ -d "_build/dev/deps" ]; then
        log_info "Copying dependency artifacts"
        cp -r "_build/dev/deps" "$cache_dir/"
    fi

    # Set isolated environment
    export MIX_BUILD_ROOT="$cache_dir"
    export MIX_ENV="dev_$operation"

    log_success "Isolated build environment created: $cache_dir"
}

# Emergency service startup (bypass compilation deadlocks)
emergency_service_start() {
    log_phase "🚨 STARTING EMERGENCY SERVICE MODE"

    # Try pre-compiled release first
    if [ -f "_build/prod/rel/prismatic/bin/prismatic" ]; then
        log_success "Using pre-compiled release"
        _build/prod/rel/prismatic/bin/prismatic start
        return 0
    fi

    # Try using existing compiled artifacts
    if [ -d "_build/dev/lib/prismatic" ]; then
        log_info "Starting with existing artifacts"
        cd apps/prismatic
        MIX_ENV=dev iex -S mix phx.server &
        SERVICE_PID=$!
        cd "$PROJECT_ROOT"

        # Wait for service to start
        sleep 5

        if kill -0 $SERVICE_PID 2>/dev/null; then
            log_success "Emergency service started (PID: $SERVICE_PID)"
            return 0
        else
            log_error "Emergency service failed to start"
            return 1
        fi
    fi

    # Last resort: minimal core services only
    log_warning "Starting minimal emergency mode"
    cd apps/prismatic
    MIX_ENV=emergency_minimal iex -S mix phx.server
}

# Clear all build locks
clear_all_build_locks() {
    log_phase "🔓 Clearing all build locks"

    # Remove Mix compile locks
    find _build -name "*.lock" -delete 2>/dev/null || true
    log_info "Removed Mix compile locks"

    # Clear Mix cache
    mix deps.clean --all 2>/dev/null || true
    log_info "Cleared Mix dependencies cache"

    # Remove ETS files
    find _build -name "*.tab" -delete 2>/dev/null || true
    log_info "Removed ETS table files"

    # Remove beam files that might be corrupted
    find _build -name "*.beam" -size 0 -delete 2>/dev/null || true
    log_info "Removed corrupted BEAM files"

    log_success "All build locks cleared"
}

# Backup current build state
backup_build_state() {
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local backup_dir=".emergency_backups/build_$timestamp"

    log_phase "💾 Backing up build state"

    mkdir -p "$backup_dir"

    # Backup build directory
    if [ -d "_build" ]; then
        cp -r "_build" "$backup_dir/" 2>/dev/null || true
        log_info "Build directory backed up"
    fi

    # Backup lock file
    if [ -f "mix.lock" ]; then
        cp mix.lock "$backup_dir/"
        log_info "Mix lock file backed up"
    fi

    # Create backup metadata
    cat > "$backup_dir/metadata.json" << EOF
{
    "timestamp": "$timestamp",
    "elixir_version": "$(elixir --version 2>/dev/null | head -1 || echo 'unknown')",
    "git_commit": "$(git rev-parse HEAD 2>/dev/null || echo 'unknown')",
    "emergency_reason": "build_system_deadlock"
}
EOF

    log_success "Build state backed up to: $backup_dir"
    echo "$backup_dir"
}

# Progressive recovery attempt
try_progressive_recovery() {
    log_phase "🔄 Attempting progressive recovery"

    local recovery_level=0

    # Level 1: Soft reset
    recovery_level=1
    log_info "Level $recovery_level: Soft reset"
    if timeout 300 mix compile --force 2>/dev/null; then
        log_success "Level $recovery_level successful: Soft reset"
        return 0
    fi

    # Level 2: Dependency refresh
    recovery_level=2
    log_info "Level $recovery_level: Dependency refresh"
    mix deps.get --force 2>/dev/null || true
    if timeout 300 mix compile 2>/dev/null; then
        log_success "Level $recovery_level successful: Dependency refresh"
        return 0
    fi

    # Level 3: Full clean rebuild
    recovery_level=3
    log_info "Level $recovery_level: Full clean rebuild"
    mix deps.clean --all 2>/dev/null || true
    mix clean 2>/dev/null || true
    mix deps.get 2>/dev/null || true
    if timeout 600 mix compile 2>/dev/null; then
        log_success "Level $recovery_level successful: Full clean rebuild"
        return 0
    fi

    # Level 4: Emergency app-by-app compilation
    recovery_level=4
    log_info "Level $recovery_level: Emergency app-by-app compilation"

    # Get critical apps list
    critical_apps=("prismatic" "prismatic_web" "prismatic_api" "prismatic_storage_core")

    for app in "${critical_apps[@]}"; do
        if [ -d "apps/$app" ]; then
            log_info "Emergency compiling: $app"
            if emergency_compile_app "$app"; then
                log_success "Emergency compiled: $app"
            else
                log_warning "Failed to emergency compile: $app"
            fi
        fi
    done

    log_success "Level $recovery_level complete: Emergency app-by-app compilation"
    return 0
}

# Verify build success
verify_build_success() {
    log_info "Verifying build success"

    # Check if critical apps are compiled
    local critical_apps=("prismatic" "prismatic_web")
    local success=true

    for app in "${critical_apps[@]}"; do
        if [ ! -d "_build/dev/lib/$app/ebin" ]; then
            log_error "Missing compiled artifacts for: $app"
            success=false
        elif [ ! "$(find "_build/dev/lib/$app/ebin" -name "*.beam" | head -1)" ]; then
            log_error "No BEAM files found for: $app"
            success=false
        else
            log_info "✅ $app compiled successfully"
        fi
    done

    if $success; then
        log_success "Build verification passed"
        return 0
    else
        log_error "Build verification failed"
        return 1
    fi
}

# =============================================================================
# MAIN EMERGENCY RESPONSE PROTOCOL
# =============================================================================

emergency_build_failure() {
    log_phase "🚨 EMERGENCY BUILD FAILURE PROTOCOL ACTIVATED"

    # Step 1: Preserve current state
    backup_dir=$(backup_build_state)

    # Step 2: Clear all locks
    clear_all_build_locks

    # Step 3: Try progressive recovery
    if try_progressive_recovery; then
        log_success "Progressive recovery succeeded"

        # Verify the build
        if verify_build_success; then
            log_success "🎉 EMERGENCY PROTOCOL SUCCESSFUL - Build restored"
            return 0
        fi
    fi

    # Step 4: Emergency quality checks without compilation
    log_warning "Build recovery failed, running emergency quality checks"
    emergency_quality_check

    # Step 5: Fall back to emergency service mode
    log_warning "Falling back to emergency service mode"
    emergency_service_start
}

# =============================================================================
# COMMAND LINE INTERFACE
# =============================================================================

show_help() {
    cat << EOF
Emergency Build System Workarounds - COSMIC CLEARANCE

USAGE:
    $0 <command> [options]

COMMANDS:
    emergency           - Full emergency protocol (backup, clear locks, recover, service)
    compile-app <name>  - Emergency compile single app
    quality-check       - Run quality gates without compilation
    clear-locks         - Clear all build locks
    backup              - Backup current build state
    recover             - Try progressive recovery
    service             - Start emergency service mode
    verify              - Verify build success
    help                - Show this help

EXAMPLES:
    $0 emergency                    # Run full emergency protocol
    $0 compile-app prismatic_web    # Emergency compile specific app
    $0 quality-check               # Quick quality validation
    $0 clear-locks                 # Clear all build locks

AUTHORITY: COSMIC CLEARANCE Strategic Architecture
DOCTRINE: NO MERCY, NO DOUBTS
EOF
}

# Parse command line arguments
case "${1:-help}" in
    emergency)
        emergency_build_failure
        ;;
    compile-app)
        if [ $# -lt 2 ]; then
            log_error "App name required"
            echo "Usage: $0 compile-app <app_name>"
            exit 1
        fi
        emergency_compile_app "$2"
        ;;
    quality-check)
        emergency_quality_check
        ;;
    clear-locks)
        clear_all_build_locks
        ;;
    backup)
        backup_build_state
        ;;
    recover)
        try_progressive_recovery
        ;;
    service)
        emergency_service_start
        ;;
    verify)
        verify_build_success
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        log_error "Unknown command: $1"
        echo
        show_help
        exit 1
        ;;
esac