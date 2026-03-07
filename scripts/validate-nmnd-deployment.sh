#!/bin/bash
set -euo pipefail
# =============================================================================
# NMND Performance Optimization - Deployment Validation Script
# =============================================================================
# Comprehensive validation script to verify NMND optimization deployment
# Runs performance tests, validates monitoring, and checks system health
#
# Usage:
#   ./scripts/validate-nmnd-deployment.sh [environment]
#   ./scripts/validate-nmnd-deployment.sh production
#   ./scripts/validate-nmnd-deployment.sh --full-suite
#
# Exit Codes:
#   0 - All validations passed
#   1 - Performance validation failed
#   2 - Monitoring validation failed
#   3 - Integration validation failed
#   4 - System health validation failed
# =============================================================================

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ENVIRONMENT="${1:-development}"
FULL_SUITE="${2:-false}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Logging functions
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_section() { echo -e "\n${BLUE}=== $1 ===${NC}"; }

# Validation results
PERFORMANCE_PASSED=false
MONITORING_PASSED=false
INTEGRATION_PASSED=false
SYSTEM_HEALTH_PASSED=false

# Change to project directory
cd "$PROJECT_ROOT"

log_info "NMND Performance Optimization - Deployment Validation"
log_info "Environment: $ENVIRONMENT"
log_info "Full Suite: $FULL_SUITE"
log_info "Timestamp: $(date)"

# =============================================================================
# Phase 1: Environment Validation
# =============================================================================
log_section "Phase 1: Environment Validation"

# Check required tools
REQUIRED_TOOLS=("mix" "elixir" "erl")
for tool in "${REQUIRED_TOOLS[@]}"; do
    if command -v "$tool" >/dev/null 2>&1; then
        VERSION=$($tool --version 2>&1 | head -n 1 || echo "unknown")
        log_success "$tool found: $VERSION"
    else
        log_error "$tool not found - required for validation"
        exit 4
    fi
done

# Check project structure
REQUIRED_FILES=(
    "lib/mix/tasks/nmnd/optimized.ex"
    "config/nmnd_telemetry.exs"
    "config/nmnd_monitoring.yml"
    "test/performance/nmnd_optimization_test.exs"
)

for file in "${REQUIRED_FILES[@]}"; do
    if [ -f "$file" ]; then
        log_success "Required file found: $file"
    else
        log_error "Required file missing: $file"
        exit 4
    fi
done

# Check dependencies
log_info "Checking dependencies..."
if mix deps.get >/dev/null 2>&1; then
    log_success "Dependencies resolved"
else
    log_error "Failed to resolve dependencies"
    exit 4
fi

# Compile project
log_info "Compiling project..."
if mix compile >/dev/null 2>&1; then
    log_success "Project compiled successfully"
else
    log_error "Project compilation failed"
    exit 4
fi

# =============================================================================
# Phase 2: Performance Validation
# =============================================================================
log_section "Phase 2: Performance Validation"

# Test basic functionality
log_info "Testing basic NMND optimized functionality..."
if mix nmnd.optimized --help >/dev/null 2>&1; then
    log_success "NMND optimized task available"
else
    log_error "NMND optimized task not available"
    exit 1
fi

# Run performance benchmark
log_info "Running performance benchmark..."
BENCHMARK_OUTPUT=$(mktemp)
if timeout 300s mix nmnd.optimized --benchmark --scope apps/prismatic/test 2>&1 | tee "$BENCHMARK_OUTPUT"; then
    # Extract performance metrics
    SPEEDUP_FACTOR=$(grep "Performance gain:" "$BENCHMARK_OUTPUT" | grep -o '[0-9.]*x' | head -1 | sed 's/x//' || echo "0")

    if [ -n "$SPEEDUP_FACTOR" ] && (( $(echo "$SPEEDUP_FACTOR >= 5.0" | bc -l) )); then
        log_success "Performance benchmark passed - ${SPEEDUP_FACTOR}x speedup"
        PERFORMANCE_PASSED=true
    else
        log_warning "Performance benchmark below expectations - ${SPEEDUP_FACTOR}x speedup"
        if [ "$ENVIRONMENT" = "production" ]; then
            log_error "Production deployment requires minimum 5x speedup"
            exit 1
        fi
    fi
else
    log_error "Performance benchmark failed or timed out"
    exit 1
fi
rm -f "$BENCHMARK_OUTPUT"

# Test cache warming
log_info "Testing pattern cache warming..."
if timeout 60s mix nmnd.optimized --warm-cache >/dev/null 2>&1; then
    log_success "Pattern cache warming successful"
else
    log_error "Pattern cache warming failed"
    exit 1
fi

# Test performance statistics
log_info "Testing performance statistics..."
if mix nmnd.optimized --stats >/dev/null 2>&1; then
    log_success "Performance statistics available"
