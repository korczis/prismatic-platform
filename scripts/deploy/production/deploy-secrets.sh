#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# ================================================================
# PRISMATIC PLATFORM - SECRETS DEPLOYMENT
# ================================================================
# Securely deploys environment variables to Fly.io secrets
# ================================================================

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() {
  echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
  echo -e "${GREEN}[SUCCESS]${NC} ✅ $1"
}

log_error() {
  echo -e "${RED}[ERROR]${NC} ❌ $1"
}

# Check if .env.production exists
if [ ! -f ".env.production" ]; then
  log_error ".env.production not found"
  log_info "Copy from template: cp .env.production.template .env.production"
  exit 1
fi

log_info "Loading secrets from .env.production..."

# Source the environment file
set -a
source .env.production
set +a

# Required secrets
REQUIRED_SECRETS=(
  "SECRET_KEY_BASE"
  "LIVE_VIEW_SIGNING_SALT"
  "STRIPE_SECRET_KEY"
  "STRIPE_PUBLISHABLE_KEY"
  "STRIPE_WEBHOOK_SECRET"
)

# Validate required secrets
log_info "Validating required secrets..."

for secret in "${REQUIRED_SECRETS[@]}"; do
  if [ -z "${!secret:-}" ]; then
    log_error "Required secret missing: $secret"
    exit 1
  fi
done

log_success "All required secrets present"

# Deploy secrets to Fly.io
log_info "Deploying secrets to prismatic-production..."

fly secrets set \
  -a prismatic-production \
  SECRET_KEY_BASE="$SECRET_KEY_BASE" \
  LIVE_VIEW_SIGNING_SALT="$LIVE_VIEW_SIGNING_SALT" \
  STRIPE_SECRET_KEY="$STRIPE_SECRET_KEY" \
  STRIPE_PUBLISHABLE_KEY="$STRIPE_PUBLISHABLE_KEY" \
  STRIPE_WEBHOOK_SECRET="$STRIPE_WEBHOOK_SECRET"

# Optional secrets (only set if defined)
OPTIONAL_SECRETS=(
  "OPENAI_API_KEY"
  "ANTHROPIC_API_KEY"
  "OLLAMA_URL"
  "LM_STUDIO_URL"
  "MEILISEARCH_API_KEY"
  "SENTRY_DSN"
  "SENDGRID_API_KEY"
)

for secret in "${OPTIONAL_SECRETS[@]}"; do
  if [ -n "${!secret:-}" ]; then
    log_info "Setting optional secret: $secret"
    fly secrets set -a prismatic-production "$secret=${!secret}"
  fi
done

log_success "All secrets deployed successfully"
log_info "Verify secrets: fly secrets list -a prismatic-production"
