#!/bin/bash
# =============================================================================
# Enterprise Quality Gates Enforcement Script
# =============================================================================
#
# MISSION: Implement comprehensive quality validation with NMND doctrine
# AUTHORITY: SUPREME COMMAND | NO MERCY, NO DOUBTS
#
# Usage: ./enterprise-quality-gates.sh [mode] [detection_level]
# Modes: validate, enforce, analyze, report
# Detection levels: basic, comprehensive, full
#
# =============================================================================

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
ARTIFACTS_DIR="${PROJECT_ROOT}/.aiad/enterprise-quality"
REPORTS_DIR="${ARTIFACTS_DIR}/reports"
EVIDENCE_DIR="${ARTIFACTS_DIR}/evidence"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Quality thresholds
MIN_TEST_COVERAGE=100
MAX_COMPLEXITY_SCORE=10
MIN_CREDO_SCORE=95
MAX_DIALYZER_WARNINGS=0

log() {
    echo -e "${CYAN}[$(date +'%H:%M:%S')]${NC} $*"
}

error() {
    echo -e "${RED}❌ ERROR:${NC} $*" >&2
}

warning() {
    echo -e "${YELLOW}⚠️ WARNING:${NC} $*"
}

success() {
    echo -e "${GREEN}✅ SUCCESS:${NC} $*"
}

info() {
    echo -e "${BLUE}ℹ️ INFO:${NC} $*"
}

# =============================================================================
# Setup and Initialization
# =============================================================================

setup_environment() {
    log "Setting up enterprise quality validation environment..."

    # Create necessary directories
    mkdir -p "$ARTIFACTS_DIR" "$REPORTS_DIR" "$EVIDENCE_DIR"

    # Ensure we're in the project root
    cd "$PROJECT_ROOT"

    # Initialize quality metrics file
    cat > "$ARTIFACTS_DIR/quality_metrics.json" <<EOF
{
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "pipeline_id": "${CI_PIPELINE_ID:-local}",
    "commit_sha": "${CI_COMMIT_SHA:-$(git rev-parse HEAD 2>/dev/null || echo 'unknown')}",
    "mode": "${1:-validate}",
    "detection_level": "${2:-basic}",
    "quality_gates": {}
}
EOF

    success "Environment setup completed"
}

# =============================================================================
# NO MERCY, NO DOUBTS (NMND) Doctrine Enforcement
# =============================================================================

