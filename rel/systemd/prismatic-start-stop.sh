#!/bin/bash

################################################################################
# Prismatic Platform - Start/Stop/Restart Management Script
#
# Wrapper around systemctl for managing Prismatic with proper error handling,
# health verification, and graceful shutdown. Designed to be called from:
# - systemd ExecStart / ExecStop directives
# - Manual operations (systemctl start prismatic, systemctl stop prismatic)
# - Monitoring systems (health checks, failover automation)
#
# Usage:
#   ./prismatic-start-stop.sh start [--check-health] [--wait-timeout 30]
#   ./prismatic-start-stop.sh stop [--wait-timeout 15]
#   ./prismatic-start-stop.sh restart [--check-health] [--wait-timeout 30]
#   ./prismatic-start-stop.sh status
#   ./prismatic-start-stop.sh logs [--lines 100] [--follow]
#
# Exit codes:
#   0 = Success
#   1 = General error
#   2 = Timeout
#   3 = Health check failed
#   4 = Already running / not running (context-dependent)
################################################################################

set -euo pipefail

# Logging helpers
log_info() {
    echo "[INFO] $(date '+%Y-%m-%d %H:%M:%S') $*" >&2
}

log_error() {
    echo "[ERROR] $(date '+%Y-%m-%d %H:%M:%S') $*" >&2
}

log_warn() {
    echo "[WARN] $(date '+%Y-%m-%d %H:%M:%S') $*" >&2
}

# Configuration
PRISMATIC_SERVICE="prismatic.service"
PRISMATIC_HOME="/opt/prismatic"
PRISMATIC_USER="prismatic"
PRISMATIC_GROUP="prismatic"
PRISMATIC_PORT="${PHX_PORT:-4000}"
PRISMATIC_HOST="${PHX_HOST:-localhost}"
HEALTH_CHECK_ENDPOINT="http://${PRISMATIC_HOST}:${PRISMATIC_PORT}/api/v1/health"
DEFAULT_WAIT_TIMEOUT=30
DEFAULT_START_TIMEOUT=30
DEFAULT_STOP_TIMEOUT=15

################################################################################
# HELPER FUNCTIONS
################################################################################

# Check if systemd unit is active
is_active() {
    systemctl is-active --quiet "$PRISMATIC_SERVICE" 2>/dev/null || return 1
}

# Wait for service to reach a specific state
wait_for_state() {
    local target_state="$1"
    local timeout="${2:-$DEFAULT_WAIT_TIMEOUT}"
    local elapsed=0
    local poll_interval=1

    log_info "Waiting for service to reach state: $target_state (timeout: ${timeout}s)"

    while [ $elapsed -lt "$timeout" ]; do
        local current_state
        current_state=$(systemctl is-active "$PRISMATIC_SERVICE" 2>/dev/null || echo "inactive")

        if [ "$current_state" = "$target_state" ]; then
            log_info "Service reached state: $target_state"
            return 0
        fi

        sleep "$poll_interval"
        elapsed=$((elapsed + poll_interval))
    done

    log_error "Timeout waiting for service state: $target_state (waited ${timeout}s)"
    return 2  # Timeout exit code
}

# Check HTTP health endpoint
check_health() {
    local max_attempts="${1:-30}"
    local attempt=0

    log_info "Checking health endpoint: $HEALTH_CHECK_ENDPOINT"

    while [ $attempt -lt "$max_attempts" ]; do
        if curl -sf -m 10 "$HEALTH_CHECK_ENDPOINT" >/dev/null 2>&1; then
            local response
            response=$(curl -s "$HEALTH_CHECK_ENDPOINT")
            local status
            status=$(echo "$response" | grep -o '"status":"[^"]*"' | cut -d'"' -f4)

            if [ "$status" = "ok" ] || [ "$status" = "degraded" ]; then
                log_info "Health check passed: status=$status"
                return 0
            else
                log_warn "Health check status: $status (degraded or critical)"
                return 3
            fi
        fi

        attempt=$((attempt + 1))
        [ $attempt -lt "$max_attempts" ] && sleep 1
    done

    log_error "Health check endpoint unavailable after ${max_attempts} attempts"
    return 3
}

# Get systemd status
get_status() {
    local state
    state=$(systemctl is-active "$PRISMATIC_SERVICE" 2>/dev/null || echo "unknown")

    log_info "Service status: $state"

    # Get additional info
    systemctl status "$PRISMATIC_SERVICE" --no-pager 2>/dev/null || true
}

