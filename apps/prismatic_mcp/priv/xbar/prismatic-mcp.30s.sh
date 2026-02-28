#!/bin/bash
# <xbar.title>Prismatic MCP Status</xbar.title>
# <xbar.version>v1.0.0</xbar.version>
# <xbar.author>Prismatic Platform</xbar.author>
# <xbar.author.github>korczis</xbar.author.github>
# <xbar.desc>Monitor Prismatic MCP daemon status, health, and metrics</xbar.desc>
# <xbar.dependencies>bash,curl,jq</xbar.dependencies>
# <xbar.var>string(MCP_HOST="localhost"): MCP API host</xbar.var>
# <xbar.var>string(MCP_PORT="4000"): MCP API port</xbar.var>
# <xbar.var>string(MCP_PID_FILE="/tmp/prismatic-mcp.pid"): PID file location</xbar.var>

# Configuration
MCP_HOST="${MCP_HOST:-localhost}"
MCP_PORT="${MCP_PORT:-4000}"
MCP_BASE_URL="http://${MCP_HOST}:${MCP_PORT}"
MCP_PID_FILE="${MCP_PID_FILE:-/tmp/prismatic-mcp.pid}"
PROJECT_DIR="${PROJECT_DIR:-$HOME/dev/prismatic-platform}"
TIMEOUT=5

# Icons (Unicode/Emoji)
ICON_HEALTHY="🟢"
ICON_DEGRADED="🟡"
ICON_DOWN="🔴"
ICON_UNKNOWN="⚪"
ICON_MCP="∇∞"

# Colors
COLOR_GREEN="#2ECC71"
COLOR_YELLOW="#F39C12"
COLOR_RED="#E74C3C"
COLOR_GRAY="#95A5A6"
COLOR_WHITE="#FFFFFF"

# Check if daemon process is running
check_daemon_process() {
    if [ -f "$MCP_PID_FILE" ]; then
        local pid
        pid=$(cat "$MCP_PID_FILE" 2>/dev/null)
        if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
            echo "running"
            return 0
        fi
    fi
    echo "stopped"
    return 1
}

# Fetch daemon status from API
fetch_status() {
    curl -s --connect-timeout "$TIMEOUT" --max-time "$TIMEOUT" \
        "${MCP_BASE_URL}/api/mcp/state" 2>/dev/null
}

# Fetch health from API
fetch_health() {
    curl -s --connect-timeout "$TIMEOUT" --max-time "$TIMEOUT" \
        "${MCP_BASE_URL}/api/mcp/describe" 2>/dev/null
}

# Fetch metrics
fetch_metrics() {
    curl -s --connect-timeout "$TIMEOUT" --max-time "$TIMEOUT" \
        "${MCP_BASE_URL}/api/metrics" 2>/dev/null
}

# Parse JSON safely with jq
parse_json() {
    local json="$1"
    local query="$2"
    echo "$json" | jq -r "$query" 2>/dev/null || echo ""
}

# Format uptime
format_uptime() {
    local seconds=$1
    if [ "$seconds" -lt 60 ]; then
        echo "${seconds}s"
    elif [ "$seconds" -lt 3600 ]; then
        echo "$((seconds / 60))m $((seconds % 60))s"
    elif [ "$seconds" -lt 86400 ]; then
        echo "$((seconds / 3600))h $((seconds % 3600 / 60))m"
    else
        echo "$((seconds / 86400))d $((seconds % 86400 / 3600))h"
    fi
}

# Format bytes to human readable
format_bytes() {
    local bytes=$1
    if [ "$bytes" -lt 1024 ]; then
        echo "${bytes}B"
    elif [ "$bytes" -lt 1048576 ]; then
        echo "$((bytes / 1024))KB"
    elif [ "$bytes" -lt 1073741824 ]; then
        echo "$((bytes / 1048576))MB"
    else
        echo "$((bytes / 1073741824))GB"
    fi
}

# Get status icon and color
get_status_display() {
    local status="$1"
    case "$status" in
        "healthy"|"running"|"up")
            echo "$ICON_HEALTHY|color=$COLOR_GREEN"
            ;;
        "degraded"|"warning")
            echo "$ICON_DEGRADED|color=$COLOR_YELLOW"
            ;;
        "down"|"stopped"|"error"|"unhealthy")
            echo "$ICON_DOWN|color=$COLOR_RED"
            ;;
        *)
            echo "$ICON_UNKNOWN|color=$COLOR_GRAY"
            ;;
    esac
}

