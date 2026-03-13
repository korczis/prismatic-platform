#!/usr/bin/env bash

# M5M Test Performance Validation Script
# Validates test suite performance against M5M discipline requirements

set -euo pipefail

# Color codes for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly PURPLE='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m' # No Color

# M5M Performance Targets
readonly TARGET_SUITE_TIME_MS=180000      # 3 minutes
readonly TARGET_CATEGORY_TIME_MS=300000   # 5 minutes
readonly MEMORY_LIMIT_BYTES=2000000000    # 2GB
readonly CPU_EFFICIENCY_TARGET=80         # 80%

# Configuration
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
readonly REPORTS_DIR="$PROJECT_ROOT/reports"
readonly LOG_FILE="$REPORTS_DIR/m5m_validation_$(date +%Y%m%d_%H%M%S).log"

# Test categories
readonly TEST_CATEGORIES=(unit integration property e2e)

# Ensure reports directory exists
mkdir -p "$REPORTS_DIR"

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" | tee -a "$LOG_FILE"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
}

log_header() {
    echo -e "\n${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}" | tee -a "$LOG_FILE"
    echo -e "${PURPLE} $1${NC}" | tee -a "$LOG_FILE"
    echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}" | tee -a "$LOG_FILE"
}

# Performance measurement functions
measure_time_ms() {
    local start_time=$(date +%s%3N)
    "$@"
    local end_time=$(date +%s%3N)
    echo $((end_time - start_time))
}

measure_memory_usage() {
    # Get peak memory usage in bytes
    if command -v ps >/dev/null 2>&1; then
        ps -o pid,vsz,rss,comm -p $$ | tail -1 | awk '{print $2 * 1024}' # VSZ in bytes
    else
        echo "0"
    fi
}

measure_cpu_usage() {
    # Simplified CPU usage measurement
    if command -v top >/dev/null 2>&1; then
        top -l 1 -n 0 | grep "CPU usage" | awk '{print $3}' | sed 's/%//' || echo "0"
    else
        echo "0"
    fi
}

# Test execution functions
run_category_tests() {
    local category="$1"
    local start_time=$(date +%s%3N)

    log_info "Running $category tests..."

    # Run tests for category and capture results
    if cd "$PROJECT_ROOT" && MIX_ENV=test mix test.performance --category "$category" > "$REPORTS_DIR/${category}_output.log" 2>&1; then
        local exit_code=0
    else
        local exit_code=$?
    fi

    local end_time=$(date +%s%3N)
    local duration=$((end_time - start_time))

    # Store results
    echo "{\"category\":\"$category\",\"duration_ms\":$duration,\"exit_code\":$exit_code,\"target_ms\":$TARGET_CATEGORY_TIME_MS}" > "$REPORTS_DIR/${category}_result.json"

    return $exit_code
}

run_complete_test_suite() {
    local start_time=$(date +%s%3N)

    log_info "Running complete test suite with M5M optimization..."

    # Run optimized test suite
    if cd "$PROJECT_ROOT" && MIX_ENV=test mix test.performance --report > "$REPORTS_DIR/complete_suite_output.log" 2>&1; then
        local exit_code=0
    else
        local exit_code=$?
    fi

    local end_time=$(date +%s%3N)
    local duration=$((end_time - start_time))

    # Store results
    echo "{\"total_duration_ms\":$duration,\"exit_code\":$exit_code,\"target_ms\":$TARGET_SUITE_TIME_MS}" > "$REPORTS_DIR/complete_suite_result.json"

    return $exit_code
}

# Validation functions
validate_category_performance() {
    local category="$1"
    local result_file="$REPORTS_DIR/${category}_result.json"

    if [[ ! -f "$result_file" ]]; then
        log_error "Result file not found for category: $category"
        return 1
    fi

    local duration=$(jq -r '.duration_ms' "$result_file")
    local exit_code=$(jq -r '.exit_code' "$result_file")
    local target=$(jq -r '.target_ms' "$result_file")

    if [[ "$exit_code" -ne 0 ]]; then
        log_error "Category $category failed with exit code: $exit_code"
        return 1
    fi

    if [[ "$duration" -le "$target" ]]; then
        log_success "Category $category: ${duration}ms ≤ ${target}ms ✅ M5M COMPLIANT"
        return 0
    else
        log_warning "Category $category: ${duration}ms > ${target}ms ❌ M5M NON-COMPLIANT"
        return 1
    fi
}

