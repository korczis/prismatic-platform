#!/bin/bash
# =============================================================================
# Blue-Green Deployment Orchestrator - Enterprise Grade
# =============================================================================
#
# MISSION: Orchestrate zero-downtime blue-green deployments with comprehensive
# health validation, automatic rollback, and enterprise monitoring.
#
# AUTHORITY: SUPREME COMMAND | NO MERCY, NO DOUBTS | NO WAY BACK
#
# Usage: ./blue-green-orchestrator.sh [command] [options]
# Commands: deploy, validate, switch, rollback, status
#
# =============================================================================

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
DEPLOYMENT_DIR="${PROJECT_ROOT}/.aiad/deployment"
STATE_DIR="${DEPLOYMENT_DIR}/state"
LOGS_DIR="${DEPLOYMENT_DIR}/logs"

# Environment Configuration
PRODUCTION_DOMAIN="${PRODUCTION_DOMAIN:-prismatic-platform.com}"
GREEN_APP="${GREEN_APP:-prismatic-prod}"
BLUE_APP="${BLUE_APP:-prismatic-staging}"
BACKUP_APP_PREFIX="${BACKUP_APP_PREFIX:-prismatic-prod-old}"
DEFAULT_REGION="${DEFAULT_REGION:-fra}"

# Health Check Configuration
HEALTH_TIMEOUT=10
READINESS_TIMEOUT=15
MAX_HEALTH_ATTEMPTS=30
DNS_PROPAGATION_WAIT=45

# Performance Thresholds
MAX_RESPONSE_TIME_MS=250
MAX_ERROR_RATE=0.05
MIN_SUCCESS_RATE=0.95

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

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

critical() {
    echo -e "${PURPLE}🚨 CRITICAL:${NC} $*"
}

# =============================================================================
# Infrastructure Setup
# =============================================================================

setup_deployment_environment() {
    log "Setting up blue-green deployment environment..."

    # Create necessary directories
    mkdir -p "$DEPLOYMENT_DIR" "$STATE_DIR" "$LOGS_DIR"

    # Ensure flyctl is available
    if ! command -v flyctl >/dev/null 2>&1; then
        error "flyctl is not installed or not in PATH"
        return 1
    fi

    # Verify authentication
    if ! flyctl auth whoami >/dev/null 2>&1; then
        error "flyctl is not authenticated"
        return 1
    fi

    # Initialize deployment state
    cat > "$STATE_DIR/deployment_state.json" <<EOF
{
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "pipeline_id": "${CI_PIPELINE_ID:-local}",
    "commit_sha": "${CI_COMMIT_SHA:-$(git rev-parse HEAD 2>/dev/null || echo 'unknown')}",
    "deployment_id": "$(uuidgen 2>/dev/null || date +%s)",
    "environment": {
        "production_domain": "$PRODUCTION_DOMAIN",
        "green_app": "$GREEN_APP",
        "blue_app": "$BLUE_APP",
        "region": "$DEFAULT_REGION"
    },
    "status": "initializing"
}
EOF

    success "Deployment environment initialized"
}

# =============================================================================
# Health Validation Functions
# =============================================================================

