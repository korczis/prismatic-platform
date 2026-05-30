#!/bin/bash
set -euo pipefail

# =============================================================================
# Blue-Green Deployment Script for Prismatic Platform
# =============================================================================
#
# MISSION: Zero-downtime deployment using Fly.io Blue-Green strategy
# AUTHORITY: SUPREME COMMAND | NO MERCY, NO DOUBTS
#
# Usage:
#   ./scripts/blue-green-deploy.sh deploy
#   ./scripts/blue-green-deploy.sh rollback
#   ./scripts/blue-green-deploy.sh status
#
# Prerequisites:
#   - FLY_API_TOKEN set
#   - flyctl installed
#   - jq and curl installed
#
# Architecture:
#   Green (Live): prismatic-prod -> prismatic-platform.com
#   Blue (Staging): prismatic-staging -> internal only
#
# =============================================================================

set -euo pipefail

# Configuration
DOMAIN="prismatic-platform.com"
GREEN_APP="prismatic-prod"
BLUE_APP="prismatic-staging"
HEALTH_TIMEOUT=300
SWITCH_TIMEOUT=60
ROLLBACK_TIMEOUT=60

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "\n${YELLOW}=== $1 ===${NC}"
}

# Validate prerequisites
validate_prerequisites() {
    log_step "Validating Prerequisites"

    # Check flyctl
    if ! command -v flyctl &> /dev/null; then
        log_error "flyctl not found. Install with: curl -L https://fly.io/install.sh | sh"
        exit 1
    fi

    # Check jq
    if ! command -v jq &> /dev/null; then
        log_error "jq not found. Install with: brew install jq"
        exit 1
    fi

    # Check API token
    if [ -z "${FLY_API_TOKEN:-}" ]; then
        log_error "FLY_API_TOKEN not set. Generate with: fly tokens create deploy"
        exit 1
    fi

    # Validate flyctl authentication
    if ! flyctl auth whoami &>/dev/null; then
        log_error "flyctl authentication failed. Check FLY_API_TOKEN"
        exit 1
    fi

    log_success "All prerequisites validated"
}

# Health check function with retry logic
health_check() {
    local app=$1
    local check_type=${2:-live}
    local timeout=${3:-30}
    local interval=${4:-5}

    log_info "Running $check_type health check for $app (timeout: ${timeout}s)"

    local attempts=$((timeout / interval))
    local url="https://${app}.fly.dev/health/${check_type}"

    for i in $(seq 1 $attempts); do
        if curl -sf --max-time $interval "$url" &>/dev/null; then
            log_success "$check_type health check passed for $app (attempt $i)"
            return 0
        fi

        if [ $i -lt $attempts ]; then
            log_info "Health check $i failed, retrying in ${interval}s..."
            sleep $interval
        fi
    done

    log_error "$check_type health check failed for $app after ${timeout}s"
    return 1
}

# Comprehensive health validation
validate_health() {
    local app=$1
    log_step "Health Validation: $app"

    # Phase 1: Liveness (quick checks)
    health_check "$app" "live" 60 5 || return 1

    # Phase 2: Readiness (includes database)
    health_check "$app" "ready" 90 10 || return 1

    # Phase 3: Deep health (full system)
    log_info "Running deep health check for $app"
    local deep_response
    if deep_response=$(curl -sf --max-time 30 "https://${app}.fly.dev/health/deep" 2>/dev/null); then
        local healthy=$(echo "$deep_response" | jq -r '.healthy // false')
        local score=$(echo "$deep_response" | jq -r '.score // 0')

        if [ "$healthy" = "true" ]; then
            log_success "Deep health check passed for $app (score: $score)"
        else
            log_warning "Deep health check degraded for $app (score: $score) - proceeding"
        fi
    else
        log_warning "Deep health endpoint not available for $app - proceeding"
    fi

    # Phase 4: Performance validation
    log_info "Running performance validation for $app"
    local total_time=0
    local successful_samples=0

    for i in $(seq 1 5); do
        local start=$(date +%s%N)
        if curl -sf -o /dev/null --max-time 10 "https://${app}.fly.dev/" 2>/dev/null; then
            local end=$(date +%s%N)
            local duration_ms=$(( (end - start) / 1000000 ))
            total_time=$((total_time + duration_ms))
            successful_samples=$((successful_samples + 1))

            if [ $duration_ms -gt 250 ]; then
                log_warning "Performance sample $i: ${duration_ms}ms (exceeds 250ms threshold)"
            else
                log_info "Performance sample $i: ${duration_ms}ms"
            fi
        else
            log_warning "Performance sample $i failed"
        fi
        sleep 2
    done

    if [ $successful_samples -gt 0 ]; then
        local avg_time=$((total_time / successful_samples))
        log_info "Performance average: ${avg_time}ms over $successful_samples samples"

        if [ $avg_time -gt 250 ]; then
            log_warning "Performance exceeds 250ms threshold but deployment proceeds"
        fi
    fi

    log_success "All health checks completed for $app"
    return 0
}

