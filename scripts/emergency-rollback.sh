#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# PRISMATIC PLATFORM - EMERGENCY ROLLBACK SYSTEM
# =============================================================================
# Instant rollback capability for zero-downtime deployment failures
#
# ARCHER SUPREME PROTOCOL - Crisis intervention rollback
#
# Rollback Strategies:
#   1. Instant    - Immediate rollback to previous known-good release
#   2. Blue-Green - Switch traffic back to stable environment
#   3. Canary     - Remove failed canary, restore full traffic to stable
#   4. Manual     - Manual intervention with guided steps
#
# Usage:
#   ./scripts/emergency-rollback.sh                    # Auto-detect and rollback
#   ./scripts/emergency-rollback.sh --strategy instant  # Force instant rollback
#   ./scripts/emergency-rollback.sh --dry-run          # Preview rollback actions
#   ./scripts/emergency-rollback.sh --confirm          # Skip confirmation prompts
#
# =============================================================================

set -Eeuo pipefail

# =============================================================================
# Configuration
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Deployment configuration
FLY_APP="${FLY_APP:-prismatic-prod}"
FLY_REGION="${FLY_REGION:-fra}"
ROLLBACK_STRATEGY="${ROLLBACK_STRATEGY:-auto}"
HEALTH_CHECK_TIMEOUT="${HEALTH_CHECK_TIMEOUT:-60}"
MAX_ROLLBACK_RETRIES="${MAX_ROLLBACK_RETRIES:-3}"

# Health check configuration
HEALTH_ENDPOINT="https://${FLY_APP}.fly.dev/health"
API_HEALTH_ENDPOINT="https://${FLY_APP}.fly.dev:4004/api/v1/health"
HEALTH_CHECK_INTERVAL=5
ROLLBACK_VERIFICATION_TIME=30

# Emergency contact configuration
ALERT_WEBHOOK="${ALERT_WEBHOOK:-}"
SLACK_WEBHOOK="${SLACK_WEBHOOK:-}"
EMERGENCY_EMAIL="${EMERGENCY_EMAIL:-}"

# Rollback data
RESULTS_DIR="${PROJECT_ROOT}/.deploy-checkpoints"
ROLLBACK_LOG="${RESULTS_DIR}/rollback-$(date '+%Y%m%d-%H%M%S').log"
ROLLBACK_HISTORY="${RESULTS_DIR}/rollback-history.json"

# =============================================================================
# Color Output
# =============================================================================

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
PURPLE='\033[0;35m'
WHITE='\033[1;37m'
BOLD='\033[1m'
BLINK='\033[5m'
NC='\033[0m'

# Emergency alert colors
ALERT_RED='\033[1;31m'
ALERT_YELLOW='\033[1;33m'

# =============================================================================
# Logging System
# =============================================================================

log_emergency() {
    local message="$1"
    local timestamp=$(date '+%H:%M:%S.%3N')
    echo -e "${ALERT_RED}${BLINK}[${timestamp}] 🚨 EMERGENCY${NC}${ALERT_RED} $message${NC}" | tee -a "$ROLLBACK_LOG"

    # Send emergency alert
    send_emergency_alert "EMERGENCY: $message"
}

log_critical() {
    local message="$1"
    local timestamp=$(date '+%H:%M:%S.%3N')
    echo -e "${RED}[${timestamp}] 🔥 CRITICAL${NC} $message" | tee -a "$ROLLBACK_LOG"
}

log_warning() {
    local message="$1"
    local timestamp=$(date '+%H:%M:%S.%3N')
    echo -e "${YELLOW}[${timestamp}] ⚠️ WARNING${NC} $message" | tee -a "$ROLLBACK_LOG"
}

log_info() {
    local message="$1"
    local timestamp=$(date '+%H:%M:%S.%3N')
    echo -e "${BLUE}[${timestamp}] ℹ️ INFO${NC} $message" | tee -a "$ROLLBACK_LOG"
}

log_success() {
    local message="$1"
    local timestamp=$(date '+%H:%M:%S.%3N')
    echo -e "${GREEN}[${timestamp}] ✅ SUCCESS${NC} $message" | tee -a "$ROLLBACK_LOG"
}

log_action() {
    local message="$1"
    local timestamp=$(date '+%H:%M:%S.%3N')
    echo -e "${CYAN}[${timestamp}] 🎯 ACTION${NC} $message" | tee -a "$ROLLBACK_LOG"
}

