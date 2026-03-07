#!/bin/bash
set -euo pipefail
# =============================================================================
# Deployment Scripts Test Suite
# =============================================================================
# Tests all deployment scripts with dry-run mode to verify they work correctly
# without actually deploying anything. Validates script structure, prerequisites
# checking, and error handling.
#
# Usage:
#   ./scripts/deploy/test-deployments.sh [script-name]
#
# Examples:
#   ./scripts/deploy/test-deployments.sh                    # Test all scripts
#   ./scripts/deploy/test-deployments.sh universal-deploy  # Test specific script
#   ./scripts/deploy/test-deployments.sh --verbose         # Verbose output
# =============================================================================

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
TEST_LOG="$PROJECT_ROOT/.claude/deploy-logs/test-deployments_${TIMESTAMP}.log"

# Test configuration
SPECIFIC_SCRIPT="${1:-all}"
VERBOSE=false
STOP_ON_ERROR=false

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

# Test results
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0

# Logging functions
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$TEST_LOG"
}

print_step() {
    echo -e "${BLUE}==>${NC} $1" | tee -a "$TEST_LOG"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" | tee -a "$TEST_LOG"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$TEST_LOG"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$TEST_LOG"
}

print_info() {
    echo -e "${CYAN}[INFO]${NC} $1" | tee -a "$TEST_LOG"
}

print_header() {
    echo "" | tee -a "$TEST_LOG"
    echo -e "${MAGENTA}=============================================================================${NC}" | tee -a "$TEST_LOG"
    echo -e "${MAGENTA} $1${NC}" | tee -a "$TEST_LOG"
    echo -e "${MAGENTA}=============================================================================${NC}" | tee -a "$TEST_LOG"
    echo "" | tee -a "$TEST_LOG"
}

# Parse command line options
parse_options() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --verbose)
                VERBOSE=true
                shift
                ;;
            --stop-on-error)
                STOP_ON_ERROR=true
                shift
                ;;
            --help)
                show_help
                exit 0
                ;;
            *)
                if [[ -z "${SPECIFIC_SCRIPT:-}" || "$SPECIFIC_SCRIPT" == "all" ]]; then
                    SPECIFIC_SCRIPT="$1"
                fi
                shift
                ;;
        esac
    done
}

# Show help information
show_help() {
    cat << 'EOF'
Deployment Scripts Test Suite
============================

USAGE:
  ./scripts/deploy/test-deployments.sh [script-name] [options]

ARGUMENTS:
  script-name     Test specific script (optional, defaults to all)

OPTIONS:
  --verbose       Enable verbose test output
  --stop-on-error Stop testing on first error
  --help          Show this help information

EXAMPLES:
  ./scripts/deploy/test-deployments.sh                    # Test all scripts
  ./scripts/deploy/test-deployments.sh universal-deploy  # Test specific script
  ./scripts/deploy/test-deployments.sh --verbose         # Verbose output

TESTED SCRIPTS:
  - universal-deploy.sh    (Master deployment router)
  - aws-deploy.sh          (AWS ECS/ECR/RDS deployment)
  - gcp-deploy.sh          (Google Cloud Run/SQL deployment)
  - azure-deploy.sh        (Azure Container Apps deployment)
  - fly-deploy.sh          (Fly.io deployment)
  - docker-local.sh        (Local Docker development)
  - kubernetes-deploy.sh   (Kubernetes Helm deployment)
  - vercel-deploy.sh       (Vercel static site deployment)
EOF
}

