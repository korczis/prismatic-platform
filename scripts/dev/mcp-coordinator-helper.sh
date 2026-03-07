#!/usr/bin/env bash
set -euo pipefail
# MCP Coordinator Helper Script
# Provides CLI commands for MCP coordination tasks

set -Eeuo pipefail

# ============================================================================
# Configuration
# ============================================================================

MCP_SERVER="${MCP_SERVER:-http://localhost:4000}"
MCP_BASE_URL="$MCP_SERVER/api/mcp"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# ============================================================================
# Utility Functions
# ============================================================================

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

pretty_json() {
    if command -v jq &> /dev/null; then
        jq '.'
    else
        cat
    fi
}

# ============================================================================
# MCP Commands
# ============================================================================

cmd_health() {
    log_info "Checking MCP server health..."
    curl -s "$MCP_BASE_URL/health" | pretty_json
}

cmd_describe() {
    log_info "Fetching MCP server description..."
    curl -s "$MCP_BASE_URL/describe" | pretty_json
}

cmd_list_instances() {
    log_info "Listing active Claude instances..."
    curl -s "$MCP_BASE_URL/describe" | jq -r '.data.instances[] | "[\(.id)] Role: \(.role) | Status: \(.status)"' 2>/dev/null || {
        curl -s "$MCP_BASE_URL/describe" | pretty_json
    }
}

cmd_list_tools() {
    log_info "Listing available MCP tools..."
    curl -s "$MCP_BASE_URL/tools" | pretty_json
}

cmd_get_state() {
    local scope="${1:-all}"
    log_info "Getting MCP state (scope: $scope)..."
    curl -s "$MCP_BASE_URL/state?scope=$scope" | pretty_json
}

cmd_create_session() {
    local pattern="${1:-leader_workers}"
    local leader="${2:-claude-1}"
    shift 2 || true
    local workers=("$@")

    if [ ${#workers[@]} -eq 0 ]; then
        workers=("claude-2" "claude-3" "claude-4")
    fi

    local workers_json=$(printf '%s\n' "${workers[@]}" | jq -R . | jq -s .)

    log_info "Creating coordination session..."
    log_info "Pattern: $pattern"
    log_info "Leader: $leader"
    log_info "Workers: ${workers[*]}"

    curl -s -X POST "$MCP_BASE_URL/jsonrpc" \
        -H "Content-Type: application/json" \
        -d "{
            \"jsonrpc\": \"2.0\",
            \"method\": \"coordination.create_session\",
            \"params\": {
                \"pattern\": \"$pattern\",
                \"leader\": \"$leader\",
                \"workers\": $workers_json
            },
            \"id\": 1
        }" | pretty_json
}

cmd_assign_task() {
    local session_id="$1"
    local worker_id="$2"
    local task_type="${3:-implement}"
    local description="${4:-Assigned task}"

    log_info "Assigning task..."
    log_info "Session: $session_id"
    log_info "Worker: $worker_id"
    log_info "Type: $task_type"

    curl -s -X POST "$MCP_BASE_URL/exec" \
        -H "Content-Type: application/json" \
        -d "{
            \"tool\": \"coordination.assign_task\",
            \"args\": {
                \"session_id\": \"$session_id\",
                \"worker_id\": \"$worker_id\",
                \"task\": {
                    \"type\": \"$task_type\",
                    \"description\": \"$description\"
                }
            }
        }" | pretty_json
}

cmd_stream_events() {
    local filter="${1:-all}"
    log_info "Streaming MCP events (filter: $filter)..."
    log_info "Press Ctrl+C to stop"
    echo

    curl -N -H "Accept: text/event-stream" "$MCP_BASE_URL/events?filter=$filter"
}

cmd_exec_tool() {
    local tool_name="$1"
    shift
    local args_json="{}"

    if [ $# -gt 0 ]; then
        args_json="$1"
    fi

    log_info "Executing tool: $tool_name"

    curl -s -X POST "$MCP_BASE_URL/exec" \
        -H "Content-Type: application/json" \
        -d "{
            \"tool\": \"$tool_name\",
            \"args\": $args_json,
            \"dry_run\": false
        }" | pretty_json
}

cmd_share_artifact() {
    local file="$1"
    local artifact_type="${2:-code}"

    if [ ! -f "$file" ]; then
        log_error "File not found: $file"
        exit 1
    fi

    local content=$(cat "$file" | jq -Rs .)

    log_info "Sharing artifact: $file (type: $artifact_type)"

    curl -s -X POST "$MCP_BASE_URL/exec" \
        -H "Content-Type: application/json" \
        -d "{
            \"tool\": \"artifacts.share\",
            \"args\": {
                \"artifact_type\": \"$artifact_type\",
                \"file\": \"$file\",
                \"content\": $content,
                \"metadata\": {
                    \"shared_at\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"
                }
            }
        }" | pretty_json
}

