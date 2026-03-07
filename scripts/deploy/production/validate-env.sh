#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# ================================================================
# PRISMATIC PLATFORM - ENVIRONMENT VARIABLE VALIDATION
# ================================================================
# Validates .env.production for all required variables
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

log_warning() {
  echo -e "${YELLOW}[WARNING]${NC} ⚠️  $1"
}

log_error() {
  echo -e "${RED}[ERROR]${NC} ❌ $1"
}

# Check if .env.production exists
if [ ! -f ".env.production" ]; then
  log_error ".env.production not found"
  log_info "Create from template: cp .env.production.template .env.production"
  exit 1
fi

log_info "Validating .env.production..."
echo ""

# Source the environment file
set -a
source .env.production 2>/dev/null || {
  log_error "Failed to load .env.production (syntax error?)"
  exit 1
}
set +a

ERRORS=0
WARNINGS=0

# ================================================================
# REQUIRED VARIABLES
# ================================================================

check_required() {
  local var_name=$1
  local description=$2
  local pattern=${3:-""}

  if [ -z "${!var_name:-}" ]; then
    log_error "$var_name is missing ($description)"
    ((ERRORS++))
    return 1
  fi

  if [ -n "$pattern" ]; then
    if [[ ! "${!var_name}" =~ $pattern ]]; then
      log_error "$var_name has invalid format ($description)"
      log_info "Expected pattern: $pattern"
      ((ERRORS++))
      return 1
    fi
  fi

  log_success "$var_name is set"
  return 0
}

check_optional() {
  local var_name=$1
  local description=$2

  if [ -z "${!var_name:-}" ]; then
    log_warning "$var_name is not set ($description)"
    ((WARNINGS++))
    return 1
  fi

  log_success "$var_name is set"
  return 0
}

# Core application
log_info "Checking core application variables..."
check_required "SECRET_KEY_BASE" "Phoenix secret key base (64+ chars)" "^.{64,}$"
check_required "LIVE_VIEW_SIGNING_SALT" "LiveView signing salt (32+ chars)" "^.{32,}$"
check_required "PHX_HOST" "Production host" ".*\.fly\.dev$|.*\..+\..+"
echo ""

# Stripe
log_info "Checking Stripe variables..."
check_required "STRIPE_SECRET_KEY" "Stripe secret key" "^sk_live_"
check_required "STRIPE_PUBLISHABLE_KEY" "Stripe publishable key" "^pk_live_"
check_required "STRIPE_WEBHOOK_SECRET" "Stripe webhook secret" "^whsec_"
echo ""

# LLM Providers (at least one required)
log_info "Checking LLM provider variables..."
OPENAI_SET=false
ANTHROPIC_SET=false

if check_optional "OPENAI_API_KEY" "OpenAI API key"; then
  OPENAI_SET=true
fi

if check_optional "ANTHROPIC_API_KEY" "Anthropic API key"; then
  ANTHROPIC_SET=true
fi

if [ "$OPENAI_SET" = false ] && [ "$ANTHROPIC_SET" = false ]; then
  log_error "At least one LLM provider (OPENAI_API_KEY or ANTHROPIC_API_KEY) must be set"
  ((ERRORS++))
fi
echo ""

# Redis (will be auto-set by Fly.io, but can be pre-set)
log_info "Checking Redis variables..."
check_optional "REDIS_URL" "Redis connection URL (auto-set by Fly.io)"
echo ""

# Database (will be auto-set by Fly.io)
log_info "Checking database variables..."
check_optional "DATABASE_URL" "Database connection URL (auto-set by Fly.io)"
echo ""

# Feature flags
log_info "Checking feature flags..."
check_optional "LLM_CACHE_ENABLED" "LLM response caching"
check_optional "STRIPE_ENABLED" "Stripe billing"
check_optional "REDIS_CACHE_ENABLED" "Redis caching"
echo ""

# ================================================================
# VALIDATION TESTS
# ================================================================

log_info "Running validation tests..."
echo ""

