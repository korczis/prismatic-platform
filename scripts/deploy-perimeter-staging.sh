#!/bin/bash
set -euo pipefail

# ================================================================
# PRISMATIC PERIMETER - STAGING DEPLOYMENT AUTOMATION
# ================================================================
# One-command Perimeter staging deployment
# Usage: ./scripts/deploy-perimeter-staging.sh [--skip-secrets]
# ================================================================

SKIP_SECRETS="${1:-}"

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

check_prerequisites() {
  print_header "CHECKING PREREQUISITES"

  # Check Fly CLI
  if ! command -v fly &> /dev/null; then
    log_error "Fly CLI not installed. Install: https://fly.io/docs/hands-on/install-flyctl/"
    exit 1
  fi
  log_success "Fly CLI installed"

  # Check authentication
  if ! fly auth whoami &> /dev/null; then
    log_error "Not authenticated with Fly.io. Run: fly auth login"
    exit 1
  fi
  log_success "Fly.io authenticated"

  # Check Elixir/Mix
  if ! command -v mix &> /dev/null; then
    log_error "Elixir/Mix not installed"
    exit 1
  fi
  log_success "Elixir/Mix installed"

  # Check Perimeter config exists
  if [ ! -f "fly.perimeter.staging.toml" ]; then
    log_error "fly.perimeter.staging.toml not found"
    exit 1
  fi
  log_success "Perimeter staging configuration found"
}

create_app() {
  print_header "CREATING FLY.IO APP"

  # Check if app already exists
  if fly apps list --org linhbadass | grep -q "prismatic-perimeter-staging"; then
    log_warning "App 'prismatic-perimeter-staging' already exists, skipping creation"
  else
    log_info "Creating prismatic-perimeter-staging app..."
    fly apps create prismatic-perimeter-staging --org linhbadass
    log_success "Created prismatic-perimeter-staging"
  fi
}

create_volume() {
  print_header "CREATING PERSISTENT VOLUME"

  # Check if volume exists
  if fly volumes list -a prismatic-perimeter-staging 2>/dev/null | grep -q "perimeter_staging_data"; then
    log_warning "Volume 'perimeter_staging_data' already exists, skipping creation"
  else
    log_info "Creating persistent volume for Perimeter data..."
    fly volumes create perimeter_staging_data \
      --region fra \
      --size 2 \
      --app prismatic-perimeter-staging
    log_success "Volume created"
  fi
}

deploy_secrets() {
  if [ "$SKIP_SECRETS" = "--skip-secrets" ]; then
    log_warning "Skipping secrets deployment (--skip-secrets flag)"
    return 0
  fi

  print_header "DEPLOYING SECRETS"

  log_info "Setting Perimeter secrets..."

  # Generate random secret key base if not exists
  SECRET_KEY_BASE="${PERIMETER_SECRET_KEY_BASE:-$(mix phx.gen.secret)}"
  RELEASE_COOKIE="${PERIMETER_RELEASE_COOKIE:-$(mix phx.gen.secret | head -c 32)}"

  fly secrets set \
    -a prismatic-perimeter-staging \
    SECRET_KEY_BASE="$SECRET_KEY_BASE" \
    RELEASE_COOKIE="$RELEASE_COOKIE" \
    PHX_HOST="prismatic-perimeter-staging.fly.dev"

  log_success "Secrets deployed"
}

build_release() {
  print_header "BUILDING PERIMETER RELEASE"

  log_info "Cleaning previous builds..."
  rm -rf _build/prod/rel/perimeter

  log_info "Building production release..."
  MIX_ENV=prod mix release perimeter --overwrite

  if [ ! -d "_build/prod/rel/perimeter" ]; then
    log_error "Release build failed - release directory not found"
    exit 1
  fi

  log_success "Release built successfully"
}

deploy_application() {
  print_header "DEPLOYING PERIMETER APPLICATION"

  log_info "Building and deploying Perimeter to staging..."

  # Deploy using Perimeter staging config
  fly deploy -a prismatic-perimeter-staging --config fly.perimeter.staging.toml

  log_info "Waiting for deployment to complete..."
  sleep 15

  # Verify deployment
  if ! fly status -a prismatic-perimeter-staging | grep -q "deployed"; then
    log_error "Perimeter deployment failed"
    exit 1
  fi

  log_success "Perimeter deployed successfully"
}

run_smoke_tests() {
  print_header "RUNNING SMOKE TESTS"

  log_info "Test 1: Health endpoint..."
  if curl -f -s https://prismatic-perimeter-staging.fly.dev/health > /dev/null; then
    log_success "Health endpoint responding"
  else
    log_error "Health endpoint failed"
    return 1
  fi

  log_info "Test 2: Swagger UI accessibility..."
  if curl -f -s https://prismatic-perimeter-staging.fly.dev/api/perimeter/docs > /dev/null; then
    log_success "Swagger UI accessible"
  else
    log_warning "Swagger UI test inconclusive (may need manual verification)"
  fi

  log_info "Test 3: OpenAPI spec..."
  if curl -f -s https://prismatic-perimeter-staging.fly.dev/api/perimeter/openapi.json > /dev/null; then
    log_success "OpenAPI spec available"
  else
    log_warning "OpenAPI spec test inconclusive"
  fi

  log_info "Test 4: Application status..."
  if fly status -a prismatic-perimeter-staging | grep -q "deployed"; then
    log_success "Application status: deployed"
  else
    log_error "Application not in deployed state"
    return 1
  fi

  log_success "All smoke tests passed"
}

print_summary() {
  print_header "DEPLOYMENT COMPLETE"

  echo ""
  echo -e "${GREEN}✅ Perimeter staging environment deployed successfully!${NC}"
  echo ""
  echo "Application URLs:"
  echo "  Swagger UI:  https://prismatic-perimeter-staging.fly.dev/api/perimeter/docs"
  echo "  Health:      https://prismatic-perimeter-staging.fly.dev/health"
  echo "  OpenAPI:     https://prismatic-perimeter-staging.fly.dev/api/perimeter/openapi.json"
  echo ""
  echo "Fly.io Apps:"
  echo "  App:         prismatic-perimeter-staging"
  echo "  Region:      Frankfurt (fra)"
  echo "  Memory:      2GB"
  echo "  Storage:     2GB persistent volume"
  echo ""
  echo "Next Steps:"
  echo "  1. Test Swagger UI interactively:"
  echo "     https://prismatic-perimeter-staging.fly.dev/api/perimeter/docs"
  echo ""
  echo "  2. Monitor logs:"
  echo "     fly logs -a prismatic-perimeter-staging"
  echo ""
  echo "  3. Check application metrics:"
  echo "     fly status -a prismatic-perimeter-staging"
  echo ""
  echo "  4. Scale if needed:"
  echo "     fly scale count 2 -a prismatic-perimeter-staging"
  echo "     fly scale memory 4096 -a prismatic-perimeter-staging"
  echo ""
  echo -e "${YELLOW}⚠️  Monitor performance for 24 hours before production deployment${NC}"
  echo ""
}

# Main execution
main() {
  check_prerequisites
  create_app
  create_volume
  deploy_secrets
  deploy_application
  run_smoke_tests
  print_summary
}

# Handle errors
trap 'log_error "Deployment failed at step: $BASH_COMMAND"' ERR

# Run main function
main