# Get current app serving the domain
get_current_app() {
    # Check which app is currently serving the domain
    local response
    if response=$(curl -sf -I "https://$DOMAIN/health/live" 2>/dev/null); then
        # Extract Fly app from server header or other indicators
        # This is a simplified check - in practice, you might use fly domains list
        if echo "$response" | grep -q "prismatic-prod"; then
            echo "$GREEN_APP"
        else
            echo "$BLUE_APP"
        fi
    else
        log_warning "Could not determine current app from domain - assuming $GREEN_APP"
        echo "$GREEN_APP"
    fi
}

# Get app status
get_app_status() {
    local app=$1
    if flyctl status --app "$app" --json 2>/dev/null | jq -r '.Status' 2>/dev/null; then
        return 0
    else
        echo "unknown"
        return 1
    fi
}

# Deploy to Blue environment
deploy_blue() {
    log_step "Blue Environment Deployment"

    # Deploy to blue environment
    log_info "Deploying to Blue environment: $BLUE_APP"
    if ! flyctl deploy --app "$BLUE_APP" --config fly.staging.toml --wait-timeout 600s; then
        log_error "Blue deployment failed"
        return 1
    fi

    # Scale Blue to 2 instances
    log_info "Scaling Blue environment to 2 instances"
    flyctl scale count 2 --app "$BLUE_APP" --region fra || log_warning "Scale command returned non-zero (may already be at target)"

    # Wait for instances to be ready
    log_info "Waiting for Blue instances to be ready"
    sleep 30

    # Validate Blue health
    if ! validate_health "$BLUE_APP"; then
        log_error "Blue environment health validation failed"
        return 1
    fi

    log_success "Blue environment deployment completed successfully"
    return 0
}

# Atomic Blue-Green switch
switch_traffic() {
    log_step "Atomic Traffic Switch"

    local current_app
    current_app=$(get_current_app)
    log_info "Current app serving $DOMAIN: $current_app"

    # Prepare switch
    if [ "$current_app" = "$GREEN_APP" ]; then
        local old_app="$GREEN_APP"
        local new_app="$BLUE_APP"
    else
        local old_app="$BLUE_APP"
        local new_app="$GREEN_APP"
    fi

    log_info "Switching traffic from $old_app to $new_app"

    # ATOMIC OPERATION: Domain transfer
    log_info "Transferring domain $DOMAIN to $new_app"
    if ! timeout $SWITCH_TIMEOUT flyctl domains transfer "$DOMAIN" "$new_app" 2>/dev/null; then
        log_error "Domain transfer failed or timed out"
        return 1
    fi

    # Wait for DNS propagation
    log_info "Waiting for DNS propagation (15s)"
    sleep 15

    # Verify new app is receiving traffic
    log_info "Verifying new app receives traffic"
    local verification_attempts=6
    for i in $(seq 1 $verification_attempts); do
        if curl -sf --max-time 10 "https://$DOMAIN/health/live" &>/dev/null; then
            log_success "Traffic successfully switched to $new_app"

            # App renaming for next deployment
            log_info "Renaming apps for next deployment cycle"
            local timestamp=$(date +%Y%m%d-%H%M%S)

            # Rename old app with timestamp
            flyctl apps rename "$old_app" "${old_app}-old-${timestamp}" || log_warning "Could not rename old app"

            # Rename new app to production name
            if [ "$new_app" = "$BLUE_APP" ]; then
                flyctl apps rename "$new_app" "$GREEN_APP" || log_warning "Could not rename new app"
            fi

            return 0
        fi

        log_info "Traffic verification attempt $i failed, retrying..."
        sleep 5
    done

    log_error "Traffic switch verification failed"
    return 1
}

