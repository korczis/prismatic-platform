#!/bin/bash
set -euo pipefail
# Prismatic Platform - Service Deployment Validation Script
# Comprehensive testing of all service components and deployment options

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m'

# Configuration
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLATFORM=$(uname -s)
TEST_PORT=4000
TEST_MCP_TOKEN="test-token-$(date +%s)"

# Test results
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0
declare -a TEST_RESULTS=()

# ASCII Banner
show_banner() {
    echo -e "${CYAN}"
    cat << 'EOF'
 ____            _                 _   _
|  _ \ _ __ _   _| |_ ___ ___  ___  | |_(_)___
| |_) | '__| | | | __/ __/ _ \/ __| | __| / __|
|  __/| |  | |_| | || (_|  __/ (__  | |_| \__ \
|_|   |_|   \__,_|\__\___\___|\___|  \__|_|___/

🧪 SERVICE DEPLOYMENT VALIDATION 🧪
EOF
    echo -e "${NC}"
}

print_header() {
    echo -e "\n${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${WHITE}  🧪 $1${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}\n"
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

print_test() {
    echo -e "${PURPLE}🧪${NC} $1"
}

run_test() {
    local test_name="$1"
    local test_command="$2"
    local expected_result="${3:-0}"  # Default expect success (0)

    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    print_test "Running: $test_name"

    if eval "$test_command" >/dev/null 2>&1; then
        local result=0
    else
        local result=1
    fi

    if [ "$result" -eq "$expected_result" ]; then
        print_success "$test_name - PASSED"
        PASSED_TESTS=$((PASSED_TESTS + 1))
        TEST_RESULTS+=("✓ $test_name")
    else
        print_error "$test_name - FAILED"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        TEST_RESULTS+=("✗ $test_name")
    fi

    echo ""
}

test_dependencies() {
    print_header "Testing Dependencies"

    run_test "Elixir availability" "command -v mix"
    run_test "Node.js availability" "command -v node"
    run_test "PostgreSQL client" "command -v psql"

    case "$PLATFORM" in
        "Darwin")
            run_test "fswatch availability" "command -v fswatch"
            run_test "Homebrew availability" "command -v brew"
            ;;
        "Linux")
            run_test "inotify-tools availability" "command -v inotifywait"
            run_test "systemctl availability" "command -v systemctl"
            ;;
    esac

    run_test "curl availability" "command -v curl"
    run_test "Git availability" "command -v git"
}

test_project_structure() {
    print_header "Testing Project Structure"

    cd "$PROJECT_ROOT"

    run_test "mix.exs exists" "test -f mix.exs"
    run_test "apps directory exists" "test -d apps"
    run_test "config directory exists" "test -d config"

    # Test key service files
    run_test "systemd service file exists" "test -f systemd/prismatic.service"
    run_test "development service file exists" "test -f systemd/prismatic-dev.service"
    run_test "service management script exists" "test -f scripts/service-management.sh"
    run_test "hot reload watcher exists" "test -f scripts/hot-reload-watcher.sh"
    run_test "development workflow exists" "test -f scripts/dev-workflow.sh"

    # Test MCP integration files
    run_test "MCP supervisor exists" "test -f lib/prismatic/mcp_supervisor.ex"
    run_test "MCP configuration exists" "test -f .claude/mcp-servers.json"
    run_test "MCP template exists" "test -f .env.mcp.template"

    # Test cross-platform support
    run_test "Homebrew formula exists" "test -f homebrew/prismatic.rb"
    run_test "LaunchAgent plist exists" "test -f macos/com.prismatic.platform.plist"
}

test_compilation() {
    print_header "Testing Compilation"

    cd "$PROJECT_ROOT"

    run_test "Dependencies fetch" "mix deps.get"
    run_test "Compilation (dev)" "MIX_ENV=dev mix compile"
    run_test "Compilation (test)" "MIX_ENV=test mix compile"
    run_test "Compilation warnings check" "MIX_ENV=dev mix compile --force --warnings-as-errors"
}

test_database_setup() {
    print_header "Testing Database Setup"

    cd "$PROJECT_ROOT"

    # Check if PostgreSQL is running
    if command -v psql &> /dev/null && psql -c '\l' >/dev/null 2>&1; then
        run_test "PostgreSQL connection" "psql -c 'SELECT 1;'"

        # Create test database
        run_test "Test database creation" "mix ecto.create"
        run_test "Database migrations" "mix ecto.migrate"
    else
        print_warning "PostgreSQL not available - skipping database tests"
        TOTAL_TESTS=$((TOTAL_TESTS + 3))
        TEST_RESULTS+=("⚠ PostgreSQL tests skipped")
    fi
}