# Test SECRET_KEY_BASE entropy
if [ -n "${SECRET_KEY_BASE:-}" ]; then
  LENGTH=${#SECRET_KEY_BASE}
  if [ $LENGTH -lt 64 ]; then
    log_error "SECRET_KEY_BASE too short (${LENGTH} chars, need 64+)"
    log_info "Generate with: mix phx.gen.secret"
    ((ERRORS++))
  else
    log_success "SECRET_KEY_BASE length OK (${LENGTH} chars)"
  fi
fi

# Test LIVE_VIEW_SIGNING_SALT
if [ -n "${LIVE_VIEW_SIGNING_SALT:-}" ]; then
  LENGTH=${#LIVE_VIEW_SIGNING_SALT}
  if [ $LENGTH -lt 32 ]; then
    log_error "LIVE_VIEW_SIGNING_SALT too short (${LENGTH} chars, need 32+)"
    log_info "Generate with: mix phx.gen.secret 32"
    ((ERRORS++))
  else
    log_success "LIVE_VIEW_SIGNING_SALT length OK (${LENGTH} chars)"
  fi
fi

# Test Stripe keys are live (not test)
if [ -n "${STRIPE_SECRET_KEY:-}" ]; then
  if [[ "${STRIPE_SECRET_KEY}" =~ ^sk_test_ ]]; then
    log_error "STRIPE_SECRET_KEY is a TEST key (need LIVE key for production)"
    log_info "Get live keys from: https://dashboard.stripe.com/apikeys"
    ((ERRORS++))
  fi
fi

if [ -n "${STRIPE_PUBLISHABLE_KEY:-}" ]; then
  if [[ "${STRIPE_PUBLISHABLE_KEY}" =~ ^pk_test_ ]]; then
    log_error "STRIPE_PUBLISHABLE_KEY is a TEST key (need LIVE key for production)"
    ((ERRORS++))
  fi
fi

echo ""

# ================================================================
# EXTERNAL SERVICE CONNECTIVITY (OPTIONAL)
# ================================================================

log_info "Testing external service connectivity (optional)..."
echo ""

# Test Stripe API
if [ -n "${STRIPE_SECRET_KEY:-}" ]; then
  log_info "Testing Stripe API connection..."
  if command -v curl &> /dev/null; then
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" \
      https://api.stripe.com/v1/balance \
      -u ***REMOVED*** 2>/dev/null || echo "000")

    if [ "$HTTP_CODE" = "200" ]; then
      log_success "Stripe API connection OK"
    elif [ "$HTTP_CODE" = "401" ]; then
      log_error "Stripe API authentication failed (invalid key?)"
      ((ERRORS++))
    elif [ "$HTTP_CODE" = "000" ]; then
      log_warning "Could not test Stripe API (network issue?)"
    else
      log_warning "Stripe API returned HTTP $HTTP_CODE"
    fi
  else
    log_warning "curl not available, skipping Stripe API test"
  fi
fi

# Test OpenAI API
if [ -n "${OPENAI_API_KEY:-}" ]; then
  log_info "Testing OpenAI API connection..."
  if command -v curl &> /dev/null; then
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" \
      https://api.openai.com/v1/models \
      -H "Authorization: Bearer ${OPENAI_API_KEY}" 2>/dev/null || echo "000")

    if [ "$HTTP_CODE" = "200" ]; then
      log_success "OpenAI API connection OK"
    elif [ "$HTTP_CODE" = "401" ]; then
      log_error "OpenAI API authentication failed (invalid key?)"
      ((ERRORS++))
    elif [ "$HTTP_CODE" = "000" ]; then
      log_warning "Could not test OpenAI API (network issue?)"
    else
      log_warning "OpenAI API returned HTTP $HTTP_CODE"
    fi
  fi
fi

# Test Anthropic API
if [ -n "${ANTHROPIC_API_KEY:-}" ]; then
  log_info "Testing Anthropic API connection..."
  if command -v curl &> /dev/null; then
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" \
      https://api.anthropic.com/v1/messages \
      -H "x-api-key: ${ANTHROPIC_API_KEY}" \
      -H "anthropic-version: 2023-06-01" \
      -H "content-type: application/json" \
      -d '{"model":"claude-3-5-sonnet-20241022","max_tokens":10,"messages":[{"role":"user","content":"test"}]}' \
      2>/dev/null || echo "000")

    if [ "$HTTP_CODE" = "200" ]; then
      log_success "Anthropic API connection OK"
    elif [ "$HTTP_CODE" = "401" ]; then
      log_error "Anthropic API authentication failed (invalid key?)"
      ((ERRORS++))
    elif [ "$HTTP_CODE" = "000" ]; then
      log_warning "Could not test Anthropic API (network issue?)"
    else
      log_warning "Anthropic API returned HTTP $HTTP_CODE"
    fi
  fi
fi

echo ""

# ================================================================
# SUMMARY
# ================================================================

log_info "Validation summary:"
echo ""
echo "═══════════════════════════════════════════════════════════"
echo "  Errors:   $ERRORS"
echo "  Warnings: $WARNINGS"
echo "═══════════════════════════════════════════════════════════"
echo ""

if [ $ERRORS -eq 0 ] && [ $WARNINGS -eq 0 ]; then
  log_success "All validation checks passed!"
  echo ""
  log_info "Ready to deploy:"
  log_info "  ./scripts/deploy/production/deploy-production.sh"
  exit 0
elif [ $ERRORS -eq 0 ]; then
  log_warning "Validation passed with warnings"
  echo ""
  log_info "You can proceed with deployment, but review warnings"
  log_info "  ./scripts/deploy/production/deploy-production.sh"
  exit 0
else
  log_error "Validation failed with $ERRORS error(s)"
  echo ""
  log_info "Fix errors before deploying"
  log_info "  1. Edit .env.production"
  log_info "  2. Re-run: ./scripts/deploy/production/validate-env.sh"
  exit 1
fi
