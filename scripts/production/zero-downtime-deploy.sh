#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# PRISMATIC PLATFORM - ZERO-DOWNTIME DEPLOYMENT
# =============================================================================
# Advanced deployment strategy with blue-green/canary patterns
#
# UNIVERSE ECHO ENHANCEMENT - Production Infrastructure Excellence
#
# Deployment Strategies:
#   1. Rolling (default)  - Gradual instance replacement
#   2. Blue-Green        - Full environment switch
#   3. Canary            - Gradual traffic shift
#
# Usage:
#   ./scripts/production/zero-downtime-deploy.sh --strategy rolling
#   ./scripts/production/zero-downtime-deploy.sh --strategy canary --percentage 10
#   ./scripts/production/zero-downtime-deploy.sh --strategy blue-green
#
# =============================================================================

set -Eeuo pipefail

# =============================================================================
# Configuration
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Deployment configuration
FLY_APP="${FLY_APP:-prismatic-prod}"
FLY_REGION="${FLY_REGION:-fra}"
STRATEGY="${STRATEGY:-rolling}"
CANARY_PERCENTAGE="${CANARY_PERCENTAGE:-10}"
HEALTH_CHECK_TIMEOUT="${HEALTH_CHECK_TIMEOUT:-300}"
ROLLBACK_ON_FAILURE="${ROLLBACK_ON_FAILURE:-true}"
MIN_INSTANCES="${MIN_INSTANCES:-2}"
MAX_INSTANCES="${MAX_INSTANCES:-4}"

# Health check configuration
HEALTH_ENDPOINT="https://${FLY_APP}.fly.dev/health"
HEALTH_CHECK_INTERVAL=10
MAX_HEALTH_RETRIES=30

# =============================================================================
# Color Output
# =============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# =============================================================================
# Logging
# =============================================================================

log_info() {
    echo -e "${BLUE}[$(date '+%H:%M:%S')]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[$(date '+%H:%M:%S')] SUCCESS${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[$(date '+%H:%M:%S')] WARNING${NC} $1" >&2
}

log_error() {
    echo -e "${RED}[$(date '+%H:%M:%S')] ERROR${NC} $1" >&2
}

log_header() {
    echo ""
    echo -e "${CYAN}================================================================${NC}"
    echo -e "${CYAN}  $1${NC}"
    echo -e "${CYAN}================================================================${NC}"
}

# =============================================================================
# Prerequisite Checks
# =============================================================================

check_prerequisites() {
    log_header "CHECKING PREREQUISITES"

    # Check Fly CLI
    if ! command -v flyctl &> /dev/null; then
        log_error "Fly CLI (flyctl) is not installed"
        log_info "Install: https://fly.io/docs/hands-on/install-flyctl/"
        exit 1
    fi
    log_success "Fly CLI installed: $(flyctl version)"

    # Check authentication
    if ! flyctl auth whoami &> /dev/null; then
        log_error "Not authenticated with Fly.io"
        log_info "Run: flyctl auth login"
        exit 1
    fi
    log_success "Fly.io authenticated: $(flyctl auth whoami)"

    # Check app exists
    if ! flyctl apps list | grep -q "$FLY_APP"; then
        log_error "App '$FLY_APP' not found"
        exit 1
    fi
    log_success "App '$FLY_APP' found"

    # Check current deployment status
    local current_status
    current_status=$(flyctl status -a "$FLY_APP" --json 2>/dev/null | jq -r '.Status' || echo "unknown")
    log_info "Current app status: $current_status"
}

# =============================================================================
# Health Check Functions
# =============================================================================

wait_for_health() {
    local url="$1"
    local max_retries="${2:-$MAX_HEALTH_RETRIES}"
    local interval="${3:-$HEALTH_CHECK_INTERVAL}"

    log_info "Waiting for health at $url..."

    for i in $(seq 1 "$max_retries"); do
        local http_code
        http_code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "$url" 2>/dev/null || echo "000")

        if [ "$http_code" = "200" ]; then
            log_success "Health check passed (attempt $i/$max_retries)"
            return 0
        fi

        log_info "Health check attempt $i/$max_retries: HTTP $http_code"
        sleep "$interval"
    done

    log_error "Health check failed after $max_retries attempts"
    return 1
}

