#!/bin/bash
set -euo pipefail
# priority-milestone-tracker.sh - Enhanced Priority Milestone Tracking
#
# ARCHER SUPREME Priority Milestone Processor
# Focuses on overdue and approaching deadline milestones
#
# Usage:
#   ./scripts/priority-milestone-tracker.sh [command]
#
# Commands:
#   critical  - Show critical/overdue milestones only
#   urgent    - Show approaching deadlines (next 30 days)
#   sync      - Update priority milestone statuses
#   report    - Generate priority milestone report

set -Eeuo pipefail

# Configuration
PROJECT_ID="korczis%2Fprismatic-platform"
API_BASE="https://gitlab.com/api/v4"
REPORT_DIR=".claude/reports/milestones"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
NC='\033[0m' # No Color

# Helper functions
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_critical() { echo -e "${PURPLE}[CRITICAL]${NC} $1"; }

check_token() {
    if [[ -z "${GITLAB_TOKEN:-}" ]]; then
        log_error "GITLAB_TOKEN environment variable not set"
        echo "  Set it with: export GITLAB_TOKEN=glpat-xxx"
        exit 1
    fi
}

# Calculate days until deadline
days_until_deadline() {
    local due_date="$1"
    if [[ "$due_date" == "null" || -z "$due_date" ]]; then
        echo "999" # No deadline
        return
    fi

    local current_epoch=$(date +%s)
    local due_epoch=$(date -d "$due_date" +%s 2>/dev/null || echo 0)

    if [[ "$due_epoch" -eq 0 ]]; then
        echo "999"
        return
    fi

    local days_diff=$(( (due_epoch - current_epoch) / 86400 ))
    echo "$days_diff"
}

# Show critical/overdue milestones
cmd_critical() {
    check_token

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "🔥 CRITICAL & OVERDUE MILESTONES"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    local milestones_data
    milestones_data=$(curl -s "$API_BASE/projects/$PROJECT_ID/milestones?state=active&per_page=50" \
        --header "PRIVATE-TOKEN: $GITLAB_TOKEN")

    echo "$milestones_data" | jq -r '.[] | select(.due_date != null) | "\(.id)|\(.title)|\(.due_date)"' | \
    while IFS='|' read -r id title due_date; do
        local days_until=$(days_until_deadline "$due_date")

        if [[ "$days_until" -lt 0 ]]; then
            log_critical "OVERDUE: $title (ID: $id)"
            echo "   Due: $due_date ($((-days_until)) days overdue)"
            echo ""
        elif [[ "$days_until" -le 7 ]]; then
            log_error "CRITICAL: $title (ID: $id)"
            echo "   Due: $due_date ($days_until days remaining)"
            echo ""
        fi
    done

    echo ""
    log_success "Critical milestone scan complete"
}

# Show urgent milestones (next 30 days)
cmd_urgent() {
    check_token

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "⚠️  URGENT MILESTONES (Next 30 Days)"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    local milestones_data
    milestones_data=$(curl -s "$API_BASE/projects/$PROJECT_ID/milestones?state=active&per_page=50" \
        --header "PRIVATE-TOKEN: $GITLAB_TOKEN")

    local urgent_count=0

    echo "$milestones_data" | jq -r '.[] | select(.due_date != null) | "\(.id)|\(.title)|\(.due_date)"' | \
    while IFS='|' read -r id title due_date; do
        local days_until=$(days_until_deadline "$due_date")

        if [[ "$days_until" -ge 0 && "$days_until" -le 30 ]]; then
            if [[ "$days_until" -le 7 ]]; then
                log_error "URGENT: $title (ID: $id)"
            else
                log_warn "APPROACHING: $title (ID: $id)"
            fi
            echo "   Due: $due_date ($days_until days remaining)"
            echo ""
            ((urgent_count++))
        fi
    done

    if [[ "$urgent_count" -eq 0 ]]; then
        log_success "No urgent milestones in next 30 days"
    else
        log_info "Found $urgent_count urgent milestones"
    fi
}

