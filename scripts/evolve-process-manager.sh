#!/bin/bash
set -euo pipefail
# EVOLVE: Intelligent Background Process Coordination System
# Created: 2025-12-10 (EVOLVE Phase 2 Implementation)
# Authority: SUPREME EVOLUTIONARY COMMAND
# Purpose: Automated process lifecycle management for development workflow optimization

set -Eeuo pipefail

# Evolution Configuration
SCRIPT_NAME="EVOLVE Process Manager"
LOG_FILE="/tmp/evolve-process-manager.log"
MAX_CONCURRENT_PROCESSES=3
PROCESS_CLEANUP_THRESHOLD=5
LOCK_TIMEOUT_SECONDS=30

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Logging function
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Evolution banner
evolution_banner() {
    echo -e "${PURPLE}"
    echo "🧬 ========================================== 🧬"
    echo "   EVOLVE: Process Management Evolution"
    echo "   Intelligent Background Process Coordination"
    echo "   Authority: SUPREME EVOLUTIONARY COMMAND"
    echo "🧬 ========================================== 🧬"
    echo -e "${NC}"
}

# Count current background processes
count_background_processes() {
    local count=$(ps aux | grep -E "(mix quality\.gates|mix phx\.server|iex -S mix)" | grep -v grep | wc -l 2>/dev/null | tr -d ' \n' || echo 0)
    echo "${count:-0}"
}

# Kill background mix processes with grace period
cleanup_background_processes() {
    local force_mode=${1:-false}
    local process_count=$(count_background_processes)

    if [[ "$process_count" -eq 0 ]]; then
        log "✅ No background processes to clean up"
        return 0
    fi

    echo -e "${YELLOW}🔧 Found $process_count background mix processes${NC}"

    if [[ "$force_mode" == "false" && "$process_count" -lt "$PROCESS_CLEANUP_THRESHOLD" ]]; then
        echo -e "${CYAN}📊 Process count ($process_count) below cleanup threshold ($PROCESS_CLEANUP_THRESHOLD)${NC}"
        return 0
    fi

    log "🚀 Cleaning up $process_count background mix processes"

    # Graceful termination first
    echo -e "${BLUE}🔄 Attempting graceful termination...${NC}"
    pkill -TERM -f "mix quality.gates" 2>/dev/null || true
    pkill -TERM -f "mix phx.server" 2>/dev/null || true
    pkill -TERM -f "iex -S mix" 2>/dev/null || true

    # Wait for graceful shutdown
    sleep 3

    # Force termination if needed
    local remaining=$(count_background_processes)
    if [[ "$remaining" -gt 0 ]]; then
        echo -e "${YELLOW}⚡ Force terminating $remaining remaining processes...${NC}"
        pkill -KILL -f "mix quality.gates" 2>/dev/null || true
        pkill -KILL -f "mix phx.server" 2>/dev/null || true
        pkill -KILL -f "iex -S mix" 2>/dev/null || true
        sleep 1
    fi

    # Verify cleanup
    local final_count=$(count_background_processes)
    if [[ "$final_count" -eq 0 ]]; then
        echo -e "${GREEN}✅ All background processes cleaned up successfully${NC}"
        log "✅ Process cleanup completed: $process_count → 0 processes"
    else
        echo -e "${RED}❌ Warning: $final_count processes still running${NC}"
        log "⚠️  Process cleanup incomplete: $final_count processes remaining"
    fi
}

# Check for build directory locks
check_build_locks() {
    echo -e "${CYAN}🔍 Checking for build directory locks...${NC}"

    if command -v lsof >/dev/null 2>&1; then
        local locks=$(lsof +D _build 2>/dev/null | wc -l || echo 0)
        if [[ "$locks" -gt 0 ]]; then
            echo -e "${YELLOW}⚠️  Found $locks build directory locks${NC}"
            log "⚠️  Build directory locks detected: $locks"
            return 1
        fi
    fi

    echo -e "${GREEN}✅ No build directory locks detected${NC}"
    return 0
}