enforce_nmnd_doctrine() {
    log "🎯 Enforcing NO MERCY, NO DOUBTS doctrine..."

    local violations=0
    local nmnd_report="$REPORTS_DIR/nmnd_violations.json"

    # Initialize NMND report
    cat > "$nmnd_report" <<EOF
{
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "violations": [],
    "summary": {
        "total_violations": 0,
        "critical_violations": 0,
        "blocking": false
    }
}
EOF

    # Check for shortcuts and placeholders in lib/ code
    info "Scanning for shortcuts and placeholders..."

    local patterns=("TODO" "FIXME" "HACK" "XXX" "PLACEHOLDER" "STUB" "TEMP" "WORKAROUND")
    for pattern in "${patterns[@]}"; do
        local files
        if files=$(find lib/ -name "*.ex" -exec grep -l "$pattern" {} \; 2>/dev/null); then
            if [[ -n "$files" ]]; then
                while IFS= read -r file; do
                    local line_numbers
                    line_numbers=$(grep -n "$pattern" "$file" | cut -d: -f1)
                    error "NMND VIOLATION: $pattern found in $file (lines: $line_numbers)"

                    # Add to JSON report
                    jq --arg file "$file" --arg pattern "$pattern" --arg lines "$line_numbers" \
                       '.violations += [{
                           "type": "shortcut",
                           "severity": "critical",
                           "pattern": $pattern,
                           "file": $file,
                           "lines": $lines,
                           "blocking": true
                       }]' "$nmnd_report" > "$nmnd_report.tmp" && mv "$nmnd_report.tmp" "$nmnd_report"

                    ((violations++))
                done <<< "$files"
            fi
        fi
    done

    # Check for hardcoded values that should be configurable
    info "Scanning for hardcoded configuration values..."
    local hardcoded_patterns=(
        'localhost:[0-9]+'
        'password.*=.*"[^"]*"'
        'api_key.*=.*"[^"]*"'
        'secret.*=.*"[^"]*"'
    )

    for pattern in "${hardcoded_patterns[@]}"; do
        local matches
        if matches=$(find lib/ -name "*.ex" -exec grep -Hn -E "$pattern" {} \; 2>/dev/null); then
            if [[ -n "$matches" ]]; then
                while IFS= read -r match; do
                    local file="${match%%:*}"
                    local line_info="${match#*:}"
                    error "NMND VIOLATION: Hardcoded value in $file: $line_info"

                    jq --arg file "$file" --arg pattern "$pattern" --arg content "$line_info" \
                       '.violations += [{
                           "type": "hardcoded_value",
                           "severity": "high",
                           "pattern": $pattern,
                           "file": $file,
                           "content": $content,
                           "blocking": true
                       }]' "$nmnd_report" > "$nmnd_report.tmp" && mv "$nmnd_report.tmp" "$nmnd_report"

                    ((violations++))
                done <<< "$matches"
            fi
        fi
    done

    # Update violation summary
    jq --argjson total "$violations" --argjson blocking "$([ $violations -gt 0 ] && echo true || echo false)" \
       '.summary.total_violations = $total | .summary.critical_violations = $total | .summary.blocking = $blocking' \
       "$nmnd_report" > "$nmnd_report.tmp" && mv "$nmnd_report.tmp" "$nmnd_report"

    # Update quality metrics
    jq --argjson violations "$violations" \
       '.quality_gates.nmnd_doctrine = {
           "violations": $violations,
           "status": (if $violations == 0 then "PASSED" else "FAILED" end),
           "blocking": (if $violations > 0 then true else false end)
       }' "$ARTIFACTS_DIR/quality_metrics.json" > "$ARTIFACTS_DIR/quality_metrics.json.tmp" && \
       mv "$ARTIFACTS_DIR/quality_metrics.json.tmp" "$ARTIFACTS_DIR/quality_metrics.json"

    if [[ $violations -eq 0 ]]; then
        success "NMND doctrine enforcement: PASSED (0 violations)"
    else
        error "NMND doctrine enforcement: FAILED ($violations violations)"
        return 1
    fi
}

# =============================================================================
# Test Coverage Validation
# =============================================================================

validate_test_coverage() {
    log "🧪 Validating comprehensive test coverage..."

    local coverage_report="$REPORTS_DIR/test_coverage.json"

    # Run tests with coverage
    info "Running comprehensive test suite with coverage analysis..."

    if ! MIX_ENV=test mix test --cover --export-coverage default --warnings-as-errors 2>&1 | tee "$REPORTS_DIR/test_output.log"; then
        error "Test suite failed - blocking deployment"
        return 1
    fi

    # Extract coverage percentage
    local coverage_percentage
    if coverage_percentage=$(mix test.coverage --threshold 0 2>/dev/null | grep -oE '[0-9]+\.[0-9]+%' | head -1 | sed 's/%//'); then
        info "Test coverage: $coverage_percentage%"
    else
        coverage_percentage="0"
        warning "Could not determine test coverage percentage"
    fi

    # Create coverage report
    cat > "$coverage_report" <<EOF
{
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "coverage_percentage": $coverage_percentage,
    "threshold": $MIN_TEST_COVERAGE,
    "status": "$([ "$(echo "$coverage_percentage >= $MIN_TEST_COVERAGE" | bc -l 2>/dev/null || echo 0)" -eq 1 ] && echo "PASSED" || echo "FAILED")",
    "blocking": $([ "$(echo "$coverage_percentage < $MIN_TEST_COVERAGE" | bc -l 2>/dev/null || echo 1)" -eq 1 ] && echo "true" || echo "false")
}
EOF

    # Update quality metrics
    jq --argjson coverage "$coverage_percentage" --argjson threshold "$MIN_TEST_COVERAGE" \
       '.quality_gates.test_coverage = {
           "percentage": $coverage,
           "threshold": $threshold,
           "status": (if $coverage >= $threshold then "PASSED" else "FAILED" end),
           "blocking": (if $coverage < $threshold then true else false end)
       }' "$ARTIFACTS_DIR/quality_metrics.json" > "$ARTIFACTS_DIR/quality_metrics.json.tmp" && \
       mv "$ARTIFACTS_DIR/quality_metrics.json.tmp" "$ARTIFACTS_DIR/quality_metrics.json"

    if [ "$(echo "$coverage_percentage >= $MIN_TEST_COVERAGE" | bc -l 2>/dev/null || echo 0)" -eq 1 ]; then
        success "Test coverage validation: PASSED ($coverage_percentage% >= $MIN_TEST_COVERAGE%)"
    else
        error "Test coverage validation: FAILED ($coverage_percentage% < $MIN_TEST_COVERAGE%)"
        return 1
    fi
}