# Sync priority milestone statuses
cmd_sync() {
    check_token

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "🔄 PRIORITY MILESTONE SYNC"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    log_info "Scanning for implementation vs tracking gaps..."

    # Key milestones to verify
    declare -A priority_milestones=(
        ["6240133"]="Visitor Intel M1"
        ["6240135"]="Visitor Intel M3"
        ["6244394"]="Technical Debt Sigma"
        ["6242649"]="HAWKEYE MVP v1.0"
    )

    for milestone_id in "${!priority_milestones[@]}"; do
        local milestone_name="${priority_milestones[$milestone_id]}"
        log_info "Checking: $milestone_name (ID: $milestone_id)"

        # Fetch current milestone info
        local milestone_info
        milestone_info=$(curl -s "$API_BASE/projects/$PROJECT_ID/milestones/$milestone_id" \
            --header "PRIVATE-TOKEN: $GITLAB_TOKEN")

        local due_date
        due_date=$(echo "$milestone_info" | jq -r '.due_date // "none"')

        local days_until=$(days_until_deadline "$due_date")

        if [[ "$days_until" -lt 0 ]]; then
            log_warn "  OVERDUE by $((-days_until)) days - needs reality check"
        elif [[ "$days_until" -le 7 ]]; then
            log_error "  CRITICAL: $days_until days remaining"
        else
            log_success "  OK: $days_until days remaining"
        fi

        echo ""
    done

    log_success "Priority milestone sync scan complete"
}

# Generate priority milestone report
cmd_report() {
    check_token

    local report_file="$REPORT_DIR/$(date +%Y-%m-%d)-priority-milestones.md"
    mkdir -p "$REPORT_DIR"

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "📝 GENERATING PRIORITY MILESTONE REPORT"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    local milestones_data
    milestones_data=$(curl -s "$API_BASE/projects/$PROJECT_ID/milestones?state=active&per_page=50" \
        --header "PRIVATE-TOKEN: $GITLAB_TOKEN")

    {
        echo "# Priority Milestone Report"
        echo ""
        echo "**Generated**: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
        echo "**Tool**: ARCHER SUPREME Priority Milestone Tracker"
        echo "**Authority**: COSMIC CLEARANCE"
        echo ""
        echo "---"
        echo ""
        echo "## Critical & Overdue Milestones"
        echo ""

        local critical_found=0
        echo "$milestones_data" | jq -r '.[] | select(.due_date != null) | "\(.id)|\(.title)|\(.due_date)"' | \
        while IFS='|' read -r id title due_date; do
            local days_until=$(days_until_deadline "$due_date")

            if [[ "$days_until" -lt 0 ]]; then
                echo "- **🔥 OVERDUE**: $title (ID: $id)"
                echo "  - Due: $due_date ($((-days_until)) days overdue)"
                echo ""
                critical_found=1
            elif [[ "$days_until" -le 7 ]]; then
                echo "- **⚠️ CRITICAL**: $title (ID: $id)"
                echo "  - Due: $due_date ($days_until days remaining)"
                echo ""
                critical_found=1
            fi
        done

        if [[ "$critical_found" -eq 0 ]]; then
            echo "- No critical milestones found"
            echo ""
        fi

        echo "## Urgent Milestones (Next 30 Days)"
        echo ""

        local urgent_found=0
        echo "$milestones_data" | jq -r '.[] | select(.due_date != null) | "\(.id)|\(.title)|\(.due_date)"' | \
        while IFS='|' read -r id title due_date; do
            local days_until=$(days_until_deadline "$due_date")

            if [[ "$days_until" -ge 8 && "$days_until" -le 30 ]]; then
                echo "- **📅 APPROACHING**: $title (ID: $id)"
                echo "  - Due: $due_date ($days_until days remaining)"
                echo ""
                urgent_found=1
            fi
        done

        if [[ "$urgent_found" -eq 0 ]]; then
            echo "- No urgent milestones in next 30 days"
            echo ""
        fi

        echo "---"
        echo ""
        echo "*Report generated by priority-milestone-tracker.sh*"
        echo "*Authority: ARCHER SUPREME COSMIC CLEARANCE*"
    } > "$report_file"

    log_success "Report generated: $report_file"
}

# Main
main() {
    local cmd="${1:-help}"

    case "$cmd" in
        critical) cmd_critical ;;
        urgent)   cmd_urgent ;;
        sync)     cmd_sync ;;
        report)   cmd_report ;;
        help|*)
            echo "Priority Milestone Tracker - ARCHER SUPREME Tool"
            echo ""
            echo "Usage: $0 [command]"
            echo ""
            echo "Commands:"
            echo "  critical    Show critical/overdue milestones only"
            echo "  urgent      Show approaching deadlines (next 30 days)"
            echo "  sync        Update priority milestone statuses"
            echo "  report      Generate priority milestone report"
            echo ""
            echo "Environment:"
            echo "  GITLAB_TOKEN  GitLab Personal Access Token (required)"
            ;;
    esac
}

main "$@"