# Emergency rollback
rollback() {
    log_step "Emergency Rollback"

    # Find old app (most recent backup)
    local old_apps
    old_apps=$(flyctl apps list --json 2>/dev/null | jq -r '.[] | select(.Name | contains("prismatic-prod-old")) | .Name' | sort -r | head -1)

    if [ -z "$old_apps" ]; then
        log_error "No old app found for rollback"
        return 1
    fi

    local old_app="$old_apps"
    log_info "Rolling back to: $old_app"

    # Scale up old app
    log_info "Scaling up old app: $old_app"
    flyctl scale count 2 --app "$old_app" --region fra || true

    # Wait for old app to be ready
    log_info "Waiting for old app to be ready"
    sleep 20

    # Transfer domain back
    log_info "Transferring domain back to $old_app"
    if ! timeout $ROLLBACK_TIMEOUT flyctl domains transfer "$DOMAIN" "$old_app"; then
        log_error "Domain transfer back failed"
        return 1
    fi

    # Verify rollback
    sleep 15
    if health_check "$old_app" "live" 60 5; then
        log_success "Rollback completed successfully"
        return 0
    else
        log_error "Rollback verification failed"
        return 1
    fi
}

# Show deployment status
show_status() {
    log_step "Deployment Status"

    # Current domain status
    echo "Domain Status:"
    echo "  Domain: $DOMAIN"
    local current_status
    if current_status=$(curl -sf -I "https://$DOMAIN/health/live" 2>/dev/null); then
        echo "  Status: ✅ Healthy"
        echo "  Response: $(echo "$current_status" | head -1)"
    else
        echo "  Status: ❌ Unhealthy"
    fi
    echo ""

    # App statuses
    echo "App Statuses:"
    for app in "$GREEN_APP" "$BLUE_APP"; do
        local status
        status=$(get_app_status "$app")
        echo "  $app: $status"
    done
    echo ""

    # Domain mappings
    echo "Domain Mappings:"
    flyctl domains list --app "$GREEN_APP" 2>/dev/null | grep "$DOMAIN" || echo "  No domains for $GREEN_APP"
    flyctl domains list --app "$BLUE_APP" 2>/dev/null | grep "$DOMAIN" || echo "  No domains for $BLUE_APP"
}

# Main execution
main() {
    local command=${1:-status}

    validate_prerequisites

    case $command in
        "deploy")
            log_info "Starting Blue-Green deployment"

            # Step 1: Deploy to Blue
            if ! deploy_blue; then
                log_error "Blue deployment failed"
                exit 1
            fi

            # Step 2: Switch traffic
            if ! switch_traffic; then
                log_error "Traffic switch failed - manual intervention may be required"
                exit 1
            fi

            log_success "Blue-Green deployment completed successfully"
            show_status
            ;;

        "rollback")
            log_info "Starting emergency rollback"
            if ! rollback; then
                log_error "Rollback failed"
                exit 1
            fi
            log_success "Emergency rollback completed"
            show_status
            ;;

        "status")
            show_status
            ;;

        *)
            echo "Usage: $0 {deploy|rollback|status}"
            echo ""
            echo "Commands:"
            echo "  deploy   - Deploy using Blue-Green strategy"
            echo "  rollback - Emergency rollback to previous version"
            echo "  status   - Show current deployment status"
            exit 1
            ;;
    esac
}

# Execute main function with all arguments
main "$@"