#!/bin/bash

# Prismatic MCP Smoke Test Suite
# Version: 2.0.0
# Purpose: Comprehensive verification of Foundation 17 tools and Claude Code integration

set -euo pipefail

# Configuration
MCP_HOST="${MCP_HOST:-localhost}"
MCP_PORT="${MCP_PORT:-3333}"
MCP_SERVER="prismatic-platform"
CLAUDE_CONFIG_PATH="${HOME}/.claude/mcp.json"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Counters
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0
SKIPPED_TESTS=0

# Logging
LOG_FILE="/tmp/mcp_smoke_test_$(date +%Y%m%d_%H%M%S).log"

# Helper functions
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $*" | tee -a "$LOG_FILE"
}

error() {
    echo -e "${RED}ERROR: $*${NC}" | tee -a "$LOG_FILE"
}

success() {
    echo -e "${GREEN}SUCCESS: $*${NC}" | tee -a "$LOG_FILE"
}

info() {
    echo -e "${BLUE}INFO: $*${NC}" | tee -a "$LOG_FILE"
}

warning() {
    echo -e "${YELLOW}WARNING: $*${NC}" | tee -a "$LOG_FILE"
}

test_start() {
    local test_name="$1"
    echo -e "${CYAN}🧪 Testing: $test_name${NC}"
    ((TOTAL_TESTS++))
}

test_pass() {
    echo -e "${GREEN}✅ PASS${NC}"
    ((PASSED_TESTS++))
}

test_fail() {
    local reason="$1"
    echo -e "${RED}❌ FAIL: $reason${NC}"
    ((FAILED_TESTS++))
}

test_skip() {
    local reason="$1"
    echo -e "${YELLOW}⏭️  SKIP: $reason${NC}"
    ((SKIPPED_TESTS++))
}

# Dependency checks
check_dependencies() {
    echo -e "${PURPLE}🔍 Checking Dependencies${NC}"
    echo "================================"

    # Check curl
    if ! command -v curl >/dev/null 2>&1; then
        error "curl not found"
        exit 1
    fi

    # Check jq
    if ! command -v jq >/dev/null 2>&1; then
        error "jq not found"
        exit 1
    fi

    # Check Claude Code
    if ! command -v claude >/dev/null 2>&1; then
        warning "Claude Code CLI not found - MCP client tests will be skipped"
        CLAUDE_AVAILABLE=false
    else
        CLAUDE_AVAILABLE=true
        info "Claude Code version: $(claude --version 2>/dev/null || echo 'unknown')"
    fi

    # Check server process
    if ! pgrep -f "mix run" >/dev/null 2>&1; then
        warning "MCP server process not found - attempting to verify via HTTP"
        SERVER_PROCESS=false
    else
        SERVER_PROCESS=true
        info "MCP server process running (PID: $(pgrep -f "mix run" | head -1))"
    fi

    echo
}

# Network connectivity tests
test_network_connectivity() {
    echo -e "${PURPLE}🌐 Network Connectivity Tests${NC}"
    echo "====================================="

    # Test 1: Basic port connectivity
    test_start "Port $MCP_PORT accessibility"
    if nc -z "$MCP_HOST" "$MCP_PORT" 2>/dev/null; then
        test_pass
    else
        test_fail "Cannot connect to $MCP_HOST:$MCP_PORT"
        return 1
    fi

    # Test 2: HTTP endpoint
    test_start "HTTP endpoint response"
    if curl -s --max-time 5 "http://$MCP_HOST:$MCP_PORT/mcp/describe" >/dev/null; then
        test_pass
    else
        test_fail "HTTP endpoint not responding"
        return 1
    fi

    # Test 3: JSON-RPC endpoint
    test_start "JSON-RPC endpoint"
    local response=$(curl -s -X POST "http://$MCP_HOST:$MCP_PORT/mcp/jsonrpc" \
        -H "Content-Type: application/json" \
        -d '{"jsonrpc":"2.0","method":"describe","id":1}' 2>/dev/null || echo "")

    if [[ -n "$response" ]] && echo "$response" | jq -e '.result' >/dev/null 2>&1; then
        test_pass
    else
        test_fail "JSON-RPC endpoint not working properly"
        return 1
    fi

    echo
}

