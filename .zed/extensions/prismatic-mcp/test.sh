#!/bin/bash

# Prismatic MCP Extension Test Suite
# Tests the direct HTTP integration with Prismatic Platform MCP server

set -e

echo "🧪 Prismatic MCP Extension Test Suite"
echo "====================================="

# Configuration
PLATFORM_URL="http://localhost:4000"
MCP_URL="$PLATFORM_URL/api/mcp"
AUTH_TOKEN="${PRISMATIC_MCP_TOKEN:-}"
TIMEOUT=10

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Test counter
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

# Helper functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[PASS]${NC} $1"
    ((TESTS_PASSED++))
}

log_error() {
    echo -e "${RED}[FAIL]${NC} $1"
    ((TESTS_FAILED++))
}

log_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

run_test() {
    local test_name="$1"
    local test_command="$2"
    local expected_status="${3:-0}"

    ((TESTS_RUN++))

    log_info "Running test: $test_name"

    if eval "$test_command" >/dev/null 2>&1; then
        local actual_status=0
    else
        local actual_status=1
    fi

    if [ "$actual_status" -eq "$expected_status" ]; then
        log_success "$test_name"
        return 0
    else
        log_error "$test_name (expected status: $expected_status, got: $actual_status)"
        return 1
    fi
}

# Create HTTP request helper
http_get() {
    local endpoint="$1"
    local expected_status="${2:-200}"

    local args=(
        --silent
        --fail
        --show-error
        --location
        --max-time "$TIMEOUT"
        --write-out "%{http_code}"
        --output /dev/null
    )

    if [ -n "$AUTH_TOKEN" ]; then
        args+=(--header "Authorization: Bearer $AUTH_TOKEN")
    fi

    args+=(--header "Accept: application/json")
    args+=("$MCP_URL$endpoint")

    local status_code
    status_code=$(curl "${args[@]}")

    if [ "$status_code" -eq "$expected_status" ]; then
        return 0
    else
        echo "HTTP $status_code (expected $expected_status)" >&2
        return 1
    fi
}

http_post() {
    local endpoint="$1"
    local data="$2"
    local expected_status="${3:-200}"

    local args=(
        --silent
        --fail
        --show-error
        --location
        --max-time "$TIMEOUT"
        --write-out "%{http_code}"
        --output /dev/null
        --header "Content-Type: application/json"
        --data "$data"
    )

    if [ -n "$AUTH_TOKEN" ]; then
        args+=(--header "Authorization: Bearer $AUTH_TOKEN")
    fi

    args+=(--header "Accept: application/json")
    args+=("$MCP_URL$endpoint")

    local status_code
    status_code=$(curl "${args[@]}")

    if [ "$status_code" -eq "$expected_status" ]; then
        return 0
    else
        echo "HTTP $status_code (expected $expected_status)" >&2
        return 1
    fi
}

# Test extension build
test_extension_build() {
    log_info "🔨 Testing extension build..."

    run_test "Extension WebAssembly module exists" "[ -f extension.wasm ]"
    run_test "Extension manifest exists" "[ -f extension.toml ]"
    run_test "Extension source code exists" "[ -d src ]"
    run_test "Cargo.toml configuration exists" "[ -f Cargo.toml ]"
}

# Test platform connectivity
test_platform_connectivity() {
    log_info "🔗 Testing platform connectivity..."

    run_test "Platform base URL accessible" "curl -s -f --max-time 5 '$PLATFORM_URL' >/dev/null"
    run_test "MCP base URL accessible" "curl -s -f --max-time 5 '$MCP_URL' >/dev/null || curl -s --max-time 5 '$MCP_URL/describe' >/dev/null"
}

# Test core MCP endpoints
test_core_endpoints() {
    log_info "🌐 Testing core MCP endpoints..."

    run_test "GET /describe endpoint" "http_get '/describe'"
    run_test "GET /state endpoint" "http_get '/state'"
    run_test "GET /tools endpoint" "http_get '/tools'"

    # Test JSON-RPC endpoint with ping
    local jsonrpc_ping='{"jsonrpc": "2.0", "id": 1, "method": "ping"}'
    run_test "POST /jsonrpc endpoint (ping)" "http_post '/jsonrpc' '$jsonrpc_ping'"
}

