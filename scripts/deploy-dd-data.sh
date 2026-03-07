#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# ================================================================
# DD CASE DATA DEPLOYMENT - Deploy DD cases to production
# ================================================================
# Deploys DD case data from local development to production Fly.io
#
# USAGE:
#   ./scripts/deploy-dd-data.sh [--dry-run] [--case CASE_ID]
#
# OPTIONS:
#   --dry-run    Show what would be deployed without actually deploying
#   --case ID    Deploy only a specific case (default: all cases)
# ================================================================

# Parse flags
DRY_RUN=false
SPECIFIC_CASE=""
FLY_APP="prismatic-production"

while [[ $# -gt 0 ]]; do
  case $1 in
    --dry-run) DRY_RUN=true ;;
    --case) SPECIFIC_CASE="$2"; shift ;;
    --app) FLY_APP="$2"; shift ;;
    *)
      if [[ "$1" == --* ]]; then
        echo "Unknown option: $1"; exit 1
      fi
      ;;
  esac
  shift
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

log_warn() {
  echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
  echo -e "${RED}[ERROR]${NC} $1"
}

log_success() {
  echo -e "${GREEN}[SUCCESS]${NC} $1"
}

# Validate prerequisites
check_prerequisites() {
  print_header "Validating Prerequisites"

  if ! command -v fly &> /dev/null; then
    log_error "Fly CLI not installed. Install from https://fly.io/docs/flyctl/"
    exit 1
  fi

  # Check if authenticated
  if ! fly auth whoami &> /dev/null; then
    log_error "Not authenticated with Fly.io. Run 'fly auth login'"
    exit 1
  fi

  # Check if app exists
  if ! fly apps list 2>/dev/null | grep -q "$FLY_APP"; then
    log_error "App '$FLY_APP' not found. Check app name."
    exit 1
  fi

  log_success "Prerequisites validated"
}