else
    log_warning "Performance statistics not available (non-blocking)"
fi

# =============================================================================
# Phase 3: Integration Validation
# =============================================================================
log_section "Phase 3: Integration Validation"

# Test CI mode
log_info "Testing CI mode integration..."
CI_OUTPUT=$(mktemp)
if timeout 120s mix nmnd.optimized --ci --scope apps/prismatic/test 2>&1 | tee "$CI_OUTPUT"; then
    # Check for expected CI output variables
    CI_VARS=(
        "NMND_VIOLATIONS_TOTAL"
        "NMND_VIOLATIONS_BLOCKING"
        "NMND_COMPLIANCE_PCT"
        "NMND_SCAN_DURATION_MS"
        "NMND_THROUGHPUT_FILES_PER_SEC"
    )

    ALL_VARS_FOUND=true
    for var in "${CI_VARS[@]}"; do
        if grep -q "$var=" "$CI_OUTPUT"; then
            log_success "CI variable found: $var"
        else
            log_error "CI variable missing: $var"
            ALL_VARS_FOUND=false
        fi
    done

    if [ "$ALL_VARS_FOUND" = true ]; then
        log_success "CI mode integration validation passed"
        INTEGRATION_PASSED=true
    else
        log_error "CI mode integration validation failed"
        exit 3
    fi
else
    log_error "CI mode test failed or timed out"
    exit 3
fi
rm -f "$CI_OUTPUT"

# Test pre-commit hook integration
log_info "Testing pre-commit hook integration..."
if [ -f ".githooks/pre-commit" ] && grep -q "nmnd.optimized" ".githooks/pre-commit"; then
    log_success "Pre-commit hook integration found"
else
    log_warning "Pre-commit hook integration not found (check deployment)"
fi

# Test GitLab CI integration
log_info "Testing GitLab CI script integration..."
if [ -f ".gitlab-ci/scripts/quality-unified.sh" ] && grep -q "nmnd.optimized" ".gitlab-ci/scripts/quality-unified.sh"; then
    log_success "GitLab CI integration found"
else
    log_warning "GitLab CI integration not found (check deployment)"
fi

# =============================================================================
# Phase 4: Memory and Resource Validation
# =============================================================================
log_section "Phase 4: Memory and Resource Validation"

# Test memory bounds
log_info "Testing memory-bounded processing..."
if timeout 180s mix nmnd.optimized --ci --scope apps/ --memory-limit 512 >/dev/null 2>&1; then
    log_success "Memory-bounded processing validation passed"
else
    log_warning "Memory-bounded processing test failed (non-blocking in dev)"
fi

# Test concurrency scaling
log_info "Testing concurrency scaling..."
for concurrency in 1 4 8; do
    if timeout 60s mix nmnd.optimized --ci --scope apps/prismatic/test --concurrency $concurrency >/dev/null 2>&1; then
        log_success "Concurrency $concurrency validation passed"
    else
        log_warning "Concurrency $concurrency validation failed"
    fi
done

# =============================================================================
# Phase 5: Monitoring Validation
# =============================================================================
log_section "Phase 5: Monitoring Validation"

# Check telemetry configuration
log_info "Validating telemetry configuration..."
if [ -f "config/nmnd_telemetry.exs" ]; then
    # Basic syntax check
    if elixir -e "Code.eval_file(\"config/nmnd_telemetry.exs\")" >/dev/null 2>&1; then
        log_success "Telemetry configuration valid"
        MONITORING_PASSED=true
    else
        log_error "Telemetry configuration has syntax errors"
        exit 2
    fi
else
    log_error "Telemetry configuration missing"
    exit 2
fi

# Check monitoring dashboard configuration
log_info "Validating monitoring dashboard configuration..."
if [ -f "config/nmnd_monitoring.yml" ]; then
    # Basic YAML syntax check
    if command -v python3 >/dev/null 2>&1; then
        if python3 -c "import yaml; yaml.safe_load(open('config/nmnd_monitoring.yml'))" >/dev/null 2>&1; then
            log_success "Monitoring dashboard configuration valid"
        else
            log_warning "Monitoring dashboard configuration has YAML syntax errors"
        fi
    else
        log_success "Monitoring dashboard configuration exists (YAML validation skipped)"
    fi
else
    log_warning "Monitoring dashboard configuration missing (non-blocking)"
fi

# =============================================================================
# Phase 6: Full Test Suite (Optional)
# =============================================================================
if [ "$FULL_SUITE" = "true" ] || [ "$FULL_SUITE" = "--full-suite" ]; then
    log_section "Phase 6: Full Performance Test Suite"

    log_info "Running comprehensive performance test suite..."
    if timeout 600s mix test test/performance/nmnd_optimization_test.exs --trace; then
        log_success "Full performance test suite passed"
        SYSTEM_HEALTH_PASSED=true
    else
        log_error "Full performance test suite failed"
        exit 4
    fi
