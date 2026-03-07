#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# Deployment Monitoring Script for Prismatic Platform
# =============================================================================
# Monitors GitLab CI/CD pipeline and Fly.io deployment status
#
# Usage:
#   ./scripts/monitor_deployment.sh                 # Monitor latest pipeline
#   ./scripts/monitor_deployment.sh <pipeline-id>   # Monitor specific pipeline
#   ./scripts/monitor_deployment.sh --continuous    # Continuous monitoring
#
# Requirements:
#   - curl
#   - jq
#   - flyctl (optional, for Fly.io monitoring)
#   - GITLAB_TOKEN environment variable (for GitLab API)
# =============================================================================

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
PROJECT_ID="${GITLAB_PROJECT_ID:-your-project-id}"
GITLAB_API="https://gitlab.com/api/v4"
FLY_APP="prismatic"
REFRESH_INTERVAL=30

# =============================================================================
# Helper Functions
# =============================================================================

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[⚠]${NC} $1"
}

log_error() {
    echo -e "${RED}[✗]${NC} $1"
}

check_requirements() {
    local missing=0

    if ! command -v curl &> /dev/null; then
        log_error "curl is required but not installed"
        missing=1
    fi

    if ! command -v jq &> /dev/null; then
        log_error "jq is required but not installed"
        missing=1
    fi

    if [ -z "${GITLAB_TOKEN:-}" ]; then
        log_warning "GITLAB_TOKEN not set - some features will be unavailable"
    fi

    if ! command -v flyctl &> /dev/null; then
        log_warning "flyctl not installed - Fly.io monitoring unavailable"
    fi

    return $missing
}

# =============================================================================
# GitLab API Functions
# =============================================================================

get_latest_pipeline() {
    if [ -z "${GITLAB_TOKEN:-}" ]; then
        log_error "GITLAB_TOKEN required for GitLab API"
        return 1
    fi

    curl -s --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
        "$GITLAB_API/projects/$PROJECT_ID/pipelines?per_page=1" \
        | jq -r '.[0].id'
}

get_pipeline_status() {
    local pipeline_id=$1

    if [ -z "${GITLAB_TOKEN:-}" ]; then
        log_error "GITLAB_TOKEN required"
        return 1
    fi

    curl -s --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
        "$GITLAB_API/projects/$PROJECT_ID/pipelines/$pipeline_id"
}

get_pipeline_jobs() {
    local pipeline_id=$1

    curl -s --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
        "$GITLAB_API/projects/$PROJECT_ID/pipelines/$pipeline_id/jobs"
}

# =============================================================================
# Fly.io Monitoring Functions
# =============================================================================

check_fly_status() {
    if ! command -v flyctl &> /dev/null; then
        log_warning "flyctl not available"
        return 1
    fi

    flyctl status -a "$FLY_APP" 2>&1
}

check_fly_health() {
    local health_url="https://prismatic-prod.fly.dev/health"
    local response
    local http_code

    response=$(curl -s -w "\n%{http_code}" "$health_url" 2>&1)
    http_code=$(echo "$response" | tail -n1)

    if [ "$http_code" = "200" ]; then
        log_success "Health check passed ($health_url)"
        return 0
    else
        log_error "Health check failed ($health_url) - HTTP $http_code"
        return 1
    fi
}

check_all_health_endpoints() {
    local endpoints=(
        "https://prismatic-prod.fly.dev/health"
        "https://prismatic-prod.fly.dev/api/health"
        "https://prismatic-prod.fly.dev/api/health/ready"
        "https://prismatic-prod.fly.dev/api/observability/health"
    )

    local failed=0

    for endpoint in "${endpoints[@]}"; do
        local http_code
        http_code=$(curl -s -o /dev/null -w "%{http_code}" "$endpoint" 2>&1)

        if [ "$http_code" = "200" ]; then
            log_success "✓ $endpoint"
        else
            log_error "✗ $endpoint (HTTP $http_code)"
            ((failed++))
        fi
    done

    return $failed
}

get_fly_logs() {
    if ! command -v flyctl &> /dev/null; then
        return 1
    fi

    flyctl logs -a "$FLY_APP" --tail 20
}

# =============================================================================
# Monitoring Display Functions
# =============================================================================

display_pipeline_status() {
    local pipeline_id=$1
    local status_json

    status_json=$(get_pipeline_status "$pipeline_id")

    if [ -z "$status_json" ]; then
        log_error "Failed to fetch pipeline status"
        return 1
    fi

    local status
    local ref
    local created_at
    local duration

    status=$(echo "$status_json" | jq -r '.status')
    ref=$(echo "$status_json" | jq -r '.ref')
    created_at=$(echo "$status_json" | jq -r '.created_at')
    duration=$(echo "$status_json" | jq -r '.duration // "N/A"')

    echo ""
    echo "═══════════════════════════════════════════════════════"
    echo "  GITLAB PIPELINE STATUS"
    echo "═══════════════════════════════════════════════════════"
    echo "  Pipeline ID: $pipeline_id"
    echo "  Branch:      $ref"
    echo "  Status:      $(format_status "$status")"
    echo "  Created:     $created_at"
    echo "  Duration:    ${duration}s"
    echo "═══════════════════════════════════════════════════════"
    echo ""
}