check_app_health() {
    local app_name="$1"
    local check_type="${2:-basic}"
    local max_attempts="${3:-$MAX_HEALTH_ATTEMPTS}"

    log "Checking health for app: $app_name (type: $check_type)"

    local app_url="https://${app_name}.fly.dev"
    local attempts=0
    local success_count=0
    local required_successes=3

    while [ $attempts -lt $max_attempts ]; do
        ((attempts++))

        case "$check_type" in
            "basic")
                if curl -sf --max-time $HEALTH_TIMEOUT "$app_url/health/live" >/dev/null 2>&1; then
                    ((success_count++))
                    info "Health check $attempts/$max_attempts: SUCCESS ($success_count/$required_successes consecutive)"

                    if [ $success_count -ge $required_successes ]; then
                        success "App $app_name is healthy"
                        return 0
                    fi
                else
                    success_count=0
                    warning "Health check $attempts/$max_attempts: FAILED (resetting counter)"
                fi
                ;;

            "ready")
                local ready_response
                if ready_response=$(curl -sf --max-time $READINESS_TIMEOUT "$app_url/health/ready" 2>/dev/null); then
                    local ready_status
                    ready_status=$(echo "$ready_response" | jq -r '.healthy // false' 2>/dev/null || echo "false")

                    if [ "$ready_status" = "true" ]; then
                        ((success_count++))
                        info "Readiness check $attempts/$max_attempts: SUCCESS ($success_count/$required_successes consecutive)"

                        if [ $success_count -ge $required_successes ]; then
                            success "App $app_name is ready"
                            return 0
                        fi
                    else
                        success_count=0
                        warning "Readiness check $attempts/$max_attempts: NOT READY (resetting counter)"
                    fi
                else
                    success_count=0
                    warning "Readiness check $attempts/$max_attempts: NO RESPONSE (resetting counter)"
                fi
                ;;

            "comprehensive")
                # Multi-endpoint health validation
                local endpoints=("/health/live" "/health/ready" "/health/deep")
                local endpoint_success=0

                for endpoint in "${endpoints[@]}"; do
                    if curl -sf --max-time $HEALTH_TIMEOUT "$app_url$endpoint" >/dev/null 2>&1; then
                        ((endpoint_success++))
                    fi
                done

                if [ $endpoint_success -eq ${#endpoints[@]} ]; then
                    ((success_count++))
                    info "Comprehensive check $attempts/$max_attempts: SUCCESS ($success_count/$required_successes consecutive)"

                    if [ $success_count -ge $required_successes ]; then
                        success "App $app_name passed comprehensive health check"
                        return 0
                    fi
                else
                    success_count=0
                    warning "Comprehensive check $attempts/$max_attempts: FAILED ($endpoint_success/${#endpoints[@]} endpoints) (resetting counter)"
                fi
                ;;
        esac

        sleep 10
    done

    error "Health check failed for app $app_name after $max_attempts attempts"
    return 1
}

validate_performance() {
    local app_name="$1"
    local sample_count="${2:-10}"

    log "Validating performance for app: $app_name"

    local app_url="https://${app_name}.fly.dev"
    local total_time=0
    local successful_samples=0
    local failed_samples=0

    for i in $(seq 1 $sample_count); do
        local start_time end_time response_time http_code

        start_time=$(date +%s%3N)
        http_code=$(curl -w "%{http_code}" -s -o /dev/null --max-time 10 "$app_url/" || echo "000")
        end_time=$(date +%s%3N)
        response_time=$((end_time - start_time))

        if [ "$http_code" = "200" ]; then
            ((successful_samples++))
            total_time=$((total_time + response_time))
            info "Performance sample $i: ${response_time}ms (HTTP $http_code)"

            if [ $response_time -gt $MAX_RESPONSE_TIME_MS ]; then
                warning "Sample $i exceeds ${MAX_RESPONSE_TIME_MS}ms threshold"
            fi
        else
            ((failed_samples++))
            error "Performance sample $i: FAILED (HTTP $http_code)"
        fi

        sleep 2
    done

    # Calculate metrics
    local success_rate error_rate avg_response_time

    if [ $successful_samples -gt 0 ]; then
        avg_response_time=$((total_time / successful_samples))
        success_rate=$(echo "scale=3; $successful_samples / $sample_count" | bc)
        error_rate=$(echo "scale=3; $failed_samples / $sample_count" | bc)

        info "Performance Summary:"
        info "  Average Response Time: ${avg_response_time}ms"
        info "  Success Rate: $(echo "$success_rate * 100" | bc)%"
        info "  Error Rate: $(echo "$error_rate * 100" | bc)%"

        # Validate against thresholds
        local performance_passed=true

        if [ $avg_response_time -gt $MAX_RESPONSE_TIME_MS ]; then
            error "Average response time ${avg_response_time}ms exceeds ${MAX_RESPONSE_TIME_MS}ms threshold"
            performance_passed=false
        fi

        if [ "$(echo "$error_rate > $MAX_ERROR_RATE" | bc)" -eq 1 ]; then
            error "Error rate $error_rate exceeds $MAX_ERROR_RATE threshold"
            performance_passed=false
        fi

        if [ "$(echo "$success_rate < $MIN_SUCCESS_RATE" | bc)" -eq 1 ]; then
            error "Success rate $success_rate below $MIN_SUCCESS_RATE threshold"
            performance_passed=false
        fi

        if $performance_passed; then
            success "Performance validation: PASSED"
            return 0
        else
            error "Performance validation: FAILED"
            return 1
        fi
    else
        error "Performance validation: NO SUCCESSFUL SAMPLES"
        return 1
    fi
}

# =============================================================================
# Deployment State Management
# =============================================================================

capture_deployment_state() {
    local phase="$1"

    log "Capturing deployment state: $phase"

    local state_file="$STATE_DIR/${phase}_state.json"

    # Capture current app states
    local green_status blue_status domain_status

    if green_status=$(flyctl status --app "$GREEN_APP" --json 2>/dev/null); then
        info "Green app ($GREEN_APP) status captured"
    else
        green_status="{\"error\": \"app not found or inaccessible\"}"
        warning "Could not capture green app status"
    fi

    if blue_status=$(flyctl status --app "$BLUE_APP" --json 2>/dev/null); then
        info "Blue app ($BLUE_APP) status captured"
    else
        blue_status="{\"error\": \"app not found or inaccessible\"}"
        warning "Could not capture blue app status"
    fi

    # Check domain connectivity
    if curl -sf --max-time 5 "https://$PRODUCTION_DOMAIN/health/live" >/dev/null 2>&1; then
        domain_status="healthy"
    else
        domain_status="unhealthy"
    fi

    # Create state snapshot
    cat > "$state_file" <<EOF
{
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "phase": "$phase",
    "domain": {
        "name": "$PRODUCTION_DOMAIN",
        "status": "$domain_status"
    },
    "apps": {
        "green": $green_status,
        "blue": $blue_status
    }
}
EOF

    success "Deployment state captured: $state_file"
}

# =============================================================================
# Blue-Green Deployment Operations
# =============================================================================

deploy_to_blue() {
    local image_tag="${1:-latest}"

    log "🔵 Deploying to blue environment: $BLUE_APP"

    capture_deployment_state "pre_blue_deploy"

    # Deploy to blue environment
    info "Starting deployment to blue environment..."

    if flyctl deploy \
        --app "$BLUE_APP" \
        --region "$DEFAULT_REGION" \
        --strategy rolling \
        --wait-timeout 900s \
        --image "$image_tag" 2>&1 | tee "$LOGS_DIR/blue_deploy.log"; then

        success "Blue environment deployment completed"
    else
        error "Blue environment deployment failed"
        return 1
    fi

    # Scale blue environment for production load
    info "Scaling blue environment for production readiness..."
    if flyctl scale count 2 --app "$BLUE_APP" --region "$DEFAULT_REGION" 2>&1 | tee -a "$LOGS_DIR/blue_deploy.log"; then
        info "Blue environment scaled to 2 instances"
    else
        warning "Blue environment scaling had issues (may already be at target)"
    fi

    # Wait for instances to stabilize
    info "Waiting for blue environment to stabilize (60s)..."
    sleep 60

    # Comprehensive health validation
    info "Validating blue environment health..."
    if check_app_health "$BLUE_APP" "comprehensive"; then
        success "Blue environment health validation: PASSED"
    else
        error "Blue environment health validation: FAILED"
        return 1
    fi

    # Performance validation
    info "Validating blue environment performance..."
    if validate_performance "$BLUE_APP" 15; then
        success "Blue environment performance validation: PASSED"
    else
        warning "Blue environment performance validation: WARNING (continuing)"
    fi

    capture_deployment_state "post_blue_deploy"
    success "🔵 Blue environment deployment: COMPLETE"
}

atomic_traffic_switch() {
    log "🔄 Executing atomic traffic switch..."

    capture_deployment_state "pre_traffic_switch"

    # Verify blue environment is ready
    info "Final blue environment validation before traffic switch..."
    if ! check_app_health "$BLUE_APP" "ready" 10; then
        error "Blue environment not ready for traffic switch"
        return 1
    fi

    # Create backup of current green app
    local timestamp
    timestamp=$(date +%Y%m%d-%H%M%S)
    local backup_app_name="${BACKUP_APP_PREFIX}-${timestamp}"

    info "Creating backup reference: $backup_app_name"

    # Execute atomic domain transfer
    critical "EXECUTING ATOMIC DOMAIN TRANSFER"
    info "Transferring $PRODUCTION_DOMAIN from $GREEN_APP to $BLUE_APP"

    local switch_start switch_end switch_duration
    switch_start=$(date +%s)

    if timeout 120 flyctl domains transfer "$PRODUCTION_DOMAIN" "$BLUE_APP" 2>&1 | tee "$LOGS_DIR/traffic_switch.log"; then
        switch_end=$(date +%s)
        switch_duration=$((switch_end - switch_start))
        success "Domain transfer completed in ${switch_duration}s"
    else
        switch_end=$(date +%s)
        switch_duration=$((switch_end - switch_start))
        critical "DOMAIN TRANSFER FAILED after ${switch_duration}s"

        # Emergency verification
        if curl -sf --max-time 5 "https://$PRODUCTION_DOMAIN/health/live" >/dev/null 2>&1; then
            warning "Domain is still accessible - manual verification required"
        else
            critical "Domain is INACCESSIBLE - emergency intervention required"
        fi
        return 1
    fi

    # DNS propagation wait
    info "Waiting for DNS propagation (${DNS_PROPAGATION_WAIT}s)..."
    sleep $DNS_PROPAGATION_WAIT

    # Traffic switch verification
    info "Verifying traffic switch success..."
    local verification_attempts=15
    local verification_success=false

    for i in $(seq 1 $verification_attempts); do
        if curl -sf --max-time $HEALTH_TIMEOUT "https://$PRODUCTION_DOMAIN/health/live" >/dev/null 2>&1; then
            info "Traffic verification attempt $i: SUCCESS"

            # Additional readiness verification
            sleep 5
            if curl -sf --max-time $READINESS_TIMEOUT "https://$PRODUCTION_DOMAIN/health/ready" >/dev/null 2>&1; then
                success "Traffic switch verification: COMPLETE"
                verification_success=true
                break
            else
                warning "Readiness check failed on attempt $i"
            fi
        else
            warning "Traffic verification attempt $i: FAILED"
        fi

        sleep 10
    done

    if [ "$verification_success" = "false" ]; then
        critical "TRAFFIC SWITCH VERIFICATION FAILED"
        error "Domain may be inaccessible - emergency intervention required"
        return 1
    fi

    # App renaming for next deployment cycle
    info "Renaming apps for next deployment cycle..."

    # Rename old green app with timestamp
    if flyctl apps rename "$GREEN_APP" "$backup_app_name" 2>&1 | tee -a "$LOGS_DIR/traffic_switch.log"; then
        info "Renamed old green app: $GREEN_APP → $backup_app_name"
    else
        warning "Could not rename old green app (may not exist or permission issue)"
    fi

    # Rename blue app to become new green
    if flyctl apps rename "$BLUE_APP" "$GREEN_APP" 2>&1 | tee -a "$LOGS_DIR/traffic_switch.log"; then
        info "Renamed blue to green: $BLUE_APP → $GREEN_APP"

        # Update environment variables for next deployment
        BLUE_APP="prismatic-staging"  # Reset blue app name
    else
        warning "Could not rename blue app to green"
    fi

    capture_deployment_state "post_traffic_switch"
    success "🔄 Atomic traffic switch: COMPLETE"
}

post_deployment_verification() {
    log "✅ Performing post-deployment verification..."

    # Comprehensive production health check
    local endpoints=("/health/live" "/health/ready" "/health/deep" "/" "/dashboard")
    local total_endpoints=0
    local failed_endpoints=0

    info "Testing production endpoints..."

    for endpoint in "${endpoints[@]}"; do
        ((total_endpoints++))

        local start_time end_time response_time http_code
        start_time=$(date +%s%3N)
        http_code=$(curl -w "%{http_code}" -s -o /dev/null --max-time 15 "https://$PRODUCTION_DOMAIN$endpoint" || echo "000")
        end_time=$(date +%s%3N)
        response_time=$((end_time - start_time))

        if [ "$http_code" = "000" ]; then
            error "FAIL: $endpoint - Connection failed"
            ((failed_endpoints++))
        elif [ "$http_code" != "200" ]; then
            warning "WARN: $endpoint - HTTP $http_code (${response_time}ms)"
            ((failed_endpoints++))
        elif [ $response_time -gt $MAX_RESPONSE_TIME_MS ]; then
            warning "WARN: $endpoint - ${response_time}ms (exceeds ${MAX_RESPONSE_TIME_MS}ms) HTTP $http_code"
        else
            success "PASS: $endpoint - ${response_time}ms HTTP $http_code"
        fi
    done

    # Generate production health summary
    info ""
    info "=== PRODUCTION HEALTH SUMMARY ==="
    info "Endpoints tested: $total_endpoints"
    info "Passed: $((total_endpoints - failed_endpoints))"
    info "Failed: $failed_endpoints"
    info "Domain: $PRODUCTION_DOMAIN"
    info "Status: PRODUCTION LIVE"

    local verification_status
    if [ $failed_endpoints -gt 1 ]; then
        warning "Multiple endpoints failed - monitor closely"
        verification_status="degraded"
    elif [ $failed_endpoints -eq 1 ]; then
        warning "One endpoint failed - acceptable for initial deployment"
        verification_status="acceptable"
    else
        success "All critical endpoints healthy"
        verification_status="healthy"
    fi

    # Update deployment state
    jq --arg status "$verification_status" --argjson failed "$failed_endpoints" --argjson total "$total_endpoints" \
       '. + {
           "verification": {
               "status": $status,
               "failed_endpoints": $failed,
               "total_endpoints": $total,
               "success_rate": ($total - $failed) / $total
           }
       }' "$STATE_DIR/deployment_state.json" > "$STATE_DIR/deployment_state.json.tmp" && \
       mv "$STATE_DIR/deployment_state.json.tmp" "$STATE_DIR/deployment_state.json"

    success "✅ Post-deployment verification: COMPLETE"
    return 0
}

