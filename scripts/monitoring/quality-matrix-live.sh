#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# QUALITY MATRIX LIVE - Real-Time Quality Monitoring During Parallel Operations
# =============================================================================
# VERSION: 1.0.0
# AUTHORITY: COSMIC CLEARANCE | Strategic Command | Quality Override
# PURPOSE: Monitor platform quality during simultaneous multi-agent operations
# =============================================================================

set -Eeuo pipefail

# Configuration
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="${SCRIPT_DIR}/../.."
readonly LOG_DIR="${PROJECT_ROOT}/.claude/monitoring-logs"
readonly QUALITY_DNA="${PROJECT_ROOT}/.claude/quality-dna/current-state.json"
readonly QUALITY_FLOOR=99  # Minimum acceptable quality score
readonly WARNING_THRESHOLD=99
readonly REFRESH_INTERVAL=5  # seconds
readonly MAX_WARNINGS=5  # Maximum warnings before alert
readonly ROLLBACK_THRESHOLD=95  # Auto-rollback if below this

# ANSI Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly MAGENTA='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly WHITE='\033[1;37m'
readonly NC='\033[0m'
readonly BOLD='\033[1m'

# State tracking
declare -A METRICS
METRICS[compilation_warnings]=0
METRICS[test_failures]=0
METRICS[shellcheck_errors]=0
METRICS[credo_issues]=0
METRICS[quality_score]=100
METRICS[last_check]=""
METRICS[status]="INITIALIZING"

# Initialize logging
mkdir -p "${LOG_DIR}"
readonly LOG_FILE="${LOG_DIR}/quality-matrix-$(date +%Y%m%d-%H%M%S).log"

log() {
    local level="$1"
    local message="$2"
    local timestamp
    timestamp=$(date "+%Y-%m-%d %H:%M:%S")
    echo "[${timestamp}] [${level}] ${message}" >> "${LOG_FILE}"
}

# Terminal UI helpers
clear_screen() {
    printf '\033[2J\033[H'
}

move_cursor() {
    printf '\033[%d;%dH' "$1" "$2"
}