display_job_status() {
    local pipeline_id=$1
    local jobs_json

    jobs_json=$(get_pipeline_jobs "$pipeline_id")

    echo "PIPELINE JOBS:"
    echo "─────────────────────────────────────────────────────"

    echo "$jobs_json" | jq -r '.[] |
        "\(.stage)\t\(.name)\t\(.status)\t\(.duration // 0)s"' | \
        while IFS=$'\t' read -r stage name status duration; do
            printf "  %-12s %-25s %-12s %s\n" \
                "$stage" \
                "$name" \
                "$(format_status "$status")" \
                "$duration"
        done

    echo ""
}

format_status() {
    local status=$1

    case "$status" in
        success|passed)
            echo -e "${GREEN}✓ SUCCESS${NC}"
            ;;
        failed)
            echo -e "${RED}✗ FAILED${NC}"
            ;;
        running)
            echo -e "${BLUE}▶ RUNNING${NC}"
            ;;
        pending)
            echo -e "${YELLOW}⏳ PENDING${NC}"
            ;;
        canceled)
            echo -e "${YELLOW}⊘ CANCELED${NC}"
            ;;
        skipped)
            echo -e "${YELLOW}⊘ SKIPPED${NC}"
            ;;
        *)
            echo "$status"
            ;;
    esac
}

display_fly_status() {
    echo "═══════════════════════════════════════════════════════"
    echo "  FLY.IO DEPLOYMENT STATUS"
    echo "═══════════════════════════════════════════════════════"

    if command -v flyctl &> /dev/null; then
        check_fly_status | head -n 20
    else
        log_warning "flyctl not installed - skipping Fly.io status"
    fi

    echo ""
    echo "HEALTH CHECKS:"
    echo "─────────────────────────────────────────────────────"
    check_all_health_endpoints
    echo "═══════════════════════════════════════════════════════"
    echo ""
}

# =============================================================================
# Main Monitoring Loop
# =============================================================================

monitor_deployment() {
    local pipeline_id=$1
    local continuous=${2:-false}

    while true; do
        clear

        echo "╔═══════════════════════════════════════════════════════╗"
        echo "║     PRISMATIC PLATFORM - DEPLOYMENT MONITOR          ║"
        echo "║     $(date '+%Y-%m-%d %H:%M:%S')                           ║"
        echo "╚═══════════════════════════════════════════════════════╝"
        echo ""

        # Display pipeline status
        if [ -n "${GITLAB_TOKEN:-}" ]; then
            display_pipeline_status "$pipeline_id"
            display_job_status "$pipeline_id"
        else
            log_warning "GITLAB_TOKEN not set - GitLab monitoring disabled"
            echo ""
        fi

        # Display Fly.io status
        display_fly_status

        # Check if pipeline is complete
        if [ -n "${GITLAB_TOKEN:-}" ]; then
            local status
            status=$(get_pipeline_status "$pipeline_id" | jq -r '.status')

            case "$status" in
                success)
                    log_success "Deployment completed successfully! 🎉"
                    if [ "$continuous" = false ]; then
                        exit 0
                    fi
                    ;;
                failed)
                    log_error "Deployment failed! ❌"
                    if [ "$continuous" = false ]; then
                        exit 1
                    fi
                    ;;
                running)
                    log_info "Deployment in progress..."
                    ;;
            esac
        fi

        if [ "$continuous" = false ] && [ -z "${GITLAB_TOKEN:-}" ]; then
            # If no GitLab token and not continuous, just show status once
            break
        fi

        if [ "$continuous" = true ] || [ -n "${GITLAB_TOKEN:-}" ]; then
            echo ""
            echo "Refreshing in $REFRESH_INTERVAL seconds... (Ctrl+C to stop)"
            sleep "$REFRESH_INTERVAL"
        else
            break
        fi
    done
}

# =============================================================================
# Main Script
# =============================================================================

main() {
    # Check requirements
    if ! check_requirements; then
        log_error "Missing required dependencies"
        exit 1
    fi

    local pipeline_id=""
    local continuous=false

    # Parse arguments
    case "${1:-}" in
        --continuous|-c)
            continuous=true
            ;;
        --help|-h)
            cat << EOF
Prismatic Platform - Deployment Monitor

Usage:
  $0                        Monitor latest pipeline
  $0 <pipeline-id>          Monitor specific pipeline
  $0 --continuous           Continuous monitoring mode
  $0 --help                 Show this help message

Environment Variables:
  GITLAB_TOKEN              GitLab personal access token
  GITLAB_PROJECT_ID         GitLab project ID

Examples:
  $0                        # Monitor latest deployment
  $0 12345                  # Monitor pipeline 12345
  $0 --continuous           # Continuous monitoring

EOF
            exit 0
            ;;
        "")
            if [ -n "${GITLAB_TOKEN:-}" ]; then
                pipeline_id=$(get_latest_pipeline)
                if [ -z "$pipeline_id" ]; then
                    log_error "Failed to get latest pipeline ID"
                    exit 1
                fi
                log_info "Monitoring latest pipeline: $pipeline_id"
            else
                log_info "Monitoring Fly.io status only (no GITLAB_TOKEN)"
            fi
            ;;
        *)
            pipeline_id=$1
            ;;
    esac

    # Start monitoring
    monitor_deployment "$pipeline_id" "$continuous"
}

# Run main function
main "$@"