# Test agent endpoints
test_agent_endpoints() {
    log_info "🤖 Testing agent endpoints..."

    run_test "GET /agent/list endpoint" "http_get '/agent/list'"

    # Test agent invocation with a simple task
    local agent_request='{"agent": "estimator", "task": "estimate development time", "priority": "low", "dry_run": true}'
    run_test "POST /agent/invoke endpoint (dry run)" "http_post '/agent/invoke' '$agent_request'"
}

# Test blackboard endpoints
test_blackboard_endpoints() {
    log_info "📋 Testing blackboard endpoints..."

    # Test blackboard put operation
    local test_data='{"frame": "test", "key": "zed-extension-test", "data": {"message": "test from zed extension", "timestamp": "2025-11-12T00:00:00Z"}, "priority": "low"}'
    run_test "POST /blackboard/put endpoint" "http_post '/blackboard/put' '$test_data'"

    # Test blackboard get operation
    run_test "GET /blackboard/get endpoint" "http_get '/blackboard/get?frame=test&key=zed-extension-test'"

    # Test blackboard query operation
    local query_data='{"frame": "test", "filter": {"key": "zed-extension-test"}, "limit": 10}'
    run_test "POST /blackboard/query endpoint" "http_post '/blackboard/query' '$query_data'"
}

# Test diagnostic endpoints
test_diagnostic_endpoints() {
    log_info "🔍 Testing diagnostic endpoints..."

    # These endpoints might require the platform to be fully running
    run_test "POST /exec endpoint (health check)" "http_post '/exec' '{\"tool\": \"system.health\", \"dry_run\": true}'"
}

# Test tool execution
test_tool_execution() {
    log_info "🛠️  Testing tool execution..."

    # Test tools list
    local tools_response
    tools_response=$(curl -s --max-time "$TIMEOUT" "$MCP_URL/tools" 2>/dev/null || echo '{}')

    if echo "$tools_response" | grep -q "compile_scan\|system\|health"; then
        log_success "Tools registry contains expected tools"
        ((TESTS_PASSED++))
    else
        log_error "Tools registry missing expected tools"
        ((TESTS_FAILED++))
    fi
    ((TESTS_RUN++))
}

# Test error handling
test_error_handling() {
    log_info "⚠️  Testing error handling..."

    run_test "GET non-existent endpoint returns 404" "http_get '/non-existent-endpoint' 404" 1

    # Test malformed JSON-RPC request
    local malformed_json='{"jsonrpc": "1.0", "method": "invalid"}'
    run_test "POST malformed JSON-RPC request" "http_post '/jsonrpc' '$malformed_json' 400" 1
}

# Test authentication (if token provided)
test_authentication() {
    if [ -z "$AUTH_TOKEN" ]; then
        log_warning "Skipping authentication tests (no PRISMATIC_MCP_TOKEN provided)"
        return 0
    fi

    log_info "🔐 Testing authentication..."

    # Test with valid token (should work - already tested above)
    run_test "Valid authentication token" "http_get '/describe'"

    # Test with invalid token
    local old_token="$AUTH_TOKEN"
    AUTH_TOKEN="invalid-token-123"
    run_test "Invalid authentication token returns 401" "http_get '/describe' 401" 1
    AUTH_TOKEN="$old_token"
}

# Performance test
test_performance() {
    log_info "⚡ Testing performance..."

    local start_time
    local end_time
    local duration

    start_time=$(date +%s%3N)

    if curl -s -f --max-time 5 "$MCP_URL/describe" >/dev/null 2>&1; then
        end_time=$(date +%s%3N)
        duration=$((end_time - start_time))

        if [ "$duration" -lt 1000 ]; then
            log_success "Response time under 1 second ($duration ms)"
            ((TESTS_PASSED++))
        else
            log_warning "Response time over 1 second ($duration ms)"
        fi
    else
        log_error "Performance test failed (endpoint unreachable)"
        ((TESTS_FAILED++))
    fi
    ((TESTS_RUN++))
}

