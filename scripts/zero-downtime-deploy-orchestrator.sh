#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# PRISMATIC PLATFORM - ZERO-DOWNTIME DEPLOYMENT ORCHESTRATOR
# =============================================================================
# Complete orchestration of zero-downtime deployment with verification
#
# ARCHER SUPREME PROTOCOL - Orchestrated deployment excellence
#
# Deployment Flow:
#   1. Pre-deployment Preparation
#   2. Verification Setup
#   3. Deployment Execution (with monitoring)
#   4. Real-time Verification
#   5. Post-deployment Validation
#   6. Rollback if needed
#   7. Final Report Generation
#
# Usage:
#   ./scripts/zero-downtime-deploy-orchestrator.sh --strategy rolling
#   ./scripts/zero-downtime-deploy-orchestrator.sh --strategy canary --monitor-duration 600
#   ./scripts/zero-downtime-deploy-orchestrator.sh --dry-run
#
# =============================================================================

set -Eeuo pipefail

# =============================================================================
# Configuration
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Deployment configuration
DEPLOYMENT_STRATEGY="${DEPLOYMENT_STRATEGY:-rolling}"
FLY_APP="${FLY_APP:-prismatic-prod}"
FLY_REGION="${FLY_REGION:-fra}"
MONITOR_DURATION="${MONITOR_DURATION:-300}"  # 5 minutes of monitoring
DRY_RUN="${DRY_RUN:-false}"
AUTO_ROLLBACK="${AUTO_ROLLBACK:-true}"
ROLLBACK_THRESHOLD="${ROLLBACK_THRESHOLD:-5}"  # Max failures before rollback

# Script paths
DEPLOY_SCRIPT="${SCRIPT_DIR}/production/zero-downtime-deploy.sh"
VERIFICATION_SCRIPT="${SCRIPT_DIR}/zero-downtime-verification.sh"
DASHBOARD_SCRIPT="${SCRIPT_DIR}/deployment-health-dashboard.sh"
WEBSOCKET_TEST_SCRIPT="${SCRIPT_DIR}/websocket-stability-test.exs"
ROLLBACK_SCRIPT="${SCRIPT_DIR}/emergency-rollback.sh"

# Results and logging
RESULTS_DIR="${PROJECT_ROOT}/.deploy-checkpoints"
ORCHESTRATION_LOG="${RESULTS_DIR}/orchestration-$(date '+%Y%m%d-%H%M%S').log"
DEPLOYMENT_ID="deploy-$(date '+%Y%m%d-%H%M%S')-$$"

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

# Special deployment colors
DEPLOY_BLUE='\033[38;5;39m'
DEPLOY_GREEN='\033[38;5;46m'

# =============================================================================
# Logging System
# =============================================================================

log_orchestration() {
    local level="$1"
    local message="$2"
    local timestamp=$(date '+%H:%M:%S.%3N')
    local color=""

    case "$level" in
        "INFO") color="${BLUE}" ;;
        "SUCCESS") color="${GREEN}" ;;
        "WARNING") color="${YELLOW}" ;;
        "ERROR") color="${RED}" ;;
        "CRITICAL") color="${RED}${BOLD}" ;;
        "DEPLOY") color="${DEPLOY_BLUE}" ;;
        "VERIFY") color="${PURPLE}" ;;
        *) color="${WHITE}" ;;
    esac

    echo -e "${color}[${timestamp}] ${level}${NC} $message" | tee -a "$ORCHESTRATION_LOG"
}

log_info() { log_orchestration "INFO" "$1"; }
log_success() { log_orchestration "SUCCESS" "$1"; }
log_warning() { log_orchestration "WARNING" "$1"; }
log_error() { log_orchestration "ERROR" "$1"; }
log_critical() { log_orchestration "CRITICAL" "$1"; }
log_deploy() { log_orchestration "DEPLOY" "$1"; }
log_verify() { log_orchestration "VERIFY" "$1"; }