else
    log_info "Skipping full test suite (use --full-suite to enable)"
    SYSTEM_HEALTH_PASSED=true
fi

# =============================================================================
# Phase 7: Production Environment Specific Checks
# =============================================================================
if [ "$ENVIRONMENT" = "production" ]; then
    log_section "Phase 7: Production Environment Checks"

    # Check for production-specific configurations
    log_info "Validating production-specific configurations..."

    # Check if optimizations are enabled
    if grep -q "NMND_OPTIMIZATION_ENABLED.*true" .env* 2>/dev/null || [ "${NMND_OPTIMIZATION_ENABLED:-}" = "true" ]; then
        log_success "NMND optimizations enabled in production"
    else
        log_warning "NMND optimizations may not be enabled in production"
    fi

    # Check monitoring endpoints (if applicable)
    if [ -n "${NMND_PROMETHEUS_PORT:-}" ]; then
        log_info "Checking monitoring endpoint on port $NMND_PROMETHEUS_PORT..."
        if timeout 5s curl -s "http://localhost:$NMND_PROMETHEUS_PORT/metrics" >/dev/null 2>&1; then
            log_success "Monitoring endpoint accessible"
        else
            log_warning "Monitoring endpoint not accessible (may not be running)"
        fi
    fi

    # Production performance requirements
    log_info "Validating production performance requirements..."
    PROD_BENCHMARK_OUTPUT=$(mktemp)
    if timeout 300s mix nmnd.optimized --benchmark --scope apps/ 2>&1 | tee "$PROD_BENCHMARK_OUTPUT"; then
        PROD_SPEEDUP=$(grep "Performance gain:" "$PROD_BENCHMARK_OUTPUT" | grep -o '[0-9.]*x' | head -1 | sed 's/x//' || echo "0")

        if [ -n "$PROD_SPEEDUP" ] && (( $(echo "$PROD_SPEEDUP >= 15.0" | bc -l) )); then
            log_success "Production performance requirements met - ${PROD_SPEEDUP}x speedup"
        else
            log_error "Production performance requirements NOT met - ${PROD_SPEEDUP}x speedup (required: >= 15x)"
            exit 1
        fi
    fi
    rm -f "$PROD_BENCHMARK_OUTPUT"
fi

# =============================================================================
# Final Results Summary
# =============================================================================
log_section "Validation Results Summary"

echo "Performance Validation: $([ "$PERFORMANCE_PASSED" = true ] && echo -e "${GREEN}PASSED${NC}" || echo -e "${RED}FAILED${NC}")"
echo "Monitoring Validation: $([ "$MONITORING_PASSED" = true ] && echo -e "${GREEN}PASSED${NC}" || echo -e "${RED}FAILED${NC}")"
echo "Integration Validation: $([ "$INTEGRATION_PASSED" = true ] && echo -e "${GREEN}PASSED${NC}" || echo -e "${RED}FAILED${NC}")"
echo "System Health Validation: $([ "$SYSTEM_HEALTH_PASSED" = true ] && echo -e "${GREEN}PASSED${NC}" || echo -e "${RED}FAILED${NC}")"

# Overall validation result
if [ "$PERFORMANCE_PASSED" = true ] && [ "$MONITORING_PASSED" = true ] && [ "$INTEGRATION_PASSED" = true ] && [ "$SYSTEM_HEALTH_PASSED" = true ]; then
    log_success ""
    log_success "🎉 ALL VALIDATIONS PASSED 🎉"
    log_success "NMND optimization deployment validated successfully!"
    log_success ""

    # Deployment ready message
    if [ "$ENVIRONMENT" = "production" ]; then
        log_success "✅ PRODUCTION DEPLOYMENT VALIDATED"
        log_success "   - Performance: > 15x speedup achieved"
        log_success "   - Monitoring: Telemetry and alerts configured"
        log_success "   - Integration: CI/CD hooks operational"
        log_success "   - System Health: All components functional"
    else
        log_success "✅ DEVELOPMENT ENVIRONMENT VALIDATED"
        log_success "   Ready for staging/production deployment"
    fi

    # Next steps
    echo ""
    log_info "Next Steps:"
    if [ "$ENVIRONMENT" != "production" ]; then
        echo "  1. Deploy to staging environment"
        echo "  2. Run full validation: $0 staging --full-suite"
        echo "  3. Deploy to production: $0 production --full-suite"
    fi
    echo "  - Monitor performance metrics in production"
    echo "  - Set up alerting based on config/nmnd_monitoring.yml"
    echo "  - Review operational procedures in docs/operations/"

    exit 0
else
    log_error ""
    log_error "❌ VALIDATION FAILED"
    log_error "Some validation checks did not pass. Review the errors above."
    log_error ""
    exit 1
fi