# Test data validation
test_data_validation() {
    log_info "✅ Testing data validation..."

    # Test describe endpoint response structure
    local describe_response
    describe_response=$(curl -s --max-time "$TIMEOUT" "$MCP_URL/describe" 2>/dev/null || echo '{}')

    if echo "$describe_response" | grep -q '"data".*"system"'; then
        log_success "Describe endpoint returns valid structure"
        ((TESTS_PASSED++))
    else
        log_error "Describe endpoint returns invalid structure"
        ((TESTS_FAILED++))
    fi
    ((TESTS_RUN++))

    # Test tools endpoint response structure
    local tools_response
    tools_response=$(curl -s --max-time "$TIMEOUT" "$MCP_URL/tools" 2>/dev/null || echo '{}')

    if echo "$tools_response" | grep -q '"tools"\|"data"'; then
        log_success "Tools endpoint returns valid structure"
        ((TESTS_PASSED++))
    else
        log_error "Tools endpoint returns invalid structure"
        ((TESTS_FAILED++))
    fi
    ((TESTS_RUN++))
}

# Main test execution
main() {
    echo ""
    log_info "Starting test suite for Prismatic MCP Extension (Direct HTTP)"
    echo ""

    # Check if we're in the right directory
    if [ ! -f "extension.toml" ]; then
        log_error "Not in extension directory. Please run from .zed/extensions/prismatic-mcp/"
        exit 1
    fi

    # Run test suites
    test_extension_build
    echo ""

    test_platform_connectivity
    echo ""

    if curl -s -f --max-time 5 "$MCP_URL/describe" >/dev/null 2>&1; then
        test_core_endpoints
        echo ""

        test_agent_endpoints
        echo ""

        test_blackboard_endpoints
        echo ""

        test_diagnostic_endpoints
        echo ""

        test_tool_execution
        echo ""

        test_authentication
        echo ""

        test_performance
        echo ""

        test_data_validation
        echo ""

        test_error_handling
        echo ""
    else
        log_warning "Platform not responding - skipping API tests"
        log_warning "Start platform with: cd ../../../ && mix phx.server"
    fi

    # Summary
    echo "🏆 Test Results Summary"
    echo "======================="
    echo "Tests Run:    $TESTS_RUN"
    echo "Tests Passed: $TESTS_PASSED"
    echo "Tests Failed: $TESTS_FAILED"

    if [ "$TESTS_FAILED" -eq 0 ]; then
        echo -e "${GREEN}✅ All tests passed!${NC}"
        echo ""
        echo "🚀 Extension is ready for use in Zed!"
        echo "   • Open Zed Agent Panel: Cmd+Shift+A (macOS) / Ctrl+Shift+A (Linux/Windows)"
        echo "   • Ask for code analysis, testing, or platform coordination"
        echo "   • The agent will use Prismatic Platform tools automatically"
        exit 0
    else
        echo -e "${RED}❌ Some tests failed.${NC}"
        echo ""
        echo "🔧 Troubleshooting:"
        echo "   • Ensure Prismatic Platform is running: mix phx.server"
        echo "   • Check MCP endpoints: curl $MCP_URL/describe"
        echo "   • Verify authentication: export PRISMATIC_MCP_TOKEN=***REMOVED***"
        echo "   • Enable debug mode: export PRISMATIC_MCP_DEBUG=true"
        exit 1
    fi
}

# Handle command line arguments
case "${1:-}" in
    --help|-h)
        echo "Prismatic MCP Extension Test Suite"
        echo ""
        echo "Usage: $0 [options]"
        echo ""
        echo "Options:"
        echo "  --help, -h      Show this help message"
        echo "  --quick         Run only basic connectivity tests"
        echo "  --platform      Test only platform connectivity"
        echo "  --auth          Test only authentication (requires PRISMATIC_MCP_TOKEN)"
        echo "  --performance   Test only performance"
        echo ""
        echo "Environment Variables:"
        echo "  PRISMATIC_MCP_TOKEN    Authentication token for testing"
        echo "  PRISMATIC_MCP_URL      Platform URL (default: http://localhost:4000/api/mcp)"
        echo "  PRISMATIC_MCP_DEBUG    Enable debug output"
        echo ""
        exit 0
        ;;
    --quick)
        echo "🏃 Running quick tests..."
        test_extension_build
        test_platform_connectivity
        test_core_endpoints
        ;;
    --platform)
        echo "🔗 Testing platform connectivity only..."
        test_platform_connectivity
        ;;
    --auth)
        echo "🔐 Testing authentication only..."
        test_authentication
        ;;
    --performance)
        echo "⚡ Testing performance only..."
        test_performance
        ;;
    *)
        main
        ;;
esac