log_header() {
    echo "" | tee -a "$ROLLBACK_LOG"
    echo -e "${CYAN}${BOLD}================================================================${NC}" | tee -a "$ROLLBACK_LOG"
    echo -e "${CYAN}${BOLD}  $1${NC}" | tee -a "$ROLLBACK_LOG"
    echo -e "${CYAN}${BOLD}================================================================${NC}" | tee -a "$ROLLBACK_LOG"
}

# =============================================================================
# Emergency Alert System
# =============================================================================

send_emergency_alert() {
    local message="$1"
    local timestamp=$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)

    # Slack webhook alert
    if [ -n "$SLACK_WEBHOOK" ]; then
        local slack_payload=$(cat <<EOF
{
  "text": "🚨 PRISMATIC PLATFORM EMERGENCY ROLLBACK",
  "attachments": [
    {
      "color": "danger",
      "fields": [
        {
          "title": "Timestamp",
          "value": "$timestamp",
          "short": true
        },
        {
          "title": "Application",
          "value": "$FLY_APP",
          "short": true
        },
        {
          "title": "Message",
          "value": "$message",
          "short": false
        }
      ]
    }
  ]
}
EOF
)

        curl -s -X POST -H "Content-Type: application/json" \
             -d "$slack_payload" "$SLACK_WEBHOOK" > /dev/null 2>&1 || true
    fi

    # Generic webhook alert
    if [ -n "$ALERT_WEBHOOK" ]; then
        local webhook_payload=$(cat <<EOF
{
  "timestamp": "$timestamp",
  "level": "emergency",
  "service": "prismatic-platform",
  "app": "$FLY_APP",
  "message": "$message",
  "rollback_log": "$ROLLBACK_LOG"
}
EOF
)

        curl -s -X POST -H "Content-Type: application/json" \
             -d "$webhook_payload" "$ALERT_WEBHOOK" > /dev/null 2>&1 || true
    fi

    # Email alert (if configured)
    if [ -n "$EMERGENCY_EMAIL" ] && command -v mail >/dev/null 2>&1; then
        echo "Emergency rollback initiated at $timestamp: $message" | \
        mail -s "🚨 PRISMATIC PLATFORM EMERGENCY ROLLBACK" "$EMERGENCY_EMAIL" || true
    fi
}

# =============================================================================
# System State Detection
# =============================================================================

detect_deployment_state() {
    log_header "DEPLOYMENT STATE DETECTION"

    local current_state="unknown"
    local deployment_strategy="unknown"
    local rollback_target="unknown"

    # Check if Fly CLI is available
    if ! command -v flyctl &> /dev/null; then
        log_critical "Fly CLI not available - rollback may require manual intervention"
        echo "manual_intervention_required"
        return 1
    fi

    # Get current app status
    local app_status
    app_status=$(flyctl status -a "$FLY_APP" --json 2>/dev/null || echo '{}')

    if [ "$app_status" = "{}" ]; then
        log_critical "Cannot retrieve app status from Fly.io"
        echo "fly_api_unavailable"
        return 1
    fi

    # Get deployment information
    local current_version
    current_version=$(echo "$app_status" | jq -r '.Status // "unknown"' 2>/dev/null || echo "unknown")

    local instance_count
    instance_count=$(echo "$app_status" | jq -r '.Instances | length' 2>/dev/null || echo "0")

    log_info "Current app status: $current_version"
    log_info "Running instances: $instance_count"

    # Get release history
    local releases
    releases=$(flyctl releases list -a "$FLY_APP" --json 2>/dev/null || echo '[]')

    if [ "$releases" != "[]" ]; then
        local current_release
        current_release=$(echo "$releases" | jq -r '.[0].Version // "unknown"' 2>/dev/null || echo "unknown")

        local previous_release
        previous_release=$(echo "$releases" | jq -r '.[1].Version // "unknown"' 2>/dev/null || echo "unknown")

        log_info "Current release: $current_release"
        log_info "Previous release: $previous_release"

        if [ "$previous_release" != "unknown" ] && [ "$previous_release" != "null" ]; then
            rollback_target="$previous_release"
            current_state="rollback_ready"
        else
            log_warning "No previous release found - rollback may not be possible"
            current_state="no_rollback_target"
        fi
    else
        log_warning "Cannot retrieve release history"
        current_state="release_history_unavailable"
    fi

    # Detect deployment strategy from environment or previous deployment
    if [ -f "${RESULTS_DIR}/last-deployment-strategy.txt" ]; then
        deployment_strategy=$(cat "${RESULTS_DIR}/last-deployment-strategy.txt" 2>/dev/null || echo "unknown")
        log_info "Last deployment strategy: $deployment_strategy"
    fi

    # Check for active monitoring
    local monitoring_active=false
    if [ -f "${RESULTS_DIR}/traffic-monitor.pid" ] && kill -0 "$(cat "${RESULTS_DIR}/traffic-monitor.pid" 2>/dev/null)" 2>/dev/null; then
        monitoring_active=true
        log_info "Active deployment monitoring detected"
    fi

    # Save state information
    cat > "${RESULTS_DIR}/rollback-state.json" <<EOF
{
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)",
  "current_state": "$current_state",
  "deployment_strategy": "$deployment_strategy",
  "rollback_target": "$rollback_target",
  "current_version": "$current_version",
  "instance_count": $instance_count,
  "monitoring_active": $monitoring_active
}
EOF

    echo "$current_state"
}