# Check local DD case data
check_local_data() {
  print_header "Checking Local DD Case Data"

  local cases_dir="apps/prismatic_dd/priv/data/cases"

  if [[ ! -d "$cases_dir" ]]; then
    log_error "Local DD cases directory not found: $cases_dir"
    exit 1
  fi

  local case_count=$(find "$cases_dir" -maxdepth 1 -type d | wc -l)
  case_count=$((case_count - 1)) # Subtract the parent directory

  log_info "Found $case_count cases in local directory"

  if [[ -n "$SPECIFIC_CASE" ]]; then
    if [[ ! -d "$cases_dir/$SPECIFIC_CASE" ]]; then
      log_error "Specific case not found: $SPECIFIC_CASE"
      exit 1
    fi
    log_info "Will deploy specific case: $SPECIFIC_CASE"
  else
    log_info "Will deploy all cases:"
    for case_dir in "$cases_dir"/*/; do
      if [[ -d "$case_dir" ]]; then
        case_id=$(basename "$case_dir")
        log_info "  - $case_id"
      fi
    done
  fi
}

# Create remote directory structure
create_remote_structure() {
  print_header "Creating Remote Directory Structure"

  local cmd="mkdir -p /app/data/dd/cases"

  if [[ "$DRY_RUN" == "true" ]]; then
    log_info "[DRY-RUN] Would run: fly ssh console -a $FLY_APP -C '$cmd'"
    return
  fi

  log_info "Creating remote directories..."
  if fly ssh console -a "$FLY_APP" -C "$cmd"; then
    log_success "Remote directories created"
  else
    log_error "Failed to create remote directories"
    exit 1
  fi
}

# Deploy case data
deploy_cases() {
  print_header "Deploying DD Case Data"

  local cases_dir="apps/prismatic_dd/priv/data/cases"
  local temp_tar="/tmp/dd_cases_$(date +%s).tar.gz"

  # Create tar archive
  log_info "Creating case data archive..."

  if [[ -n "$SPECIFIC_CASE" ]]; then
    if [[ ! -d "$cases_dir/$SPECIFIC_CASE" ]]; then
      log_error "Case directory not found: $cases_dir/$SPECIFIC_CASE"
      exit 1
    fi
    tar -czf "$temp_tar" -C "$cases_dir" "$SPECIFIC_CASE"
    log_info "Created archive with case: $SPECIFIC_CASE"
  else
    tar -czf "$temp_tar" -C "$cases_dir" .
    log_info "Created archive with all cases"
  fi

  if [[ "$DRY_RUN" == "true" ]]; then
    log_info "[DRY-RUN] Would upload archive: $temp_tar"
    log_info "[DRY-RUN] Would extract to: /app/data/dd/cases/"
    rm -f "$temp_tar"
    return
  fi

  # Upload and extract
  log_info "Uploading case data to production..."

  # Copy the tar file to the remote instance
  if fly ssh sftp put "$temp_tar" /tmp/dd_cases.tar.gz -a "$FLY_APP"; then
    log_success "Archive uploaded successfully"
  else
    log_error "Failed to upload archive"
    rm -f "$temp_tar"
    exit 1
  fi

  # Extract on remote
  log_info "Extracting case data on production..."
  local extract_cmd="cd /app/data/dd/cases && tar -xzf /tmp/dd_cases.tar.gz && rm -f /tmp/dd_cases.tar.gz"

  if fly ssh console -a "$FLY_APP" -C "$extract_cmd"; then
    log_success "Case data extracted successfully"
  else
    log_error "Failed to extract case data"
    rm -f "$temp_tar"
    exit 1
  fi

  # Clean up local temp file
  rm -f "$temp_tar"
  log_info "Cleaned up temporary files"
}

# Verify deployment
verify_deployment() {
  print_header "Verifying Deployment"

  local verify_cmd="ls -la /app/data/dd/cases/"

  if [[ "$DRY_RUN" == "true" ]]; then
    log_info "[DRY-RUN] Would verify with: fly ssh console -a $FLY_APP -C '$verify_cmd'"
    return
  fi

  log_info "Verifying deployed cases..."

  if fly ssh console -a "$FLY_APP" -C "$verify_cmd"; then
    log_success "Deployment verified successfully"
  else
    log_warn "Could not verify deployment (this might be expected)"
  fi

  # Test specific case if provided
  if [[ -n "$SPECIFIC_CASE" ]]; then
    local test_cmd="test -f /app/data/dd/cases/$SPECIFIC_CASE/case.json && echo 'Case file exists' || echo 'Case file missing'"

    log_info "Testing specific case: $SPECIFIC_CASE"
    fly ssh console -a "$FLY_APP" -C "$test_cmd"
  fi
}

# Restart application to reload data
restart_app() {
  print_header "Restarting Application"

  if [[ "$DRY_RUN" == "true" ]]; then
    log_info "[DRY-RUN] Would restart app: $FLY_APP"
    return
  fi

  log_info "Restarting application to reload DD data..."

  if fly deploy --no-build -a "$FLY_APP"; then
    log_success "Application restarted successfully"
  else
    log_warn "Failed to restart application (data may still be available)"
  fi
}

# Main deployment flow
main() {
  print_header "DD Case Data Deployment"

  if [[ "$DRY_RUN" == "true" ]]; then
    log_info "DRY-RUN MODE - No changes will be made"
  fi

  check_prerequisites
  check_local_data
  create_remote_structure
  deploy_cases
  verify_deployment
  restart_app

  print_header "Deployment Complete"
  log_success "DD case data deployment completed successfully!"

  if [[ -n "$SPECIFIC_CASE" ]]; then
    log_info "Case URL: https://prismatic-prod.fly.dev/dd/cases/$SPECIFIC_CASE/investigate"
  else
    log_info "All cases available at: https://prismatic-prod.fly.dev/dd/cases"
  fi
}

# Run main function
main "$@"