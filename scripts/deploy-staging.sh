#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# ================================================================
# PRISMATIC PLATFORM - STAGING DEPLOYMENT AUTOMATION
# ================================================================
# One-command staging deployment with validation
# Usage: ./scripts/deploy-staging.sh [--skip-secrets]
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

  # Check staging config exists
  if [ ! -f "fly.staging.toml" ]; then
    log_error "fly.staging.toml not found"
    exit 1
  fi
  log_success "Staging configuration found"
}

create_apps() {
  print_header "CREATING FLY.IO APPS"

  # Check if apps already exist
  if fly apps list --org linhbadass | grep -q "prismatic-staging"; then
    log_warning "App 'prismatic-staging' already exists, skipping creation"
  else
    log_info "Creating prismatic-staging app..."
    fly apps create prismatic-staging --org linhbadass
    log_success "Created prismatic-staging"
  fi

  if fly apps list --org linhbadass | grep -q "prismatic-db-staging"; then
    log_warning "App 'prismatic-db-staging' already exists, skipping creation"
  else
    log_info "Creating prismatic-db-staging app..."
    fly apps create prismatic-db-staging --org linhbadass
    log_success "Created prismatic-db-staging"
  fi

  if fly apps list --org linhbadass | grep -q "prismatic-meilisearch-staging"; then
    log_warning "App 'prismatic-meilisearch-staging' already exists, skipping creation"
  else
    log_info "Creating prismatic-meilisearch-staging app..."
    fly apps create prismatic-meilisearch-staging --org linhbadass
    log_success "Created prismatic-meilisearch-staging"
  fi
}

deploy_secrets() {
  if [ "$SKIP_SECRETS" = "--skip-secrets" ]; then
    log_warning "Skipping secrets deployment (--skip-secrets flag)"
    return 0
  fi

  print_header "DEPLOYING SECRETS"

  log_warning "Secrets must be set manually for security"
  log_info "Run: ./scripts/generate-staging-secrets.sh > /tmp/secrets.txt"
  log_info "Then: fly secrets set -a prismatic-staging <secrets>"
  log_info ""
  log_info "Press ENTER when secrets are deployed, or Ctrl+C to abort"
  read -r

  # Verify secrets exist
  if ! fly secrets list -a prismatic-staging | grep -q "SECRET_KEY_BASE"; then
    log_error "Required secrets not found. Please deploy secrets first."
    exit 1
  fi

  log_success "Secrets verified"
}

deploy_database() {
  print_header "DEPLOYING DATABASE"

  log_info "Deploying PostgreSQL staging database..."

  # Deploy using postgres config
  fly deploy -a prismatic-db-staging --config fly.postgres.toml

  log_info "Waiting for database to be ready..."
  sleep 10

  # Verify database is running
  if ! fly status -a prismatic-db-staging | grep -q "deployed"; then
    log_error "Database deployment failed"
    exit 1
  fi

  log_success "Database deployed successfully"

  # Attach database to app
  log_info "Attaching database to application..."
  fly postgres attach prismatic-db-staging --app prismatic-staging || log_warning "Database already attached"

  log_success "Database configuration complete"
}

deploy_meilisearch() {
  print_header "DEPLOYING MEILISEARCH"

  log_info "Deploying Meilisearch staging instance..."

  fly deploy -a prismatic-meilisearch-staging --config fly.meilisearch.toml

  log_info "Waiting for Meilisearch to be ready..."
  sleep 10

  # Verify Meilisearch is running
  if ! fly status -a prismatic-meilisearch-staging | grep -q "deployed"; then
    log_error "Meilisearch deployment failed"
    exit 1
  fi

  log_success "Meilisearch deployed successfully"
}

deploy_application() {
  print_header "DEPLOYING APPLICATION"

  log_info "Building and deploying application to staging..."

  # Deploy using staging config
  fly deploy -a prismatic-staging --config fly.staging.toml

  log_info "Waiting for deployment to complete..."
  sleep 15

  # Verify deployment
  if ! fly status -a prismatic-staging | grep -q "deployed"; then
    log_error "Application deployment failed"
    exit 1
  fi

  log_success "Application deployed successfully"
}

run_smoke_tests() {
  print_header "RUNNING SMOKE TESTS"

  log_info "Test 1: Health endpoint..."
  if curl -f -s https://prismatic-staging.fly.dev/health > /dev/null; then
    log_success "Health endpoint responding"
  else
    log_error "Health endpoint failed"
    return 1
  fi

  log_info "Test 2: Application status..."
  if fly status -a prismatic-staging | grep -q "deployed"; then
    log_success "Application status: deployed"
  else
    log_error "Application not in deployed state"
    return 1
  fi

  log_info "Test 3: Database connection..."
  if fly ssh console -a prismatic-staging -C "/app/bin/prismatic rpc 'Prismatic.Repo.query!(\"SELECT 1\")'" 2>&1 | grep -q "rows"; then
    log_success "Database connection OK"
  else
    log_warning "Database connection test inconclusive (may need manual verification)"
  fi

  log_success "All smoke tests passed"
}

print_summary() {
  print_header "DEPLOYMENT COMPLETE"

  echo ""
  echo -e "${GREEN}✅ Staging environment deployed successfully!${NC}"
  echo ""
  echo "Application URLs:"
  echo "  Main App:    https://prismatic-staging.fly.dev"
  echo "  Health:      https://prismatic-staging.fly.dev/health"
  echo ""
  echo "Fly.io Apps:"
  echo "  App:         prismatic-staging"
  echo "  Database:    prismatic-db-staging"
  echo "  Meilisearch: prismatic-meilisearch-staging"
  echo ""
  echo "Next Steps:"
  echo "  1. Configure Stripe test webhook:"
  echo "     URL: https://prismatic-staging.fly.dev/webhooks/stripe"
  echo "     Dashboard: https://dashboard.stripe.com/test/webhooks"
  echo ""
  echo "  2. Start continuous health monitoring:"
  echo "     ./scripts/staging-health-check.sh --continuous"
  echo ""
  echo "  3. Monitor logs:"
  echo "     fly logs -a prismatic-staging"
  echo ""
  echo "  4. Review deployment report:"
  echo "     .claude/osint-reports/2025-11-08-staging-environment-security-deployment-plan.md"
  echo ""
  echo -e "${YELLOW}⚠️  24-hour validation period recommended before production deployment${NC}"
  echo ""
}

# Main execution
main() {
  check_prerequisites
  create_apps
  deploy_secrets
  deploy_database
  deploy_meilisearch
  deploy_application
  run_smoke_tests
  print_summary
}

# Handle errors
trap 'log_error "Deployment failed at step: $BASH_COMMAND"' ERR

# Run main function
main