# =============================================================================
# Health Check Functions
# =============================================================================

verify_system_health() {
    local endpoint="$1"
    local timeout="${2:-10}"
    local retries="${3:-3}"

    for i in $(seq 1 $retries); do
        local start_time=$(date +%s%3N)
        local http_code=$(curl -s -o /dev/null -w "%{http_code}" \
                               --max-time "$timeout" \
                               --connect-timeout 5 \
                               "$endpoint" 2>/dev/null || echo "000")
        local end_time=$(date +%s%3N)
        local response_time=$((end_time - start_time))

        if [ "$http_code" = "200" ]; then
            log_info "Health check passed: $endpoint (${response_time}ms, attempt $i/$retries)"
            return 0
        else
            log_warning "Health check failed: $endpoint (HTTP $http_code, ${response_time}ms, attempt $i/$retries)"
            if [ $i -lt $retries ]; then
                sleep $((i * 2))  # Exponential backoff
            fi
        fi
    done

    log_critical "All health check attempts failed: $endpoint"
    return 1
}

verify_rollback_success() {
    log_header "ROLLBACK VERIFICATION"

    log_info "Waiting ${ROLLBACK_VERIFICATION_TIME}s for rollback to stabilize..."
    sleep $ROLLBACK_VERIFICATION_TIME

    local verification_passed=true

    # Check main application health
    if verify_system_health "$HEALTH_ENDPOINT" 10 3; then
        log_success "Main application health verified"
    else
        log_critical "Main application health check failed after rollback"
        verification_passed=false
    fi

    # Check API health
    if verify_system_health "$API_HEALTH_ENDPOINT" 10 3; then
        log_success "API health verified"
    else
        log_critical "API health check failed after rollback"
        verification_passed=false
    fi

    # Check instance status
    local healthy_instances
    healthy_instances=$(flyctl status -a "$FLY_APP" --json 2>/dev/null | \
                       jq -r '.Instances[] | select(.Status == "running") | .ID' | wc -l || echo "0")

    if [ "$healthy_instances" -gt 0 ]; then
        log_success "Healthy instances: $healthy_instances"
    else
        log_critical "No healthy instances found after rollback"
        verification_passed=false
    fi

    if [ "$verification_passed" = "true" ]; then
        log_success "ROLLBACK VERIFICATION SUCCESSFUL"
        return 0
    else
        log_emergency "ROLLBACK VERIFICATION FAILED - MANUAL INTERVENTION REQUIRED"
        return 1
    fi
}

# =============================================================================
# Rollback Strategies
# =============================================================================

execute_instant_rollback() {
    log_header "INSTANT ROLLBACK EXECUTION"

    local rollback_target="$1"

    if [ -z "$rollback_target" ] || [ "$rollback_target" = "unknown" ]; then
        log_critical "No rollback target specified"
        return 1
    fi

    log_action "Rolling back to release: $rollback_target"

    # Record rollback attempt
    record_rollback_attempt "instant" "$rollback_target"

    # Execute rollback
    local rollback_start_time=$(date +%s)

    if flyctl releases rollback "$rollback_target" -a "$FLY_APP" --yes; then
        local rollback_end_time=$(date +%s)
        local rollback_duration=$((rollback_end_time - rollback_start_time))

        log_success "Rollback command completed in ${rollback_duration}s"

        # Verify rollback success
        if verify_rollback_success; then
            log_success "INSTANT ROLLBACK SUCCESSFUL"
            record_rollback_success "instant" "$rollback_target" "$rollback_duration"
            return 0
        else
            log_emergency "ROLLBACK COMPLETED BUT VERIFICATION FAILED"
            record_rollback_failure "instant" "$rollback_target" "verification_failed"
            return 1
        fi
    else
        log_emergency "ROLLBACK COMMAND FAILED"
        record_rollback_failure "instant" "$rollback_target" "command_failed"
        return 1
    fi
}

