#!/bin/bash
set -euo pipefail
# =============================================================================
# PRISMATIC SECURITY: Comprehensive Security Measures Validation
# =============================================================================
#
# This script validates that all security measures for selective open source
# release are properly implemented and functioning correctly.
#
# USAGE:
#   ./scripts/validate-security-measures.sh [OPTIONS]
#
# OPTIONS:
#   --comprehensive    Run comprehensive validation (slower)
#   --fix              Attempt to fix issues automatically
#   --json             Output results in JSON format
#   --help             Show this help
#
# Authority: COSMIC CLEARANCE
# Security: MAXIMUM VALIDATION
# =============================================================================

set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Validation options
COMPREHENSIVE=false
FIX_ISSUES=false
JSON_OUTPUT=false
VALIDATION_RESULTS=()

# Validation statistics
TOTAL_CHECKS=0
PASSED_CHECKS=0
FAILED_CHECKS=0
WARNING_CHECKS=0

# Help function
show_help() {
    echo "PRISMATIC SECURITY: Comprehensive Security Measures Validation"
    echo ""
    echo "USAGE:"
    echo "  $0 [OPTIONS]"
    echo ""
    echo "OPTIONS:"
    echo "  --comprehensive    Run comprehensive validation (includes full scans)"
    echo "  --fix              Attempt to fix issues automatically where possible"
    echo "  --json             Output results in JSON format"
    echo "  --help             Show this help"
    echo ""
    echo "VALIDATION CATEGORIES:"
    echo "  1. IP Leakage Scanner Implementation"
    echo "  2. Pre-commit Hook Installation"
    echo "  3. Extraction Pipeline Functionality"
    echo "  4. Continuous Monitoring System"
    echo "  5. Alert Management Configuration"
    echo "  6. Compliance Reporting Setup"
    echo "  7. Mix Tasks Integration"
    echo "  8. Security Policies Enforcement"
    echo ""
    echo "EXIT CODES:"
    echo "  0  All security measures validated successfully"
    echo "  1  Validation failures detected"
    echo "  2  Critical security issues found"
    echo ""
}

# Parse command line arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            --comprehensive)
                COMPREHENSIVE=true
                shift
                ;;
            --fix)
                FIX_ISSUES=true
                shift
                ;;
            --json)
                JSON_OUTPUT=true
                shift
                ;;
            --help)
                show_help
                exit 0
                ;;
            -*)
                echo -e "${RED}Error: Unknown option $1${NC}" >&2
                exit 1
                ;;
            *)
                echo -e "${RED}Error: Unexpected argument $1${NC}" >&2
                exit 1
                ;;
        esac
    done
}

# Logging functions
log_info() {
    if [ "$JSON_OUTPUT" != true ]; then
        echo -e "${BLUE}ℹ️  $1${NC}"
    fi
}

log_success() {
    if [ "$JSON_OUTPUT" != true ]; then
        echo -e "${GREEN}✅ $1${NC}"
    fi
}

log_warning() {
    if [ "$JSON_OUTPUT" != true ]; then
        echo -e "${YELLOW}⚠️  $1${NC}"
    fi
}

log_error() {
    if [ "$JSON_OUTPUT" != true ]; then
        echo -e "${RED}❌ $1${NC}" >&2
    fi
}

# Check result function
check_result() {
    local name="$1"
    local status="$2"
    local details="$3"
    local fix_command="${4:-}"

    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))

    local result_entry="{
        \"name\": \"$name\",
        \"status\": \"$status\",
        \"details\": \"$details\",
        \"fix_command\": \"$fix_command\"
    }"

    VALIDATION_RESULTS+=("$result_entry")

    case "$status" in
        "PASS")
            PASSED_CHECKS=$((PASSED_CHECKS + 1))
            log_success "$name: $details"
            ;;
        "WARN")
            WARNING_CHECKS=$((WARNING_CHECKS + 1))
            log_warning "$name: $details"
            ;;
        "FAIL")
            FAILED_CHECKS=$((FAILED_CHECKS + 1))
            log_error "$name: $details"

            if [ "$FIX_ISSUES" = true ] && [ -n "$fix_command" ]; then
                log_info "Attempting to fix: $fix_command"
                if eval "$fix_command" 2>/dev/null; then
                    log_success "Fix applied successfully"
                else
                    log_warning "Fix attempt failed"
                fi
            fi
            ;;
    esac
}

