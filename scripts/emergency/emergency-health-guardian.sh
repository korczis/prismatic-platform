#!/bin/bash
# Emergency Health Guardian - Comprehensive emergency monitoring orchestrator
# Usage: ./scripts/emergency/emergency-health-guardian.sh [start|stop|status]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLATFORM_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Configuration
GUARDIAN_PID_FILE="/tmp/emergency-health-guardian.pid"
LOG_FILE="/tmp/emergency-health-guardian-$(date +%Y%m%d).log"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') [GUARDIAN] $1" | tee -a "$LOG_FILE"
}

alert() {
    echo -e "${RED}🚨 EMERGENCY GUARDIAN ALERT: $1${NC}" | tee -a "$LOG_FILE"

    # Write alert to emergency alert file for external monitoring
    echo "$(date -Iseconds) ALERT: $1" >> "/tmp/emergency-alerts.log"
}

info() {
    echo -e "${BLUE}ℹ️  [GUARDIAN] $1${NC}" | tee -a "$LOG_FILE"
}

success() {
    echo -e "${GREEN}✅ [GUARDIAN] $1${NC}" | tee -a "$LOG_FILE"
}

is_running() {
    if [[ -f "$GUARDIAN_PID_FILE" ]]; then
        local pid
        pid=$(cat "$GUARDIAN_PID_FILE")
        if kill -0 "$pid" 2>/dev/null; then
            return 0
        else
            # Stale PID file
            rm -f "$GUARDIAN_PID_FILE"
            return 1
        fi
    fi
    return 1
}

start_monitors() {
    cd "$PLATFORM_ROOT"

    info "Starting Emergency Health Guardian system..."

    # Start integration failure monitor in background
    info "Starting integration failure monitor..."
    "$SCRIPT_DIR/integration-failure-monitor.sh" 60 30 > "/tmp/integration-monitor.log" 2>&1 &
    local integration_pid=$!
    echo "$integration_pid" > "/tmp/integration-monitor.pid"
    info "Integration monitor started (PID: $integration_pid)"

    # Start production monitor in background
    info "Starting production monitor..."
    "$SCRIPT_DIR/production-monitor.sh" > "/tmp/production-monitor.log" 2>&1 &
    local production_pid=$!
    echo "$production_pid" > "/tmp/production-monitor.pid"
    info "Production monitor started (PID: $production_pid)"

    # Store guardian info
    {
        echo "GUARDIAN_START_TIME=$(date -Iseconds)"
        echo "INTEGRATION_MONITOR_PID=$integration_pid"
        echo "PRODUCTION_MONITOR_PID=$production_pid"
        echo "GUARDIAN_PID=$$"
    } > "/tmp/emergency-guardian-info"

    success "All monitors started successfully"
}

monitor_health() {
    while true; do
        # Check if child monitors are still running
        if [[ -f "/tmp/integration-monitor.pid" ]]; then
            local int_pid
            int_pid=$(cat "/tmp/integration-monitor.pid")
            if ! kill -0 "$int_pid" 2>/dev/null; then
                alert "Integration monitor died (PID: $int_pid) - restarting"
                "$SCRIPT_DIR/integration-failure-monitor.sh" 60 30 > "/tmp/integration-monitor.log" 2>&1 &
                echo $! > "/tmp/integration-monitor.pid"
            fi
        fi

        if [[ -f "/tmp/production-monitor.pid" ]]; then
            local prod_pid
            prod_pid=$(cat "/tmp/production-monitor.pid")
            if ! kill -0 "$prod_pid" 2>/dev/null; then
                alert "Production monitor died (PID: $prod_pid) - restarting"
                "$SCRIPT_DIR/production-monitor.sh" > "/tmp/production-monitor.log" 2>&1 &
                echo $! > "/tmp/production-monitor.pid"
            fi
        fi

        # Check for emergency alert conditions
        if [[ -f "/tmp/emergency-alerts.log" ]]; then
            local alert_count
            alert_count=$(wc -l < "/tmp/emergency-alerts.log")
            if (( alert_count > 10 )); then
                alert "High alert volume detected ($alert_count alerts) - potential emergency"
            fi
        fi

        # Comprehensive platform health check
        local health_issues=0

        # Check compilation status
        if ! mix compile --return-errors >/dev/null 2>&1; then
            alert "Platform compilation failed"
            ((health_issues++))
        fi

        # Check critical services
        if ! pgrep postgres >/dev/null 2>&1; then
            alert "PostgreSQL service not running"
            ((health_issues++))
        fi

        if ! pgrep redis-server >/dev/null 2>&1; then
            alert "Redis service not running"
            ((health_issues++))
        fi

        # Check disk space
        local disk_usage
        disk_usage=$(df . | tail -1 | awk '{print $5}' | sed 's/%//')
        if (( disk_usage > 90 )); then
            alert "Disk space critical: ${disk_usage}% used"
            ((health_issues++))
        fi

        # Check memory usage
        if command -v vm_stat >/dev/null 2>&1; then  # macOS
            local memory_pressure
            memory_pressure=$(vm_stat | grep "Pages wired down" | awk '{print $4}' | sed 's/\.//')
            if (( memory_pressure > 1000000 )); then  # Rough heuristic
                alert "Memory pressure detected"
                ((health_issues++))
            fi
        fi

        if (( health_issues >= 3 )); then
            alert "Multiple critical health issues detected ($health_issues) - emergency state"
        fi

        # Log heartbeat
        log "Health guardian heartbeat - $health_issues issues detected"

        sleep 120  # Check every 2 minutes
    done
}