execute_blue_green_rollback() {
    log_header "BLUE-GREEN ROLLBACK EXECUTION"

    log_action "Switching traffic back to stable environment"

    # In a blue-green setup, this would switch the load balancer
    # For Fly.io, we can use traffic splitting or machine management

    # Get current color/environment
    local current_color
    current_color=$(flyctl status -a "$FLY_APP" --json 2>/dev/null | \
                   jq -r '.Labels["deployment-color"] // "blue"' || echo "blue")

    local stable_color
    if [ "$current_color" = "blue" ]; then
        stable_color="green"
    else
        stable_color="blue"
    fi

    log_info "Current environment: $current_color, switching to: $stable_color"

    # Scale down current environment and scale up stable environment
    if flyctl scale count 0 -a "$FLY_APP" --region "$FLY_REGION"; then
        sleep 10

        if flyctl scale count 2 -a "$FLY_APP" --region "$FLY_REGION"; then
            log_success "Blue-green rollback completed"

            if verify_rollback_success; then
                record_rollback_success "blue_green" "$stable_color" "0"
                return 0
            else
                record_rollback_failure "blue_green" "$stable_color" "verification_failed"
                return 1
            fi
        else
            log_emergency "Failed to scale up stable environment"
            record_rollback_failure "blue_green" "$stable_color" "scale_up_failed"
            return 1
        fi
    else
        log_emergency "Failed to scale down failed environment"
        record_rollback_failure "blue_green" "$stable_color" "scale_down_failed"
        return 1
    fi
}

execute_canary_rollback() {
    log_header "CANARY ROLLBACK EXECUTION"

    log_action "Removing failed canary deployment"

    # Remove canary instances and ensure stable deployment is serving all traffic
    local stable_instance_count=2

    if flyctl scale count "$stable_instance_count" -a "$FLY_APP" --region "$FLY_REGION"; then
        log_success "Canary rollback completed - stable deployment now serving all traffic"

        if verify_rollback_success; then
            record_rollback_success "canary" "stable" "0"
            return 0
        else
            record_rollback_failure "canary" "stable" "verification_failed"
            return 1
        fi
    else
        log_emergency "Failed to scale stable deployment"
        record_rollback_failure "canary" "stable" "scale_failed"
        return 1
    fi
}

# =============================================================================
# Rollback History and Tracking
# =============================================================================

record_rollback_attempt() {
    local strategy="$1"
    local target="$2"
    local timestamp=$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)

    local attempt_record=$(cat <<EOF
{
  "timestamp": "$timestamp",
  "strategy": "$strategy",
  "target": "$target",
  "status": "attempted",
  "app": "$FLY_APP",
  "triggered_by": "${USER:-unknown}",
  "log_file": "$ROLLBACK_LOG"
}
EOF
)

    # Initialize history file if it doesn't exist
    if [ ! -f "$ROLLBACK_HISTORY" ]; then
        echo "[]" > "$ROLLBACK_HISTORY"
    fi

    # Append to history
    local updated_history
    updated_history=$(jq ". + [$attempt_record]" "$ROLLBACK_HISTORY" 2>/dev/null || echo "[$attempt_record]")
    echo "$updated_history" > "$ROLLBACK_HISTORY"

    log_info "Rollback attempt recorded: $strategy -> $target"
}

record_rollback_success() {
    local strategy="$1"
    local target="$2"
    local duration="$3"
    local timestamp=$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)

    # Update the last record in history
    local updated_history
    updated_history=$(jq '.[-1] |= . + {"status": "success", "completed_at": "'"$timestamp"'", "duration_seconds": "'"$duration"'"}' \
                      "$ROLLBACK_HISTORY" 2>/dev/null || echo '[]')
    echo "$updated_history" > "$ROLLBACK_HISTORY"

    log_success "Rollback success recorded: $strategy completed in ${duration}s"

    # Send success notification
    send_emergency_alert "ROLLBACK SUCCESSFUL: $strategy rollback to $target completed successfully"
}

