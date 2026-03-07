#!/bin/bash
set -euo pipefail
# Prismatic MCP Service Manager
# macOS LaunchAgent service control for MCP coordination server
#
# Usage:
#   prismatic-mcp-service.sh [command]
#
# Commands:
#   start     - Start the MCP service
#   stop      - Stop the MCP service
#   restart   - Restart the MCP service
#   status    - Show service status
#   install   - Install the service (load into launchd)
#   uninstall - Uninstall the service (unload from launchd)
#   logs      - Show service logs
#   tail      - Tail service logs in real-time
#   health    - Check MCP server health
#   info      - Show service configuration info

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
PLIST_NAME="com.prismatic.mcp-server.plist"
PLIST_SOURCE="$SCRIPT_DIR/$PLIST_NAME"
PLIST_DEST="$HOME/Library/LaunchAgents/$PLIST_NAME"
LOG_DIR="$HOME/Library/Logs"
LOG_FILE="$LOG_DIR/prismatic-mcp-server.log"
ERROR_LOG_FILE="$LOG_DIR/prismatic-mcp-server.error.log"
PID_FILE="$PROJECT_ROOT/tmp/pids/mcp-server.pid"
MCP_HEALTH_URL="http://localhost:4000/api/mcp/health"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color
BOLD='\033[1m'

# Print functions
print_header() {
    echo ""
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}  ${BOLD}$1${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_info() {
    echo -e "${CYAN}ℹ${NC} $1"
}

# Check if service is installed
is_installed() {
    [ -f "$PLIST_DEST" ]
}

# Check if service is loaded
is_loaded() {
    launchctl list 2>/dev/null | grep -q "com.prismatic.mcp-server"
}

# Check if service is running
is_running() {
    if is_loaded; then
        local pid=$(launchctl list | grep "com.prismatic.mcp-server" | awk '{print $1}')
        [ "$pid" != "-" ] && [ "$pid" != "" ]
    else
        return 1
    fi
}

# Get service PID
get_pid() {
    if is_loaded; then
        launchctl list | grep "com.prismatic.mcp-server" | awk '{print $1}'
    else
        echo "-"
    fi
}

# Check MCP health
check_health() {
    local timeout=5
    local response
    response=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout $timeout "$MCP_HEALTH_URL" 2>/dev/null || echo "000")

    if [ "$response" = "200" ]; then
        return 0
    else
        return 1
    fi
}

# Wait for service to be healthy
wait_for_health() {
    local max_attempts=${1:-30}
    local attempt=0

    print_info "Waiting for MCP server to become healthy..."

    while [ $attempt -lt $max_attempts ]; do
        if check_health; then
            return 0
        fi
        sleep 1
        attempt=$((attempt + 1))
        echo -n "."
    done

    echo ""
    return 1
}

# Install service
cmd_install() {
    print_header "Installing Prismatic MCP Service"

    # Check if plist source exists
    if [ ! -f "$PLIST_SOURCE" ]; then
        print_error "Plist file not found: $PLIST_SOURCE"
        exit 1
    fi

    # Create LaunchAgents directory if needed
    mkdir -p "$HOME/Library/LaunchAgents"
    mkdir -p "$LOG_DIR"

    # Copy plist file
    print_info "Copying service definition..."
    cp "$PLIST_SOURCE" "$PLIST_DEST"

    # Update plist with current user paths
    print_info "Configuring service paths..."
    sed -i '' "s|/Users/korczis|$HOME|g" "$PLIST_DEST"
    sed -i '' "s|korczis|$(whoami)|g" "$PLIST_DEST"

    # Set correct permissions
    chmod 644 "$PLIST_DEST"

    # Load the service
    print_info "Loading service into launchd..."
    if launchctl load "$PLIST_DEST" 2>/dev/null; then
        print_success "Service installed and loaded successfully"
    else
        # Try bootstrap if load fails
        if launchctl bootstrap "gui/$(id -u)" "$PLIST_DEST" 2>/dev/null; then
            print_success "Service installed via bootstrap"
        else
            print_warning "Service installed but may need manual start"
        fi
    fi

    echo ""
    print_info "Service installed at: $PLIST_DEST"
    print_info "Logs will be written to: $LOG_FILE"
    print_info "Error logs: $ERROR_LOG_FILE"
    echo ""
    print_info "The service will automatically start on login."
    print_info "Use 'prismatic-mcp-service.sh start' to start it now."
}

