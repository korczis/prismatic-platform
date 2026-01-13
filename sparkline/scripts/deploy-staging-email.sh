#!/bin/bash
set -euo pipefail

# Staging Email Configuration Deploy Script
# Sets up Mailgun configuration for staging environment with safety controls

echo "🚀 Deploying Staging Email Configuration"
echo "========================================="

# Check if we're targeting staging
if [[ "${FLY_APP:-}" != "sparkline-staging" ]]; then
  echo "⚠️  Warning: This script is intended for sparkline-staging only"
  echo "Current FLY_APP: ${FLY_APP:-not set}"
  read -p "Continue anyway? (y/N) " -n 1 -r
  echo
  if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    exit 1
  fi
fi

# Required environment variables
MAILGUN_API_KEY="${MAILGUN_API_KEY:-}"
STAGING_EMAIL_ALLOWLIST="${STAGING_EMAIL_ALLOWLIST:-}"

# Validate required variables
if [[ -z "$MAILGUN_API_KEY" ]]; then
  echo "❌ Error: MAILGUN_API_KEY is required"
  echo "   Set it with: export MAILGUN_API_KEY='***REMOVED***'"
  exit 1
fi

echo "📧 Email Configuration:"
echo "  - Domain: viral.expert"
echo "  - From: hello@viral.expert"
echo "  - Provider: Mailgun"

if [[ -n "$STAGING_EMAIL_ALLOWLIST" ]]; then
  echo "  - Allowlist: $STAGING_EMAIL_ALLOWLIST"
else
  echo "  - Allowlist: Not configured (all emails will be sent)"
  echo ""
  echo "⚠️  WARNING: No email allowlist configured!"
  echo "   To prevent accidental emails, set STAGING_EMAIL_ALLOWLIST"
  echo "   Example: export STAGING_EMAIL_ALLOWLIST='user@example.com,admin@viral.expert'"
  echo ""
  read -p "Continue without allowlist? (y/N) " -n 1 -r
  echo
  if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    exit 1
  fi
fi

# Set Fly.io secrets for staging
echo ""
echo "🔒 Setting Fly.io secrets..."

fly secrets set \
  ENVIRONMENT=staging \
  MAILGUN_API_KEY="$MAILGUN_API_KEY" \
  MAILGUN_DOMAIN="viral.expert" \
  STAGING_EMAIL_ALLOWLIST="$STAGING_EMAIL_ALLOWLIST" \
  --app sparkline-staging

echo ""
echo "✅ Email configuration deployed to staging!"
echo ""
echo "📝 Configuration Summary:"
echo "  - Environment: staging"
echo "  - Email domain: viral.expert"
echo "  - From address: hello@viral.expert"
echo "  - Safety controls: ACTIVE"
echo ""

if [[ -n "$STAGING_EMAIL_ALLOWLIST" ]]; then
  echo "📬 Allowed recipients:"
  IFS=',' read -ra EMAILS <<< "$STAGING_EMAIL_ALLOWLIST"
  for email in "${EMAILS[@]}"; do
    echo "  - ${email// /}"
  done
else
  echo "⚠️  No allowlist configured - all emails will be sent!"
fi

echo ""
echo "🧪 Test the configuration:"
echo "  1. Register a new user via API"
echo "  2. Request password reset"
echo "  3. Check Mailgun dashboard for sent emails"
echo ""
echo "📊 Monitor logs:"
echo "  fly logs --app sparkline-staging | grep -E 'Email|STAGING'"
echo ""