cmd_benchmark() {
    log_info "Running MCP performance benchmark..."

    local start=$(date +%s%N)

    # Test 1: Health check
    echo -n "Health check... "
    curl -s -o /dev/null -w "HTTP %{http_code} in %{time_total}s\n" "$MCP_BASE_URL/health"

    # Test 2: Describe
    echo -n "Describe... "
    curl -s -o /dev/null -w "HTTP %{http_code} in %{time_total}s\n" "$MCP_BASE_URL/describe"

    # Test 3: List tools
    echo -n "List tools... "
    curl -s -o /dev/null -w "HTTP %{http_code} in %{time_total}s\n" "$MCP_BASE_URL/tools"

    # Test 4: Get state
    echo -n "Get state... "
    curl -s -o /dev/null -w "HTTP %{http_code} in %{time_total}s\n" "$MCP_BASE_URL/state?scope=all"

    local end=$(date +%s%N)
    local elapsed=$(echo "scale=3; ($end - $start) / 1000000000" | bc)

    log_success "Benchmark completed in ${elapsed}s"
}

cmd_monitor() {
    log_info "Starting MCP monitor (updates every 5s, Ctrl+C to stop)"
    echo

    while true; do
        clear
        echo -e "${CYAN}=== MCP Monitor ===${NC}"
        echo -e "${CYAN}Time: $(date)${NC}"
        echo

        echo -e "${BLUE}Server Health:${NC}"
        curl -s "$MCP_BASE_URL/health" | jq -r '"Status: \(.status) | Timestamp: \(.timestamp)"' 2>/dev/null || echo "Error fetching health"
        echo

        echo -e "${BLUE}Active Instances:${NC}"
        curl -s "$MCP_BASE_URL/describe" | jq -r '.data.instances[] | "  [\(.id)] \(.role) - \(.status)"' 2>/dev/null || echo "Error fetching instances"
        echo

        echo -e "${BLUE}Recent Events (last 5):${NC}"
        # This would require event history API
        echo "  (Event history requires server-side implementation)"
        echo

        sleep 5
    done
}

# ============================================================================
# Help
# ============================================================================

show_help() {
    cat <<EOF
${GREEN}MCP Coordinator Helper${NC}

${BLUE}Usage:${NC}
  $0 <command> [arguments]

${BLUE}Commands:${NC}

  ${CYAN}Server Status:${NC}
    health                          Check MCP server health
    describe                        Get server description
    list-instances                  List active Claude instances
    list-tools                      List available MCP tools
    state [scope]                   Get MCP state (default: all)

  ${CYAN}Coordination:${NC}
    create-session [pattern] [leader] [workers...]
                                    Create coordination session
                                    Default: leader_workers claude-1 claude-2 claude-3 claude-4

    assign-task <session_id> <worker_id> [type] [description]
                                    Assign task to worker
                                    Default type: implement

  ${CYAN}Events:${NC}
    stream [filter]                 Stream SSE events (default: all)
                                    Filters: all, coordination, artifacts, system

  ${CYAN}Tools:${NC}
    exec <tool_name> [args_json]    Execute MCP tool
    share <file> [type]             Share artifact (default type: code)

  ${CYAN}Monitoring:${NC}
    benchmark                       Run performance benchmark
    monitor                         Live monitoring dashboard (5s refresh)

${BLUE}Examples:${NC}
  # Check server
  $0 health

  # Create 3-instance session
  $0 create-session leader_workers claude-1 claude-2 claude-3

  # Assign task
  $0 assign-task session_123 claude-2 implement "Add auth module"

  # Stream coordination events
  $0 stream coordination

  # Share code artifact
  $0 share lib/feature.ex code

  # Monitor system
  $0 monitor

${BLUE}Environment:${NC}
  MCP_SERVER    MCP server URL (default: http://localhost:4000)

${BLUE}Documentation:${NC}
  .claude/workflows/SELF_DEVELOPMENT_WORKFLOW.md
  .claude/mcp/MCP-USAGE-GUIDE.md
  config/mcp_coordination.exs

EOF
}

# ============================================================================
# Main
# ============================================================================

main() {
    if [ $# -eq 0 ]; then
        show_help
        exit 0
    fi

    local command="$1"
    shift

    case "$command" in
        health)
            cmd_health
            ;;
        describe)
            cmd_describe
            ;;
        list-instances|instances)
            cmd_list_instances
            ;;
        list-tools|tools)
            cmd_list_tools
            ;;
        state)
            cmd_get_state "$@"
            ;;
        create-session|session)
            cmd_create_session "$@"
            ;;
        assign-task|assign)
            if [ $# -lt 2 ]; then
                log_error "Usage: $0 assign-task <session_id> <worker_id> [type] [description]"
                exit 1
            fi
            cmd_assign_task "$@"
            ;;
        stream|events)
            cmd_stream_events "$@"
            ;;
        exec)
            if [ $# -lt 1 ]; then
                log_error "Usage: $0 exec <tool_name> [args_json]"
                exit 1
            fi
            cmd_exec_tool "$@"
            ;;
        share)
            if [ $# -lt 1 ]; then
                log_error "Usage: $0 share <file> [type]"
                exit 1
            fi
            cmd_share_artifact "$@"
            ;;
        benchmark|bench)
            cmd_benchmark
            ;;
        monitor|mon)
            cmd_monitor
            ;;
        help|-h|--help)
            show_help
            ;;
        *)
            log_error "Unknown command: $command"
            echo
            show_help
            exit 1
            ;;
    esac
}

main "$@"
