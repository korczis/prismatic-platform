#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# ================================================================
# PRISMATIC PLATFORM - STAGING HEALTH CHECK
# ================================================================
# Automated health monitoring for staging environment
# Usage: ./scripts/staging-health-check.sh [--continuous]
# ================================================================

APP="prismatic-staging"
WEBHOOK_URL="${SLACK_WEBHOOK_URL:-}"  # Optional Slack notifications
CHECK_INTERVAL="${CHECK_INTERVAL:-300}"  # 5 minutes default
CONTINUOUS="${1:-}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
  echo -e "${BLUE}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $1"
}

log_success() {
  echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} ✅ $1"
}

log_warning() {
  echo -e "${YELLOW}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} ⚠️  $1"
}

log_error() {
  echo -e "${RED}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} ❌ $1"
}

send_notification() {
  local message="$1"
  local status="$2"  # success, warning, error

  if [ -n "$WEBHOOK_URL" ]; then
    local emoji="✅"
    [ "$status" = "warning" ] && emoji="⚠️"
    [ "$status" = "error" ] && emoji="❌"

    curl -X POST "$WEBHOOK_URL" \
      -H "Content-Type: application/json" \
      -d "{\"text\":\"$emoji $message\"}" \
      --silent --show-error || true
  fi
}

check_health_endpoint() {
  log_info "Checking health endpoint..."

  local response
  local http_code

  response=$(curl -f -s -w "\n%{http_code}" https://$APP.fly.dev/health 2>&1 || true)
  http_code=$(echo "$response" | tail -1)

  if [ "$http_code" != "200" ]; then
    log_error "Health endpoint returned HTTP $http_code"
    return 1
  fi

  # Check response time
  local response_time
  response_time=$(curl -s -w "%{time_total}" -o /dev/null https://$APP.fly.dev/health)

  if (( $(echo "$response_time > 5.0" | bc -l) )); then
    log_warning "Health endpoint slow: ${response_time}s (> 5s threshold)"
    return 2  # Warning, not critical
  fi

  log_success "Health endpoint OK (${response_time}s)"
  return 0
}

check_app_status() {
  log_info "Checking application status..."

  if ! fly status -a $APP | grep -q "deployed"; then
    log_error "Application not in deployed state"
    return 1
  fi

  log_success "Application status: deployed"
  return 0
}

check_error_logs() {
  log_info "Checking recent error logs (last 5 minutes)..."

  local error_count
  error_count=$(fly logs -a $APP --since 5m 2>&1 | grep -i "error\|exception\|crash" | wc -l)

  if [ "$error_count" -gt 10 ]; then
    log_error "High error count: $error_count errors in last 5 minutes"
    return 1
  elif [ "$error_count" -gt 0 ]; then
    log_warning "Error count: $error_count errors in last 5 minutes"
    return 2
  fi

  log_success "No errors in recent logs"
  return 0
}

check_resources() {
  log_info "Checking resource usage..."

  # Note: Fly.io metrics require fly dashboard metrics command
  # This is a simplified check using status output

  local status_output
  status_output=$(fly status -a $APP 2>&1)

  if echo "$status_output" | grep -q "oom"; then
    log_error "Out of memory detected!"
    return 1
  fi

  log_success "Resource usage within limits"
  return 0
}

check_database() {
  log_info "Checking database connectivity..."

  # Test database connection via remote command
  if fly ssh console -a $APP -C "/app/bin/prismatic rpc 'Prismatic.Repo.query!(\"SELECT 1\")'" 2>&1 | grep -q "error"; then
    log_error "Database connection failed"
    return 1
  fi

  log_success "Database connection OK"
  return 0
}

run_health_check() {
  local failures=0
  local warnings=0

  echo "================================================================"
  log_info "Starting health check for $APP"
  echo "================================================================"

  # Run all checks
  check_health_endpoint || failures=$((failures + 1))
  check_app_status || failures=$((failures + 1))
  check_error_logs
  local log_status=$?
  [ $log_status -eq 1 ] && failures=$((failures + 1))
  [ $log_status -eq 2 ] && warnings=$((warnings + 1))
  check_resources || failures=$((failures + 1))
  check_database || failures=$((failures + 1))

  echo "================================================================"

  if [ $failures -gt 0 ]; then
    log_error "Health check FAILED: $failures critical issues, $warnings warnings"
    send_notification "Staging health check FAILED: $failures critical issues" "error"
    return 1
  elif [ $warnings -gt 0 ]; then
    log_warning "Health check PASSED with warnings: $warnings warnings"
    send_notification "Staging health check passed with $warnings warnings" "warning"
    return 0
  else
    log_success "Health check PASSED: All systems operational"
    send_notification "Staging health check passed: All systems operational" "success"
    return 0
  fi
}

# Main execution
if [ "$CONTINUOUS" = "--continuous" ]; then
  log_info "Running in continuous mode (interval: ${CHECK_INTERVAL}s)"
  log_info "Press Ctrl+C to stop"

  while true; do
    run_health_check || true  # Don't exit on failure in continuous mode
    log_info "Waiting ${CHECK_INTERVAL}s until next check..."
    sleep "$CHECK_INTERVAL"
  done
else
  run_health_check
  exit $?
fi
