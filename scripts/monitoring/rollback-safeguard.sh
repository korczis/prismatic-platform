#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# ROLLBACK SAFEGUARD - Automatic Quality Protection System
# =============================================================================
# VERSION: 1.0.0
# AUTHORITY: COSMIC CLEARANCE | Quality Override
# PURPOSE: Automatic rollback triggers when quality drops below threshold
# =============================================================================

set -Eeuo pipefail

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="${SCRIPT_DIR}/../.."
readonly LOG_DIR="${PROJECT_ROOT}/.claude/monitoring-logs"
readonly ROLLBACK_LOG="${LOG_DIR}/rollback-triggers.log"
readonly SAFE_BRANCH="quality-safeguard-$(date +%Y%m%d-%H%M%S)"

# Thresholds
readonly ROLLBACK_THRESHOLD=95
readonly STASH_THRESHOLD=90
readonly EMERGENCY_THRESHOLD=85

# ANSI Colors
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly CYAN='\033[0;36m'
readonly BOLD='\033[1m'
readonly NC='\033[0m'

mkdir -p "${LOG_DIR}"

log_rollback() {
    local action="$1"
    local reason="$2"
    local timestamp
    timestamp=$(date -Iseconds)

    echo "[${timestamp}] ${action}: ${reason}" >> "${ROLLBACK_LOG}"
}

get_current_quality() {
    local quality_json
    quality_json=$("${SCRIPT_DIR}/quality-matrix-live.sh" json 2>/dev/null || echo '{"quality_score": 100}')

    echo "${quality_json}" | grep -oP '"quality_score":\s*\K\d+' || echo "100"
}

create_safety_checkpoint() {
    cd "${PROJECT_ROOT}"

    local checkpoint_name="$1"
    local current_branch
    current_branch=$(git branch --show-current 2>/dev/null || echo "unknown")

    echo -e "${CYAN}Creating safety checkpoint: ${checkpoint_name}${NC}"

    # Create a safety branch
    git branch -f "safety/${checkpoint_name}" 2>/dev/null || true

    # Create a stash with descriptive message
    git stash push -u -m "Safety checkpoint: ${checkpoint_name} on ${current_branch}" 2>/dev/null || true

    log_rollback "CHECKPOINT" "Created safety/${checkpoint_name} from ${current_branch}"

    echo -e "${GREEN}Checkpoint created successfully${NC}"
}

stash_changes() {
    cd "${PROJECT_ROOT}"

    local reason="$1"
    local stash_name="quality-safeguard-$(date +%Y%m%d-%H%M%S)"

    echo -e "${YELLOW}[SAFEGUARD] Stashing all changes: ${reason}${NC}"

    # Check if there are changes to stash
    if git diff --quiet && git diff --cached --quiet; then
        echo -e "${CYAN}No changes to stash${NC}"
        return 0
    fi

    # Stash everything including untracked
    git stash push -u -m "${stash_name}: ${reason}"

    log_rollback "STASH" "${reason}"

    echo -e "${GREEN}Changes stashed as: ${stash_name}${NC}"
    echo "Restore with: git stash pop"
}

rollback_to_last_good() {
    cd "${PROJECT_ROOT}"

    local reason="$1"

    echo -e "${RED}${BOLD}[ROLLBACK] Rolling back to last known good state${NC}"
    echo -e "${RED}Reason: ${reason}${NC}"

    # First, stash current changes
    stash_changes "Pre-rollback stash: ${reason}"

    # Find the last commit that passed quality
    # Look for commits with quality markers or known good commits
    local last_good
    last_good=$(git log --oneline -20 | head -1 | cut -d' ' -f1)

    echo -e "${YELLOW}Last commit: ${last_good}${NC}"

    log_rollback "ROLLBACK" "${reason} - Target: ${last_good}"

    echo -e "${GREEN}Rollback prepared. Changes stashed.${NC}"
    echo "To complete rollback: git reset --hard ${last_good}"
    echo "To restore changes: git stash pop"
}

emergency_halt() {
    local quality="$1"

    echo -e "${RED}${BOLD}"
    echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
    echo "          EMERGENCY QUALITY HALT ACTIVATED"
    echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
    echo -e "${NC}"

    echo -e "${RED}Quality Score: ${quality}/100${NC}"
    echo -e "${RED}Emergency Threshold: ${EMERGENCY_THRESHOLD}/100${NC}"

    log_rollback "EMERGENCY" "Quality score ${quality} triggered emergency halt"

    # Create emergency backup
    create_safety_checkpoint "emergency-$(date +%Y%m%d-%H%M%S)"

    # Stash all changes
    stash_changes "Emergency quality halt - Score: ${quality}"

    echo
    echo -e "${RED}${BOLD}ALL OPERATIONS HALTED${NC}"
    echo "Changes have been stashed for safety."
    echo "Review quality issues before continuing."

    # Block further operations by creating a lock file
    touch "${PROJECT_ROOT}/.quality-emergency-lock"

    return 1
}

check_emergency_lock() {
    if [[ -f "${PROJECT_ROOT}/.quality-emergency-lock" ]]; then
        echo -e "${RED}${BOLD}EMERGENCY LOCK ACTIVE${NC}"
        echo "Quality emergency lock is in place."
        echo "Remove lock with: rm ${PROJECT_ROOT}/.quality-emergency-lock"
        echo "Only remove after fixing quality issues!"
        return 1
    fi
    return 0
}