# =============================================================================
# Code Quality Analysis
# =============================================================================

analyze_code_quality() {
    log "📊 Analyzing code quality with Credo..."

    local credo_report="$REPORTS_DIR/credo_analysis.json"

    # Run Credo analysis
    info "Running Credo static code analysis..."

    if mix credo --strict --all --format json > "$credo_report" 2>&1; then
        local credo_score
        credo_score=$(jq -r '.summary.score // 0' "$credo_report" 2>/dev/null || echo "0")

        if [[ "$credo_score" =~ ^[0-9]+$ ]] && [ "$credo_score" -ge "$MIN_CREDO_SCORE" ]; then
            success "Credo analysis: PASSED (score: $credo_score)"
            local credo_status="PASSED"
            local credo_blocking="false"
        else
            error "Credo analysis: FAILED (score: $credo_score < $MIN_CREDO_SCORE)"
            local credo_status="FAILED"
            local credo_blocking="true"
        fi
    else
        error "Credo analysis failed to run"
        local credo_score="0"
        local credo_status="FAILED"
        local credo_blocking="true"
    fi

    # Update quality metrics
    jq --argjson score "$credo_score" --argjson threshold "$MIN_CREDO_SCORE" --arg status "$credo_status" --argjson blocking "$credo_blocking" \
       '.quality_gates.code_quality = {
           "score": $score,
           "threshold": $threshold,
           "status": $status,
           "blocking": $blocking
       }' "$ARTIFACTS_DIR/quality_metrics.json" > "$ARTIFACTS_DIR/quality_metrics.json.tmp" && \
       mv "$ARTIFACTS_DIR/quality_metrics.json.tmp" "$ARTIFACTS_DIR/quality_metrics.json"

    [[ "$credo_status" == "PASSED" ]]
}

# =============================================================================
# Security Analysis
# =============================================================================

