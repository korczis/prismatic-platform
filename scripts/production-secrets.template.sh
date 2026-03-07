#!/bin/bash
set -euo pipefail
#
# Production Secrets Template
# ===========================
# Copy this file and fill in the actual values before deploying
#
# Usage:
#   cp scripts/production-secrets.template.sh scripts/production-secrets.sh
#   # Edit production-secrets.sh with real values
#   source scripts/production-secrets.sh
#
# WARNING: Never commit production-secrets.sh to git!
#

set -Eeuo pipefail

APP_NAME="${APP_NAME:-prismatic-prod}"

echo "Setting production secrets for $APP_NAME..."

# ============================================
# CORE APPLICATION SECRETS (REQUIRED)
# ============================================

# Generate with: mix phx.gen.secret
fly secrets set SECRET_KEY_BASE="" --app "$APP_NAME"

# Generate with: openssl rand -base64 64
fly secrets set JWT_SECRET="" --app "$APP_NAME"

# ============================================
# DATABASE (Usually auto-attached)
# ============================================

# If using Fly.io Postgres, this is set automatically when you attach
# fly postgres attach <postgres-app> --app $APP_NAME

# For manual configuration:
# fly secrets set DATABASE_URL="ecto://user:pass@host:5432/db" --app "$APP_NAME"

# ============================================
# STRIPE BILLING (REQUIRED for payments)
# ============================================

# From Stripe Dashboard > Developers > API keys
fly secrets set STRIPE_SECRET_KEY="sk_live_..." --app "$APP_NAME"
fly secrets set STRIPE_PUBLISHABLE_KEY="pk_live_..." --app "$APP_NAME"

# From Stripe Dashboard > Developers > Webhooks
fly secrets set STRIPE_WEBHOOK_SECRET="whsec_..." --app "$APP_NAME"

# Subscription Price IDs from Stripe Products
fly secrets set STRIPE_PRICE_STARTER_MONTHLY="price_..." --app "$APP_NAME"
fly secrets set STRIPE_PRICE_STARTER_ANNUAL="price_..." --app "$APP_NAME"
fly secrets set STRIPE_PRICE_PROFESSIONAL_MONTHLY="price_..." --app "$APP_NAME"
fly secrets set STRIPE_PRICE_PROFESSIONAL_ANNUAL="price_..." --app "$APP_NAME"
fly secrets set STRIPE_PRICE_ENTERPRISE_MONTHLY="price_..." --app "$APP_NAME"
fly secrets set STRIPE_PRICE_ENTERPRISE_ANNUAL="price_..." --app "$APP_NAME"

# ============================================
# LLM PROVIDERS (REQUIRED for AI features)
# ============================================

# From Anthropic Console
fly secrets set ANTHROPIC_API_KEY="sk-ant-..." --app "$APP_NAME"

# From OpenAI Dashboard (optional fallback)
fly secrets set OPENAI_API_KEY="sk-..." --app "$APP_NAME"

# ============================================
# MEILISEARCH (REQUIRED for search)
# ============================================

# Generate with: openssl rand -base64 32
fly secrets set MEILISEARCH_MASTER_KEY="" --app "$APP_NAME"

# ============================================
# EMAIL (REQUIRED for user notifications)
# ============================================

# From Mailgun Dashboard
fly secrets set MAILGUN_API_KEY="" --app "$APP_NAME"
fly secrets set MAILGUN_DOMAIN="prismatic.app" --app "$APP_NAME"

# ============================================
# REDIS (OPTIONAL - for session caching)
# ============================================

fly secrets set REDIS_PASSWORD="" --app "$APP_NAME"

# ============================================
# MCP COORDINATION (OPTIONAL - for multi-instance)
# ============================================

# Generate with: openssl rand -base64 48
fly secrets set MCP_TOKEN="" --app "$APP_NAME"

# ============================================
# VERIFICATION
# ============================================

echo ""
echo "Verifying secrets..."
fly secrets list --app "$APP_NAME"

echo ""
echo "Secrets configured! Deploy with:"
echo "  fly deploy --config fly.prod.toml"