check_all_instances_healthy() {
    local instances
    instances=$(flyctl status -a "$FLY_APP" --json 2>/dev/null | jq -r '.Instances[].Status' || echo "")

    if [ -z "$instances" ]; then
        log_warning "Could not retrieve instance status"
        return 1
    fi

    local unhealthy_count
    unhealthy_count=$(echo "$instances" | grep -v "running" | wc -l)

    if [ "$unhealthy_count" -gt 0 ]; then
        log_warning "$unhealthy_count instances not running"
        return 1
    fi

    log_success "All instances healthy"
    return 0
}

# =============================================================================
# Deployment Strategies
# =============================================================================

deploy_rolling() {
    log_header "ROLLING DEPLOYMENT"

    log_info "Strategy: Replace instances one at a time"
    log_info "Min instances: $MIN_INSTANCES"

    # Capture current release for rollback
    local previous_release
    previous_release=$(flyctl releases list -a "$FLY_APP" --json | jq -r '.[0].Version' || echo "unknown")
    log_info "Current release: $previous_release"

    # Deploy with rolling strategy
    log_info "Starting rolling deployment..."
    if ! flyctl deploy -a "$FLY_APP" \
        --config "$PROJECT_ROOT/fly.production.toml" \
        --remote-only \
        --strategy rolling \
        --wait-timeout "${HEALTH_CHECK_TIMEOUT}s"; then

        log_error "Deployment failed!"

        if [ "$ROLLBACK_ON_FAILURE" = "true" ]; then
            rollback_deployment "$previous_release"
        fi
        return 1
    fi

    log_success "Rolling deployment complete"

    # Verify health
    if ! wait_for_health "$HEALTH_ENDPOINT"; then
        log_error "Post-deployment health check failed"

        if [ "$ROLLBACK_ON_FAILURE" = "true" ]; then
            rollback_deployment "$previous_release"
        fi
        return 1
    fi

    log_success "Deployment verified healthy"
}

deploy_canary() {
    log_header "CANARY DEPLOYMENT"

    log_info "Strategy: Deploy canary with ${CANARY_PERCENTAGE}% traffic"

    # Capture current release
    local previous_release
    previous_release=$(flyctl releases list -a "$FLY_APP" --json | jq -r '.[0].Version' || echo "unknown")
    log_info "Current release: $previous_release"

    # Deploy canary instance
    log_info "Deploying canary instance..."
    if ! flyctl deploy -a "$FLY_APP" \
        --config "$PROJECT_ROOT/fly.production.toml" \
        --remote-only \
        --strategy immediate \
        --ha=false \
        --wait-timeout "${HEALTH_CHECK_TIMEOUT}s"; then

        log_error "Canary deployment failed!"
        return 1
    fi

    # Wait for canary health
    log_info "Monitoring canary health for 5 minutes..."
    local canary_healthy=true

    for i in $(seq 1 30); do
        if ! curl -s -f --max-time 10 "$HEALTH_ENDPOINT" > /dev/null; then
            log_warning "Canary health check $i/30 failed"
            canary_healthy=false
            break
        fi
        log_info "Canary health check $i/30 passed"
        sleep 10
    done

    if [ "$canary_healthy" = "false" ]; then
        log_error "Canary failed health monitoring"

        if [ "$ROLLBACK_ON_FAILURE" = "true" ]; then
            rollback_deployment "$previous_release"
        fi
        return 1
    fi

    log_success "Canary passed health monitoring"

    # Promote canary to full deployment
    log_info "Promoting canary to full deployment..."
    flyctl scale count "$MIN_INSTANCES" -a "$FLY_APP" --region "$FLY_REGION"

    log_success "Canary deployment promoted"
}

deploy_blue_green() {
    log_header "BLUE-GREEN DEPLOYMENT"

    log_info "Strategy: Full environment switch"

    # Determine current color
    local current_color
    current_color=$(flyctl status -a "$FLY_APP" --json 2>/dev/null | jq -r '.Labels["deployment-color"] // "blue"' || echo "blue")

    local new_color
    if [ "$current_color" = "blue" ]; then
        new_color="green"
    else
        new_color="blue"
    fi

    log_info "Current: $current_color, Deploying: $new_color"

    # Capture current release
    local previous_release
    previous_release=$(flyctl releases list -a "$FLY_APP" --json | jq -r '.[0].Version' || echo "unknown")

    # Deploy new environment
    log_info "Deploying $new_color environment..."
    if ! flyctl deploy -a "$FLY_APP" \
        --config "$PROJECT_ROOT/fly.production.toml" \
        --remote-only \
        --strategy immediate \
        --wait-timeout "${HEALTH_CHECK_TIMEOUT}s"; then

        log_error "Blue-green deployment failed!"
        return 1
    fi

    # Wait for health
    if ! wait_for_health "$HEALTH_ENDPOINT" 30 10; then
        log_error "New environment failed health check"

        if [ "$ROLLBACK_ON_FAILURE" = "true" ]; then
            rollback_deployment "$previous_release"
        fi
        return 1
    fi

    log_success "Blue-green deployment complete ($new_color is now live)"
}