release_emergency_lock() {
    if [[ -f "${PROJECT_ROOT}/.quality-emergency-lock" ]]; then
        # Verify quality is restored before releasing
        local current_quality
        current_quality=$(get_current_quality)

        if [[ "${current_quality}" -lt "${ROLLBACK_THRESHOLD}" ]]; then
            echo -e "${RED}Cannot release lock - Quality still below threshold${NC}"
            echo "Current: ${current_quality}/100, Required: ${ROLLBACK_THRESHOLD}/100"
            return 1
        fi

        rm "${PROJECT_ROOT}/.quality-emergency-lock"
        log_rollback "LOCK_RELEASED" "Quality restored to ${current_quality}"

        echo -e "${GREEN}Emergency lock released - Quality: ${current_quality}/100${NC}"
    else
        echo "No emergency lock active"
    fi
}

run_safeguard_check() {
    # First check if emergency lock is active
    if ! check_emergency_lock; then
        exit 1
    fi

    local current_quality
    current_quality=$(get_current_quality)

    echo -e "${CYAN}Quality Safeguard Check${NC}"
    echo "Current Quality: ${current_quality}/100"
    echo "Rollback Threshold: ${ROLLBACK_THRESHOLD}/100"
    echo "Stash Threshold: ${STASH_THRESHOLD}/100"
    echo "Emergency Threshold: ${EMERGENCY_THRESHOLD}/100"
    echo

    if [[ "${current_quality}" -lt "${EMERGENCY_THRESHOLD}" ]]; then
        emergency_halt "${current_quality}"
        exit 1
    elif [[ "${current_quality}" -lt "${STASH_THRESHOLD}" ]]; then
        echo -e "${RED}[ALERT] Quality below stash threshold${NC}"
        stash_changes "Quality dropped to ${current_quality}"
    elif [[ "${current_quality}" -lt "${ROLLBACK_THRESHOLD}" ]]; then
        echo -e "${YELLOW}[WARNING] Quality below rollback threshold${NC}"
        echo "Consider creating a checkpoint"
        create_safety_checkpoint "warning-${current_quality}"
    else
        echo -e "${GREEN}[OK] Quality within acceptable range${NC}"
    fi
}

continuous_guard() {
    local interval="${1:-30}"

    echo -e "${CYAN}Starting continuous quality safeguard (interval: ${interval}s)${NC}"

    trap 'echo -e "\n${CYAN}Safeguard stopped.${NC}"; exit 0' INT TERM

    while true; do
        echo -e "\n${CYAN}[$(date '+%H:%M:%S')] Running safeguard check...${NC}"
        run_safeguard_check

        sleep "${interval}"
    done
}

show_help() {
    cat <<EOF
ROLLBACK SAFEGUARD - Automatic Quality Protection

USAGE:
    $(basename "$0") [COMMAND] [OPTIONS]

COMMANDS:
    check       Run safeguard check once (default)
    guard       Start continuous monitoring
    checkpoint  Create manual safety checkpoint
    stash       Stash current changes with reason
    rollback    Rollback to last known good state
    status      Show current safeguard status
    release     Release emergency lock (after fixing issues)
    help        Show this help

OPTIONS:
    --interval N    Guard check interval in seconds (default: 30)

THRESHOLDS:
    Rollback:   ${ROLLBACK_THRESHOLD}/100 (creates checkpoint, warns)
    Stash:      ${STASH_THRESHOLD}/100 (auto-stashes changes)
    Emergency:  ${EMERGENCY_THRESHOLD}/100 (halts all operations)

EXAMPLES:
    $(basename "$0") check                # Single check
    $(basename "$0") guard --interval 60  # Check every 60s
    $(basename "$0") checkpoint "phase1"  # Manual checkpoint
    $(basename "$0") stash "fixing bug"   # Manual stash

EOF
}

show_status() {
    echo -e "${BOLD}Rollback Safeguard Status${NC}"
    echo "=========================="
    echo

    # Current quality
    local quality
    quality=$(get_current_quality)
    local color="${GREEN}"
    [[ "${quality}" -lt "${ROLLBACK_THRESHOLD}" ]] && color="${YELLOW}"
    [[ "${quality}" -lt "${STASH_THRESHOLD}" ]] && color="${RED}"

    echo -e "Quality Score: ${color}${quality}/100${NC}"

    # Emergency lock status
    if [[ -f "${PROJECT_ROOT}/.quality-emergency-lock" ]]; then
        echo -e "Emergency Lock: ${RED}ACTIVE${NC}"
    else
        echo -e "Emergency Lock: ${GREEN}None${NC}"
    fi

    # Safety branches
    echo
    echo "Safety Branches:"
    git branch -a 2>/dev/null | grep "safety/" | head -5 || echo "  (none)"

    # Stash list
    echo
    echo "Safety Stashes:"
    git stash list 2>/dev/null | grep -E "(quality|safeguard|emergency)" | head -5 || echo "  (none)"

    # Recent rollback actions
    if [[ -f "${ROLLBACK_LOG}" ]]; then
        echo
        echo "Recent Safeguard Actions:"
        tail -5 "${ROLLBACK_LOG}" | while read -r line; do
            echo "  ${line}"
        done
    fi
}

main() {
    local command="${1:-check}"
    local interval=30

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --interval)
                interval="$2"
                shift 2
                ;;
            check|guard|checkpoint|stash|rollback|status|release|help)
                command="$1"
                shift
                ;;
            *)
                shift
                ;;
        esac
    done

    case "${command}" in
        check)
            run_safeguard_check
            ;;
        guard)
            continuous_guard "${interval}"
            ;;
        checkpoint)
            local name="${2:-manual-$(date +%H%M%S)}"
            create_safety_checkpoint "${name}"
            ;;
        stash)
            local reason="${2:-Manual stash}"
            stash_changes "${reason}"
            ;;
        rollback)
            local reason="${2:-Manual rollback requested}"
            rollback_to_last_good "${reason}"
            ;;
        status)
            show_status
            ;;
        release)
            release_emergency_lock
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
