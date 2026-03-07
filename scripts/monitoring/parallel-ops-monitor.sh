#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# PARALLEL OPERATIONS MONITOR - Multi-Agent Quality Tracking
# =============================================================================
# VERSION: 1.0.0
# AUTHORITY: COSMIC CLEARANCE | Strategic Command
# PURPOSE: Monitor quality during simultaneous multi-agent script operations
# =============================================================================

set -Eeuo pipefail

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="${SCRIPT_DIR}/../.."
readonly LOG_DIR="${PROJECT_ROOT}/.claude/monitoring-logs"
readonly STATE_FILE="${LOG_DIR}/parallel-ops-state.json"

# ANSI Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly BOLD='\033[1m'
readonly NC='\033[0m'

# Initialize
mkdir -p "${LOG_DIR}"

# State management
init_state() {
    cat > "${STATE_FILE}" <<EOF
{
  "start_time": "$(date -Iseconds)",
  "agents_active": 0,
  "operations_completed": 0,
  "operations_failed": 0,
  "quality_baseline": 100,
  "current_quality": 100,
  "alerts": [],
  "checkpoints": []
}
EOF
}

update_state() {
    local key="$1"
    local value="$2"

    if command -v jq &>/dev/null; then
        local temp_file="${STATE_FILE}.tmp"
        jq ".${key} = ${value}" "${STATE_FILE}" > "${temp_file}" && mv "${temp_file}" "${STATE_FILE}"
    fi
}

add_checkpoint() {
    local name="$1"
    local quality="$2"
    local timestamp
    timestamp=$(date -Iseconds)

    if command -v jq &>/dev/null; then
        local temp_file="${STATE_FILE}.tmp"
        jq ".checkpoints += [{\"name\": \"${name}\", \"quality\": ${quality}, \"timestamp\": \"${timestamp}\"}]" \
            "${STATE_FILE}" > "${temp_file}" && mv "${temp_file}" "${STATE_FILE}"
    fi

    echo -e "${GREEN}[CHECKPOINT]${NC} ${name} - Quality: ${quality}/100 at ${timestamp}"
}

add_alert() {
    local severity="$1"
    local message="$2"
    local timestamp
    timestamp=$(date -Iseconds)

    if command -v jq &>/dev/null; then
        local temp_file="${STATE_FILE}.tmp"
        jq ".alerts += [{\"severity\": \"${severity}\", \"message\": \"${message}\", \"timestamp\": \"${timestamp}\"}]" \
            "${STATE_FILE}" > "${temp_file}" && mv "${temp_file}" "${STATE_FILE}"
    fi

    local color="${YELLOW}"
    [[ "${severity}" == "ERROR" ]] && color="${RED}"
    [[ "${severity}" == "INFO" ]] && color="${CYAN}"

    echo -e "${color}[${severity}]${NC} ${message}"
}

# Git monitoring
get_git_status() {
    cd "${PROJECT_ROOT}"

    local staged
    local modified
    local untracked

    staged=$(git diff --cached --name-only 2>/dev/null | wc -l | tr -d ' ')
    modified=$(git diff --name-only 2>/dev/null | wc -l | tr -d ' ')
    untracked=$(git ls-files --others --exclude-standard 2>/dev/null | wc -l | tr -d ' ')

    echo "STAGED:${staged}|MODIFIED:${modified}|UNTRACKED:${untracked}"
}

get_recent_commits() {
    cd "${PROJECT_ROOT}"
    git log --oneline -5 2>/dev/null || echo "No commits"
}

# Script monitoring
count_scripts() {
    find "${PROJECT_ROOT}/scripts" -name "*.sh" -type f ! -path "*/node_modules/*" 2>/dev/null | wc -l | tr -d ' '
}

check_script_changes() {
    cd "${PROJECT_ROOT}"

    local changed_scripts
    changed_scripts=$(git diff --name-only scripts/ 2>/dev/null | wc -l | tr -d ' ')

    echo "${changed_scripts}"
}

# Compilation monitoring
get_compilation_status() {
    cd "${PROJECT_ROOT}"

    local output
    local warnings=0
    local errors=0

    output=$(mix compile 2>&1 || true)

    if echo "${output}" | grep -q "Compilation failed"; then
        errors=1
    fi

    warnings=$(echo "${output}" | grep -c "warning:" || echo "0")

    echo "ERRORS:${errors}|WARNINGS:${warnings}"
}

# Test monitoring
get_test_status() {
    cd "${PROJECT_ROOT}"

    local output
    local passed=0
    local failed=0
    local total=0

    output=$(mix test --max-failures 5 2>&1 || true)

    if echo "${output}" | grep -qE '[0-9]+ tests?,'; then
        total=$(echo "${output}" | grep -oE '[0-9]+ tests?' | grep -oE '[0-9]+' | head -1 || echo "0")
    fi

    if echo "${output}" | grep -qE '[0-9]+ failures?'; then
        failed=$(echo "${output}" | grep -oE '[0-9]+ failures?' | grep -oE '[0-9]+' | head -1 || echo "0")
    fi

    passed=$((total - failed))

    echo "TOTAL:${total}|PASSED:${passed}|FAILED:${failed}"
}

# Display functions
print_header() {
    echo -e "${CYAN}${BOLD}"
    echo "================================================================="
    echo "     PARALLEL OPERATIONS MONITOR - Real-Time Quality Tracking"
    echo "================================================================="
    echo -e "${NC}"
}

print_git_status() {
    local status
    status=$(get_git_status)

    local staged modified untracked
    staged=$(echo "${status}" | grep -oP 'STAGED:\K\d+')
    modified=$(echo "${status}" | grep -oP 'MODIFIED:\K\d+')
    untracked=$(echo "${status}" | grep -oP 'UNTRACKED:\K\d+')

    echo -e "${BOLD}GIT STATUS:${NC}"
    echo "  Staged:     ${staged} files"
    echo "  Modified:   ${modified} files"
    echo "  Untracked:  ${untracked} files"
    echo
}