# Server introspection tests
test_server_introspection() {
    echo -e "${PURPLE}🏢 Server Introspection Tests${NC}"
    echo "=================================="

    # Test 1: Platform description
    test_start "platform.describe tool"
    if $CLAUDE_AVAILABLE; then
        local result=$(claude mcp call "$MCP_SERVER" platform.describe '{}' 2>/dev/null || echo "")
        if echo "$result" | jq -e '.name' >/dev/null 2>&1; then
            local name=$(echo "$result" | jq -r '.name')
            local version=$(echo "$result" | jq -r '.version')
            local foundation_tools=$(echo "$result" | jq -r '.foundation_tools')

            if [[ "$foundation_tools" == "17" ]]; then
                test_pass
                info "Platform: $name v$version with $foundation_tools Foundation tools"
            else
                test_fail "Expected 17 Foundation tools, got: $foundation_tools"
            fi
        else
            test_fail "Invalid platform.describe response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    # Test 2: Runtime health
    test_start "runtime.health tool"
    if $CLAUDE_AVAILABLE; then
        local result=$(claude mcp call "$MCP_SERVER" runtime.health '{}' 2>/dev/null || echo "")
        if echo "$result" | jq -e '.status' >/dev/null 2>&1; then
            local status=$(echo "$result" | jq -r '.status')
            local uptime=$(echo "$result" | jq -r '.uptime_seconds')
            local memory_mb=$(echo "$result" | jq -r '.memory_mb.total')

            if [[ "$status" == "healthy" ]]; then
                test_pass
                info "Status: $status, Uptime: ${uptime}s, Memory: ${memory_mb}MB"
            else
                test_fail "Unhealthy status: $status"
            fi
        else
            test_fail "Invalid runtime.health response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    echo
}

# Development tools tests
test_development_tools() {
    echo -e "${PURPLE}🔧 Development Tools Tests${NC}"
    echo "=============================="

    # Test 1: App listing
    test_start "app.list tool"
    if $CLAUDE_AVAILABLE; then
        local result=$(claude mcp call "$MCP_SERVER" app.list '{}' 2>/dev/null || echo "")
        if echo "$result" | jq -e '.apps' >/dev/null 2>&1; then
            local total=$(echo "$result" | jq -r '.total')
            test_pass
            info "Found $total umbrella apps"
        else
            test_fail "Invalid app.list response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    # Test 2: Dependency tracing
    test_start "dependency.trace tool"
    if $CLAUDE_AVAILABLE; then
        local result=$(claude mcp call "$MCP_SERVER" dependency.trace '{"app": "prismatic_mcp"}' 2>/dev/null || echo "")
        if echo "$result" | jq -e '.app' >/dev/null 2>&1; then
            local app=$(echo "$result" | jq -r '.app')
            local dep_count=$(echo "$result" | jq -r '.dependency_count')
            test_pass
            info "App: $app has $dep_count dependencies"
        else
            test_fail "Invalid dependency.trace response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    # Test 3: Compile check (basic validation)
    test_start "compile.check tool"
    if $CLAUDE_AVAILABLE; then
        local result=$(claude mcp call "$MCP_SERVER" compile.check '{}' 2>/dev/null || echo "")
        if echo "$result" | jq -e '.status' >/dev/null 2>&1; then
            local status=$(echo "$result" | jq -r '.status')
            test_pass
            info "Compile status: $status"
        else
            test_fail "Invalid compile.check response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    echo
}