# Test a single deployment script
test_deployment_script() {
    local script_name="$1"
    local script_path="$SCRIPT_DIR/${script_name}.sh"

    print_step "Testing $script_name..."

    # Check if script exists
    if [[ ! -f "$script_path" ]]; then
        print_error "Script not found: $script_path"
        ((FAILED_TESTS++))
        return 1
    fi

    # Check if script is executable
    if [[ ! -x "$script_path" ]]; then
        print_error "Script not executable: $script_path"
        ((FAILED_TESTS++))
        return 1
    fi

    local test_failed=false

    # Test 1: Help option
    print_info "  Testing help option..."
    if ! "$script_path" --help &> /dev/null; then
        print_warning "  Help option test failed for $script_name"
        test_failed=true
    fi

    # Test 2: Dry run with development environment
    print_info "  Testing dry run (development)..."
    local dry_run_output
    if dry_run_output=$("$script_path" development --dry-run 2>&1); then
        if [[ "$VERBOSE" == "true" ]]; then
            echo "$dry_run_output" | head -20 | sed 's/^/    /'
        fi
    else
        print_warning "  Dry run test failed for $script_name"
        if [[ "$VERBOSE" == "true" ]]; then
            echo "$dry_run_output" | tail -10 | sed 's/^/    /'
        fi
        test_failed=true
    fi

    # Test 3: Dry run with staging environment
    print_info "  Testing dry run (staging)..."
    if ! "$script_path" staging --dry-run &> /dev/null; then
        print_warning "  Staging dry run test failed for $script_name"
        test_failed=true
    fi

    # Test 4: Check script structure (basic validation)
    print_info "  Testing script structure..."
    local required_functions=("main" "show_help" "print_error" "print_success")
    for func in "${required_functions[@]}"; do
        if ! grep -q "^$func()" "$script_path" && ! grep -q "^$func ()" "$script_path"; then
            print_warning "  Missing function '$func' in $script_name"
            test_failed=true
        fi
    done

    # Test 5: Check error handling
    print_info "  Testing error handling..."
    if ! grep -q "set -Eeuo pipefail" "$script_path"; then
        print_warning "  Missing error handling (set -Eeuo pipefail) in $script_name"
        test_failed=true
    fi

    # Test 6: Check logging functions
    print_info "  Testing logging functions..."
    local required_logging=("print_step" "print_success" "print_error" "print_warning")
    for func in "${required_logging[@]}"; do
        if ! grep -q "$func" "$script_path"; then
            print_warning "  Missing logging function '$func' in $script_name"
            test_failed=true
        fi
    done

    # Update test results
    ((TOTAL_TESTS++))
    if [[ "$test_failed" == "false" ]]; then
        print_success "✓ $script_name passed all tests"
        ((PASSED_TESTS++))
    else
        print_error "✗ $script_name failed some tests"
        ((FAILED_TESTS++))

        if [[ "$STOP_ON_ERROR" == "true" ]]; then
            print_error "Stopping on first error as requested"
            return 1
        fi
    fi

    return 0
}

# Test script prerequisites
test_script_prerequisites() {
    local script_name="$1"
    local script_path="$SCRIPT_DIR/${script_name}.sh"

    print_step "Testing prerequisites for $script_name..."

    # Run the script's prerequisite check if it has one
    if grep -q "check.*prerequisites" "$script_path"; then
        print_info "  Prerequisites check found in script"

        # Try to run dry-run which should trigger prerequisite checks
        local prereq_output
        if prereq_output=$("$script_path" development --dry-run 2>&1); then
            print_success "  Prerequisites check passed"
            return 0
        else
            # Check if failure is due to missing tools (expected for some providers)
            if echo "$prereq_output" | grep -qi "not installed\|not found\|not available"; then
                print_info "  Prerequisites check correctly identified missing tools"
                return 0
            else
                print_warning "  Prerequisites check failed unexpectedly"
                if [[ "$VERBOSE" == "true" ]]; then
                    echo "$prereq_output" | tail -10 | sed 's/^/    /'
                fi
                return 1
            fi
        fi
    else
        print_warning "  No prerequisites check found in script"
        return 1
    fi
}

# Test all deployment scripts
test_all_scripts() {
    print_header "Testing All Deployment Scripts"

    local scripts=(
        "universal-deploy"
        "aws-deploy"
        "gcp-deploy"
        "azure-deploy"
        "fly-deploy"
        "docker-local"
        "kubernetes-deploy"
        "vercel-deploy"
    )

    for script in "${scripts[@]}"; do
        if [[ "$SPECIFIC_SCRIPT" != "all" && "$SPECIFIC_SCRIPT" != "$script" ]]; then
            continue
        fi

        test_deployment_script "$script"

        # Also test prerequisites
        test_script_prerequisites "$script"

        echo "" | tee -a "$TEST_LOG"
    done
}