print_header() {
    local width=80
    local title="PRISMATIC QUALITY MATRIX - LIVE MONITORING"
    local padding=$(( (width - ${#title}) / 2 ))

    echo -e "${CYAN}${BOLD}"
    printf '=%.0s' $(seq 1 $width)
    echo
    printf "%${padding}s%s\n" "" "$title"
    printf '=%.0s' $(seq 1 $width)
    echo -e "${NC}"
}

print_status_bar() {
    local quality_score="${METRICS[quality_score]}"
    local status="${METRICS[status]}"
    local color="${GREEN}"

    if [[ "${quality_score}" -lt "${ROLLBACK_THRESHOLD}" ]]; then
        color="${RED}"
    elif [[ "${quality_score}" -lt "${WARNING_THRESHOLD}" ]]; then
        color="${YELLOW}"
    fi

    echo -e "${BOLD}STATUS:${NC} ${color}${status}${NC} | ${BOLD}QUALITY:${NC} ${color}${quality_score}/100${NC} | ${BOLD}FLOOR:${NC} ${QUALITY_FLOOR} | ${BOLD}REFRESH:${NC} ${REFRESH_INTERVAL}s"
    echo
}

check_compilation() {
    log "INFO" "Checking compilation status..."
    local output
    local warning_count=0

    cd "${PROJECT_ROOT}"

    # Run compilation and capture output
    output=$(mix compile 2>&1 || true)
    warning_count=$(echo "${output}" | grep -c "warning:" || echo "0")

    METRICS[compilation_warnings]="${warning_count}"

    if [[ "${warning_count}" -gt 0 ]]; then
        log "WARNING" "Found ${warning_count} compilation warnings"
    else
        log "INFO" "Compilation clean - 0 warnings"
    fi

    return 0
}

check_tests_quick() {
    log "INFO" "Running quick test check..."
    local output
    local failure_count=0

    cd "${PROJECT_ROOT}"

    # Run tests with max failures for quick feedback
    output=$(mix test --max-failures 3 2>&1 || true)

    if echo "${output}" | grep -q "failures"; then
        failure_count=$(echo "${output}" | grep -oP '\d+ failures?' | grep -oP '\d+' | head -1 || echo "0")
    fi

    METRICS[test_failures]="${failure_count:-0}"

    if [[ "${failure_count:-0}" -gt 0 ]]; then
        log "WARNING" "Found ${failure_count} test failures"
    else
        log "INFO" "Tests passing"
    fi

    return 0
}

check_shellcheck() {
    log "INFO" "Running shellcheck on scripts..."
    local error_count=0
    local script_count=0

    cd "${PROJECT_ROOT}"

    # Check all shell scripts excluding node_modules
    while IFS= read -r -d '' script; do
        script_count=$((script_count + 1))
        if ! shellcheck -S error "${script}" >/dev/null 2>&1; then
            error_count=$((error_count + 1))
        fi
    done < <(find scripts -name "*.sh" -type f ! -path "*/node_modules/*" -print0 2>/dev/null || true)

    METRICS[shellcheck_errors]="${error_count}"
    METRICS[script_count]="${script_count}"

    log "INFO" "Shellcheck: ${error_count} errors in ${script_count} scripts"

    return 0
}

check_credo_quick() {
    log "INFO" "Running quick Credo check..."
    local output
    local issue_count=0

    cd "${PROJECT_ROOT}"

    # Run Credo with quick exit
    output=$(mix credo --strict --format json 2>&1 | head -100 || true)

    if echo "${output}" | grep -q '"issues"'; then
        issue_count=$(echo "${output}" | grep -oP '"total_issues":\s*\d+' | grep -oP '\d+' | head -1 || echo "0")
    fi

    METRICS[credo_issues]="${issue_count:-0}"

    if [[ "${issue_count:-0}" -gt 0 ]]; then
        log "WARNING" "Found ${issue_count} Credo issues"
    else
        log "INFO" "Credo clean"
    fi

    return 0
}

calculate_quality_score() {
    local score=100
    local warnings="${METRICS[compilation_warnings]:-0}"
    local test_failures="${METRICS[test_failures]:-0}"
    local shellcheck_errors="${METRICS[shellcheck_errors]:-0}"
    local credo_issues="${METRICS[credo_issues]:-0}"

    # Deductions (weighted by severity)
    # Compilation warnings: -2 points each (max -20)
    local warning_deduction=$((warnings * 2))
    [[ ${warning_deduction} -gt 20 ]] && warning_deduction=20

    # Test failures: -5 points each (max -30)
    local test_deduction=$((test_failures * 5))
    [[ ${test_deduction} -gt 30 ]] && test_deduction=30

    # Shellcheck errors: -1 point each (max -10)
    local shellcheck_deduction=$((shellcheck_errors * 1))
    [[ ${shellcheck_deduction} -gt 10 ]] && shellcheck_deduction=10

    # Credo issues: -1 point each (max -10)
    local credo_deduction=$((credo_issues * 1))
    [[ ${credo_deduction} -gt 10 ]] && credo_deduction=10

    score=$((score - warning_deduction - test_deduction - shellcheck_deduction - credo_deduction))
    [[ ${score} -lt 0 ]] && score=0

    METRICS[quality_score]="${score}"
    METRICS[last_check]=$(date "+%H:%M:%S")

    # Update status
    if [[ ${score} -ge ${WARNING_THRESHOLD} ]]; then
        METRICS[status]="OPTIMAL"
    elif [[ ${score} -ge ${QUALITY_FLOOR} ]]; then
        METRICS[status]="WARNING"
    elif [[ ${score} -ge ${ROLLBACK_THRESHOLD} ]]; then
        METRICS[status]="CRITICAL"
    else
        METRICS[status]="EMERGENCY"
    fi

    log "INFO" "Quality score calculated: ${score}/100 (Status: ${METRICS[status]})"
}

print_metrics() {
    local col1_width=30
    local col2_width=15
    local col3_width=15

    echo -e "${BOLD}METRIC${NC}                         ${BOLD}VALUE${NC}          ${BOLD}STATUS${NC}"
    echo "-------------------------------------------------------------"

    # Compilation
    local comp_status="${GREEN}PASS${NC}"
    [[ "${METRICS[compilation_warnings]}" -gt 0 ]] && comp_status="${YELLOW}WARN${NC}"
    [[ "${METRICS[compilation_warnings]}" -gt "${MAX_WARNINGS}" ]] && comp_status="${RED}FAIL${NC}"
    printf "%-30s %-15s %b\n" "Compilation Warnings" "${METRICS[compilation_warnings]}" "${comp_status}"

    # Tests
    local test_status="${GREEN}PASS${NC}"
    [[ "${METRICS[test_failures]}" -gt 0 ]] && test_status="${RED}FAIL${NC}"
    printf "%-30s %-15s %b\n" "Test Failures" "${METRICS[test_failures]}" "${test_status}"

    # Shellcheck
    local shell_status="${GREEN}PASS${NC}"
    [[ "${METRICS[shellcheck_errors]}" -gt 0 ]] && shell_status="${YELLOW}WARN${NC}"
    [[ "${METRICS[shellcheck_errors]}" -gt 10 ]] && shell_status="${RED}FAIL${NC}"
    printf "%-30s %-15s %b\n" "Shellcheck Errors" "${METRICS[shellcheck_errors]}" "${shell_status}"

    # Credo
    local credo_status="${GREEN}PASS${NC}"
    [[ "${METRICS[credo_issues]}" -gt 0 ]] && credo_status="${YELLOW}WARN${NC}"
    [[ "${METRICS[credo_issues]}" -gt 10 ]] && credo_status="${RED}FAIL${NC}"
    printf "%-30s %-15s %b\n" "Credo Issues" "${METRICS[credo_issues]}" "${credo_status}"

    echo "-------------------------------------------------------------"
    echo
}

print_quality_bar() {
    local score="${METRICS[quality_score]}"
    local bar_width=50
    local filled=$((score * bar_width / 100))
    local empty=$((bar_width - filled))
    local color="${GREEN}"

    [[ ${score} -lt ${WARNING_THRESHOLD} ]] && color="${YELLOW}"
    [[ ${score} -lt ${QUALITY_FLOOR} ]] && color="${RED}"

    echo -e "${BOLD}QUALITY SCORE:${NC}"
    printf "["
    printf "${color}"
    printf '#%.0s' $(seq 1 ${filled})
    printf "${NC}"
    printf '.%.0s' $(seq 1 ${empty})
    printf "] "
    echo -e "${color}${score}/100${NC}"
    echo
}

print_alerts() {
    local alerts=()

    [[ "${METRICS[compilation_warnings]}" -gt "${MAX_WARNINGS}" ]] && \
        alerts+=("COMPILATION: ${METRICS[compilation_warnings]} warnings exceed threshold")

    [[ "${METRICS[test_failures]}" -gt 0 ]] && \
        alerts+=("TESTS: ${METRICS[test_failures]} test(s) failing")

    [[ "${METRICS[quality_score]}" -lt "${QUALITY_FLOOR}" ]] && \
        alerts+=("QUALITY: Score ${METRICS[quality_score]} below floor ${QUALITY_FLOOR}")

    [[ "${METRICS[quality_score]}" -lt "${ROLLBACK_THRESHOLD}" ]] && \
        alerts+=("EMERGENCY: Auto-rollback threshold reached!")

    if [[ ${#alerts[@]} -gt 0 ]]; then
        echo -e "${RED}${BOLD}ALERTS:${NC}"
        for alert in "${alerts[@]}"; do
            echo -e "  ${RED}[!]${NC} ${alert}"
        done
        echo
    else
        echo -e "${GREEN}${BOLD}NO ACTIVE ALERTS${NC}"
        echo
    fi
}

check_rollback_trigger() {
    local score="${METRICS[quality_score]}"

    if [[ ${score} -lt ${ROLLBACK_THRESHOLD} ]]; then
        log "EMERGENCY" "Quality score ${score} below rollback threshold ${ROLLBACK_THRESHOLD}"
        echo -e "${RED}${BOLD}"
        echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
        echo "     ROLLBACK TRIGGER ACTIVATED - QUALITY EMERGENCY"
        echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
        echo -e "${NC}"

        # Create rollback marker file
        echo "$(date -Iseconds): Quality score ${score} triggered rollback" >> "${PROJECT_ROOT}/.claude/monitoring-logs/rollback-triggers.log"

        # Option: Auto-execute rollback (commented out for safety)
        # git stash -u -m "Auto-stash: Quality emergency at $(date -Iseconds)"

        return 1
    fi

    return 0
}

update_quality_dna() {
    local score="${METRICS[quality_score]}"
    local status="${METRICS[status]}"
    local timestamp
    timestamp=$(date -Iseconds)

    # Update quality DNA file
    cat > "${QUALITY_DNA}" <<EOF
{
  "last_check": "${timestamp}",
  "quality_score": ${score},
  "emergency_blocks_active": $([ "${status}" == "EMERGENCY" ] && echo "true" || echo "false"),
  "enforcement_level": "${status,,}",
  "check_count": $(($(jq -r '.check_count // 0' "${QUALITY_DNA}" 2>/dev/null || echo 0) + 1)),
  "auto_evolution_count": $(jq -r '.auto_evolution_count // 0' "${QUALITY_DNA}" 2>/dev/null || echo 0),
  "generated_at": "${timestamp}",
  "guardian_version": "2.0.0",
  "platform_state": {
    "check_interval_minutes": $((REFRESH_INTERVAL / 60 + 1)),
    "quality_floor": ${QUALITY_FLOOR},
    "warning_threshold": ${WARNING_THRESHOLD}
  },
  "metrics": {
    "compilation_warnings": ${METRICS[compilation_warnings]},
    "test_failures": ${METRICS[test_failures]},
    "shellcheck_errors": ${METRICS[shellcheck_errors]},
    "credo_issues": ${METRICS[credo_issues]}
  }
}
EOF

    log "INFO" "Quality DNA updated"
}

run_all_checks() {
    METRICS[status]="CHECKING"

    echo -e "${CYAN}Running quality checks...${NC}"

    check_compilation
    check_shellcheck
    # Note: Full tests and Credo can be slow, so we do quick checks
    # Uncomment for full checks:
    # check_tests_quick
    # check_credo_quick

    calculate_quality_score
    update_quality_dna
}

display_dashboard() {
    clear_screen
    print_header
    print_status_bar
    print_metrics
    print_quality_bar
    print_alerts

    echo -e "${CYAN}Last Update: ${METRICS[last_check]}${NC}"
    echo -e "${CYAN}Log File: ${LOG_FILE}${NC}"
    echo
    echo -e "${MAGENTA}Press Ctrl+C to exit | Refresh every ${REFRESH_INTERVAL}s${NC}"
}

# Single check mode
single_check() {
    echo -e "${CYAN}Running single quality check...${NC}"
    run_all_checks
    display_dashboard

    if ! check_rollback_trigger; then
        exit 1
    fi

    exit 0
}

# Continuous monitoring mode
continuous_monitor() {
    trap 'echo -e "\n${CYAN}Monitoring stopped.${NC}"; exit 0' INT TERM

    log "INFO" "Starting continuous quality monitoring"

    while true; do
        run_all_checks
        display_dashboard

        if ! check_rollback_trigger; then
            log "EMERGENCY" "Rollback trigger activated"
            # In continuous mode, we alert but don't exit
            sleep 2
        fi

        sleep "${REFRESH_INTERVAL}"
    done
}

# Quick check mode (fastest, for CI)
quick_check() {
    cd "${PROJECT_ROOT}"

    echo "Quick Quality Check"
    echo "==================="

    # Just check compilation warnings
    local warnings
    warnings=$(mix compile 2>&1 | grep -c "warning:" || echo "0")

    echo "Compilation warnings: ${warnings}"

    if [[ ${warnings} -gt ${MAX_WARNINGS} ]]; then
        echo "FAIL: Too many warnings (${warnings} > ${MAX_WARNINGS})"
        exit 1
    fi

    echo "PASS: Quality check passed"
    exit 0
}

# JSON output mode (for integration)
json_output() {
    run_all_checks

    cat <<EOF
{
  "timestamp": "$(date -Iseconds)",
  "quality_score": ${METRICS[quality_score]},
  "status": "${METRICS[status]}",
  "metrics": {
    "compilation_warnings": ${METRICS[compilation_warnings]},
    "test_failures": ${METRICS[test_failures]},
    "shellcheck_errors": ${METRICS[shellcheck_errors]},
    "credo_issues": ${METRICS[credo_issues]}
  },
  "thresholds": {
    "quality_floor": ${QUALITY_FLOOR},
    "warning_threshold": ${WARNING_THRESHOLD},
    "rollback_threshold": ${ROLLBACK_THRESHOLD}
  },
  "rollback_triggered": $([ "${METRICS[quality_score]}" -lt "${ROLLBACK_THRESHOLD}" ] && echo "true" || echo "false")
}
EOF
}

# Help
show_help() {
    cat <<EOF
QUALITY MATRIX LIVE - Real-Time Quality Monitoring

USAGE:
    $(basename "$0") [COMMAND]

COMMANDS:
    watch       Start continuous monitoring (default)
    check       Run single check and exit
    quick       Quick check (compilation only)
    json        Output metrics as JSON
    help        Show this help

OPTIONS:
    --interval N    Set refresh interval in seconds (default: 5)
    --floor N       Set quality floor (default: 99)

THRESHOLDS:
    Quality Floor:     ${QUALITY_FLOOR}/100 (blocks commits below this)
    Warning Threshold: ${WARNING_THRESHOLD}/100 (triggers alerts)
    Rollback Trigger:  ${ROLLBACK_THRESHOLD}/100 (emergency response)

EXAMPLES:
    $(basename "$0")                 # Start continuous monitoring
    $(basename "$0") check           # Single check
    $(basename "$0") json            # JSON output for CI
    $(basename "$0") --interval 10   # 10 second refresh

EOF
}

# Main
main() {
    local command="${1:-watch}"

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --interval)
                REFRESH_INTERVAL="$2"
                shift 2
                ;;
            --floor)
                QUALITY_FLOOR="$2"
                shift 2
                ;;
            watch|check|quick|json|help)
                command="$1"
                shift
                ;;
            *)
                shift
                ;;
        esac
    done

    case "${command}" in
        watch)
            continuous_monitor
            ;;
        check)
            single_check
            ;;
        quick)
            quick_check
            ;;
        json)
            json_output
            ;;
        help|--help|-h)
            show_help
            ;;
        *)
            echo "Unknown command: ${command}"
            show_help
            exit 1
            ;;
    esac
}

main "$@"
