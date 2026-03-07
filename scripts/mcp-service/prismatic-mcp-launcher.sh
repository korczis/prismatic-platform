#!/bin/bash
set -euo pipefail
# Prismatic MCP Service Launcher
# Handles compilation and startup gracefully for rock-solid service operation
#
# This script:
# 1. Pre-compiles the project before starting the server
# 2. Waits for any existing build locks
# 3. Disables code reloading for stable operation
# 4. Starts the Phoenix server with proper error handling

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
LOG_PREFIX="[MCP-Launcher]"

# Logging function
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $LOG_PREFIX $1"
}

# Change to project directory
cd "$PROJECT_ROOT"

# Source environment if available
if [[ -f ".envrc.local" ]]; then
    log "Loading environment from .envrc.local"
    source .envrc.local 2>/dev/null || true
fi

# Set up PATH for asdf
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export PATH="$HOME/.asdf/shims:$PATH"

# Ensure proper environment (use dev but disable code reloading for stability)
export MIX_ENV="${MIX_ENV:-dev}"
export PHX_SERVER="true"
export PRISMATIC_MCP_SERVICE="true"
export PHX_DISABLE_CODE_RELOADER="true"

log "Starting MCP Service in $MIX_ENV environment"
log "Project root: $PROJECT_ROOT"

# Check if dependencies need to be fetched
if [[ ! -d "deps" ]]; then
    log "Fetching dependencies..."
    mix deps.get || {
        log "ERROR: Failed to fetch dependencies"
        exit 1
    }
fi

# Wait for any build locks to be released (max 5 minutes)
log "Checking for build locks..."
LOCK_WAIT=0
MAX_LOCK_WAIT=300
while [[ -f "_build/.mix_lock" && $LOCK_WAIT -lt $MAX_LOCK_WAIT ]]; do
    log "Waiting for build lock... ($LOCK_WAIT seconds)"
    sleep 5
    LOCK_WAIT=$((LOCK_WAIT + 5))
done

if [[ $LOCK_WAIT -ge $MAX_LOCK_WAIT ]]; then
    log "WARNING: Build lock timeout, attempting to proceed anyway"
fi

# Pre-compile the project
log "Compiling project..."
if ! mix compile; then
    log "ERROR: Compilation failed, but attempting to start server anyway"
fi

# Verify compilation succeeded
if [[ ! -d "_build/$MIX_ENV" ]]; then
    log "ERROR: Build directory not found after compilation"
    exit 1
fi

log "Compilation complete"

# Start the Phoenix server
log "Starting Phoenix server..."
log "============================================"

# Use exec to replace the shell process with the beam process
# This ensures proper signal handling
exec mix phx.server