print_compilation_status() {
    local status
    status=$(get_compilation_status)

    local errors warnings
    errors=$(echo "${status}" | grep -oP 'ERRORS:\K\d+')
    warnings=$(echo "${status}" | grep -oP 'WARNINGS:\K\d+')

    local status_color="${GREEN}"
    local status_text="PASS"

    if [[ "${errors}" -gt 0 ]]; then
        status_color="${RED}"
        status_text="FAIL"
    elif [[ "${warnings}" -gt 5 ]]; then
        status_color="${YELLOW}"
        status_text="WARN"
    fi

    echo -e "${BOLD}COMPILATION:${NC}"
    echo -e "  Status:   ${status_color}${status_text}${NC}"
    echo "  Errors:   ${errors}"
    echo "  Warnings: ${warnings}"
    echo
}

print_script_status() {
    local total_scripts
    local changed_scripts

    total_scripts=$(count_scripts)
    changed_scripts=$(check_script_changes)

    echo -e "${BOLD}SCRIPTS:${NC}"
    echo "  Total:    ${total_scripts} scripts"
    echo "  Changed:  ${changed_scripts} scripts"
    echo
}

print_quality_summary() {
    local quality_output
    quality_output=$("${SCRIPT_DIR}/quality-matrix-live.sh" json 2>/dev/null || echo '{"quality_score": 0}')

    local score
    score=$(echo "${quality_output}" | grep -oP '"quality_score":\s*\K\d+' || echo "0")

    local color="${GREEN}"
    [[ "${score}" -lt 99 ]] && color="${YELLOW}"
    [[ "${score}" -lt 95 ]] && color="${RED}"

    echo -e "${BOLD}QUALITY SCORE:${NC} ${color}${score}/100${NC}"

    # Progress bar
    local bar_width=40
    local filled=$((score * bar_width / 100))
    local empty=$((bar_width - filled))

    printf "  ["
    printf "${color}"
    printf '#%.0s' $(seq 1 ${filled})
    printf "${NC}"
    printf '.%.0s' $(seq 1 ${empty})
    printf "]\n"
    echo
}

print_recent_activity() {
    echo -e "${BOLD}RECENT COMMITS:${NC}"
    get_recent_commits | while read -r line; do
        echo "  ${line}"
    done
    echo
}

# Main monitoring loop
monitor_loop() {
    local interval="${1:-10}"

    init_state
    add_checkpoint "START" 100

    trap 'echo -e "\n${CYAN}Monitoring stopped.${NC}"; exit 0' INT TERM

    while true; do
        clear

        print_header
        echo -e "${CYAN}Timestamp: $(date '+%Y-%m-%d %H:%M:%S')${NC}"
        echo

        print_quality_summary
        print_compilation_status
        print_script_status
        print_git_status
        print_recent_activity

        echo -e "${MAGENTA}Press Ctrl+C to exit | Refresh every ${interval}s${NC}"

        sleep "${interval}"
    done
}

# Single check
single_check() {
    print_header
    echo -e "${CYAN}Timestamp: $(date '+%Y-%m-%d %H:%M:%S')${NC}"
    echo

    print_quality_summary
    print_compilation_status
    print_script_status
    print_git_status
}

# JSON output
json_output() {
    local git_status compilation_status script_count changed_scripts

    git_status=$(get_git_status)
    compilation_status=$(get_compilation_status)
    script_count=$(count_scripts)
    changed_scripts=$(check_script_changes)

    cat <<EOF
{
  "timestamp": "$(date -Iseconds)",
  "git": {
    "staged": $(echo "${git_status}" | grep -oP 'STAGED:\K\d+'),
    "modified": $(echo "${git_status}" | grep -oP 'MODIFIED:\K\d+'),
    "untracked": $(echo "${git_status}" | grep -oP 'UNTRACKED:\K\d+')
  },
  "compilation": {
    "errors": $(echo "${compilation_status}" | grep -oP 'ERRORS:\K\d+'),
    "warnings": $(echo "${compilation_status}" | grep -oP 'WARNINGS:\K\d+')
  },
  "scripts": {
    "total": ${script_count},
    "changed": ${changed_scripts}
  }
}
EOF
}

# Help
show_help() {
    cat <<EOF
PARALLEL OPERATIONS MONITOR

USAGE:
    $(basename "$0") [COMMAND] [OPTIONS]

COMMANDS:
    watch       Start continuous monitoring (default)
    check       Run single check and exit
    json        Output metrics as JSON
    checkpoint  Create named checkpoint
    help        Show this help

OPTIONS:
    --interval N    Set refresh interval in seconds (default: 10)

EXAMPLES:
    $(basename "$0")                     # Start monitoring
    $(basename "$0") check               # Single check
    $(basename "$0") --interval 5        # 5 second refresh
    $(basename "$0") checkpoint "phase1" # Create checkpoint

EOF
}

# Main
main() {
    local command="${1:-watch}"
    local interval=10

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --interval)
                interval="$2"
                shift 2
                ;;
            watch|check|json|help|checkpoint)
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
            monitor_loop "${interval}"
            ;;
        check)
            single_check
            ;;
        json)
            json_output
            ;;
        checkpoint)
            local name="${2:-manual}"
            local quality
            quality=$("${SCRIPT_DIR}/quality-matrix-live.sh" json 2>/dev/null | grep -oP '"quality_score":\s*\K\d+' || echo "100")
            add_checkpoint "${name}" "${quality}"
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