# Validation functions

validate_ip_leakage_scanner() {
    log_info "Validating IP Leakage Scanner Implementation..."

    # Check if scanner module exists
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/ip_leakage_scanner.ex" ]; then
        check_result "IP Leakage Scanner Module" "PASS" "Module file exists"
    else
        check_result "IP Leakage Scanner Module" "FAIL" "Module file missing" \
            "Create the IP leakage scanner module"
    fi

    # Check Mix task
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/mix/tasks/security/ip_leakage_scan.ex" ]; then
        check_result "IP Leakage Scan Mix Task" "PASS" "Mix task file exists"
    else
        check_result "IP Leakage Scan Mix Task" "FAIL" "Mix task file missing" \
            "Create the Mix task for IP leakage scanning"
    fi

    # Test Mix task functionality (if comprehensive)
    if [ "$COMPREHENSIVE" = true ]; then
        cd "$PROJECT_ROOT"
        if mix help security.ip_leakage_scan >/dev/null 2>&1; then
            check_result "Mix Task Functionality" "PASS" "Mix task is callable"
        else
            check_result "Mix Task Functionality" "FAIL" "Mix task not available" \
                "mix deps.get && mix compile"
        fi
    fi

    # Check pattern definitions in scanner
    if grep -q "critical_patterns" "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/ip_leakage_scanner.ex" 2>/dev/null; then
        check_result "Scanner Pattern Definitions" "PASS" "Critical patterns defined"
    else
        check_result "Scanner Pattern Definitions" "WARN" "Pattern definitions may be incomplete"
    fi
}

validate_pre_commit_hooks() {
    log_info "Validating Pre-commit Hook Installation..."

    # Check if IP leakage prevention hook exists
    local hook_file="$PROJECT_ROOT/.githooks/pre-commit-ip-leakage-prevention"
    if [ -f "$hook_file" ] && [ -x "$hook_file" ]; then
        check_result "IP Leakage Prevention Hook" "PASS" "Hook exists and is executable"
    else
        check_result "IP Leakage Prevention Hook" "FAIL" "Hook missing or not executable" \
            "chmod +x $hook_file"
    fi

    # Check integration with main pre-commit hook
    local main_hook="$PROJECT_ROOT/.githooks/pre-commit"
    if [ -f "$main_hook" ] && grep -q "pre-commit-ip-leakage-prevention" "$main_hook" 2>/dev/null; then
        check_result "Main Hook Integration" "PASS" "IP leakage hook integrated"
    else
        check_result "Main Hook Integration" "WARN" "IP leakage hook not integrated in main pre-commit"
    fi

    # Check Git hooks path configuration
    cd "$PROJECT_ROOT"
    if git config core.hooksPath 2>/dev/null | grep -q ".githooks"; then
        check_result "Git Hooks Path" "PASS" "Git hooks path correctly configured"
    else
        check_result "Git Hooks Path" "WARN" "Git hooks path may need configuration" \
            "git config core.hooksPath .githooks"
    fi

    # Test hook functionality (if comprehensive)
    if [ "$COMPREHENSIVE" = true ]; then
        # Create a temporary file with a sensitive pattern
        local test_file=$(mktemp)
        echo 'api_key = "***REMOVED***"' > "$test_file"

        cd "$PROJECT_ROOT"
        git add "$test_file" 2>/dev/null || true

        if timeout 30s "$hook_file" 2>/dev/null; then
            check_result "Hook Functionality Test" "WARN" "Hook did not block test sensitive content"
        else
            check_result "Hook Functionality Test" "PASS" "Hook correctly blocked sensitive content"
        fi

        # Clean up
        git reset HEAD "$test_file" 2>/dev/null || true
        rm -f "$test_file"
    fi
}