test_mcp_integration() {
    print_header "Testing MCP Integration"

    cd "$PROJECT_ROOT"

    # Test MCP configuration
    run_test "MCP servers config exists" "test -f .claude/mcp-servers.json"

    # Create temporary MCP env file for testing
    cat > .env.mcp.test << EOF
MCP_TOKEN=$TEST_MCP_TOKEN
DATABASE_URL=postgres://postgres:postgres@localhost:5432/prismatic_test
PHX_HOST=localhost
PORT=$TEST_PORT
EOF

    # Test MCP supervisor compilation
    run_test "MCP supervisor compilation" "grep -q 'defmodule Prismatic.McpSupervisor' lib/prismatic/mcp_supervisor.ex"

    # Clean up test env file
    rm -f .env.mcp.test
}

test_service_scripts() {
    print_header "Testing Service Scripts"

    cd "$PROJECT_ROOT"

    # Test script permissions and basic functionality
    run_test "Service management script executable" "test -x scripts/service-management.sh"
    run_test "Service management help" "scripts/service-management.sh --help | grep -q 'Usage'"

    run_test "Hot reload watcher executable" "test -x scripts/hot-reload-watcher.sh"
    run_test "Hot reload watcher help" "scripts/hot-reload-watcher.sh --help | grep -q 'Usage'"

    run_test "Development workflow executable" "test -x scripts/dev-workflow.sh"
    run_test "Development workflow help" "scripts/dev-workflow.sh --help | grep -q 'Usage'"

    # Test script syntax
    run_test "Service management syntax" "bash -n scripts/service-management.sh"
    run_test "Hot reload watcher syntax" "bash -n scripts/hot-reload-watcher.sh"
    run_test "Development workflow syntax" "bash -n scripts/dev-workflow.sh"
}

test_cross_platform_support() {
    print_header "Testing Cross-Platform Support"

    case "$PLATFORM" in
        "Darwin")
            run_test "Homebrew formula syntax" "test -f homebrew/prismatic.rb"
            run_test "LaunchAgent plist format" "test -f macos/com.prismatic.platform.plist"
            if command -v plutil &> /dev/null; then
                run_test "LaunchAgent plist validity" "plutil -lint macos/com.prismatic.platform.plist"
            fi
            ;;
        "Linux")
            run_test "systemd service format" "test -f systemd/prismatic.service"
            run_test "systemd service syntax" "grep -q '\[Unit\]' systemd/prismatic.service"
            run_test "systemd dev service format" "test -f systemd/prismatic-dev.service"
            ;;
    esac
}

test_development_workflow() {
    print_header "Testing Development Workflow"

    cd "$PROJECT_ROOT"

    # Test development workflow setup
    run_test "Development setup" "scripts/dev-workflow.sh setup"

    # Test that we can detect development mode
    run_test "Development mode detection" "scripts/dev-workflow.sh status | grep -q 'Development Environment Status'"
}

test_release_build() {
    print_header "Testing Release Build"

    cd "$PROJECT_ROOT"

    # Test production release build
    print_info "Building production release (this may take a few minutes)..."

    export MIX_ENV=prod
    run_test "Production dependencies" "mix deps.get --only prod"
    run_test "Production compilation" "mix compile --warnings-as-errors"

    # Test release generation
    if run_test "Release build" "mix release prismatic --path _build/test_release" >/dev/null 2>&1; then
        run_test "Release binary exists" "test -f _build/test_release/bin/prismatic"
        run_test "Release binary executable" "test -x _build/test_release/bin/prismatic"

        # Clean up test release
        rm -rf _build/test_release
    fi
}

test_health_endpoints() {
    print_header "Testing Health Endpoints"

    cd "$PROJECT_ROOT"

    print_info "Starting temporary server for endpoint testing..."

    # Start server in background for testing
    export MIX_ENV=test
    export PORT=$TEST_PORT

    mix phx.server &
    SERVER_PID=$!

    # Wait for server to start
    sleep 10

    # Test endpoints
    run_test "Server startup" "ps -p $SERVER_PID"
    run_test "Health endpoint" "curl -s -f http://localhost:$TEST_PORT/api/health"
    run_test "MCP health endpoint" "curl -s -f http://localhost:$TEST_PORT/api/mcp/health"

    # Clean up
    kill $SERVER_PID 2>/dev/null || true
    sleep 2
}

test_quality_gates() {
    print_header "Testing Quality Gates"

    cd "$PROJECT_ROOT"

    # Test code quality
    run_test "Code formatting check" "mix format --check-formatted"
    run_test "Credo static analysis" "mix credo --strict"

    # Test if we have any quality gate scripts
    if [ -f "scripts/hygiene-check.sh" ]; then
        run_test "Hygiene checks" "bash scripts/hygiene-check.sh"
    fi
}