# File operations tests
test_file_operations() {
    echo -e "${PURPLE}📁 File Operations Tests${NC}"
    echo "========================="

    local test_file="tmp/mcp_smoke_test.txt"
    local test_content="MCP Smoke Test $(date)"

    # Ensure tmp directory exists
    mkdir -p tmp

    # Test 1: File writing
    test_start "file.write tool"
    if $CLAUDE_AVAILABLE; then
        local write_params=$(jq -n --arg path "$test_file" --arg content "$test_content" \
            '{path: $path, content: $content}')
        local result=$(claude mcp call "$MCP_SERVER" file.write "$write_params" 2>/dev/null || echo "")

        if echo "$result" | jq -e '.bytes_written' >/dev/null 2>&1; then
            local bytes=$(echo "$result" | jq -r '.bytes_written')
            test_pass
            info "Wrote $bytes bytes to $test_file"
        else
            test_fail "Invalid file.write response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    # Test 2: File reading
    test_start "file.read tool"
    if $CLAUDE_AVAILABLE && [[ -f "$test_file" ]]; then
        local read_params=$(jq -n --arg path "$test_file" '{path: $path}')
        local result=$(claude mcp call "$MCP_SERVER" file.read "$read_params" 2>/dev/null || echo "")

        if echo "$result" | jq -e '.content' >/dev/null 2>&1; then
            local content=$(echo "$result" | jq -r '.content')
            local lines_read=$(echo "$result" | jq -r '.lines_read')
            test_pass
            info "Read $lines_read lines from $test_file"
        else
            test_fail "Invalid file.read response"
        fi
    else
        test_skip "Prerequisites not met"
    fi

    # Test 3: File editing
    test_start "file.edit tool"
    if $CLAUDE_AVAILABLE && [[ -f "$test_file" ]]; then
        local edit_params=$(jq -n \
            --arg path "$test_file" \
            --arg old_string "Smoke Test" \
            --arg new_string "Integration Test" \
            '{path: $path, old_string: $old_string, new_string: $new_string}')
        local result=$(claude mcp call "$MCP_SERVER" file.edit "$edit_params" 2>/dev/null || echo "")

        if echo "$result" | jq -e '.replacements_made' >/dev/null 2>&1; then
            local replacements=$(echo "$result" | jq -r '.replacements_made')
            test_pass
            info "Made $replacements replacements in $test_file"
        else
            test_fail "Invalid file.edit response"
        fi
    else
        test_skip "Prerequisites not met"
    fi

    # Cleanup
    rm -f "$test_file"

    echo
}

# Search functionality tests
test_search_functionality() {
    echo -e "${PURPLE}🔍 Search Functionality Tests${NC}"
    echo "============================="

    # Test 1: Glob search
    test_start "search.glob tool"
    if $CLAUDE_AVAILABLE; then
        local glob_params=$(jq -n '{pattern: "*.ex", base_path: "lib/"}')
        local result=$(claude mcp call "$MCP_SERVER" search.glob "$glob_params" 2>/dev/null || echo "")

        if echo "$result" | jq -e '.files' >/dev/null 2>&1; then
            local total_found=$(echo "$result" | jq -r '.total_found')
            test_pass
            info "Found $total_found Elixir files"
        else
            test_fail "Invalid search.glob response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    # Test 2: Grep search
    test_start "search.grep tool"
    if $CLAUDE_AVAILABLE; then
        local grep_params=$(jq -n '{pattern: "def ", paths: ["lib/"], max_matches: 5}')
        local result=$(claude mcp call "$MCP_SERVER" search.grep "$grep_params" 2>/dev/null || echo "")

        if echo "$result" | jq -e '.matches' >/dev/null 2>&1; then
            local total_matches=$(echo "$result" | jq -r '.total_matches')
            test_pass
            info "Found $total_matches function definitions"
        else
            test_fail "Invalid search.grep response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    echo
}