# =============================================================================
# Emergency Rollback Operations
# =============================================================================

emergency_rollback() {
    local reason="${1:-manual_trigger}"

    critical "🚨 EMERGENCY ROLLBACK INITIATED"
    log "Reason: $reason"

    capture_deployment_state "pre_emergency_rollback"

    # Find most recent backup app
    local old_apps
    if old_apps=$(flyctl apps list --json 2>/dev/null | jq -r ".[] | select(.Name | contains(\"$BACKUP_APP_PREFIX\")) | .Name" | sort -r | head -1); then
        if [[ -z "$old_apps" ]]; then
            critical "No backup app found for emergency rollback"
            error "Available apps:"
            flyctl apps list 2>/dev/null || error "Could not list apps"
            return 1
        fi
    else
        critical "Could not query apps for rollback"
        return 1
    fi

    local old_app="$old_apps"
    critical "Rolling back to: $old_app"

    # Scale up backup app
    info "Scaling up backup app for rollback..."
    if flyctl scale count 2 --app "$old_app" --region "$DEFAULT_REGION"; then
        info "Backup app scaled successfully"
    else
        warning "Scale command had issues - continuing"
    fi

    # Wait for backup app readiness
    info "Waiting for backup app to be ready (60s)..."
    sleep 60

    # Validate backup app health before switching traffic
    info "Validating backup app health..."
    if ! check_app_health "$old_app" "ready" 20; then
        critical "Backup app is not healthy - cannot complete rollback safely"
        return 1
    fi

    # Transfer domain back to backup app
    critical "Transferring domain back to $old_app"
    if timeout 120 flyctl domains transfer "$PRODUCTION_DOMAIN" "$old_app" 2>&1 | tee "$LOGS_DIR/emergency_rollback.log"; then
        success "Emergency domain transfer completed"
    else
        critical "EMERGENCY ROLLBACK DOMAIN TRANSFER FAILED"
        return 1
    fi

    # Wait for DNS propagation
    info "Waiting for DNS propagation (${DNS_PROPAGATION_WAIT}s)..."
    sleep $DNS_PROPAGATION_WAIT

    # Verify rollback success
    info "Verifying emergency rollback success..."
    for i in {1..15}; do
        if curl -sf --max-time $HEALTH_TIMEOUT "https://$PRODUCTION_DOMAIN/health/live" >/dev/null 2>&1; then
            success "Emergency rollback verification: SUCCESS on attempt $i"

            # Additional comprehensive verification
            if check_app_health "$(echo "$PRODUCTION_DOMAIN" | cut -d. -f1)" "ready" 5; then
                critical "🎯 EMERGENCY ROLLBACK COMPLETED SUCCESSFULLY"
                capture_deployment_state "post_emergency_rollback"
                return 0
            fi
        fi
        warning "Rollback verification attempt $i failed"
        sleep 15
    done

    critical "EMERGENCY ROLLBACK VERIFICATION FAILED"
    critical "MANUAL INTERVENTION REQUIRED IMMEDIATELY"
    return 1
}