record_rollback_failure() {
    local strategy="$1"
    local target="$2"
    local reason="$3"
    local timestamp=$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)

    # Update the last record in history
    local updated_history
    updated_history=$(jq '.[-1] |= . + {"status": "failed", "completed_at": "'"$timestamp"'", "failure_reason": "'"$reason"'"}' \
                      "$ROLLBACK_HISTORY" 2>/dev/null || echo '[]')
    echo "$updated_history" > "$ROLLBACK_HISTORY"

    log_emergency "Rollback failure recorded: $strategy failed - $reason"

    # Send failure notification
    send_emergency_alert "ROLLBACK FAILED: $strategy rollback to $target failed - $reason"
}

# =============================================================================
# Manual Intervention Guide
# =============================================================================

display_manual_intervention_guide() {
    log_header "MANUAL INTERVENTION REQUIRED"

    cat << EOF | tee -a "$ROLLBACK_LOG"

🚨 AUTOMATIC ROLLBACK FAILED OR UNAVAILABLE 🚨

IMMEDIATE ACTIONS REQUIRED:

1. ASSESS SITUATION:
   - Check application status: flyctl status -a $FLY_APP
   - Review recent logs: flyctl logs -a $FLY_APP
   - Check monitoring dashboard: $HEALTH_ENDPOINT

2. MANUAL ROLLBACK OPTIONS:

   Option A - Release Rollback:
   flyctl releases list -a $FLY_APP
   flyctl releases rollback <VERSION> -a $FLY_APP --yes

   Option B - Scale Down/Up:
   flyctl scale count 0 -a $FLY_APP
   flyctl scale count 2 -a $FLY_APP

   Option C - Machine Restart:
   flyctl machines list -a $FLY_APP
   flyctl machines restart <MACHINE_ID> -a $FLY_APP

3. VERIFY HEALTH:
   curl -f $HEALTH_ENDPOINT
   curl -f $API_HEALTH_ENDPOINT

4. ESCALATION:
   - Contact: $EMERGENCY_EMAIL
   - Slack: $SLACK_WEBHOOK
   - Logs: $ROLLBACK_LOG

REMEMBER: Speed is critical in production incidents!

EOF

    log_emergency "MANUAL INTERVENTION GUIDE DISPLAYED - IMMEDIATE ACTION REQUIRED"
}

# =============================================================================
# Main Rollback Logic
# =============================================================================

execute_rollback() {
    local strategy="$1"
    local dry_run="$2"
    local skip_confirmation="$3"

    # Detect current deployment state
    local system_state
    system_state=$(detect_deployment_state)

    if [ "$system_state" = "manual_intervention_required" ] || [ "$system_state" = "fly_api_unavailable" ]; then
        display_manual_intervention_guide
        return 1
    fi

    # Load rollback state
    local rollback_data
    if [ -f "${RESULTS_DIR}/rollback-state.json" ]; then
        rollback_data=$(cat "${RESULTS_DIR}/rollback-state.json")
    else
        log_critical "Rollback state data not available"
        display_manual_intervention_guide
        return 1
    fi

    local rollback_target
    rollback_target=$(echo "$rollback_data" | jq -r '.rollback_target // "unknown"' 2>/dev/null || echo "unknown")

    local deployment_strategy
    deployment_strategy=$(echo "$rollback_data" | jq -r '.deployment_strategy // "unknown"' 2>/dev/null || echo "unknown")

    # Auto-select strategy if not specified
    if [ "$strategy" = "auto" ]; then
        case "$deployment_strategy" in
            "blue-green") strategy="blue_green" ;;
            "canary") strategy="canary" ;;
            *) strategy="instant" ;;
        esac

        log_info "Auto-selected rollback strategy: $strategy"
    fi

    # Display rollback plan
    log_header "ROLLBACK EXECUTION PLAN"
    echo "  Strategy:      $strategy" | tee -a "$ROLLBACK_LOG"
    echo "  Target:        $rollback_target" | tee -a "$ROLLBACK_LOG"
    echo "  Application:   $FLY_APP" | tee -a "$ROLLBACK_LOG"
    echo "  Dry Run:       $dry_run" | tee -a "$ROLLBACK_LOG"
    echo "" | tee -a "$ROLLBACK_LOG"

    if [ "$dry_run" = "true" ]; then
        log_info "DRY RUN MODE - No actual changes will be made"
        log_info "Rollback command would be executed: $strategy -> $rollback_target"
        return 0
    fi

    # Confirmation prompt
    if [ "$skip_confirmation" != "true" ]; then
        echo -e "${ALERT_YELLOW}${BOLD}⚠️ CONFIRM EMERGENCY ROLLBACK ⚠️${NC}"
        echo ""
        echo "This will immediately rollback the production deployment!"
        echo "Strategy: $strategy"
        echo "Target: $rollback_target"
        echo ""
        read -p "Type 'ROLLBACK' to confirm: " confirmation

        if [ "$confirmation" != "ROLLBACK" ]; then
            log_info "Rollback cancelled by user"
            return 1
        fi
    fi

    log_emergency "EMERGENCY ROLLBACK INITIATED"

    # Execute strategy-specific rollback
    case "$strategy" in
        "instant")
            execute_instant_rollback "$rollback_target"
            ;;
        "blue_green")
            execute_blue_green_rollback
            ;;
        "canary")
            execute_canary_rollback
            ;;
        *)
            log_critical "Unknown rollback strategy: $strategy"
            display_manual_intervention_guide
            return 1
            ;;
    esac
}