log_phase() {
    local phase="$1"
    echo "" | tee -a "$ORCHESTRATION_LOG"
    echo -e "${CYAN}${BOLD}════════════════════════════════════════════════════════════════${NC}" | tee -a "$ORCHESTRATION_LOG"
    echo -e "${CYAN}${BOLD}  PHASE: $phase${NC}" | tee -a "$ORCHESTRATION_LOG"
    echo -e "${CYAN}${BOLD}════════════════════════════════════════════════════════════════${NC}" | tee -a "$ORCHESTRATION_LOG"
}

log_step() {
    local step="$1"
    echo "" | tee -a "$ORCHESTRATION_LOG"
    echo -e "${WHITE}${BOLD}--- $step ---${NC}" | tee -a "$ORCHESTRATION_LOG"
}

# =============================================================================
# Prerequisites and Setup
# =============================================================================

check_prerequisites() {
    log_phase "PREREQUISITES CHECK"

    local missing_tools=()
    local required_scripts=()

    # Check required tools
    local tools=("flyctl" "curl" "jq" "bc" "mix")
    for tool in "${tools[@]}"; do
        if ! command -v "$tool" &> /dev/null; then
            missing_tools+=("$tool")
        fi
    done

    if [ ${#missing_tools[@]} -gt 0 ]; then
        log_critical "Missing required tools: ${missing_tools[*]}"
        return 1
    fi

    log_success "All required tools available"

    # Check required scripts
    local scripts=("$DEPLOY_SCRIPT" "$VERIFICATION_SCRIPT" "$ROLLBACK_SCRIPT")
    for script in "${scripts[@]}"; do
        if [ ! -x "$script" ]; then
            required_scripts+=("$script")
        fi
    done

    if [ ${#required_scripts[@]} -gt 0 ]; then
        log_critical "Missing or non-executable scripts: ${required_scripts[*]}"
        return 1
    fi

    log_success "All required scripts available"

    # Check Fly.io authentication
    if ! flyctl auth whoami &> /dev/null; then
        log_critical "Not authenticated with Fly.io - run: flyctl auth login"
        return 1
    fi

    log_success "Fly.io authentication verified"

    # Check app exists
    if ! flyctl apps list | grep -q "$FLY_APP"; then
        log_critical "App '$FLY_APP' not found in Fly.io"
        return 1
    fi

    log_success "Target app '$FLY_APP' verified"

    # Create results directory
    mkdir -p "$RESULTS_DIR"
    log_info "Results directory: $RESULTS_DIR"

    return 0
}

# =============================================================================
# Pre-deployment Phase
# =============================================================================

execute_pre_deployment() {
    log_phase "PRE-DEPLOYMENT PREPARATION"

    # Record deployment start
    cat > "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json" <<EOF
{
  "deployment_id": "$DEPLOYMENT_ID",
  "strategy": "$DEPLOYMENT_STRATEGY",
  "app": "$FLY_APP",
  "region": "$FLY_REGION",
  "start_time": "$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)",
  "monitor_duration": $MONITOR_DURATION,
  "auto_rollback": $AUTO_ROLLBACK,
  "dry_run": $DRY_RUN,
  "status": "preparing"
}
EOF

    log_info "Deployment recorded: $DEPLOYMENT_ID"

    # Save deployment strategy for rollback reference
    echo "$DEPLOYMENT_STRATEGY" > "${RESULTS_DIR}/last-deployment-strategy.txt"

    # Get current app status
    log_step "Capturing Current State"

    local current_status
    current_status=$(flyctl status -a "$FLY_APP" --json 2>/dev/null || echo '{}')

    echo "$current_status" > "${RESULTS_DIR}/pre-deployment-state.json"
    log_info "Current app state captured"

    # Get current release for rollback preparation
    local current_release
    current_release=$(flyctl releases list -a "$FLY_APP" --json 2>/dev/null | jq -r '.[0].Version' || echo "unknown")

    if [ "$current_release" != "unknown" ] && [ "$current_release" != "null" ]; then
        log_info "Current release: $current_release"
        echo "flyctl releases rollback $current_release -a $FLY_APP --yes" > "${RESULTS_DIR}/rollback-command.sh"
        chmod +x "${RESULTS_DIR}/rollback-command.sh"
        log_success "Rollback command prepared"
    else
        log_warning "Could not determine current release - rollback may require manual intervention"
    fi

    # Verify system health before deployment
    log_step "Pre-deployment Health Check"

    if "$VERIFICATION_SCRIPT" --mode validate --production-url "https://${FLY_APP}.fly.dev" > "${RESULTS_DIR}/pre-deployment-health.log" 2>&1; then
        log_success "Pre-deployment health check passed"
    else
        log_error "Pre-deployment health check failed"
        log_info "Health check log: ${RESULTS_DIR}/pre-deployment-health.log"

        if [ "$AUTO_ROLLBACK" = "true" ]; then
            log_critical "Aborting deployment due to health check failure"
            return 1
        else
            log_warning "Continuing deployment despite health check failure (auto-rollback disabled)"
        fi
    fi

    return 0
}

# =============================================================================
# Monitoring Setup
# =============================================================================

start_monitoring() {
    log_phase "MONITORING SETUP"

    # Start verification monitoring
    log_step "Starting Verification Monitoring"

    "$VERIFICATION_SCRIPT" --mode monitor --duration "$MONITOR_DURATION" \
        --production-url "https://${FLY_APP}.fly.dev" \
        --api-url "https://${FLY_APP}.fly.dev:4004" \
        > "${RESULTS_DIR}/verification-monitor.log" 2>&1 &

    local verification_pid=$!
    echo "$verification_pid" > "${RESULTS_DIR}/verification-monitor.pid"
    log_success "Verification monitoring started (PID: $verification_pid)"

    # Start WebSocket stability test
    if [ -x "$WEBSOCKET_TEST_SCRIPT" ]; then
        log_step "Starting WebSocket Stability Test"

        "$WEBSOCKET_TEST_SCRIPT" \
            --url "wss://${FLY_APP}.fly.dev/live/websocket" \
            --duration "$MONITOR_DURATION" \
            --connections 5 \
            > "${RESULTS_DIR}/websocket-stability.log" 2>&1 &

        local websocket_pid=$!
        echo "$websocket_pid" > "${RESULTS_DIR}/websocket-test.pid"
        log_success "WebSocket stability test started (PID: $websocket_pid)"
    else
        log_warning "WebSocket test script not available - skipping"
    fi

    # Optional: Start dashboard in background
    if [ -x "$DASHBOARD_SCRIPT" ] && [ "$DRY_RUN" = "false" ]; then
        log_step "Starting Health Dashboard"

        "$DASHBOARD_SCRIPT" \
            --production-url "https://${FLY_APP}.fly.dev" \
            --api-url "https://${FLY_APP}.fly.dev:4004" \
            > "${RESULTS_DIR}/dashboard.log" 2>&1 &

        local dashboard_pid=$!
        echo "$dashboard_pid" > "${RESULTS_DIR}/dashboard.pid"
        log_info "Health dashboard started (PID: $dashboard_pid) - access at terminal"
        log_info "Dashboard log: ${RESULTS_DIR}/dashboard.log"
    fi

    return 0
}

# =============================================================================
# Deployment Execution
# =============================================================================

execute_deployment() {
    log_phase "DEPLOYMENT EXECUTION"

    if [ "$DRY_RUN" = "true" ]; then
        log_info "DRY RUN MODE - Simulating deployment"
        sleep 10
        log_success "Deployment simulation completed"
        return 0
    fi

    log_deploy "Starting zero-downtime deployment"
    log_info "Strategy: $DEPLOYMENT_STRATEGY"
    log_info "App: $FLY_APP"
    log_info "Region: $FLY_REGION"

    # Update deployment status
    jq '.status = "deploying" | .deploy_start_time = "'"$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)"'"' \
        "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json" > "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp"
    mv "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp" "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json"

    # Execute deployment
    local deploy_start_time=$(date +%s)

    if "$DEPLOY_SCRIPT" --strategy "$DEPLOYMENT_STRATEGY" \
                        --app "$FLY_APP" \
                        --region "$FLY_REGION" \
                        > "${RESULTS_DIR}/deployment.log" 2>&1; then

        local deploy_end_time=$(date +%s)
        local deploy_duration=$((deploy_end_time - deploy_start_time))

        log_success "Deployment completed in ${deploy_duration}s"

        # Update deployment status
        jq '.status = "deployed" | .deploy_end_time = "'"$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)"'" | .deploy_duration = '"$deploy_duration"' | .deploy_success = true' \
            "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json" > "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp"
        mv "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp" "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json"

        return 0
    else
        local deploy_end_time=$(date +%s)
        local deploy_duration=$((deploy_end_time - deploy_start_time))

        log_error "Deployment failed after ${deploy_duration}s"
        log_info "Deployment log: ${RESULTS_DIR}/deployment.log"

        # Update deployment status
        jq '.status = "failed" | .deploy_end_time = "'"$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)"'" | .deploy_duration = '"$deploy_duration"' | .deploy_success = false' \
            "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json" > "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp"
        mv "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp" "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json"

        return 1
    fi
}

# =============================================================================
# Real-time Verification
# =============================================================================

monitor_deployment_progress() {
    log_phase "REAL-TIME VERIFICATION"

    if [ "$DRY_RUN" = "true" ]; then
        log_info "DRY RUN MODE - Simulating monitoring"
        sleep 5
        return 0
    fi

    log_verify "Monitoring deployment for ${MONITOR_DURATION}s"

    local monitor_start_time=$(date +%s)
    local alert_count=0
    local consecutive_failures=0

    # Monitor verification progress
    while [ $(($(date +%s) - monitor_start_time)) -lt "$MONITOR_DURATION" ]; do
        sleep 10  # Check every 10 seconds

        # Check for alerts
        if [ -f "${RESULTS_DIR}/rollback-alert.flag" ]; then
            log_error "Rollback threshold exceeded detected"
            ((alert_count++))
            ((consecutive_failures++))
        else
            consecutive_failures=0
        fi

        if [ -f "${RESULTS_DIR}/database-alert.flag" ]; then
            log_error "Database instability detected"
            ((alert_count++))
        fi

        if [ -f "${RESULTS_DIR}/performance-alert.flag" ]; then
            log_warning "Performance degradation detected"
            ((alert_count++))
        fi

        # Check if rollback threshold is exceeded
        if [ $consecutive_failures -ge $ROLLBACK_THRESHOLD ] && [ "$AUTO_ROLLBACK" = "true" ]; then
            log_critical "AUTOMATIC ROLLBACK TRIGGERED - Consecutive failure threshold exceeded"
            return 2  # Special return code for automatic rollback
        fi

        local elapsed=$(($(date +%s) - monitor_start_time))
        local remaining=$((MONITOR_DURATION - elapsed))

        if [ $remaining -gt 0 ]; then
            log_info "Monitoring progress: ${elapsed}s elapsed, ${remaining}s remaining, ${alert_count} alerts"
        fi
    done

    log_info "Real-time verification completed"
    log_info "Total alerts during monitoring: $alert_count"

    if [ $alert_count -gt 0 ]; then
        log_warning "Deployment monitoring completed with $alert_count alerts"
        return 1
    else
        log_success "Deployment monitoring completed successfully"
        return 0
    fi
}

# =============================================================================
# Post-deployment Validation
# =============================================================================

execute_post_deployment_validation() {
    log_phase "POST-DEPLOYMENT VALIDATION"

    # Wait for monitoring processes to complete
    log_step "Waiting for Monitoring Processes"

    if [ -f "${RESULTS_DIR}/verification-monitor.pid" ]; then
        local verification_pid=$(cat "${RESULTS_DIR}/verification-monitor.pid" 2>/dev/null || echo "")
        if [ -n "$verification_pid" ] && kill -0 "$verification_pid" 2>/dev/null; then
            log_info "Waiting for verification monitoring to complete..."
            wait "$verification_pid" 2>/dev/null || true
        fi
    fi

    if [ -f "${RESULTS_DIR}/websocket-test.pid" ]; then
        local websocket_pid=$(cat "${RESULTS_DIR}/websocket-test.pid" 2>/dev/null || echo "")
        if [ -n "$websocket_pid" ] && kill -0 "$websocket_pid" 2>/dev/null; then
            log_info "Waiting for WebSocket test to complete..."
            wait "$websocket_pid" 2>/dev/null || true
        fi
    fi

    # Execute final validation
    log_step "Final System Validation"

    if "$VERIFICATION_SCRIPT" --mode validate \
        --production-url "https://${FLY_APP}.fly.dev" \
        --api-url "https://${FLY_APP}.fly.dev:4004" \
        > "${RESULTS_DIR}/post-deployment-validation.log" 2>&1; then

        log_success "Post-deployment validation passed"

        # Update deployment status
        jq '.status = "validated" | .validation_time = "'"$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)"'" | .validation_success = true' \
            "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json" > "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp"
        mv "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp" "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json"

        return 0
    else
        log_error "Post-deployment validation failed"
        log_info "Validation log: ${RESULTS_DIR}/post-deployment-validation.log"

        # Update deployment status
        jq '.status = "validation_failed" | .validation_time = "'"$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)"'" | .validation_success = false' \
            "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json" > "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp"
        mv "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp" "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json"

        return 1
    fi
}

# =============================================================================
# Rollback Execution
# =============================================================================

execute_emergency_rollback() {
    log_phase "EMERGENCY ROLLBACK"

    log_critical "Executing emergency rollback due to deployment failure"

    if "$ROLLBACK_SCRIPT" --strategy "$DEPLOYMENT_STRATEGY" --confirm \
        > "${RESULTS_DIR}/emergency-rollback.log" 2>&1; then

        log_success "Emergency rollback completed successfully"

        # Update deployment status
        jq '.status = "rolled_back" | .rollback_time = "'"$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)"'" | .rollback_success = true' \
            "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json" > "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp"
        mv "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp" "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json"

        return 0
    else
        log_critical "Emergency rollback failed - manual intervention required"
        log_info "Rollback log: ${RESULTS_DIR}/emergency-rollback.log"

        # Update deployment status
        jq '.status = "rollback_failed" | .rollback_time = "'"$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)"'" | .rollback_success = false' \
            "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json" > "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp"
        mv "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp" "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json"

        return 1
    fi
}

# =============================================================================
# Report Generation
# =============================================================================

generate_final_report() {
    log_phase "FINAL REPORT GENERATION"

    # Stop dashboard if running
    if [ -f "${RESULTS_DIR}/dashboard.pid" ]; then
        local dashboard_pid=$(cat "${RESULTS_DIR}/dashboard.pid" 2>/dev/null || echo "")
        if [ -n "$dashboard_pid" ] && kill -0 "$dashboard_pid" 2>/dev/null; then
            kill "$dashboard_pid" 2>/dev/null || true
            log_info "Health dashboard stopped"
        fi
    fi

    # Generate comprehensive verification report
    "$VERIFICATION_SCRIPT" --mode report > "${RESULTS_DIR}/final-verification-report.log" 2>&1 || true

    # Load deployment data
    local deployment_data
    if [ -f "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json" ]; then
        deployment_data=$(cat "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json")
    else
        deployment_data='{}'
    fi

    local deployment_status=$(echo "$deployment_data" | jq -r '.status // "unknown"')
    local deploy_success=$(echo "$deployment_data" | jq -r '.deploy_success // false')
    local validation_success=$(echo "$deployment_data" | jq -r '.validation_success // false')
    local rollback_success=$(echo "$deployment_data" | jq -r '.rollback_success // false')

    local final_report="${RESULTS_DIR}/deployment-orchestration-report-${DEPLOYMENT_ID}.md"

    # Generate final report
    cat > "$final_report" << EOF
# Zero-Downtime Deployment Orchestration Report

**Deployment ID**: $DEPLOYMENT_ID
**Generated**: $(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)
**Strategy**: $DEPLOYMENT_STRATEGY
**Application**: $FLY_APP
**Region**: $FLY_REGION

## Executive Summary

$(case "$deployment_status" in
    "validated") echo "✅ **DEPLOYMENT SUCCESSFUL** - Zero-downtime achieved" ;;
    "rolled_back") echo "⚠️ **DEPLOYMENT ROLLED BACK** - Issues detected and resolved" ;;
    "rollback_failed") echo "❌ **CRITICAL FAILURE** - Rollback failed, manual intervention required" ;;
    "failed") echo "❌ **DEPLOYMENT FAILED** - Deployment process failed" ;;
    *) echo "⚠️ **STATUS UNKNOWN** - Deployment in unknown state" ;;
esac)

