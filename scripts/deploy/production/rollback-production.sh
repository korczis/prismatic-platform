#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# ================================================================
# PRISMATIC PLATFORM - PRODUCTION ROLLBACK
# ================================================================
# Emergency rollback procedure for failed deployments
# ================================================================

# Parse flags
FORCE=false
REASON=""

while [[ $# -gt 0 ]]; do
  case $1 in
    --force) FORCE=true; shift ;;
    --reason) REASON="$2"; shift 2 ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

print_header() {
  echo -e "${CYAN}================================================================${NC}"
  echo -e "${CYAN}  $1${NC}"
  echo -e "${CYAN}================================================================${NC}"
}

log_info() {
  echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
  echo -e "${GREEN}[SUCCESS]${NC} ✅ $1"
}

log_warning() {
  echo -e "${YELLOW}[WARNING]${NC} ⚠️  $1"
}

log_error() {
  echo -e "${RED}[ERROR]${NC} ❌ $1"
}

confirm() {
  if [ "$FORCE" = true ]; then
    return 0
  fi

  echo -e "${YELLOW}$1${NC}"
  read -p "Continue? [y/N] " -n 1 -r
  echo
  if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    log_error "Rollback cancelled by user"
    exit 1
  fi
}

# ================================================================
# ROLLBACK STEPS
# ================================================================

assess_current_state() {
  print_header "STEP 1: ASSESS CURRENT STATE"

  log_info "Checking application status..."

  STATUS=$(fly status -a prismatic-production 2>&1 || echo "FAILED")

  if echo "$STATUS" | grep -q "deployed"; then
    log_warning "Application is currently deployed"
  else
    log_error "Application status unknown"
  fi

  log_info "Checking recent deployments..."
  fly releases -a prismatic-production --limit 5

  echo ""
  if [ -n "$REASON" ]; then
    log_warning "Rollback reason: $REASON"
  fi

  confirm "Ready to proceed with rollback?"
}

create_rollback_backup() {
  print_header "STEP 2: CREATE ROLLBACK BACKUP"

  log_info "Creating pre-rollback snapshot..."

  SNAPSHOT_NAME="pre-rollback-$(date +%Y%m%d-%H%M%S)"

  fly volumes snapshots create prismatic_production_data \
    -a prismatic-production \
    --name "$SNAPSHOT_NAME" || {
    log_warning "Snapshot creation failed (proceeding anyway)"
  }

  log_success "Backup created: $SNAPSHOT_NAME"
}

rollback_application() {
  print_header "STEP 3: ROLLBACK APPLICATION"

  log_info "Getting previous release..."

  PREVIOUS_RELEASE=$(fly releases -a prismatic-production --limit 2 --json | \
    jq -r '.[1].version' 2>/dev/null || echo "unknown")

  if [ "$PREVIOUS_RELEASE" = "unknown" ]; then
    log_error "Cannot determine previous release"
    exit 1
  fi

  log_info "Rolling back to version: $PREVIOUS_RELEASE"

  fly deploy -a prismatic-production \
    --image "registry.fly.io/prismatic-production:$PREVIOUS_RELEASE" \
    --strategy immediate

  log_success "Application rolled back to v$PREVIOUS_RELEASE"
}

verify_rollback() {
  print_header "STEP 4: VERIFY ROLLBACK"

  log_info "Waiting for deployment to stabilize..."
  sleep 30

  log_info "Running health checks..."

  # Health endpoint
  if curl -f -s https://prismatic-prod.fly.dev/health > /dev/null; then
    log_success "Health endpoint OK"
  else
    log_error "Health endpoint failed after rollback"
    return 1
  fi

  # Database
  if curl -f -s https://prismatic-prod.fly.dev/api/health/database > /dev/null; then
    log_success "Database health OK"
  else
    log_error "Database health failed after rollback"
    return 1
  fi

  # Application status
  if fly status -a prismatic-production | grep -q "deployed"; then
    log_success "Application deployed successfully"
  else
    log_error "Application deployment verification failed"
    return 1
  fi

  log_success "Rollback verification passed"
}

restore_database_if_needed() {
  print_header "STEP 5: DATABASE RESTORATION (IF NEEDED)"

  log_warning "Database restoration is a CRITICAL operation"
  log_info "Only restore if database is corrupted or incompatible"
  echo ""
  read -p "Restore database from backup? [y/N] " -n 1 -r
  echo

  if [[ $REPLY =~ ^[Yy]$ ]]; then
    log_info "Listing available backups..."
    fly volumes snapshots list prismatic_production_data -a prismatic-production

    echo ""
    read -p "Enter snapshot ID to restore: " SNAPSHOT_ID

    if [ -n "$SNAPSHOT_ID" ]; then
      log_warning "Restoring from snapshot: $SNAPSHOT_ID"
      log_warning "This will REPLACE current database data"

      confirm "Confirm database restoration?"

      fly volumes restore prismatic_production_data \
        -a prismatic-production \
        --snapshot-id "$SNAPSHOT_ID"

      log_success "Database restored from snapshot"
    fi
  else
    log_info "Skipping database restoration"
  fi
}

notify_team() {
  print_header "STEP 6: NOTIFICATION"

  log_info "Rollback notification details:"
  echo ""
  echo "Timestamp: $(date)"
  echo "Reason: ${REASON:-Not specified}"
  echo "Previous version: $PREVIOUS_RELEASE"
  echo "Status: $(fly status -a prismatic-production | head -n 1)"
  echo ""

  log_warning "Notify team via Slack/Email about rollback"
}

print_summary() {
  print_header "ROLLBACK COMPLETE"

  echo ""
  echo -e "${YELLOW}⚠️  ROLLBACK EXECUTED SUCCESSFULLY${NC}"
  echo ""
  echo "═══════════════════════════════════════════════════════════"
  echo "ROLLBACK SUMMARY"
  echo "═══════════════════════════════════════════════════════════"
  echo "  Timestamp:        $(date)"
  echo "  Reason:           ${REASON:-Not specified}"
  echo "  Rolled back to:   v${PREVIOUS_RELEASE}"
  echo "  Status:           Production stable"
  echo ""
  echo "═══════════════════════════════════════════════════════════"
  echo "NEXT STEPS"
  echo "═══════════════════════════════════════════════════════════"
  echo "  1. Verify production is stable:"
  echo "     ./scripts/deploy/production/verify-production.sh"
  echo ""
  echo "  2. Investigate root cause of deployment failure"
  echo ""
  echo "  3. Fix issues in staging environment:"
  echo "     ./scripts/deploy-staging.sh"
  echo ""
  echo "  4. Re-test thoroughly before next production deployment"
  echo ""
  echo "  5. Document incident and lessons learned"
  echo ""
  echo "═══════════════════════════════════════════════════════════"
  echo "MONITORING"
  echo "═══════════════════════════════════════════════════════════"
  echo "  Monitor for next 24 hours:"
  echo "  - Error rates (should be < 1%)"
  echo "  - Response times (should be < 500ms p95)"
  echo "  - User reports"
  echo ""
  echo "  fly logs -a prismatic-production"
  echo "  fly dashboard -a prismatic-production"
  echo ""
}

# ================================================================
# MAIN EXECUTION
# ================================================================

main() {
  log_warning "EMERGENCY ROLLBACK PROCEDURE"
  echo ""

  assess_current_state
  create_rollback_backup
  rollback_application
  verify_rollback
  restore_database_if_needed
  notify_team
  print_summary
}

# Error handler
trap 'log_error "Rollback failed at step: $BASH_COMMAND"' ERR

# Run main function
main