# Test universal deployment routing
test_universal_routing() {
    print_header "Testing Universal Deployment Routing"

    local universal_script="$SCRIPT_DIR/universal-deploy.sh"

    # Test provider auto-detection
    print_step "Testing provider auto-detection..."

    local auto_output
    if auto_output=$("$universal_script" auto development --dry-run 2>&1); then
        print_success "Auto-detection test passed"

        if [[ "$VERBOSE" == "true" ]]; then
            echo "$auto_output" | grep -i "detected\|provider\|routing" | sed 's/^/  /'
        fi
    else
        print_error "Auto-detection test failed"
        ((FAILED_TESTS++))
    fi

    # Test explicit provider routing
    local providers=("aws" "gcp" "azure" "fly" "docker" "kubernetes" "vercel")

    for provider in "${providers[@]}"; do
        print_info "Testing routing to $provider..."

        if "$universal_script" "$provider" development --dry-run &> /dev/null; then
            print_success "✓ Routing to $provider works"
        else
            print_warning "✗ Routing to $provider failed"
        fi
    done
}

# Test configuration templates
test_configuration_templates() {
    print_header "Testing Configuration Templates"

    local config_dir="$SCRIPT_DIR/config"

    if [[ ! -d "$config_dir" ]]; then
        print_warning "Configuration directory not found: $config_dir"
        return 0
    fi

    # Test template files
    local templates=(
        "aws-config.template.json"
        "docker-compose.template.yml"
        "kubernetes-values.template.yaml"
    )

    for template in "${templates[@]}"; do
        local template_path="$config_dir/$template"

        if [[ -f "$template_path" ]]; then
            print_info "Testing template: $template"

            # Basic syntax validation
            case "$template" in
                *.json)
                    if command -v jq &> /dev/null; then
                        if jq . "$template_path" > /dev/null; then
                            print_success "✓ Valid JSON: $template"
                        else
                            print_error "✗ Invalid JSON: $template"
                            ((FAILED_TESTS++))
                        fi
                    else
                        print_info "  jq not available, skipping JSON validation"
                    fi
                    ;;
                *.yml|*.yaml)
                    if command -v yamllint &> /dev/null; then
                        if yamllint "$template_path" > /dev/null 2>&1; then
                            print_success "✓ Valid YAML: $template"
                        else
                            print_warning "✗ YAML validation failed: $template"
                        fi
                    else
                        print_info "  yamllint not available, skipping YAML validation"
                    fi
                    ;;
            esac
        else
            print_warning "Template not found: $template"
        fi
    done
}

# Generate test report
generate_test_report() {
    print_header "Test Results Summary"

    echo "Test execution completed at $(date)" | tee -a "$TEST_LOG"
    echo "Total tests: $TOTAL_TESTS" | tee -a "$TEST_LOG"
    echo "Passed: $PASSED_TESTS" | tee -a "$TEST_LOG"
    echo "Failed: $FAILED_TESTS" | tee -a "$TEST_LOG"
    echo "Success rate: $(( PASSED_TESTS * 100 / TOTAL_TESTS ))%" | tee -a "$TEST_LOG"
    echo ""
    echo "Test log saved to: $TEST_LOG"

    if [[ $FAILED_TESTS -eq 0 ]]; then
        print_success "All tests passed! ✅"
        return 0
    else
        print_error "Some tests failed! ❌"
        return 1
    fi
}

# Main execution function
main() {
    print_header "Prismatic Platform Deployment Scripts Test Suite"

    # Create log directory
    mkdir -p "$(dirname "$TEST_LOG")"

    # Parse command line options
    parse_options "$@"

    print_info "Testing deployment scripts with dry-run mode"
    print_info "Specific script: $SPECIFIC_SCRIPT"
    print_info "Verbose mode: $VERBOSE"
    print_info "Stop on error: $STOP_ON_ERROR"
    echo ""

    # Run tests
    test_all_scripts

    if [[ "$SPECIFIC_SCRIPT" == "all" || "$SPECIFIC_SCRIPT" == "universal-deploy" ]]; then
        test_universal_routing
    fi

    test_configuration_templates

    # Generate report
    generate_test_report
}

# Error handling
cleanup_on_error() {
    local exit_code=$?
    print_error "Test suite failed with exit code: $exit_code"
    print_info "Check test log: $TEST_LOG"
    exit $exit_code
}

trap cleanup_on_error ERR

# Execute main function with all arguments
main "$@"