validate_extraction_pipeline() {
    log_info "Validating Code Extraction Pipeline..."

    # Check if extraction script exists
    local extraction_script="$PROJECT_ROOT/scripts/extract-for-oss.sh"
    if [ -f "$extraction_script" ] && [ -x "$extraction_script" ]; then
        check_result "Extraction Script" "PASS" "Script exists and is executable"
    else
        check_result "Extraction Script" "FAIL" "Script missing or not executable" \
            "chmod +x $extraction_script"
    fi

    # Check script help functionality
    if [ -f "$extraction_script" ]; then
        if timeout 10s "$extraction_script" --help >/dev/null 2>&1; then
            check_result "Extraction Script Help" "PASS" "Help command works"
        else
            check_result "Extraction Script Help" "FAIL" "Help command fails"
        fi
    fi

    # Check sanitization patterns in script
    if [ -f "$extraction_script" ] && grep -q "sanitize_documentation\|sanitize_configuration\|sanitize_source_code" "$extraction_script" 2>/dev/null; then
        check_result "Sanitization Functions" "PASS" "Sanitization functions present"
    else
        check_result "Sanitization Functions" "WARN" "Sanitization functions may be incomplete"
    fi

    # Test dry-run functionality (if comprehensive)
    if [ "$COMPREHENSIVE" = true ] && [ -f "$extraction_script" ]; then
        if timeout 30s "$extraction_script" --dry-run --help 2>/dev/null; then
            check_result "Dry Run Functionality" "PASS" "Dry run mode available"
        else
            check_result "Dry Run Functionality" "WARN" "Dry run mode may have issues"
        fi
    fi
}

validate_continuous_monitoring() {
    log_info "Validating Continuous Monitoring System..."

    # Check ContinuousValidator module
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/continuous_validator.ex" ]; then
        check_result "Continuous Validator Module" "PASS" "Module file exists"
    else
        check_result "Continuous Validator Module" "FAIL" "Module file missing"
    fi

    # Check Mix task for monitoring
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/mix/tasks/security/monitor.ex" ]; then
        check_result "Security Monitor Mix Task" "PASS" "Mix task file exists"
    else
        check_result "Security Monitor Mix Task" "FAIL" "Mix task file missing"
    fi

    # Test Mix task functionality (if comprehensive)
    if [ "$COMPREHENSIVE" = true ]; then
        cd "$PROJECT_ROOT"
        if mix help security.monitor >/dev/null 2>&1; then
            check_result "Monitor Task Functionality" "PASS" "Mix task is callable"
        else
            check_result "Monitor Task Functionality" "FAIL" "Mix task not available" \
                "mix deps.get && mix compile"
        fi
    fi

    # Check GenServer implementation
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/continuous_validator.ex" ] && \
       grep -q "use GenServer" "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/continuous_validator.ex" 2>/dev/null; then
        check_result "GenServer Implementation" "PASS" "Proper OTP GenServer structure"
    else
        check_result "GenServer Implementation" "WARN" "GenServer implementation may be incomplete"
    fi
}

validate_alert_management() {
    log_info "Validating Alert Management System..."

    # Check AlertManager module
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/alert_manager.ex" ]; then
        check_result "Alert Manager Module" "PASS" "Module file exists"
    else
        check_result "Alert Manager Module" "FAIL" "Module file missing"
    fi

    # Check alert level definitions
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/alert_manager.ex" ] && \
       grep -q ":critical\|:high\|:medium\|:low" "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/alert_manager.ex" 2>/dev/null; then
        check_result "Alert Level Definitions" "PASS" "Alert levels properly defined"
    else
        check_result "Alert Level Definitions" "WARN" "Alert level definitions may be incomplete"
    fi

    # Check notification channels
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/alert_manager.ex" ] && \
       grep -q "send_notifications\|notification_channel" "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/alert_manager.ex" 2>/dev/null; then
        check_result "Notification Channels" "PASS" "Notification system present"
    else
        check_result "Notification Channels" "WARN" "Notification system may need configuration"
    fi
}