perform_security_analysis() {
    log "🔒 Performing comprehensive security analysis..."

    local security_report="$REPORTS_DIR/security_analysis.json"
    local vulnerabilities=0

    # Initialize security report
    cat > "$security_report" <<EOF
{
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "scans": {
        "dependency_audit": {},
        "sobelow_analysis": {},
        "secret_detection": {}
    },
    "summary": {
        "total_vulnerabilities": 0,
        "critical_vulnerabilities": 0,
        "status": "UNKNOWN",
        "blocking": false
    }
}
EOF

    # Dependency vulnerability audit
    info "Running dependency vulnerability audit..."
    if mix deps.audit --format json > "$REPORTS_DIR/deps_audit.json" 2>&1; then
        local high_vulns
        high_vulns=$(jq '[.advisories[] | select(.severity == "high" or .severity == "critical")] | length' "$REPORTS_DIR/deps_audit.json" 2>/dev/null || echo "0")
        vulnerabilities=$((vulnerabilities + high_vulns))

        jq --argjson vulns "$high_vulns" '.scans.dependency_audit = {"vulnerabilities": $vulns, "status": (if $vulns == 0 then "CLEAN" else "VULNERABLE")}' \
           "$security_report" > "$security_report.tmp" && mv "$security_report.tmp" "$security_report"

        if [ "$high_vulns" -eq 0 ]; then
            success "Dependency audit: CLEAN"
        else
            error "Dependency audit: $high_vulns high/critical vulnerabilities found"
        fi
    else
        warning "Dependency audit failed to run"
        jq '.scans.dependency_audit = {"status": "ERROR", "message": "Audit failed to run"}' \
           "$security_report" > "$security_report.tmp" && mv "$security_report.tmp" "$security_report"
    fi

    # Sobelow security analysis (if available)
    info "Running Sobelow Phoenix security analysis..."
    if command -v mix sobelow >/dev/null 2>&1; then
        if mix sobelow --exit Low --format json > "$REPORTS_DIR/sobelow.json" 2>&1; then
            local sobelow_vulns
            sobelow_vulns=$(jq '[.vulnerabilities[] | select(.severity == "High" or .severity == "Medium")] | length' "$REPORTS_DIR/sobelow.json" 2>/dev/null || echo "0")
            vulnerabilities=$((vulnerabilities + sobelow_vulns))

            jq --argjson vulns "$sobelow_vulns" '.scans.sobelow_analysis = {"vulnerabilities": $vulns, "status": (if $vulns == 0 then "CLEAN" else "VULNERABLE")}' \
               "$security_report" > "$security_report.tmp" && mv "$security_report.tmp" "$security_report"

            if [ "$sobelow_vulns" -eq 0 ]; then
                success "Sobelow analysis: CLEAN"
            else
                error "Sobelow analysis: $sobelow_vulns vulnerabilities found"
            fi
        fi
    else
        info "Sobelow not available, skipping Phoenix security analysis"
    fi

    # Secret detection
    info "Running secret detection scan..."
    local secrets=0
    local secret_patterns=(
        'password\s*=\s*["'"'"'][^"'"'"']{8,}["'"'"']'
        'api_key\s*=\s*["'"'"'][^"'"'"']{8,}["'"'"']'
        'secret\s*=\s*["'"'"'][^"'"'"']{8,}["'"'"']'
        'token\s*=\s*["'"'"'][^"'"'"']{8,}["'"'"']'
    )

    for pattern in "${secret_patterns[@]}"; do
        if grep -r -E "$pattern" lib/ --exclude-dir=.git >/dev/null 2>&1; then
            ((secrets++))
            error "Secret pattern detected: $pattern"
        fi
    done

    jq --argjson secrets "$secrets" '.scans.secret_detection = {"secrets": $secrets, "status": (if $secrets == 0 then "CLEAN" else "COMPROMISED")}' \
       "$security_report" > "$security_report.tmp" && mv "$security_report.tmp" "$security_report"

    vulnerabilities=$((vulnerabilities + secrets))

    # Update security summary
    jq --argjson total "$vulnerabilities" --argjson blocking "$([ $vulnerabilities -gt 0 ] && echo true || echo false)" \
       '.summary.total_vulnerabilities = $total |
        .summary.critical_vulnerabilities = $total |
        .summary.status = (if $total == 0 then "SECURE" else "VULNERABLE") |
        .summary.blocking = $blocking' \
       "$security_report" > "$security_report.tmp" && mv "$security_report.tmp" "$security_report"

    # Update quality metrics
    jq --argjson vulns "$vulnerabilities" \
       '.quality_gates.security = {
           "vulnerabilities": $vulns,
           "status": (if $vulns == 0 then "PASSED" else "FAILED" end),
           "blocking": (if $vulns > 0 then true else false end)
       }' "$ARTIFACTS_DIR/quality_metrics.json" > "$ARTIFACTS_DIR/quality_metrics.json.tmp" && \
       mv "$ARTIFACTS_DIR/quality_metrics.json.tmp" "$ARTIFACTS_DIR/quality_metrics.json"

    if [ $vulnerabilities -eq 0 ]; then
        success "Security analysis: PASSED (0 vulnerabilities)"
    else
        error "Security analysis: FAILED ($vulnerabilities vulnerabilities)"
        return 1
    fi
}

# =============================================================================
# Performance Validation
# =============================================================================