# Get systemd logs
show_logs() {
    local lines="${1:-50}"
    local follow="${2:-}"

    local journalctl_opts=("-u" "$PRISMATIC_SERVICE" "-n" "$lines" "--no-pager")

    if [ "$follow" = "--follow" ] || [ "$follow" = "-f" ]; then
        journalctl_opts+=("-f")
    fi

    journalctl "${journalctl_opts[@]}"
}

################################################################################
# MAIN COMMANDS
################################################################################

start_prismatic() {
    local check_health=false
    local wait_timeout="$DEFAULT_START_TIMEOUT"

    # Parse arguments
    while [ $# -gt 0 ]; do
        case "$1" in
            --check-health)
                check_health=true
                ;;
            --wait-timeout)
                wait_timeout="${2:-$DEFAULT_START_TIMEOUT}"
                shift
                ;;
            *)
                log_error "Unknown option: $1"
                return 1
                ;;
        esac
        shift
    done

    # Check if already running
    if is_active; then
        log_warn "Service is already running"
        return 4
    fi

    log_info "Starting Prismatic service..."

    # Start the service
    if ! systemctl start "$PRISMATIC_SERVICE"; then
        log_error "Failed to start service via systemctl"
        return 1
    fi

    # Wait for service to be active
    if ! wait_for_state "active" "$wait_timeout"; then
        log_error "Service did not reach 'active' state within timeout"
        systemctl status "$PRISMATIC_SERVICE" --no-pager || true
        return 2
    fi

    # Check health if requested
    if [ "$check_health" = true ]; then
        if ! check_health 30; then
            log_error "Health check failed; service may be in degraded state"
            return 3
        fi
    fi

    log_info "Prismatic service started successfully"
    return 0
}

stop_prismatic() {
    local wait_timeout="$DEFAULT_STOP_TIMEOUT"

    # Parse arguments
    while [ $# -gt 0 ]; do
        case "$1" in
            --wait-timeout)
                wait_timeout="${2:-$DEFAULT_STOP_TIMEOUT}"
                shift
                ;;
            *)
                log_error "Unknown option: $1"
                return 1
                ;;
        esac
        shift
    done

    # Check if already stopped
    if ! is_active; then
        log_warn "Service is not running"
        return 4
    fi

    log_info "Stopping Prismatic service (timeout: ${wait_timeout}s)..."

    # Request graceful stop
    if ! systemctl stop "$PRISMATIC_SERVICE"; then
        log_error "Failed to stop service via systemctl"
        return 1
    fi

    # Wait for service to be inactive
    if ! wait_for_state "inactive" "$wait_timeout"; then
        log_error "Service did not stop gracefully within timeout; forcing..."
        # Force-kill if graceful stop didn't work
        systemctl kill -s KILL "$PRISMATIC_SERVICE" || true
        sleep 1
        return 2
    fi

    log_info "Prismatic service stopped successfully"
    return 0
}

restart_prismatic() {
    local check_health=false
    local wait_timeout="$DEFAULT_START_TIMEOUT"

    # Parse arguments
    while [ $# -gt 0 ]; do
        case "$1" in
            --check-health)
                check_health=true
                ;;
            --wait-timeout)
                wait_timeout="${2:-$DEFAULT_START_TIMEOUT}"
                shift
                ;;
            *)
                log_error "Unknown option: $1"
                return 1
                ;;
        esac
        shift
    done

    log_info "Restarting Prismatic service..."

    # Stop with timeout
    if ! stop_prismatic --wait-timeout 15; then
        log_warn "Stop completed with issues; proceeding to start"
    fi

    # Start with timeout
    if ! start_prismatic --wait-timeout "$wait_timeout"; then
        log_error "Failed to restart service"
        return 1
    fi

    # Check health if requested
    if [ "$check_health" = true ]; then
        if ! check_health 30; then
            log_error "Health check failed after restart"
            return 3
        fi
    fi

    log_info "Prismatic service restarted successfully"
    return 0
}

################################################################################
# MAIN ENTRY POINT
################################################################################

main() {
    if [ $# -lt 1 ]; then
        log_error "Usage: $0 {start|stop|restart|status|logs} [OPTIONS]"
        return 1
    fi

    local command="$1"
    shift

    case "$command" in
        start)
            start_prismatic "$@"
            ;;
        stop)
            stop_prismatic "$@"
            ;;
        restart)
            restart_prismatic "$@"
            ;;
        status)
            get_status
            ;;
        logs)
            show_logs "$@"
            ;;
        *)
            log_error "Unknown command: $command"
            log_error "Available commands: start, stop, restart, status, logs"
            return 1
            ;;
    esac
}

# Execute main function
main "$@"
exit $?