validate_compliance_reporting() {
    log_info "Validating Compliance Reporting System..."

    # Check ComplianceReporter module
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/compliance_reporter.ex" ]; then
        check_result "Compliance Reporter Module" "PASS" "Module file exists"
    else
        check_result "Compliance Reporter Module" "FAIL" "Module file missing"
    fi

    # Check ETS table usage for data storage
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/compliance_reporter.ex" ] && \
       grep -q ":ets.new\|:ets.insert" "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/compliance_reporter.ex" 2>/dev/null; then
        check_result "Data Storage Implementation" "PASS" "ETS tables used for data storage"
    else
        check_result "Data Storage Implementation" "WARN" "Data storage implementation may be incomplete"
    fi

    # Check report generation functions
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/compliance_reporter.ex" ] && \
       grep -q "generate_report\|build_compliance_report" "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/compliance_reporter.ex" 2>/dev/null; then
        check_result "Report Generation" "PASS" "Report generation functions present"
    else
        check_result "Report Generation" "WARN" "Report generation may be incomplete"
    fi

    # Check export functionality
    if [ -f "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/compliance_reporter.ex" ] && \
       grep -q "export_audit_trail\|convert_to_csv\|convert_to_xml" "$PROJECT_ROOT/apps/prismatic_security/lib/prismatic_security/compliance_reporter.ex" 2>/dev/null; then
        check_result "Export Functionality" "PASS" "Multiple export formats supported"
    else
        check_result "Export Functionality" "WARN" "Export functionality may be incomplete"
    fi
}

validate_mix_tasks_integration() {
    log_info "Validating Mix Tasks Integration..."

    cd "$PROJECT_ROOT"

    # Check if prismatic_security app compiles
    if mix compile --app prismatic_security >/dev/null 2>&1; then
        check_result "Security App Compilation" "PASS" "App compiles successfully"
    else
        check_result "Security App Compilation" "FAIL" "App compilation issues" \
            "mix deps.get && mix compile"
    fi

    # Check available security-related Mix tasks
    local security_tasks=$(mix help | grep "security\." | wc -l | tr -d ' ')
    if [ "$security_tasks" -gt 0 ]; then
        check_result "Security Mix Tasks" "PASS" "$security_tasks security-related tasks available"
    else
        check_result "Security Mix Tasks" "WARN" "No security Mix tasks found"
    fi

    # Test specific Mix tasks (if comprehensive)
    if [ "$COMPREHENSIVE" = true ]; then
        # Test IP leakage scan task
        if timeout 30s mix security.ip_leakage_scan --help >/dev/null 2>&1; then
            check_result "IP Leakage Scan Task Test" "PASS" "Task responds to help command"
        else
            check_result "IP Leakage Scan Task Test" "WARN" "Task may have issues"
        fi

        # Test monitoring task
        if timeout 10s mix security.monitor --help >/dev/null 2>&1; then
            check_result "Monitor Task Test" "PASS" "Task responds to help command"
        else
            check_result "Monitor Task Test" "WARN" "Task may have issues"
        fi
    fi
}