# Uninstall service
cmd_uninstall() {
    print_header "Uninstalling Prismatic MCP Service"

    if ! is_installed; then
        print_warning "Service is not installed"
        return 0
    fi

    # Stop the service first
    if is_loaded; then
        print_info "Stopping service..."
        launchctl unload "$PLIST_DEST" 2>/dev/null || true
        launchctl bootout "gui/$(id -u)" "$PLIST_DEST" 2>/dev/null || true
    fi

    # Remove plist file
    print_info "Removing service definition..."
    rm -f "$PLIST_DEST"

    print_success "Service uninstalled successfully"

    echo ""
    print_info "Note: Log files are preserved at:"
    print_info "  - $LOG_FILE"
    print_info "  - $ERROR_LOG_FILE"
    print_info "Remove them manually if desired."
}

# Start service
cmd_start() {
    print_header "Starting Prismatic MCP Service"

    if ! is_installed; then
        print_error "Service is not installed. Run 'install' first."
        exit 1
    fi

    if is_running; then
        print_warning "Service is already running (PID: $(get_pid))"
        return 0
    fi

    print_info "Starting service..."

    if is_loaded; then
        launchctl kickstart -k "gui/$(id -u)/com.prismatic.mcp-server" 2>/dev/null || \
        launchctl start com.prismatic.mcp-server 2>/dev/null || true
    else
        launchctl load "$PLIST_DEST" 2>/dev/null || \
        launchctl bootstrap "gui/$(id -u)" "$PLIST_DEST" 2>/dev/null || true
    fi

    # Wait for service to start
    sleep 2

    if is_running; then
        print_success "Service started (PID: $(get_pid))"

        # Wait for health
        if wait_for_health 30; then
            print_success "MCP server is healthy and responding"
        else
            print_warning "Service started but MCP health check failed"
            print_info "Check logs: $LOG_FILE"
        fi
    else
        print_error "Failed to start service"
        print_info "Check error logs: $ERROR_LOG_FILE"
        exit 1
    fi
}

# Stop service
cmd_stop() {
    print_header "Stopping Prismatic MCP Service"

    if ! is_installed; then
        print_warning "Service is not installed"
        return 0
    fi

    if ! is_running; then
        print_warning "Service is not running"
        return 0
    fi

    local pid=$(get_pid)
    print_info "Stopping service (PID: $pid)..."

    # Graceful stop
    launchctl stop com.prismatic.mcp-server 2>/dev/null || true

    # Wait for stop
    local attempts=0
    while is_running && [ $attempts -lt 30 ]; do
        sleep 1
        attempts=$((attempts + 1))
    done

    if is_running; then
        print_warning "Graceful stop timed out, forcing kill..."
        launchctl kill SIGKILL "gui/$(id -u)/com.prismatic.mcp-server" 2>/dev/null || true
        sleep 2
    fi

    if ! is_running; then
        print_success "Service stopped successfully"
    else
        print_error "Failed to stop service"
        exit 1
    fi
}

# Restart service
cmd_restart() {
    print_header "Restarting Prismatic MCP Service"

    cmd_stop 2>/dev/null || true
    sleep 2
    cmd_start
}