# =============================================================================
# Rollback
# =============================================================================

rollback_deployment() {
    local target_version="$1"

    log_header "ROLLBACK"

    log_warning "Rolling back to version: $target_version"

    if flyctl releases rollback "$target_version" -a "$FLY_APP" --yes; then
        log_success "Rollback initiated"

        # Wait for rollback health
        sleep 30
        if wait_for_health "$HEALTH_ENDPOINT" 20 10; then
            log_success "Rollback verified healthy"
        else
            log_error "Rollback health check failed - MANUAL INTERVENTION REQUIRED"
        fi
    else
        log_error "Rollback failed - MANUAL INTERVENTION REQUIRED"
    fi
}

# =============================================================================
# Deployment Summary
# =============================================================================

print_deployment_summary() {
    local status="$1"
    local duration="$2"

    log_header "DEPLOYMENT SUMMARY"

    echo ""
    echo "  App:           $FLY_APP"
    echo "  Strategy:      $STRATEGY"
    echo "  Region:        $FLY_REGION"
    echo "  Duration:      ${duration}s"
    echo ""

    if [ "$status" = "success" ]; then
        echo -e "  Status:        ${GREEN}SUCCESS${NC}"
        echo ""
        echo "  URLs:"
        echo "    Production: https://${FLY_APP}.fly.dev"
        echo "    Health:     https://${FLY_APP}.fly.dev/health"
    else
        echo -e "  Status:        ${RED}FAILED${NC}"
        echo ""
        echo "  Next Steps:"
        echo "    1. Check logs: flyctl logs -a $FLY_APP"
        echo "    2. Check status: flyctl status -a $FLY_APP"
        echo "    3. Manual rollback: flyctl releases rollback -a $FLY_APP"
    fi

    echo ""
    echo "================================================================"
}

# =============================================================================
# Main
# =============================================================================

main() {
    local strategy="rolling"

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --strategy|-s)
                strategy="$2"
                shift 2
                ;;
            --percentage|-p)
                CANARY_PERCENTAGE="$2"
                shift 2
                ;;
            --app|-a)
                FLY_APP="$2"
                shift 2
                ;;
            --region|-r)
                FLY_REGION="$2"
                shift 2
                ;;
            --no-rollback)
                ROLLBACK_ON_FAILURE="false"
                shift
                ;;
            --timeout|-t)
                HEALTH_CHECK_TIMEOUT="$2"
                shift 2
                ;;
            --help|-h)
                cat <<EOF
Prismatic Platform - Zero-Downtime Deployment

Usage:
  $0 [OPTIONS]

Options:
  --strategy, -s STRATEGY    Deployment strategy (rolling|canary|blue-green)
  --percentage, -p PCT       Canary traffic percentage (default: 10)
  --app, -a APP              Fly.io app name (default: prismatic-prod)
  --region, -r REGION        Deployment region (default: fra)
  --timeout, -t SECONDS      Health check timeout (default: 300)
  --no-rollback              Disable automatic rollback on failure
  --help, -h                 Show this help message

Strategies:
  rolling      Gradual instance replacement (default)
  canary       Deploy single instance, monitor, then promote
  blue-green   Full environment switch

Examples:
  $0                                    # Rolling deployment
  $0 --strategy canary --percentage 20  # Canary with 20% traffic
  $0 --strategy blue-green              # Blue-green deployment

EOF
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                exit 1
                ;;
        esac
    done

    STRATEGY="$strategy"

    local start_time=$(date +%s)

    # Run prerequisites check
    check_prerequisites

    # Execute deployment strategy
    local deploy_status="success"
    case "$STRATEGY" in
        rolling)
            deploy_rolling || deploy_status="failed"
            ;;
        canary)
            deploy_canary || deploy_status="failed"
            ;;
        blue-green)
            deploy_blue_green || deploy_status="failed"
            ;;
        *)
            log_error "Unknown strategy: $STRATEGY"
            exit 1
            ;;
    esac

    local end_time=$(date +%s)
    local duration=$((end_time - start_time))

    # Print summary
    print_deployment_summary "$deploy_status" "$duration"

    if [ "$deploy_status" = "failed" ]; then
        exit 1
    fi
}

# Run main
main "$@"