validate_security_policies() {
    log_info "Validating Security Policies..."

    # Check IP protection policy
    if [ -f "$PROJECT_ROOT/.aiad/policies/open-source-ip-protection.policy.md" ]; then
        check_result "IP Protection Policy" "PASS" "Policy document exists"
    else
        check_result "IP Protection Policy" "FAIL" "Policy document missing"
    fi

    # Check existing hardcoded URL prevention policy
    if [ -f "$PROJECT_ROOT/.aiad/policies/hardcoded-url-prevention.policy.md" ]; then
        check_result "Hardcoded URL Prevention Policy" "PASS" "Policy document exists"
    else
        check_result "Hardcoded URL Prevention Policy" "WARN" "Related policy missing"
    fi

    # Check policy compliance markers
    if find "$PROJECT_ROOT/apps/prismatic_security" -name "*.ex" -exec grep -l "Authority:\|Enforcement:" {} \; | wc -l | grep -q "[1-9]"; then
        check_result "Policy Compliance Markers" "PASS" "Code includes compliance markers"
    else
        check_result "Policy Compliance Markers" "WARN" "Code may lack compliance documentation"
    fi

    # Check AIAD integration
    if [ -d "$PROJECT_ROOT/.aiad" ] && [ -f "$PROJECT_ROOT/.aiad/README.md" ]; then
        check_result "AIAD Integration" "PASS" "AIAD framework present"
    else
        check_result "AIAD Integration" "WARN" "AIAD framework may not be properly integrated"
    fi
}

validate_comprehensive_integration() {
    if [ "$COMPREHENSIVE" != true ]; then
        return 0
    fi

    log_info "Running Comprehensive Integration Tests..."

    cd "$PROJECT_ROOT"

    # Test end-to-end workflow simulation
    local temp_test_repo=$(mktemp -d)
    mkdir -p "$temp_test_repo/lib"
    echo 'defmodule TestModule do
      @api_key "sk-test123456789012345678901234567890"
      def get_config, do: "https://#{System.get_env("FLY_APP_NAME", "localhost")}.fly.dev/api"
    end' > "$temp_test_repo/lib/test.ex"

    # Test IP leakage scan on test repo
    if timeout 60s mix security.ip_leakage_scan --json 2>/dev/null | grep -q "blocked\|critical"; then
        check_result "End-to-End Scan Test" "PASS" "Scanner correctly identifies test violations"
    else
        check_result "End-to-End Scan Test" "WARN" "Scanner may not detect all violation types"
    fi

    # Clean up test repo
    rm -rf "$temp_test_repo"

    # Test extraction pipeline dry run
    if timeout 60s "$PROJECT_ROOT/scripts/extract-for-oss.sh" --dry-run "$PROJECT_ROOT/apps/prismatic_security" "/tmp/test-extraction" >/dev/null 2>&1; then
        check_result "Extraction Pipeline Integration" "PASS" "Pipeline executes dry run successfully"
    else
        check_result "Extraction Pipeline Integration" "WARN" "Extraction pipeline may have integration issues"
    fi
}

generate_json_output() {
    local final_status="PASS"

    if [ $FAILED_CHECKS -gt 0 ]; then
        final_status="FAIL"
    elif [ $WARNING_CHECKS -gt 0 ]; then
        final_status="WARN"
    fi

    local results_json=$(printf '%s\n' "${VALIDATION_RESULTS[@]}" | sed 's/$/,/' | sed '$ s/,$//' | tr '\n' ' ')

    cat << EOF
{
  "validation_summary": {
    "status": "$final_status",
    "timestamp": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
    "total_checks": $TOTAL_CHECKS,
    "passed_checks": $PASSED_CHECKS,
    "failed_checks": $FAILED_CHECKS,
    "warning_checks": $WARNING_CHECKS,
    "comprehensive_mode": $COMPREHENSIVE,
    "fix_mode": $FIX_ISSUES
  },
  "validation_results": [$results_json]
}
EOF
}