# Main menu bar display
main() {
    local daemon_status
    local api_response
    local health_response
    local overall_status="unknown"

    # Check daemon process
    daemon_status=$(check_daemon_process)

    # Try to fetch API status
    if [ "$daemon_status" = "running" ]; then
        api_response=$(fetch_status)
        health_response=$(fetch_health)

        if [ -n "$api_response" ] && [ "$api_response" != "null" ]; then
            local state
            state=$(parse_json "$api_response" '.state // .status // "unknown"')

            if [ -n "$state" ] && [ "$state" != "null" ]; then
                overall_status="$state"
            else
                overall_status="running"
            fi
        else
            overall_status="degraded"
        fi
    else
        overall_status="down"
    fi

    # Menu bar title
    local status_display
    status_display=$(get_status_display "$overall_status")
    local icon
    local color
    icon=$(echo "$status_display" | cut -d'|' -f1)
    color=$(echo "$status_display" | cut -d'=' -f2)

    echo "$ICON_MCP $icon | color=$color font=Menlo size=12"
    echo "---"

    # Status header
    echo "Prismatic MCP Daemon | size=14 color=$COLOR_WHITE"
    echo "---"

    # Current status
    case "$overall_status" in
        "running"|"healthy")
            echo "$ICON_HEALTHY Running | color=$COLOR_GREEN"
            ;;
        "degraded")
            echo "$ICON_DEGRADED Degraded | color=$COLOR_YELLOW"
            ;;
        "down"|"stopped")
            echo "$ICON_DOWN Stopped | color=$COLOR_RED"
            ;;
        *)
            echo "$ICON_UNKNOWN Unknown | color=$COLOR_GRAY"
            ;;
    esac

    # Show PID if running
    if [ "$daemon_status" = "running" ] && [ -f "$MCP_PID_FILE" ]; then
        local pid
        pid=$(cat "$MCP_PID_FILE" 2>/dev/null)
        echo "PID: $pid | color=$COLOR_GRAY size=11"
    fi

    echo "---"

    # Metrics section (if API available)
    if [ -n "$api_response" ] && [ "$api_response" != "null" ]; then
        echo "Metrics | size=12"

        # Uptime
        local uptime_seconds
        uptime_seconds=$(parse_json "$api_response" '.uptime_seconds // 0')
        if [ -n "$uptime_seconds" ] && [ "$uptime_seconds" != "null" ] && [ "$uptime_seconds" != "0" ]; then
            local uptime_formatted
            uptime_formatted=$(format_uptime "$uptime_seconds")
            echo "-- Uptime: $uptime_formatted | color=$COLOR_GRAY"
        fi

        # Requests
        local requests
        requests=$(parse_json "$api_response" '.requests_total // .metrics.requests_total // 0')
        if [ -n "$requests" ] && [ "$requests" != "null" ]; then
            echo "-- Requests: $requests | color=$COLOR_GRAY"
        fi

        # Errors
        local errors
        errors=$(parse_json "$api_response" '.errors_total // .metrics.errors_total // 0')
        if [ -n "$errors" ] && [ "$errors" != "null" ]; then
            if [ "$errors" = "0" ]; then
                echo "-- Errors: 0 | color=$COLOR_GREEN"
            else
                echo "-- Errors: $errors | color=$COLOR_RED"
            fi
        fi

        # Memory (from Erlang VM)
        local memory
        memory=$(parse_json "$api_response" '.memory_mb // 0')
        if [ -n "$memory" ] && [ "$memory" != "null" ] && [ "$memory" != "0" ]; then
            echo "-- Memory: ${memory}MB | color=$COLOR_GRAY"
        fi
    fi

    echo "---"

    # Subsystems section
    if [ -n "$api_response" ] && [ "$api_response" != "null" ]; then
        local subsystems
        subsystems=$(parse_json "$api_response" '.subsystems // .health.subsystems // {}')

        if [ -n "$subsystems" ] && [ "$subsystems" != "{}" ] && [ "$subsystems" != "null" ]; then
            echo "Subsystems | size=12"

            # Parse each subsystem
            echo "$subsystems" | jq -r 'to_entries[] | "\(.key):\(.value)"' 2>/dev/null | while read -r line; do
                local name
                local status
                name=$(echo "$line" | cut -d':' -f1)
                status=$(echo "$line" | cut -d':' -f2)

                local subsystem_display
                subsystem_display=$(get_status_display "$status")
                local sub_icon
                sub_icon=$(echo "$subsystem_display" | cut -d'|' -f1)
                local sub_color
                sub_color=$(echo "$subsystem_display" | cut -d'=' -f2)

                # Format name nicely
                local nice_name
                nice_name=$(echo "$name" | sed 's/_/ /g' | sed 's/\b\(.\)/\u\1/g')
                echo "-- $sub_icon $nice_name | color=$sub_color size=11"
            done
        fi
    fi

    echo "---"

    # API Endpoints section
    echo "API Endpoints | size=12"
    echo "-- /api/mcp/describe | href=${MCP_BASE_URL}/api/mcp/describe color=$COLOR_GRAY size=11"
    echo "-- /api/mcp/state | href=${MCP_BASE_URL}/api/mcp/state color=$COLOR_GRAY size=11"
    echo "-- /api/mcp/tools | href=${MCP_BASE_URL}/api/mcp/tools color=$COLOR_GRAY size=11"
    echo "-- /api/mcp/events (SSE) | href=${MCP_BASE_URL}/api/mcp/events color=$COLOR_GRAY size=11"
    echo "-- /api/mcp/jsonrpc | href=${MCP_BASE_URL}/api/mcp/jsonrpc color=$COLOR_GRAY size=11"

    echo "---"

    # Actions
    echo "Actions | size=12"

    if [ "$daemon_status" = "running" ]; then
        echo "-- ↻ Restart Daemon | bash='$0' param1=restart terminal=false refresh=true"
        echo "-- ⏹ Stop Daemon | bash='$0' param1=stop terminal=false refresh=true"
        echo "-- 🔍 Check Health | bash='$0' param1=health terminal=true"
    else
        echo "-- ▶ Start Daemon | bash='$0' param1=start terminal=false refresh=true"
    fi

    echo "-- 📊 View Metrics | bash='$0' param1=metrics terminal=true"
    echo "-- 📋 View Logs | bash='$0' param1=logs terminal=true"
    echo "---"

    # Quick Links
    echo "Quick Links | size=12"
    echo "-- Open Project | bash='code' param1='$PROJECT_DIR' terminal=false"
    echo "-- Open API Docs | href=${MCP_BASE_URL}/api/mcp/openapi color=$COLOR_GRAY size=11"
    echo "-- Open Dashboard | href=${MCP_BASE_URL}/dashboard color=$COLOR_GRAY size=11"

    echo "---"

    # Configuration
    echo "Configuration | size=12"
    echo "-- Host: $MCP_HOST | color=$COLOR_GRAY size=11"
    echo "-- Port: $MCP_PORT | color=$COLOR_GRAY size=11"
    echo "-- PID File: $MCP_PID_FILE | color=$COLOR_GRAY size=11"

    echo "---"

    # Footer
    local timestamp
    timestamp=$(date "+%H:%M:%S")
    echo "Last updated: $timestamp | color=$COLOR_GRAY size=10"
    echo "Refresh | refresh=true"
}

