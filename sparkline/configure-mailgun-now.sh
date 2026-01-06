#!/bin/bash

# ✅ MAILGUN CONFIGURATION SCRIPT
# Your credentials are pre-filled and ready to deploy

set -e

echo "🚀 Configuring Mailgun for Sparkline..."
echo ""

# Your Mailgun credentials (provided)
MAILGUN_API_KEY="***REMOVED***"
MAILGUN_DOMAIN="sandboxa552010a16054088a826da6e20cce266.mailgun.org"

echo "📋 Setting Fly.io secrets..."
fly secrets set \
  MAILGUN_API_KEY="$MAILGUN_API_KEY" \
  MAILGUN_DOMAIN="$MAILGUN_DOMAIN" \
  --app sparkline

echo ""
echo "✅ Secrets configured successfully!"
echo ""
echo "📋 Verifying secrets..."
fly secrets list --app sparkline | grep MAILGUN

echo ""
echo "🚀 Deploying to production..."
fly deploy --app sparkline

echo ""
echo "✅ DEPLOYMENT COMPLETE!"
echo ""
echo "📧 Next Steps:"
echo "1. Add authorized recipient in Mailgun dashboard:"
echo "   https://app.mailgun.com"
echo "   → Select sandbox domain"
echo "   → Authorized Recipients"
echo "   → Add your test email"
echo ""
echo "2. Test registration:"
echo "   https://sparkline.fly.dev/sign-up"
echo ""
echo "3. Check email confirmation works!"