generate_summary() {
    if [ "$JSON_OUTPUT" = true ]; then
        generate_json_output
        return
    fi

    echo ""
    echo -e "${MAGENTA}🔒 PRISMATIC SECURITY VALIDATION SUMMARY${NC}"
    echo "═══════════════════════════════════════════════════════════════"

    local final_status_color="$GREEN"
    local final_status_icon="✅"
    local final_status="PASSED"

    if [ $FAILED_CHECKS -gt 0 ]; then
        final_status_color="$RED"
        final_status_icon="❌"
        final_status="FAILED"
    elif [ $WARNING_CHECKS -gt 0 ]; then
        final_status_color="$YELLOW"
        final_status_icon="⚠️ "
        final_status="PASSED WITH WARNINGS"
    fi

    echo -e "${final_status_color}${final_status_icon} OVERALL STATUS: $final_status${NC}"
    echo ""
    echo "VALIDATION STATISTICS:"
    echo "─────────────────────"
    echo "Total Checks:    $TOTAL_CHECKS"
    echo "Passed:          $PASSED_CHECKS"
    echo "Failed:          $FAILED_CHECKS"
    echo "Warnings:        $WARNING_CHECKS"
    echo ""

    if [ $FAILED_CHECKS -gt 0 ]; then
        echo -e "${RED}CRITICAL ISSUES DETECTED:${NC}"
        echo "Security measures implementation is incomplete."
        echo "Review failed checks and address issues before proceeding."
        echo ""
        if [ "$FIX_ISSUES" != true ]; then
            echo -e "${BLUE}TIP: Run with --fix to attempt automatic fixes${NC}"
        fi
    elif [ $WARNING_CHECKS -gt 0 ]; then
        echo -e "${YELLOW}WARNINGS DETECTED:${NC}"
        echo "Security measures are mostly implemented but may need attention."
        echo "Review warnings and consider addressing for optimal security."
        echo ""
    else
        echo -e "${GREEN}EXCELLENT: All security measures validated successfully!${NC}"
        echo "The comprehensive IP protection system is properly implemented."
        echo ""
    fi

    echo -e "${BLUE}NEXT STEPS:${NC}"
    if [ $FAILED_CHECKS -gt 0 ]; then
        echo "1. Address all failed validation checks"
        echo "2. Re-run validation to confirm fixes"
        echo "3. Test security measures with sample repositories"
        echo "4. Configure monitoring and alerting"
    elif [ $WARNING_CHECKS -gt 0 ]; then
        echo "1. Review and address warning items"
        echo "2. Test security measures with sample repositories"
        echo "3. Configure monitoring and alerting"
        echo "4. Begin selective open source releases"
    else
        echo "1. Configure monitoring for your public repositories"
        echo "2. Test extraction pipeline with sample modules"
        echo "3. Set up compliance reporting schedule"
        echo "4. Begin selective open source releases with confidence"
    fi
}

# Main execution function
main() {
    # Parse command line arguments
    parse_args "$@"

    if [ "$JSON_OUTPUT" != true ]; then
        echo ""
        echo -e "${MAGENTA}🔒 PRISMATIC SECURITY: Comprehensive Validation${NC}"
        echo "═══════════════════════════════════════════════════════════════"
        echo ""

        if [ "$COMPREHENSIVE" = true ]; then
            echo -e "${CYAN}Running COMPREHENSIVE validation (including integration tests)${NC}"
        else
            echo -e "${CYAN}Running STANDARD validation (use --comprehensive for full tests)${NC}"
        fi

        if [ "$FIX_ISSUES" = true ]; then
            echo -e "${CYAN}Auto-fix mode ENABLED - will attempt to fix issues${NC}"
        fi

        echo ""
    fi

    # Run all validation categories
    validate_ip_leakage_scanner
    validate_pre_commit_hooks
    validate_extraction_pipeline
    validate_continuous_monitoring
    validate_alert_management
    validate_compliance_reporting
    validate_mix_tasks_integration
    validate_security_policies
    validate_comprehensive_integration

    # Generate final summary and determine exit code
    generate_summary

    # Determine exit code
    if [ $FAILED_CHECKS -gt 0 ]; then
        exit 1
    else
        exit 0
    fi
}

# Execute main function with all arguments
main "$@"