validate_performance() {
    log "⚡ Validating performance benchmarks..."

    local performance_report="$REPORTS_DIR/performance_validation.json"

    # Initialize performance report
    cat > "$performance_report" <<EOF
{
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "benchmarks": {
        "compile_time": {},
        "memory_usage": {},
        "type_checking": {}
    },
    "summary": {
        "status": "UNKNOWN",
        "blocking": false
    }
}
EOF

    # Compilation time benchmark
    info "Measuring compilation performance..."
    local compile_start compile_end compile_time
    compile_start=$(date +%s)
    if mix compile --force >/dev/null 2>&1; then
        compile_end=$(date +%s)
        compile_time=$((compile_end - compile_start))

        jq --argjson time "$compile_time" \
           '.benchmarks.compile_time = {
               "duration_seconds": $time,
               "threshold": 300,
               "status": (if $time <= 300 then "PASSED" else "WARNING")
           }' "$performance_report" > "$performance_report.tmp" && mv "$performance_report.tmp" "$performance_report"

        if [ $compile_time -le 300 ]; then
            success "Compilation performance: PASSED (${compile_time}s <= 300s)"
        else
            warning "Compilation performance: SLOW (${compile_time}s > 300s)"
        fi
    else
        error "Compilation failed during performance test"
        return 1
    fi

    # Type checking performance (Dialyzer)
    if [ -f "priv/plts/dialyzer.plt" ]; then
        info "Measuring type checking performance..."
        local dialyzer_start dialyzer_end dialyzer_time
        dialyzer_start=$(date +%s)
        if mix dialyzer --quiet >/dev/null 2>&1; then
            dialyzer_end=$(date +%s)
            dialyzer_time=$((dialyzer_end - dialyzer_start))

            jq --argjson time "$dialyzer_time" \
               '.benchmarks.type_checking = {
                   "duration_seconds": $time,
                   "threshold": 600,
                   "status": (if $time <= 600 then "PASSED" else "WARNING")
               }' "$performance_report" > "$performance_report.tmp" && mv "$performance_report.tmp" "$performance_report"

            if [ $dialyzer_time -le 600 ]; then
                success "Type checking performance: PASSED (${dialyzer_time}s <= 600s)"
            else
                warning "Type checking performance: SLOW (${dialyzer_time}s > 600s)"
            fi
        fi
    else
        info "Dialyzer PLT not found, skipping type checking performance test"
    fi

    # Update quality metrics with overall performance status
    jq '.quality_gates.performance = {
           "compile_time": .benchmarks.compile_time.duration_seconds,
           "status": "PASSED",
           "blocking": false
       }' "$performance_report" | \
    jq -s '.[0] as $perf | .[1] | .quality_gates.performance = $perf.quality_gates.performance' \
       - "$ARTIFACTS_DIR/quality_metrics.json" > "$ARTIFACTS_DIR/quality_metrics.json.tmp" && \
       mv "$ARTIFACTS_DIR/quality_metrics.json.tmp" "$ARTIFACTS_DIR/quality_metrics.json"

    success "Performance validation completed"
}

# =============================================================================
# Final Quality Report Generation
# =============================================================================

generate_quality_report() {
    log "📋 Generating comprehensive quality report..."

    local final_report="$ARTIFACTS_DIR/enterprise_quality_report.json"
    local summary_report="$ARTIFACTS_DIR/quality_summary.md"

    # Aggregate all quality data
    local nmnd_status test_coverage_status security_status code_quality_status
    nmnd_status=$(jq -r '.quality_gates.nmnd_doctrine.status // "UNKNOWN"' "$ARTIFACTS_DIR/quality_metrics.json")
    test_coverage_status=$(jq -r '.quality_gates.test_coverage.status // "UNKNOWN"' "$ARTIFACTS_DIR/quality_metrics.json")
    security_status=$(jq -r '.quality_gates.security.status // "UNKNOWN"' "$ARTIFACTS_DIR/quality_metrics.json")
    code_quality_status=$(jq -r '.quality_gates.code_quality.status // "UNKNOWN"' "$ARTIFACTS_DIR/quality_metrics.json")

    local overall_status="PASSED"
    local blocking_gates=0

    # Check for blocking failures
    if [[ "$nmnd_status" == "FAILED" || "$test_coverage_status" == "FAILED" || "$security_status" == "FAILED" || "$code_quality_status" == "FAILED" ]]; then
        overall_status="FAILED"

        [[ "$nmnd_status" == "FAILED" ]] && ((blocking_gates++))
        [[ "$test_coverage_status" == "FAILED" ]] && ((blocking_gates++))
        [[ "$security_status" == "FAILED" ]] && ((blocking_gates++))
        [[ "$code_quality_status" == "FAILED" ]] && ((blocking_gates++))
    fi

    # Create comprehensive final report
    jq --arg overall_status "$overall_status" --argjson blocking_gates "$blocking_gates" \
       '. + {
           "overall_status": $overall_status,
           "blocking_gates": $blocking_gates,
           "deployment_approved": ($overall_status == "PASSED"),
           "report_generated": (now | strftime("%Y-%m-%dT%H:%M:%SZ"))
       }' "$ARTIFACTS_DIR/quality_metrics.json" > "$final_report"

    # Generate markdown summary
    cat > "$summary_report" <<EOF