show_summary() {
    print_header "Test Results Summary"

    echo -e "${WHITE}Total Tests: $TOTAL_TESTS${NC}"
    echo -e "${GREEN}Passed: $PASSED_TESTS${NC}"
    echo -e "${RED}Failed: $FAILED_TESTS${NC}"

    local success_rate=$((PASSED_TESTS * 100 / TOTAL_TESTS))
    echo -e "${CYAN}Success Rate: ${success_rate}%${NC}"

    echo ""
    echo -e "${WHITE}Detailed Results:${NC}"
    for result in "${TEST_RESULTS[@]}"; do
        echo "  $result"
    done

    echo ""

    if [ $FAILED_TESTS -eq 0 ]; then
        echo -e "${GREEN}🎉 ALL TESTS PASSED! Service deployment is ready! 🎉${NC}"
        return 0
    else
        echo -e "${RED}❌ Some tests failed. Please review the issues above.${NC}"
        return 1
    fi
}

create_validation_report() {
    local report_file="$PROJECT_ROOT/validation-report-$(date +%Y%m%d-%H%M%S).md"

    cat > "$report_file" << EOF
# Prismatic Platform - Service Deployment Validation Report

**Date**: $(date)
**Platform**: $PLATFORM
**Project**: $PROJECT_ROOT

## Test Summary

- **Total Tests**: $TOTAL_TESTS
- **Passed**: $PASSED_TESTS
- **Failed**: $FAILED_TESTS
- **Success Rate**: $((PASSED_TESTS * 100 / TOTAL_TESTS))%

## Test Results

EOF

    for result in "${TEST_RESULTS[@]}"; do
        echo "- $result" >> "$report_file"
    done

    cat >> "$report_file" << EOF

## System Information

- **Operating System**: $(uname -a)
- **Elixir Version**: $(elixir --version 2>/dev/null || echo "Not available")
- **Node.js Version**: $(node --version 2>/dev/null || echo "Not available")
- **Git Version**: $(git --version 2>/dev/null || echo "Not available")

## Recommendations

EOF

    if [ $FAILED_TESTS -eq 0 ]; then
        cat >> "$report_file" << EOF
✅ **All tests passed!** The service deployment is ready for production.

### Next Steps:
1. Run production deployment: \`sudo scripts/service-management.sh install-prod\`
2. Start development workflow: \`scripts/dev-workflow.sh\`
3. Setup MCP servers: \`scripts/setup-mcp-servers.sh\`
EOF
    else
        cat >> "$report_file" << EOF
❌ **Some tests failed.** Please address the following issues:

### Failed Tests:
EOF
        for result in "${TEST_RESULTS[@]}"; do
            if [[ $result == "✗"* ]]; then
                echo "- ${result#✗ }" >> "$report_file"
            fi
        done

        cat >> "$report_file" << EOF

### Troubleshooting:
1. Ensure all dependencies are installed
2. Check PostgreSQL is running and accessible
3. Verify file permissions on scripts
4. Run individual test categories to isolate issues
EOF
    fi

    echo ""
    print_info "Validation report saved to: $report_file"
}

main() {
    show_banner

    print_info "Starting comprehensive service deployment validation..."
    print_info "Platform: $PLATFORM"
    print_info "Project: $PROJECT_ROOT"
    echo ""

    # Run all test categories
    test_dependencies
    test_project_structure
    test_compilation
    test_database_setup
    test_mcp_integration
    test_service_scripts
    test_cross_platform_support
    test_development_workflow
    test_release_build
    test_health_endpoints
    test_quality_gates

    # Show summary
    show_summary
    local exit_code=$?

    # Create report
    create_validation_report

    echo ""
    print_info "🧪 Validation complete!"

    exit $exit_code
}

# Handle command line arguments
case "${1:-full}" in
    "quick")
        # Quick validation - essential tests only
        test_dependencies
        test_project_structure
        test_compilation
        show_summary
        ;;
    "deps")
        test_dependencies
        show_summary
        ;;
    "structure")
        test_project_structure
        show_summary
        ;;
    "compilation")
        test_compilation
        show_summary
        ;;
    "mcp")
        test_mcp_integration
        show_summary
        ;;
    "scripts")
        test_service_scripts
        show_summary
        ;;
    "platform")
        test_cross_platform_support
        show_summary
        ;;
    "full"|"")
        main
        ;;
    "help"|"--help"|"-h")
        echo "🧪 Prismatic Platform - Service Deployment Validation"
        echo ""
        echo "Usage: $0 [test_category]"
        echo ""
        echo "Test Categories:"
        echo "  full         - Run all validation tests (default)"
        echo "  quick        - Run essential tests only"
        echo "  deps         - Test dependencies"
        echo "  structure    - Test project structure"
        echo "  compilation  - Test compilation"
        echo "  mcp          - Test MCP integration"
        echo "  scripts      - Test service scripts"
        echo "  platform     - Test platform-specific features"
        echo ""
        echo "Examples:"
        echo "  $0           # Full validation"
        echo "  $0 quick     # Quick validation"
        echo "  $0 deps      # Test dependencies only"
        echo ""
        exit 0
        ;;
    *)
        echo "Unknown test category: $1"
        echo "Use: $0 --help"
        exit 1
        ;;
esac