# Session management tests
test_session_management() {
    echo -e "${PURPLE}📊 Session Management Tests${NC}"
    echo "============================"

    # Test 1: Blackboard write
    test_start "blackboard.write tool"
    if $CLAUDE_AVAILABLE; then
        local write_params=$(jq -n \
            '{frame: "smoke_test", key: "test_data", value: {timestamp: now, test: "smoke"}}')
        local result=$(claude mcp call "$MCP_SERVER" blackboard.write "$write_params" 2>/dev/null || echo "")

        if echo "$result" | jq -e '.written' >/dev/null 2>&1; then
            local written=$(echo "$result" | jq -r '.written')
            test_pass
            info "Blackboard write successful: $written"
        else
            test_fail "Invalid blackboard.write response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    # Test 2: Blackboard read
    test_start "blackboard.read tool"
    if $CLAUDE_AVAILABLE; then
        local read_params=$(jq -n '{frame: "smoke_test", key: "test_data"}')
        local result=$(claude mcp call "$MCP_SERVER" blackboard.read "$read_params" 2>/dev/null || echo "")

        if echo "$result" | jq -e '.value' >/dev/null 2>&1; then
            test_pass
            info "Blackboard read successful"
        else
            test_fail "Invalid blackboard.read response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    # Test 3: Session context
    test_start "session_context.get tool"
    if $CLAUDE_AVAILABLE; then
        local result=$(claude mcp call "$MCP_SERVER" session_context.get '{}' 2>/dev/null || echo "")

        if echo "$result" | jq -e '.session_id' >/dev/null 2>&1; then
            local session_id=$(echo "$result" | jq -r '.session_id')
            test_pass
            info "Session ID: $session_id"
        else
            test_fail "Invalid session_context.get response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    echo
}

# Agent coordination tests
test_agent_coordination() {
    echo -e "${PURPLE}🤖 Agent Coordination Tests${NC}"
    echo "============================"

    # Test 1: Agent discovery
    test_start "agent.discover tool"
    if $CLAUDE_AVAILABLE; then
        local discover_params=$(jq -n '{domain: "development", limit: 5}')
        local result=$(claude mcp call "$MCP_SERVER" agent.discover "$discover_params" 2>/dev/null || echo "")

        if echo "$result" | jq -e '.agents' >/dev/null 2>&1; then
            local total=$(echo "$result" | jq -r '.total')
            test_pass
            info "Discovered $total development agents"
        else
            test_fail "Invalid agent.discover response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    # Test 2: Agent routing
    test_start "agent.route tool"
    if $CLAUDE_AVAILABLE; then
        local route_params=$(jq -n '{task: "Test compilation and quality checks", domain: "development"}')
        local result=$(claude mcp call "$MCP_SERVER" agent.route "$route_params" 2>/dev/null || echo "")

        if echo "$result" | jq -e '.recommended_agents' >/dev/null 2>&1; then
            local suggested_domain=$(echo "$result" | jq -r '.suggested_domain')
            local confidence=$(echo "$result" | jq -r '.confidence')
            test_pass
            info "Routed to $suggested_domain domain with $confidence confidence"
        else
            test_fail "Invalid agent.route response"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    echo
}

# Configuration verification
test_configuration() {
    echo -e "${PURPLE}⚙️  Configuration Tests${NC}"
    echo "========================"

    # Test 1: Claude Code MCP configuration
    test_start "Claude Code MCP configuration"
    if $CLAUDE_AVAILABLE && [[ -f "$CLAUDE_CONFIG_PATH" ]]; then
        if jq -e ".servers.\"$MCP_SERVER\"" "$CLAUDE_CONFIG_PATH" >/dev/null 2>&1; then
            local command=$(jq -r ".servers.\"$MCP_SERVER\".command" "$CLAUDE_CONFIG_PATH")
            test_pass
            info "Server configured with command: ${command:0:50}..."
        else
            test_fail "Server $MCP_SERVER not configured in Claude Code"
        fi
    else
        test_skip "Claude Code config not available"
    fi

    # Test 2: Tool registry completeness
    test_start "Foundation 17 tools completeness"
    if $CLAUDE_AVAILABLE; then
        local tools=$(claude mcp tools "$MCP_SERVER" 2>/dev/null || echo "")
        if echo "$tools" | jq -e '.tools' >/dev/null 2>&1; then
            local tool_count=$(echo "$tools" | jq '.tools | length')
            if [[ "$tool_count" -ge 17 ]]; then
                test_pass
                info "Found $tool_count tools (>= 17 Foundation tools)"
            else
                test_fail "Expected at least 17 tools, found: $tool_count"
            fi
        else
            test_fail "Could not retrieve tool registry"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    echo
}

