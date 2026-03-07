#!/bin/bash
set -euo pipefail

# LANDING PAGE MONITOR - Detect conflicts and protect integrity
# Supreme Command: Continuous monitoring of landing page health

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
PORT="${PORT:-4001}"
CHECK_INTERVAL="${CHECK_INTERVAL:-10}"
LANDING_URL="http://localhost:${PORT}"
HAWKEYE_CHECK="HAWKEYE - Privacy-First B2B Visitor Intelligence"

# Logging
log() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

# Check for multiple Phoenix processes on the same port
check_server_conflicts() {
    local pids=$(lsof -ti :${PORT} 2>/dev/null || true)

    if [ -z "$pids" ]; then
        warning "No Phoenix server found on port ${PORT}"
        return 1
    fi

    local pid_count=$(echo "$pids" | wc -l | tr -d ' ')

    if [ "$pid_count" -gt 1 ]; then
        error "Multiple servers detected on port ${PORT}!"
        echo "PIDs: $pids"
        echo ""
        echo "To fix this issue:"
        echo "1. Kill all Phoenix processes: pkill -f 'beam.smp.*phx.server'"
        echo "2. Or kill specific PIDs: kill $pids"
        echo "3. Restart with: iex -S mix phx.server"
        return 1
    fi

    success "Single Phoenix server running (PID: $pids)"
    return 0
}

# Verify landing page content
check_landing_content() {
    local response=$(curl -s -w "\n%{http_code}" "$LANDING_URL" 2>/dev/null || echo "000")
    local http_code=$(echo "$response" | tail -n1)
    local body=$(echo "$response" | head -n-1)

    if [ "$http_code" != "200" ]; then
        error "Landing page returned HTTP $http_code"
        return 1
    fi

    # Check for HAWKEYE branding
    if echo "$body" | grep -q "$HAWKEYE_CHECK"; then
        success "Landing page content verified (HAWKEYE mode)"
    else
        warning "Landing page content may have changed"
        echo "Expected to find: $HAWKEYE_CHECK"
    fi

    # Check for error indicators
    if echo "$body" | grep -q "Internal Server Error\|Phoenix.Router.NoRouteError\|500 Error"; then
        error "Landing page contains error content!"
        return 1
    fi

    return 0
}

# Check router configuration
check_router_config() {
    local router_file="apps/prismatic_web/lib/prismatic_web/router.ex"

    if [ ! -f "$router_file" ]; then
        error "Router file not found!"
        return 1
    fi

    # Check for HawkeyeLandingController route
    if grep -q 'get "/", HawkeyeLandingController, :index' "$router_file"; then
        success "Router configured for HawkeyeLandingController"
    else
        warning "Router may not be properly configured for landing page"
    fi

    return 0
}

# Monitor template integrity
check_template_integrity() {
    local template="apps/prismatic_web/lib/prismatic_web/controllers/hawkeye_landing_html/index.html.heex"

    if [ ! -f "$template" ]; then
        error "Landing page template missing!"
        return 1
    fi

    # Calculate checksum
    local checksum=$(md5sum "$template" | cut -d' ' -f1)
    local checksum_file="/tmp/.landing_page_checksum"

    if [ -f "$checksum_file" ]; then
        local stored_checksum=$(cat "$checksum_file")
        if [ "$checksum" != "$stored_checksum" ]; then
            warning "Landing page template has been modified!"
            echo "Previous checksum: $stored_checksum"
            echo "Current checksum:  $checksum"
        fi
    fi

    echo "$checksum" > "$checksum_file"
    success "Template integrity checked (checksum: ${checksum:0:8}...)"
    return 0
}

# Main monitoring loop
main() {
    log "Starting Landing Page Monitor"
    log "Monitoring: $LANDING_URL"
    log "Check interval: ${CHECK_INTERVAL}s"
    echo ""

    local error_count=0
    local max_errors=3

    while true; do
        log "Running health checks..."

        # Run all checks
        local all_passed=true

        if ! check_server_conflicts; then
            all_passed=false
        fi

        if ! check_landing_content; then
            all_passed=false
        fi

        if ! check_router_config; then
            all_passed=false
        fi

        if ! check_template_integrity; then
            all_passed=false
        fi

        # Track errors
        if [ "$all_passed" = false ]; then
            ((error_count++))

            if [ $error_count -ge $max_errors ]; then
                error "Too many errors detected ($error_count/$max_errors)"
                echo ""
                echo "RECOMMENDED ACTIONS:"
                echo "1. Check for multiple Phoenix servers: ps aux | grep beam.smp"
                echo "2. Restart Phoenix: pkill -f beam.smp && iex -S mix phx.server"
                echo "3. Verify router configuration: mix compile --force"
                echo "4. Check git status for unexpected changes: git status"
                exit 1
            fi
        else
            error_count=0
            success "All checks passed ✅"
        fi

        echo "---"
        sleep "$CHECK_INTERVAL"
    done
}

# Handle script termination
trap 'echo -e "\n${BLUE}Landing Page Monitor stopped${NC}"; exit 0' SIGINT SIGTERM

# Show usage if --help
if [[ "${1:-}" == "--help" ]]; then
    cat << EOF
Landing Page Monitor - Protect against unauthorized changes

Usage: $0 [OPTIONS]

Options:
  --help        Show this help message

Environment Variables:
  PORT          Phoenix server port (default: 4001)
  CHECK_INTERVAL  Seconds between checks (default: 10)

Examples:
  # Monitor default port 4001
  $0

  # Monitor port 4000 with 5 second intervals
  PORT=4000 CHECK_INTERVAL=5 $0

  # Run in background
  nohup $0 > landing-monitor.log 2>&1 &
EOF
    exit 0
fi

# Run main monitoring loop
main