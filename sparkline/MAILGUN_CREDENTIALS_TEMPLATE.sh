#!/bin/bash

# MAILGUN CREDENTIALS SETUP TEMPLATE
# Replace with your actual Mailgun credentials

echo "🚀 Setting Mailgun credentials for Sparkline..."

# REPLACE THESE WITH YOUR ACTUAL MAILGUN CREDENTIALS:
MAILGUN_API_KEY="key-YOUR-MAILGUN-API-KEY-HERE"  # From Mailgun dashboard → API Keys
MAILGUN_DOMAIN="sandboxYOUR-SANDBOX-ID.mailgun.org"  # Your sandbox domain

# Set secrets on Fly.io
fly secrets set \
  MAILGUN_API_KEY="$MAILGUN_API_KEY" \
  MAILGUN_DOMAIN="$MAILGUN_DOMAIN" \
  --app sparkline

echo "✅ Mailgun secrets configured!"
echo ""
echo "Next steps:"
echo "1. Verify secrets: fly secrets list --app sparkline | grep MAILGUN"
echo "2. Deploy to apply: fly deploy --app sparkline"
echo "3. Add authorized recipients in Mailgun dashboard (for sandbox)"
echo "4. Test email confirmation flow"