# =============================================================================
# Status and Monitoring
# =============================================================================

show_deployment_status() {
    log "📊 Current Deployment Status"

    # Current domain status
    if curl -sf --max-time 5 "https://$PRODUCTION_DOMAIN/health/live" >/dev/null 2>&1; then
        success "Production domain ($PRODUCTION_DOMAIN): HEALTHY"
    else
        error "Production domain ($PRODUCTION_DOMAIN): UNHEALTHY"
    fi

    # App status
    for app in "$GREEN_APP" "$BLUE_APP"; do
        if flyctl status --app "$app" >/dev/null 2>&1; then
            local app_status
            app_status=$(flyctl status --app "$app" --json | jq -r '.Status // "unknown"')
            info "App $app: $app_status"
        else
            warning "App $app: NOT ACCESSIBLE"
        fi
    done

    # Recent backup apps
    info "Available backup apps:"
    flyctl apps list --json 2>/dev/null | jq -r ".[] | select(.Name | contains(\"$BACKUP_APP_PREFIX\")) | .Name" | sort -r | head -5 || warning "Could not list backup apps"

    # Latest deployment state
    if [[ -f "$STATE_DIR/deployment_state.json" ]]; then
        local last_update
        last_update=$(jq -r '.timestamp // "unknown"' "$STATE_DIR/deployment_state.json")
        info "Last state update: $last_update"
    fi
}