# Show status
cmd_status() {
    print_header "Prismatic MCP Service Status"

    echo -e "${BOLD}Service Configuration:${NC}"
    echo "  Plist source:    $PLIST_SOURCE"
    echo "  Plist installed: $PLIST_DEST"
    echo "  Project root:    $PROJECT_ROOT"
    echo ""

    echo -e "${BOLD}Service State:${NC}"
    if is_installed; then
        print_success "Installed"
    else
        print_error "Not installed"
    fi

    if is_loaded; then
        print_success "Loaded in launchd"
    else
        print_warning "Not loaded in launchd"
    fi

    if is_running; then
        print_success "Running (PID: $(get_pid))"
    else
        print_error "Not running"
    fi

    echo ""
    echo -e "${BOLD}MCP Health:${NC}"
    if check_health; then
        print_success "MCP server is healthy ($MCP_HEALTH_URL)"

        # Get detailed health info
        local health_response
        health_response=$(curl -s "$MCP_HEALTH_URL" 2>/dev/null || echo "{}")
        if [ -n "$health_response" ] && [ "$health_response" != "{}" ]; then
            echo ""
            echo "  Response:"
            echo "$health_response" | python3 -m json.tool 2>/dev/null | sed 's/^/    /' || echo "    $health_response"
        fi
    else
        print_error "MCP server is not responding"
    fi

    echo ""
    echo -e "${BOLD}Log Files:${NC}"
    if [ -f "$LOG_FILE" ]; then
        local log_size=$(ls -lh "$LOG_FILE" 2>/dev/null | awk '{print $5}')
        local log_modified=$(stat -f "%Sm" "$LOG_FILE" 2>/dev/null || stat -c "%y" "$LOG_FILE" 2>/dev/null | cut -d'.' -f1)
        echo "  Output: $LOG_FILE ($log_size, modified: $log_modified)"
    else
        echo "  Output: $LOG_FILE (not found)"
    fi

    if [ -f "$ERROR_LOG_FILE" ]; then
        local err_size=$(ls -lh "$ERROR_LOG_FILE" 2>/dev/null | awk '{print $5}')
        local err_modified=$(stat -f "%Sm" "$ERROR_LOG_FILE" 2>/dev/null || stat -c "%y" "$ERROR_LOG_FILE" 2>/dev/null | cut -d'.' -f1)
        echo "  Errors: $ERROR_LOG_FILE ($err_size, modified: $err_modified)"
    else
        echo "  Errors: $ERROR_LOG_FILE (not found)"
    fi
}

# Show logs
cmd_logs() {
    print_header "Prismatic MCP Service Logs"

    local lines=${1:-100}

    if [ -f "$LOG_FILE" ]; then
        print_info "Last $lines lines from $LOG_FILE:"
        echo ""
        tail -n "$lines" "$LOG_FILE"
    else
        print_warning "Log file not found: $LOG_FILE"
    fi

    echo ""

    if [ -f "$ERROR_LOG_FILE" ]; then
        local error_count=$(wc -l < "$ERROR_LOG_FILE" | tr -d ' ')
        if [ "$error_count" -gt 0 ]; then
            print_info "Last 20 lines from error log:"
            echo ""
            tail -n 20 "$ERROR_LOG_FILE"
        else
            print_info "No errors in error log"
        fi
    fi
}

# Tail logs
cmd_tail() {
    print_header "Tailing Prismatic MCP Service Logs"
    print_info "Press Ctrl+C to stop"
    echo ""

    if [ -f "$LOG_FILE" ]; then
        tail -f "$LOG_FILE"
    else
        print_error "Log file not found: $LOG_FILE"
        print_info "Service may not have started yet. Try 'start' first."
        exit 1
    fi
}

# Health check
cmd_health() {
    print_header "Prismatic MCP Health Check"

    print_info "Checking MCP server at $MCP_HEALTH_URL..."
    echo ""

    local response
    local http_code

    response=$(curl -s --connect-timeout 5 "$MCP_HEALTH_URL" 2>/dev/null || echo "")
    http_code=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 5 "$MCP_HEALTH_URL" 2>/dev/null || echo "000")

    if [ "$http_code" = "200" ]; then
        print_success "MCP server is healthy"
        echo ""
        echo "Response:"
        echo "$response" | python3 -m json.tool 2>/dev/null | sed 's/^/  /' || echo "  $response"
    else
        print_error "MCP server is not healthy (HTTP $http_code)"

        if [ -n "$response" ]; then
            echo ""
            echo "Response:"
            echo "$response" | sed 's/^/  /'
        fi

        exit 1
    fi

    echo ""

    # Additional endpoints check
    print_info "Checking additional MCP endpoints..."

    local endpoints=("describe" "state" "tools")
    for endpoint in "${endpoints[@]}"; do
        local url="http://localhost:4000/api/mcp/$endpoint"
        local code=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 3 "$url" 2>/dev/null || echo "000")

        if [ "$code" = "200" ]; then
            print_success "/api/mcp/$endpoint (HTTP $code)"
        else
            print_warning "/api/mcp/$endpoint (HTTP $code)"
        fi
    done
}