stop_monitors() {
    info "Stopping Emergency Health Guardian system..."

    # Stop integration monitor
    if [[ -f "/tmp/integration-monitor.pid" ]]; then
        local int_pid
        int_pid=$(cat "/tmp/integration-monitor.pid")
        if kill "$int_pid" 2>/dev/null; then
            info "Integration monitor stopped (PID: $int_pid)"
        fi
        rm -f "/tmp/integration-monitor.pid"
    fi

    # Stop production monitor
    if [[ -f "/tmp/production-monitor.pid" ]]; then
        local prod_pid
        prod_pid=$(cat "/tmp/production-monitor.pid")
        if kill "$prod_pid" 2>/dev/null; then
            info "Production monitor stopped (PID: $prod_pid)"
        fi
        rm -f "/tmp/production-monitor.pid"
    fi

    # Clean up guardian files
    rm -f "$GUARDIAN_PID_FILE"
    rm -f "/tmp/emergency-guardian-info"

    success "Emergency Health Guardian stopped"
}

show_status() {
    if is_running; then
        local guardian_pid
        guardian_pid=$(cat "$GUARDIAN_PID_FILE")
        echo -e "${GREEN}🛡️  Emergency Health Guardian is RUNNING (PID: $guardian_pid)${NC}"

        if [[ -f "/tmp/emergency-guardian-info" ]]; then
            echo ""
            echo "Guardian Info:"
            cat "/tmp/emergency-guardian-info" | while IFS='=' read -r key value; do
                echo "  $key: $value"
            done
        fi

        echo ""
        echo "Monitor Status:"

        if [[ -f "/tmp/integration-monitor.pid" ]]; then
            local int_pid
            int_pid=$(cat "/tmp/integration-monitor.pid")
            if kill -0 "$int_pid" 2>/dev/null; then
                echo -e "  Integration Monitor: ${GREEN}RUNNING${NC} (PID: $int_pid)"
            else
                echo -e "  Integration Monitor: ${RED}DEAD${NC} (stale PID: $int_pid)"
            fi
        else
            echo -e "  Integration Monitor: ${RED}NOT RUNNING${NC}"
        fi

        if [[ -f "/tmp/production-monitor.pid" ]]; then
            local prod_pid
            prod_pid=$(cat "/tmp/production-monitor.pid")
            if kill -0 "$prod_pid" 2>/dev/null; then
                echo -e "  Production Monitor: ${GREEN}RUNNING${NC} (PID: $prod_pid)"
            else
                echo -e "  Production Monitor: ${RED}DEAD${NC} (stale PID: $prod_pid)"
            fi
        else
            echo -e "  Production Monitor: ${RED}NOT RUNNING${NC}"
        fi

        # Show recent alerts
        if [[ -f "/tmp/emergency-alerts.log" ]]; then
            local alert_count
            alert_count=$(wc -l < "/tmp/emergency-alerts.log")
            if (( alert_count > 0 )); then
                echo ""
                echo -e "${YELLOW}Recent Alerts (last 5):${NC}"
                tail -5 "/tmp/emergency-alerts.log" | while read -r line; do
                    echo "  $line"
                done
            fi
        fi

    else
        echo -e "${RED}🔴 Emergency Health Guardian is NOT RUNNING${NC}"
    fi
}

main() {
    case "${1:-status}" in
        start)
            if is_running; then
                echo -e "${YELLOW}Emergency Health Guardian is already running${NC}"
                exit 1
            fi

            # Start as daemon
            echo $$ > "$GUARDIAN_PID_FILE"

            # Set up signal handlers
            trap 'stop_monitors; exit 0' INT TERM
            trap 'log "Guardian received SIGHUP - reloading"' HUP

            start_monitors
            monitor_health
            ;;

        stop)
            if ! is_running; then
                echo -e "${YELLOW}Emergency Health Guardian is not running${NC}"
                exit 1
            fi

            local guardian_pid
            guardian_pid=$(cat "$GUARDIAN_PID_FILE")

            if kill "$guardian_pid" 2>/dev/null; then
                sleep 2  # Allow graceful shutdown
                success "Emergency Health Guardian stopped"
            else
                warn "Failed to stop guardian gracefully - cleaning up"
                stop_monitors
            fi
            ;;

        status)
            show_status
            ;;

        restart)
            if is_running; then
                "$0" stop
                sleep 2
            fi
            "$0" start
            ;;

        logs)
            if [[ -f "$LOG_FILE" ]]; then
                tail -f "$LOG_FILE"
            else
                echo "No log file found at $LOG_FILE"
                exit 1
            fi
            ;;

        *)
            echo "Usage: $0 {start|stop|status|restart|logs}"
            echo ""
            echo "Emergency Health Guardian orchestrates monitoring of:"
            echo "  - Integration failures and merge conflicts"
            echo "  - Production health and performance"
            echo "  - Critical system services"
            echo "  - Platform compilation status"
            echo "  - Resource usage (disk, memory)"
            echo ""
            echo "Commands:"
            echo "  start   - Start guardian and all monitors as daemon"
            echo "  stop    - Stop guardian and all monitors"
            echo "  status  - Show guardian and monitor status"
            echo "  restart - Stop and start guardian"
            echo "  logs    - Follow guardian log output"
            exit 1
            ;;
    esac
}

main "$@"