# Action handlers
case "${1:-}" in
    "start")
        cd "$PROJECT_DIR" || exit 1
        echo "Starting MCP Daemon..."
        MIX_ENV=prod mix mcp.daemon start &
        sleep 2
        echo "Daemon started"
        ;;
    "stop")
        echo "Stopping MCP Daemon..."
        if [ -f "$MCP_PID_FILE" ]; then
            pid=$(cat "$MCP_PID_FILE")
            kill -TERM "$pid" 2>/dev/null && echo "Sent SIGTERM to $pid"
            sleep 1
            if kill -0 "$pid" 2>/dev/null; then
                kill -KILL "$pid" 2>/dev/null && echo "Sent SIGKILL to $pid"
            fi
            rm -f "$MCP_PID_FILE"
        else
            echo "PID file not found"
        fi
        ;;
    "restart")
        "$0" stop
        sleep 1
        "$0" start
        ;;
    "health")
        echo "Checking MCP Health..."
        echo "========================"
        response=$(curl -s "${MCP_BASE_URL}/api/mcp/describe")
        if [ -n "$response" ]; then
            echo "$response" | jq . 2>/dev/null || echo "$response"
        else
            echo "Failed to connect to MCP API"
        fi
        echo ""
        echo "Press any key to close..."
        read -n 1
        ;;
    "metrics")
        echo "MCP Metrics"
        echo "========================"
        response=$(curl -s "${MCP_BASE_URL}/api/mcp/state")
        if [ -n "$response" ]; then
            echo "$response" | jq . 2>/dev/null || echo "$response"
        else
            echo "Failed to connect to MCP API"
        fi
        echo ""
        echo "Prometheus Metrics:"
        echo "-------------------"
        curl -s "${MCP_BASE_URL}/api/metrics" 2>/dev/null || echo "No metrics endpoint"
        echo ""
        echo "Press any key to close..."
        read -n 1
        ;;
    "logs")
        echo "MCP Daemon Logs"
        echo "========================"
        log_file="/tmp/prismatic-mcp.log"
        if [ -f "$log_file" ]; then
            tail -100 "$log_file"
        else
            echo "Log file not found at $log_file"
            echo "Checking Erlang logs..."
            if [ -d "$PROJECT_DIR/_build/prod/rel/prismatic/log" ]; then
                tail -100 "$PROJECT_DIR/_build/prod/rel/prismatic/log/erlang.log.1"
            fi
        fi
        echo ""
        echo "Press any key to close..."
        read -n 1
        ;;
    *)
        main
        ;;
esac