validate_suite_performance() {
    local result_file="$REPORTS_DIR/complete_suite_result.json"

    if [[ ! -f "$result_file" ]]; then
        log_error "Complete suite result file not found"
        return 1
    fi

    local duration=$(jq -r '.total_duration_ms' "$result_file")
    local exit_code=$(jq -r '.exit_code' "$result_file")
    local target=$(jq -r '.target_ms' "$result_file")

    if [[ "$exit_code" -ne 0 ]]; then
        log_error "Complete test suite failed with exit code: $exit_code"
        return 1
    fi

    if [[ "$duration" -le "$target" ]]; then
        log_success "Complete suite: ${duration}ms ≤ ${target}ms ✅ M5M COMPLIANT"
        return 0
    else
        log_warning "Complete suite: ${duration}ms > ${target}ms ❌ M5M NON-COMPLIANT"
        return 1
    fi
}

# Analysis functions
analyze_performance_bottlenecks() {
    log_header "PERFORMANCE BOTTLENECK ANALYSIS"

    # Analyze category performance
    local slowest_category=""
    local slowest_duration=0

    for category in "${TEST_CATEGORIES[@]}"; do
        local result_file="$REPORTS_DIR/${category}_result.json"
        if [[ -f "$result_file" ]]; then
            local duration=$(jq -r '.duration_ms' "$result_file")
            if [[ "$duration" -gt "$slowest_duration" ]]; then
                slowest_duration="$duration"
                slowest_category="$category"
            fi
        fi
    done

    if [[ -n "$slowest_category" ]]; then
        log_warning "Slowest category: $slowest_category (${slowest_duration}ms)"

        # Provide optimization suggestions
        case "$slowest_category" in
            "unit")
                log_info "Unit test optimization suggestions:"
                log_info "  • Increase async test parallelization"
                log_info "  • Reduce database operations in unit tests"
                log_info "  • Use mocks instead of real dependencies"
                ;;
            "integration")
                log_info "Integration test optimization suggestions:"
                log_info "  • Optimize database pool configuration"
                log_info "  • Use database transactions for isolation"
                log_info "  • Reduce test data setup overhead"
                ;;
            "property")
                log_info "Property test optimization suggestions:"
                log_info "  • Reduce property test iterations"
                log_info "  • Optimize generator complexity"
                log_info "  • Use parallel property checking"
                ;;
            "e2e")
                log_info "E2E test optimization suggestions:"
                log_info "  • Run E2E tests in parallel where possible"
                log_info "  • Optimize application startup time"
                log_info "  • Use test-specific configurations"
                ;;
        esac
    fi

    # Analyze memory usage
    log_info "\nMemory Analysis:"
    local memory_files=("$REPORTS_DIR"/*memory*.log)
    if [[ -e "${memory_files[0]}" ]]; then
        for file in "${memory_files[@]}"; do
            log_info "  • $(basename "$file"): $(cat "$file") bytes"
        done
    else
        log_warning "  • No memory usage data collected"
    fi
}

generate_optimization_recommendations() {
    log_header "M5M OPTIMIZATION RECOMMENDATIONS"

    local total_violations=0

    # Check each category for violations
    for category in "${TEST_CATEGORIES[@]}"; do
        local result_file="$REPORTS_DIR/${category}_result.json"
        if [[ -f "$result_file" ]]; then
            local duration=$(jq -r '.duration_ms' "$result_file")
            local target=$(jq -r '.target_ms' "$result_file")

            if [[ "$duration" -gt "$target" ]]; then
                ((total_violations++))
            fi
        fi
    done

    if [[ "$total_violations" -gt 0 ]]; then
        log_warning "$total_violations categories exceed M5M time limits"

        log_info "\n🚀 Immediate Actions:"
        log_info "  1. Enable parallel test execution:"
        log_info "     mix test.performance --parallel"
        log_info ""
        log_info "  2. Use optimized test configuration:"
        log_info "     mix test.performance --config test_optimized"
        log_info ""
        log_info "  3. Focus on fast categories first:"
        log_info "     mix test.performance --category unit"
        log_info ""

        log_info "🔧 Infrastructure Improvements:"
        log_info "  • Increase database connection pools"
        log_info "  • Enable more aggressive ExUnit parallelization"
        log_info "  • Optimize test data setup/teardown"
        log_info "  • Use in-memory databases for unit tests"
        log_info ""

        log_info "📊 Monitoring Enhancements:"
        log_info "  • Enable continuous performance monitoring"
        log_info "  • Set up performance regression detection"
        log_info "  • Implement automatic optimization triggers"

    else
        log_success "All categories meet M5M performance requirements! 🎉"

        log_info "\n🎯 Maintenance Recommendations:"
        log_info "  • Continue monitoring performance trends"
        log_info "  • Regular performance regression testing"
        log_info "  • Keep optimizations up to date"
    fi
}

generate_final_report() {
    log_header "M5M VALIDATION FINAL REPORT"

    local compliance_score=0
    local total_categories=${#TEST_CATEGORIES[@]}

    # Calculate compliance score
    for category in "${TEST_CATEGORIES[@]}"; do
        local result_file="$REPORTS_DIR/${category}_result.json"
        if [[ -f "$result_file" ]]; then
            local duration=$(jq -r '.duration_ms' "$result_file")
            local target=$(jq -r '.target_ms' "$result_file")

            if [[ "$duration" -le "$target" ]]; then
                ((compliance_score++))
            fi
        fi
    done

    local compliance_percentage=$((compliance_score * 100 / total_categories))

    # Check overall suite compliance
    local suite_compliant="false"
    local suite_result_file="$REPORTS_DIR/complete_suite_result.json"
    if [[ -f "$suite_result_file" ]]; then
        local suite_duration=$(jq -r '.total_duration_ms' "$suite_result_file")
        local suite_target=$(jq -r '.target_ms' "$suite_result_file")

        if [[ "$suite_duration" -le "$suite_target" ]]; then
            suite_compliant="true"
        fi
    fi

    # Generate JSON report
    cat > "$REPORTS_DIR/m5m_validation_report.json" <<EOF
{
  "timestamp": "$(date -Iseconds)",
  "m5m_compliance": {
    "overall_compliant": $suite_compliant,
    "category_compliance_score": $compliance_score,
    "category_compliance_percentage": $compliance_percentage,
    "total_categories": $total_categories
  },
  "performance_targets": {
    "target_suite_time_ms": $TARGET_SUITE_TIME_MS,
    "target_category_time_ms": $TARGET_CATEGORY_TIME_MS,
    "memory_limit_bytes": $MEMORY_LIMIT_BYTES,
    "cpu_efficiency_target": $CPU_EFFICIENCY_TARGET
  },
  "results": {
    "validation_log": "$LOG_FILE",
    "reports_directory": "$REPORTS_DIR"
  }
}
EOF

    # Print summary
    if [[ "$suite_compliant" == "true" ]]; then
        log_success "🎯 M5M DISCIPLINE COMPLIANCE: ✅ ACHIEVED"
    else
        log_warning "🎯 M5M DISCIPLINE COMPLIANCE: ❌ REQUIRES OPTIMIZATION"
    fi

    log_info ""
    log_info "📊 Category Compliance: $compliance_score/$total_categories ($compliance_percentage%)"
    log_info "📄 Full report: $REPORTS_DIR/m5m_validation_report.json"
    log_info "📝 Detailed log: $LOG_FILE"

    echo ""
}

# Main execution
main() {
    log_header "M5M TEST PERFORMANCE VALIDATION"
    log_info "Starting M5M test performance validation..."
    log_info "Project root: $PROJECT_ROOT"
    log_info "Reports directory: $REPORTS_DIR"
    log_info "Log file: $LOG_FILE"

    # Verify dependencies
    log_info "Checking dependencies..."
    if ! command -v mix >/dev/null 2>&1; then
        log_error "Mix not found. Please ensure Elixir is installed."
        exit 1
    fi

    if ! command -v jq >/dev/null 2>&1; then
        log_error "jq not found. Please install jq for JSON processing."
        exit 1
    fi

    # Set MIX environment
    export MIX_ENV=test

    # Change to project directory
    cd "$PROJECT_ROOT"

    # Ensure test database is set up
    log_info "Setting up test environment..."
    mix deps.get >/dev/null 2>&1 || true
    mix ecto.create >/dev/null 2>&1 || true
    mix ecto.migrate >/dev/null 2>&1 || true

    # Run individual category tests
    log_header "CATEGORY PERFORMANCE TESTING"
    local category_results=()

    for category in "${TEST_CATEGORIES[@]}"; do
        if run_category_tests "$category"; then
            if validate_category_performance "$category"; then
                category_results+=("$category:PASS")
            else
                category_results+=("$category:FAIL")
            fi
        else
            category_results+=("$category:ERROR")
        fi
    done

    # Run complete test suite
    log_header "COMPLETE SUITE PERFORMANCE TESTING"
    if run_complete_test_suite; then
        validate_suite_performance
    else
        log_error "Complete test suite execution failed"
    fi

    # Analyze performance
    analyze_performance_bottlenecks

    # Generate recommendations
    generate_optimization_recommendations

    # Generate final report
    generate_final_report

    log_success "M5M validation completed successfully!"
}

# Execute main function
main "$@"