# Coordinated mix operation with lock management
coordinated_mix() {
    local operation="$1"
    shift
    local args="$@"

    echo -e "${PURPLE}🎯 Executing coordinated mix operation: $operation${NC}"
    log "🎯 Starting coordinated operation: mix $operation $args"

    # Check process count before operation
    local pre_count=$(count_background_processes)
    if [[ "$pre_count" -ge "$MAX_CONCURRENT_PROCESSES" ]]; then
        echo -e "${YELLOW}📊 Process limit reached ($pre_count/$MAX_CONCURRENT_PROCESSES), cleaning up...${NC}"
        cleanup_background_processes true
    fi

    # Check for locks
    if ! check_build_locks; then
        echo -e "${YELLOW}🔧 Build locks detected, attempting cleanup...${NC}"
        cleanup_background_processes true
        sleep 2
    fi

    # Execute operation with timeout
    echo -e "${BLUE}⚡ Executing: mix $operation $args${NC}"
    if timeout "${LOCK_TIMEOUT_SECONDS}s" mix "$operation" $args; then
        echo -e "${GREEN}✅ Operation completed successfully${NC}"
        log "✅ Completed: mix $operation $args"
        return 0
    else
        echo -e "${RED}❌ Operation failed or timed out${NC}"
        log "❌ Failed: mix $operation $args"
        return 1
    fi
}

# System status check
system_status() {
    echo -e "${CYAN}📊 System Status${NC}"
    echo "----------------------------------------"

    local process_count=$(count_background_processes)
    echo "Background Mix Processes: $process_count"

    if [[ "$process_count" -eq 0 ]]; then
        echo -e "Process Status: ${GREEN}OPTIMAL${NC}"
    elif [[ "$process_count" -lt "$PROCESS_CLEANUP_THRESHOLD" ]]; then
        echo -e "Process Status: ${YELLOW}ACCEPTABLE${NC}"
    else
        echo -e "Process Status: ${RED}REQUIRES CLEANUP${NC}"
    fi

    echo "Max Concurrent Limit: $MAX_CONCURRENT_PROCESSES"
    echo "Cleanup Threshold: $PROCESS_CLEANUP_THRESHOLD"
    echo "Lock Timeout: ${LOCK_TIMEOUT_SECONDS}s"
    echo "----------------------------------------"
}

# Main function
main() {
    evolution_banner

    case "${1:-status}" in
        "status")
            system_status
            ;;
        "cleanup")
            cleanup_background_processes true
            ;;
        "auto-cleanup")
            cleanup_background_processes false
            ;;
        "compile")
            coordinated_mix "compile" "--warnings-as-errors" "--force"
            ;;
        "quality")
            coordinated_mix "quality.gates" "--format=short"
            ;;
        "test")
            coordinated_mix "test"
            ;;
        "coordinated")
            shift
            coordinated_mix "$@"
            ;;
        *)
            echo "EVOLVE Process Manager Usage:"
            echo "  $0 status          - Show system status"
            echo "  $0 cleanup         - Force cleanup all processes"
            echo "  $0 auto-cleanup    - Cleanup if threshold exceeded"
            echo "  $0 compile         - Coordinated compilation"
            echo "  $0 quality         - Coordinated quality gates"
            echo "  $0 test            - Coordinated testing"
            echo "  $0 coordinated <cmd> - Execute any mix command with coordination"
            echo ""
            echo "Evolution Features:"
            echo "  • Automatic process lifecycle management"
            echo "  • Build lock coordination"
            echo "  • Resource contention prevention"
            echo "  • Development workflow optimization"
            ;;
    esac
}

# Initialize logging
touch "$LOG_FILE"
log "🧬 EVOLVE Process Manager initialized (PID: $$)"

# Execute main function
main "$@"