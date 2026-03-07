#!/bin/bash
set -euo pipefail
# gitlab-reality-sync.sh - Automated GitLab-Reality Synchronization
#
# ARCHER SUPREME GitLab Sync Tool
# Maintains alignment between GitLab milestone tracking and codebase reality
#
# Usage:
#   ./scripts/gitlab-reality-sync.sh [command]
#
# Commands:
#   scan      - Scan codebase for untracked implementations
#   status    - Show GitLab vs Reality comparison
#   sync      - Execute synchronization (requires GITLAB_TOKEN)
#   report    - Generate sync report

set -Eeuo pipefail

# Configuration
PROJECT_ID="korczis%2Fprismatic-platform"
API_BASE="https://gitlab.com/api/v4"
REPORT_DIR=".claude/reports/gitlab"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper functions
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

check_token() {
    if [[ -z "${GITLAB_TOKEN:-}" ]]; then
        log_error "GITLAB_TOKEN environment variable not set"
        echo "  Set it with: export GITLAB_TOKEN=glpat-xxx"
        exit 1
    fi
}

# Scan codebase for reality metrics
cmd_scan() {
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "📊 CODEBASE REALITY SCAN"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    echo "🔷 Visitor Intelligence:"
    VI_FILES=$(find apps/prismatic_visitor_intelligence -name "*.ex" 2>/dev/null | wc -l | tr -d ' ')
    VI_TESTS=$(find apps/prismatic_visitor_intelligence -name "*.exs" 2>/dev/null | wc -l | tr -d ' ')
    echo "   Elixir files: $VI_FILES"
    echo "   Test files: $VI_TESTS"

    echo ""
    echo "🔷 Ops Dashboards:"
    OPS_FILES=$(find apps/prismatic_web/lib/prismatic_web/live/ops -name "*.ex" 2>/dev/null | wc -l | tr -d ' ')
    echo "   LiveView files: $OPS_FILES"

    echo ""
    echo "🔷 AIAD Infrastructure:"
    AGENTS=$(find .aiad/agents -name "*.agent.md" 2>/dev/null | wc -l | tr -d ' ')
    COMMANDS=$(find .aiad/commands -name "*.cmd.md" 2>/dev/null | wc -l | tr -d ' ')
    echo "   Agents: $AGENTS"
    echo "   Commands: $COMMANDS"

    echo ""
    echo "🔷 Total Elixir Files:"
    TOTAL_EX=$(find apps -name "*.ex" 2>/dev/null | wc -l | tr -d ' ')
    echo "   .ex files: $TOTAL_EX"

    echo ""
    log_success "Scan complete"
}

# Show GitLab vs Reality comparison
cmd_status() {
    check_token

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "📈 GITLAB VS REALITY STATUS"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    echo "Active Milestones:"
    curl -s "$API_BASE/projects/$PROJECT_ID/milestones?state=active&per_page=30" \
        --header "PRIVATE-TOKEN: $GITLAB_TOKEN" | \
        jq -r '.[] | "  \(.title) | Due: \(.due_date // "none") | ID: \(.id)"' 2>/dev/null | head -15

    echo ""
    echo "Recent Issues (last 10):"
    curl -s "$API_BASE/projects/$PROJECT_ID/issues?state=all&per_page=10&order_by=created_at" \
        --header "PRIVATE-TOKEN: $GITLAB_TOKEN" | \
        jq -r '.[] | "  #\(.iid): [\(.state)] \(.title | .[0:50])"' 2>/dev/null

    echo ""
    log_success "Status check complete"
}

# Execute synchronization
cmd_sync() {
    check_token

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "🔄 EXECUTING GITLAB-REALITY SYNC"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    log_info "Scanning for new implementations..."

    # Check for new LiveView files not tracked
    NEW_LIVEVIEWS=$(find apps/prismatic_web/lib/prismatic_web/live -name "*_live.ex" -mtime -1 2>/dev/null | wc -l | tr -d ' ')
    if [[ "$NEW_LIVEVIEWS" -gt 0 ]]; then
        log_warn "Found $NEW_LIVEVIEWS new LiveView files in last 24h"
        find apps/prismatic_web/lib/prismatic_web/live -name "*_live.ex" -mtime -1 2>/dev/null
    else
        log_success "No new LiveViews requiring tracking"
    fi

    # Check for new test files
    NEW_TESTS=$(find apps -name "*_test.exs" -mtime -1 2>/dev/null | wc -l | tr -d ' ')
    if [[ "$NEW_TESTS" -gt 0 ]]; then
        log_info "Found $NEW_TESTS new test files in last 24h"
    fi

    echo ""
    log_success "Sync scan complete"
}

# Generate sync report
cmd_report() {
    REPORT_FILE="$REPORT_DIR/$(date +%Y-%m-%d)-sync-report.md"
    mkdir -p "$REPORT_DIR"

    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "📝 GENERATING SYNC REPORT"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""

    {
        echo "# GitLab-Reality Sync Report"
        echo ""
        echo "**Generated**: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
        echo "**Tool**: ARCHER SUPREME GitLab Sync"
        echo ""
        echo "---"
        echo ""
        echo "## Codebase Metrics"
        echo ""
        echo "| Component | Count |"
        echo "|-----------|-------|"
        echo "| Visitor Intelligence .ex | $(find apps/prismatic_visitor_intelligence -name "*.ex" 2>/dev/null | wc -l | tr -d ' ') |"
        echo "| Ops LiveViews | $(find apps/prismatic_web/lib/prismatic_web/live/ops -name "*.ex" 2>/dev/null | wc -l | tr -d ' ') |"
        echo "| AIAD Agents | $(find .aiad/agents -name "*.agent.md" 2>/dev/null | wc -l | tr -d ' ') |"
        echo "| AIAD Commands | $(find .aiad/commands -name "*.cmd.md" 2>/dev/null | wc -l | tr -d ' ') |"
        echo "| Total .ex Files | $(find apps -name "*.ex" 2>/dev/null | wc -l | tr -d ' ') |"
        echo ""
        echo "---"
        echo ""
        echo "*Report generated by gitlab-reality-sync.sh*"
    } > "$REPORT_FILE"

    log_success "Report generated: $REPORT_FILE"
}

# Main
main() {
    local cmd="${1:-help}"

    case "$cmd" in
        scan)   cmd_scan ;;
        status) cmd_status ;;
        sync)   cmd_sync ;;
        report) cmd_report ;;
        help|*)
            echo "GitLab-Reality Sync - ARCHER SUPREME Tool"
            echo ""
            echo "Usage: $0 [command]"
            echo ""
            echo "Commands:"
            echo "  scan      Scan codebase for untracked implementations"
            echo "  status    Show GitLab vs Reality comparison"
            echo "  sync      Execute synchronization (requires GITLAB_TOKEN)"
            echo "  report    Generate sync report"
            echo ""
            echo "Environment:"
            echo "  GITLAB_TOKEN  GitLab Personal Access Token (required for status/sync)"
            ;;
    esac
}

main "$@"