## Deployment Results

- **Strategy**: $DEPLOYMENT_STRATEGY
- **Deployment Success**: $([ "$deploy_success" = "true" ] && echo "✅ Yes" || echo "❌ No")
- **Validation Success**: $([ "$validation_success" = "true" ] && echo "✅ Yes" || echo "❌ No")
- **Rollback Required**: $([ "$rollback_success" = "true" ] && echo "⚠️ Yes (successful)" || echo "✅ No")
- **Final Status**: $deployment_status

## Monitoring Results

$(if [ -f "${RESULTS_DIR}/verification-monitor.log" ]; then
    local traffic_success=$(grep -c "SUCCESS" "${RESULTS_DIR}/traffic-success.log" 2>/dev/null || echo "0")
    local traffic_errors=$(grep -c "ERROR" "${RESULTS_DIR}/traffic-errors.log" 2>/dev/null || echo "0")
    local total_traffic=$((traffic_success + traffic_errors))

    if [ $total_traffic -gt 0 ]; then
        local success_rate=$(echo "scale=2; $traffic_success * 100 / $total_traffic" | bc -l)
        echo "- **Traffic Success Rate**: ${success_rate}% (${traffic_success}/${total_traffic})"
    else
        echo "- **Traffic Monitoring**: No data collected"
    fi

    local alert_count=$(ls "${RESULTS_DIR}"/*-alert.flag 2>/dev/null | wc -l || echo "0")
    echo "- **Alerts Generated**: $alert_count"
else
    echo "- **Monitoring**: Not available"
fi)

## WebSocket Stability

$(if [ -f "${RESULTS_DIR}/websocket-stability.log" ]; then
    if grep -q "STABILITY TEST PASSED" "${RESULTS_DIR}/websocket-stability.log"; then
        echo "- ✅ **WebSocket connections remained stable during deployment**"
    else
        echo "- ⚠️ **WebSocket stability issues detected**"
    fi
else
    echo "- **WebSocket Test**: Not executed"
fi)

## Performance Impact

$(if [ -f "${RESULTS_DIR}/performance-samples.log" ]; then
    local sample_count=$(wc -l < "${RESULTS_DIR}/performance-samples.log")
    local min_perf=$(sort -n "${RESULTS_DIR}/performance-samples.log" | head -1)
    local max_perf=$(sort -n "${RESULTS_DIR}/performance-samples.log" | tail -1)
    local avg_perf=$(awk '{sum+=$1} END {print int(sum/NR)}' "${RESULTS_DIR}/performance-samples.log")

    echo "- **Performance Samples**: $sample_count"
    echo "- **Response Time Range**: ${min_perf}ms - ${max_perf}ms"
    echo "- **Average Response**: ${avg_perf}ms"
else
    echo "- **Performance Data**: Not collected"
fi)

## Files Generated

- **Orchestration Log**: ${ORCHESTRATION_LOG}
- **Deployment Log**: ${RESULTS_DIR}/deployment.log
- **Verification Report**: ${RESULTS_DIR}/final-verification-report.log
$([ -f "${RESULTS_DIR}/emergency-rollback.log" ] && echo "- **Rollback Log**: ${RESULTS_DIR}/emergency-rollback.log")
$([ -f "${RESULTS_DIR}/websocket-stability.log" ] && echo "- **WebSocket Test**: ${RESULTS_DIR}/websocket-stability.log")
- **Dashboard Log**: ${RESULTS_DIR}/dashboard.log
- **Final Report**: $final_report

## Next Steps

$(case "$deployment_status" in
    "validated")
        echo "- ✅ **Monitor system for next 30 minutes**"
        echo "- Archive deployment artifacts"
        echo "- Update deployment documentation with lessons learned"
        ;;
    "rolled_back")
        echo "- ⚠️ **Investigate root cause of deployment issues**"
        echo "- Review monitoring logs for failure patterns"
        echo "- Plan remediation before next deployment attempt"
        ;;
    "rollback_failed")
        echo "- 🚨 **IMMEDIATE MANUAL INTERVENTION REQUIRED**"
        echo "- Check application status: flyctl status -a $FLY_APP"
        echo "- Contact emergency support if needed"
        ;;
    *)
        echo "- **Investigate deployment status and take appropriate action**"
        ;;
esac)

## ARCHER SUPREME Orchestration Status

$(if [ "$deploy_success" = "true" ] && [ "$validation_success" = "true" ]; then
    echo "✅ **MISSION ACCOMPLISHED** - Zero-downtime deployment orchestrated successfully"
else
    echo "⚠️ **MISSION REQUIRES ATTENTION** - Review deployment results and take corrective action"
fi)

---
*Generated by Prismatic Platform Zero-Downtime Deployment Orchestrator*
EOF

    log_success "Final report generated: $final_report"

    # Display summary
    echo ""
    echo -e "${BOLD}DEPLOYMENT ORCHESTRATION COMPLETE${NC}"
    echo "======================================="
    echo "Status: $deployment_status"
    echo "Report: $final_report"
    echo "Logs: $ORCHESTRATION_LOG"

    return 0
}

# =============================================================================
# Cleanup Function
# =============================================================================

cleanup() {
    log_info "Cleaning up orchestration processes..."

    # Stop monitoring processes
    local pids_to_kill=()

    if [ -f "${RESULTS_DIR}/verification-monitor.pid" ]; then
        local pid=$(cat "${RESULTS_DIR}/verification-monitor.pid" 2>/dev/null || echo "")
        [ -n "$pid" ] && pids_to_kill+=("$pid")
    fi

    if [ -f "${RESULTS_DIR}/websocket-test.pid" ]; then
        local pid=$(cat "${RESULTS_DIR}/websocket-test.pid" 2>/dev/null || echo "")
        [ -n "$pid" ] && pids_to_kill+=("$pid")
    fi

    if [ -f "${RESULTS_DIR}/dashboard.pid" ]; then
        local pid=$(cat "${RESULTS_DIR}/dashboard.pid" 2>/dev/null || echo "")
        [ -n "$pid" ] && pids_to_kill+=("$pid")
    fi

    for pid in "${pids_to_kill[@]}"; do
        if kill -0 "$pid" 2>/dev/null; then
            kill "$pid" 2>/dev/null || true
            log_info "Stopped process: $pid"
        fi
    done

    # Update deployment status if interrupted
    if [ -f "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json" ]; then
        jq '.status = "interrupted" | .interrupted_time = "'"$(date -u +%Y-%m-%dT%H:%M:%S.%3NZ)"'"' \
            "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json" > "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp"
        mv "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json.tmp" "${RESULTS_DIR}/deployment-${DEPLOYMENT_ID}.json"
    fi

    log_warning "Deployment orchestration interrupted"
}

# =============================================================================
# Main Orchestration Logic
# =============================================================================

main() {
    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --strategy|-s)
                DEPLOYMENT_STRATEGY="$2"
                shift 2
                ;;
            --monitor-duration|-d)
                MONITOR_DURATION="$2"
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
            --dry-run)
                DRY_RUN="true"
                shift
                ;;
            --no-auto-rollback)
                AUTO_ROLLBACK="false"
                shift
                ;;
            --rollback-threshold)
                ROLLBACK_THRESHOLD="$2"
                shift 2
                ;;
            --help|-h)
                cat <<EOF
Prismatic Platform - Zero-Downtime Deployment Orchestrator

Usage:
  $0 [OPTIONS]

Options:
  --strategy, -s STRATEGY        Deployment strategy (rolling|canary|blue-green)
  --monitor-duration, -d SECONDS Monitoring duration (default: 300)
  --app, -a APP                  Fly.io app name (default: prismatic-prod)
  --region, -r REGION            Deployment region (default: fra)
  --dry-run                      Preview orchestration without executing
  --no-auto-rollback             Disable automatic rollback on failure
  --rollback-threshold COUNT     Max failures before rollback (default: 5)
  --help, -h                     Show this help

Strategies:
  rolling      Gradual instance replacement (default)
  canary       Deploy single instance, monitor, then promote
  blue-green   Full environment switch

Examples:
  $0                                    # Rolling deployment with default settings
  $0 --strategy canary --monitor-duration 600  # Canary with 10-minute monitoring
  $0 --dry-run                         # Preview orchestration
  $0 --no-auto-rollback                # Manual rollback control

EOF
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                exit 1
                ;;
        esac
    done

    # Set up signal handlers
    trap cleanup SIGINT SIGTERM

    # Create results directory and initialize log
    mkdir -p "$RESULTS_DIR"
    echo "# Zero-Downtime Deployment Orchestration Log - $(date)" > "$ORCHESTRATION_LOG"

    log_phase "ZERO-DOWNTIME DEPLOYMENT ORCHESTRATION"
    log_info "Deployment ID: $DEPLOYMENT_ID"
    log_info "Strategy: $DEPLOYMENT_STRATEGY"
    log_info "App: $FLY_APP"
    log_info "Region: $FLY_REGION"
    log_info "Monitor Duration: ${MONITOR_DURATION}s"
    log_info "Dry Run: $DRY_RUN"
    log_info "Auto Rollback: $AUTO_ROLLBACK"

    local overall_success=true

    # Execute orchestration phases
    if ! check_prerequisites; then
        log_critical "Prerequisites check failed"
        exit 1
    fi

    if ! execute_pre_deployment; then
        log_critical "Pre-deployment preparation failed"
        exit 1
    fi

    if ! start_monitoring; then
        log_error "Monitoring setup failed"
        overall_success=false
    fi

    local deployment_result=0
    if ! execute_deployment; then
        log_error "Deployment execution failed"
        deployment_result=1
        overall_success=false
    fi

    local monitoring_result=0
    if ! monitor_deployment_progress; then
        monitoring_result=$?
        if [ $monitoring_result -eq 2 ]; then
            log_critical "Automatic rollback triggered during monitoring"
            if execute_emergency_rollback; then
                log_success "Emergency rollback completed successfully"
                overall_success=true  # Rollback saved us
            else
                log_critical "Emergency rollback failed"
                overall_success=false
            fi
        else
            log_warning "Monitoring detected issues"
        fi
    fi

    # Only validate if deployment succeeded and no rollback was triggered
    if [ $deployment_result -eq 0 ] && [ $monitoring_result -ne 2 ]; then
        if ! execute_post_deployment_validation; then
            log_error "Post-deployment validation failed"
            if [ "$AUTO_ROLLBACK" = "true" ]; then
                log_info "Attempting rollback due to validation failure"
                if execute_emergency_rollback; then
                    log_success "Rollback after validation failure completed successfully"
                    overall_success=true
                else
                    log_critical "Rollback after validation failure failed"
                    overall_success=false
                fi
            else
                overall_success=false
            fi
        fi
    fi

    # Generate final report
    generate_final_report

    # Final status
    if [ "$overall_success" = "true" ]; then
        log_success "ZERO-DOWNTIME DEPLOYMENT ORCHESTRATION COMPLETED SUCCESSFULLY"
        exit 0
    else
        log_critical "DEPLOYMENT ORCHESTRATION COMPLETED WITH ERRORS"
        exit 1
    fi
}

# Run main function
main "$@"