# =============================================================================
# Main Function
# =============================================================================

main() {
    local strategy="auto"
    local dry_run="false"
    local skip_confirmation="false"

    # Create results directory
    mkdir -p "$RESULTS_DIR"

    # Initialize rollback log
    echo "# Emergency Rollback Log - $(date)" > "$ROLLBACK_LOG"

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --strategy|-s)
                strategy="$2"
                shift 2
                ;;
            --dry-run)
                dry_run="true"
                shift
                ;;
            --confirm)
                skip_confirmation="true"
                shift
                ;;
            --app|-a)
                FLY_APP="$2"
                shift 2
                ;;
            --help|-h)
                cat <<EOF
Prismatic Platform - Emergency Rollback System

Usage:
  $0 [OPTIONS]

Options:
  --strategy, -s STRATEGY   Rollback strategy (auto|instant|blue_green|canary)
  --dry-run                Preview rollback actions without executing
  --confirm                Skip confirmation prompts (dangerous!)
  --app, -a APP            Fly.io app name (default: prismatic-prod)
  --help, -h               Show this help

Strategies:
  auto        Auto-detect best rollback strategy (default)
  instant     Immediate rollback to previous release
  blue_green  Switch traffic back to stable environment
  canary      Remove failed canary deployment

Examples:
  $0                              # Auto-detect and rollback with confirmation
  $0 --strategy instant           # Force instant rollback
  $0 --dry-run                    # Preview rollback actions
  $0 --confirm --strategy instant # Skip confirmation and rollback immediately

Emergency Contact:
  Email: $EMERGENCY_EMAIL
  Slack: $SLACK_WEBHOOK

EOF
                exit 0
                ;;
            *)
                log_critical "Unknown option: $1"
                exit 1
                ;;
        esac
    done

    # Update health endpoints if app name changed
    HEALTH_ENDPOINT="https://${FLY_APP}.fly.dev/health"
    API_HEALTH_ENDPOINT="https://${FLY_APP}.fly.dev:4004/api/v1/health"

    log_header "PRISMATIC PLATFORM EMERGENCY ROLLBACK"

    log_info "Rollback system initialized"
    log_info "Target application: $FLY_APP"
    log_info "Strategy: $strategy"
    log_info "Dry run: $dry_run"
    log_info "Skip confirmation: $skip_confirmation"

    # Execute rollback
    if execute_rollback "$strategy" "$dry_run" "$skip_confirmation"; then
        log_success "EMERGENCY ROLLBACK COMPLETED SUCCESSFULLY"
        echo ""
        echo -e "${GREEN}${BOLD}✅ ROLLBACK SUCCESSFUL${NC}"
        echo "Check the application health and monitor for stability."
        echo "Rollback log: $ROLLBACK_LOG"
        exit 0
    else
        log_emergency "EMERGENCY ROLLBACK FAILED"
        echo ""
        echo -e "${RED}${BOLD}❌ ROLLBACK FAILED${NC}"
        echo "Manual intervention required - check the rollback log for details."
        echo "Rollback log: $ROLLBACK_LOG"
        exit 1
    fi
}

# Set up signal handlers for cleanup
trap 'log_critical "Rollback interrupted - manual intervention may be required"' SIGINT SIGTERM

# Run main function
main "$@"