# =============================================================================
# Main Execution
# =============================================================================

main() {
    local command="${1:-status}"
    shift || true

    case "$command" in
        "deploy")
            local image_tag="${1:-latest}"
            setup_deployment_environment
            deploy_to_blue "$image_tag" || return 1
            ;;

        "switch")
            setup_deployment_environment
            atomic_traffic_switch || return 1
            post_deployment_verification || return 1
            ;;

        "full-deploy")
            local image_tag="${1:-latest}"
            setup_deployment_environment
            deploy_to_blue "$image_tag" || return 1
            atomic_traffic_switch || return 1
            post_deployment_verification || return 1
            ;;

        "validate")
            local app_name="${1:-$BLUE_APP}"
            local check_type="${2:-comprehensive}"
            check_app_health "$app_name" "$check_type" || return 1
            validate_performance "$app_name" || return 1
            ;;

        "rollback")
            local reason="${1:-manual_trigger}"
            setup_deployment_environment
            emergency_rollback "$reason" || return 1
            ;;

        "status")
            setup_deployment_environment
            show_deployment_status
            ;;

        *)
            error "Unknown command: $command"
            echo "Usage: $0 [deploy|switch|full-deploy|validate|rollback|status] [options]"
            echo ""
            echo "Commands:"
            echo "  deploy <image_tag>         Deploy to blue environment"
            echo "  switch                     Switch traffic from green to blue"
            echo "  full-deploy <image_tag>    Complete blue-green deployment"
            echo "  validate <app> <type>      Validate app health and performance"
            echo "  rollback <reason>          Emergency rollback to previous version"
            echo "  status                     Show current deployment status"
            return 1
            ;;
    esac

    success "Blue-green orchestrator: $command completed successfully"
}

# Execute main function with all arguments
main "$@"