# Enterprise Quality Gates Report

**Generated**: $(date -u +%Y-%m-%dT%H:%M:%SZ)
**Pipeline**: ${CI_PIPELINE_ID:-local}
**Commit**: ${CI_COMMIT_SHA:-$(git rev-parse HEAD 2>/dev/null | head -c 8 || echo 'unknown')}

## Overall Status: **$overall_status**

### Quality Gates Summary

| Gate | Status | Details |
|------|--------|---------|
| NMND Doctrine | $nmnd_status | $(jq -r '.quality_gates.nmnd_doctrine.violations // "N/A"' "$ARTIFACTS_DIR/quality_metrics.json") violations |
| Test Coverage | $test_coverage_status | $(jq -r '.quality_gates.test_coverage.percentage // "N/A"' "$ARTIFACTS_DIR/quality_metrics.json")% coverage |
| Security | $security_status | $(jq -r '.quality_gates.security.vulnerabilities // "N/A"' "$ARTIFACTS_DIR/quality_metrics.json") vulnerabilities |
| Code Quality | $code_quality_status | Credo score $(jq -r '.quality_gates.code_quality.score // "N/A"' "$ARTIFACTS_DIR/quality_metrics.json") |

### Deployment Decision

EOF

    if [[ "$overall_status" == "PASSED" ]]; then
        echo "✅ **DEPLOYMENT APPROVED** - All quality gates passed" >> "$summary_report"
        echo "" >> "$summary_report"
        echo "The code meets all enterprise quality standards and is ready for deployment." >> "$summary_report"
    else
        echo "❌ **DEPLOYMENT BLOCKED** - $blocking_gates quality gate(s) failed" >> "$summary_report"
        echo "" >> "$summary_report"
        echo "The following issues must be resolved before deployment:" >> "$summary_report"
        echo "" >> "$summary_report"

        [[ "$nmnd_status" == "FAILED" ]] && echo "- NMND Doctrine violations must be fixed" >> "$summary_report"
        [[ "$test_coverage_status" == "FAILED" ]] && echo "- Test coverage must reach 100%" >> "$summary_report"
        [[ "$security_status" == "FAILED" ]] && echo "- Security vulnerabilities must be addressed" >> "$summary_report"
        [[ "$code_quality_status" == "FAILED" ]] && echo "- Code quality issues must be resolved" >> "$summary_report"
    fi

    info "Quality report generated: $final_report"
    info "Summary available: $summary_report"

    # Output final status
    if [[ "$overall_status" == "PASSED" ]]; then
        success "🎉 Enterprise Quality Validation: ALL GATES PASSED"
        return 0
    else
        error "💥 Enterprise Quality Validation: $blocking_gates GATES FAILED"
        return 1
    fi
}

# =============================================================================
# Main Execution
# =============================================================================

main() {
    local mode="${1:-validate}"
    local detection_level="${2:-basic}"

    case "$mode" in
        "validate")
            setup_environment "$mode" "$detection_level"
            enforce_nmnd_doctrine || return 1
            validate_test_coverage || return 1
            analyze_code_quality || return 1
            perform_security_analysis || return 1
            validate_performance || return 1
            generate_quality_report || return 1
            ;;
        "enforce")
            setup_environment "$mode" "$detection_level"
            enforce_nmnd_doctrine || return 1
            validate_test_coverage || return 1
            perform_security_analysis || return 1
            generate_quality_report || return 1
            ;;
        "analyze")
            setup_environment "$mode" "$detection_level"
            analyze_code_quality || return 1
            validate_performance || return 1
            generate_quality_report || return 1
            ;;
        "report")
            setup_environment "$mode" "$detection_level"
            generate_quality_report || return 1
            ;;
        *)
            error "Unknown mode: $mode"
            echo "Usage: $0 [validate|enforce|analyze|report] [basic|comprehensive|full]"
            return 1
            ;;
    esac

    success "Enterprise quality validation completed successfully"
}

# Execute main function with all arguments
main "$@"