# Show info
cmd_info() {
    print_header "Prismatic MCP Service Information"

    echo -e "${BOLD}Service Details:${NC}"
    echo "  Name:         com.prismatic.mcp-server"
    echo "  Type:         macOS LaunchAgent (user-level service)"
    echo "  Description:  Prismatic Platform MCP Server for AI coordination"
    echo ""

    echo -e "${BOLD}Paths:${NC}"
    echo "  Project:      $PROJECT_ROOT"
    echo "  Plist:        $PLIST_DEST"
    echo "  Output log:   $LOG_FILE"
    echo "  Error log:    $ERROR_LOG_FILE"
    echo ""

    echo -e "${BOLD}Endpoints:${NC}"
    echo "  Health:       http://localhost:4000/api/mcp/health"
    echo "  Describe:     http://localhost:4000/api/mcp/describe"
    echo "  State:        http://localhost:4000/api/mcp/state"
    echo "  Tools:        http://localhost:4000/api/mcp/tools"
    echo "  JSON-RPC:     http://localhost:4000/api/mcp/jsonrpc"
    echo "  Blackboard:   http://localhost:4000/api/mcp/blackboard/*"
    echo "  Events (SSE): http://localhost:4000/api/mcp/events"
    echo ""

    echo -e "${BOLD}Features:${NC}"
    echo "  - Multi-instance Claude Code coordination"
    echo "  - Blackboard shared memory system"
    echo "  - Real-time PubSub event streaming"
    echo "  - 268+ agent orchestration"
    echo "  - Platform diagnostics and health monitoring"
    echo "  - Auto-restart on crash"
    echo "  - Automatic startup on user login"
    echo ""

    echo -e "${BOLD}Commands:${NC}"
    echo "  start     - Start the service"
    echo "  stop      - Stop the service"
    echo "  restart   - Restart the service"
    echo "  status    - Show service status"
    echo "  install   - Install the service"
    echo "  uninstall - Uninstall the service"
    echo "  logs      - Show recent logs"
    echo "  tail      - Tail logs in real-time"
    echo "  health    - Check MCP health"
    echo "  info      - Show this information"
}

# Help
cmd_help() {
    echo "Prismatic MCP Service Manager"
    echo ""
    echo "Usage: $(basename "$0") [command]"
    echo ""
    echo "Commands:"
    echo "  start       Start the MCP service"
    echo "  stop        Stop the MCP service"
    echo "  restart     Restart the MCP service"
    echo "  status      Show service status"
    echo "  install     Install the service (load into launchd)"
    echo "  uninstall   Uninstall the service (unload from launchd)"
    echo "  logs [n]    Show last n lines of logs (default: 100)"
    echo "  tail        Tail logs in real-time"
    echo "  health      Check MCP server health"
    echo "  info        Show service configuration info"
    echo "  help        Show this help message"
    echo ""
    echo "Examples:"
    echo "  $(basename "$0") install    # First-time setup"
    echo "  $(basename "$0") start      # Start the service"
    echo "  $(basename "$0") status     # Check if running"
    echo "  $(basename "$0") logs 50    # Show last 50 log lines"
    echo ""
}

# Main entry point
main() {
    local command="${1:-status}"
    shift 2>/dev/null || true

    case "$command" in
        start)
            cmd_start
            ;;
        stop)
            cmd_stop
            ;;
        restart)
            cmd_restart
            ;;
        status)
            cmd_status
            ;;
        install)
            cmd_install
            ;;
        uninstall)
            cmd_uninstall
            ;;
        logs)
            cmd_logs "$@"
            ;;
        tail)
            cmd_tail
            ;;
        health)
            cmd_health
            ;;
        info)
            cmd_info
            ;;
        help|--help|-h)
            cmd_help
            ;;
        *)
            print_error "Unknown command: $command"
            echo ""
            cmd_help
            exit 1
            ;;
    esac
}

main "$@"