# Performance benchmarks
test_performance() {
    echo -e "${PURPLE}⚡ Performance Benchmarks${NC}"
    echo "=========================="

    # Test 1: Basic tool latency
    test_start "Basic tool response time"
    if $CLAUDE_AVAILABLE; then
        local start_time=$(date +%s%N)
        claude mcp call "$MCP_SERVER" platform.describe '{}' >/dev/null 2>&1
        local end_time=$(date +%s%N)
        local duration_ms=$(( (end_time - start_time) / 1000000 ))

        if [[ $duration_ms -lt 5000 ]]; then  # Less than 5 seconds
            test_pass
            info "Response time: ${duration_ms}ms"
        else
            test_fail "Response time too slow: ${duration_ms}ms"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    # Test 2: Concurrent tool execution
    test_start "Concurrent tool execution"
    if $CLAUDE_AVAILABLE; then
        local start_time=$(date +%s%N)

        # Run 3 tools concurrently
        claude mcp call "$MCP_SERVER" platform.describe '{}' >/dev/null 2>&1 &
        claude mcp call "$MCP_SERVER" runtime.health '{}' >/dev/null 2>&1 &
        claude mcp call "$MCP_SERVER" app.list '{}' >/dev/null 2>&1 &

        wait  # Wait for all background jobs

        local end_time=$(date +%s%N)
        local duration_ms=$(( (end_time - start_time) / 1000000 ))

        if [[ $duration_ms -lt 10000 ]]; then  # Less than 10 seconds
            test_pass
            info "Concurrent execution time: ${duration_ms}ms"
        else
            test_fail "Concurrent execution too slow: ${duration_ms}ms"
        fi
    else
        test_skip "Claude Code CLI not available"
    fi

    echo
}

# Summary report
generate_report() {
    echo
    echo -e "${PURPLE}📋 Smoke Test Summary${NC}"
    echo "====================="
    echo "Total Tests:  $TOTAL_TESTS"
    echo -e "Passed:       ${GREEN}$PASSED_TESTS${NC}"
    echo -e "Failed:       ${RED}$FAILED_TESTS${NC}"
    echo -e "Skipped:      ${YELLOW}$SKIPPED_TESTS${NC}"
    echo
    echo "Success Rate: $(( PASSED_TESTS * 100 / (TOTAL_TESTS - SKIPPED_TESTS) ))%"
    echo "Log File:     $LOG_FILE"
    echo

    if [[ $FAILED_TESTS -eq 0 ]]; then
        echo -e "${GREEN}🎉 All tests passed! MCP server is ready for use.${NC}"
        return 0
    else
        echo -e "${RED}💥 $FAILED_TESTS test(s) failed. Check log for details.${NC}"
        echo
        echo "Troubleshooting suggestions:"
        echo "• Ensure MCP server is running: cd apps/prismatic_mcp && mix run --no-halt"
        echo "• Check Claude Code configuration: cat ~/.claude/mcp.json"
        echo "• Verify network connectivity: curl http://localhost:3333/mcp/describe"
        echo "• Review logs: tail -f $LOG_FILE"
        return 1
    fi
}

# Main execution
main() {
    echo -e "${PURPLE}🚀 Prismatic MCP Smoke Test Suite v2.0.0${NC}"
    echo "=============================================="
    echo "Testing Foundation 17 tools and Claude Code integration"
    echo "Target: $MCP_HOST:$MCP_PORT"
    echo "Log: $LOG_FILE"
    echo

    # Initialize log file
    log "Starting Prismatic MCP smoke test suite"
    log "Target server: $MCP_HOST:$MCP_PORT"

    # Run test suites
    check_dependencies
    test_network_connectivity || exit 1  # Critical - exit if network fails
    test_server_introspection
    test_development_tools
    test_file_operations
    test_search_functionality
    test_session_management
    test_agent_coordination
    test_configuration
    test_performance

    # Generate final report
    generate_report
}

# Script entry point
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi