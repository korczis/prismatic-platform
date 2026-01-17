#!/bin/bash

# Dodo Webhook Secret Verification Script
# Usage: ./verify_dodo_webhook_secret.sh
# Purpose: Verify that DODO_WEBHOOK_SECRET is correctly configured on staging

set -e

echo "================================================"
echo "Dodo Webhook Secret Verification Script"
echo "Environment: STAGING (sparkline-staging)"
echo "Timestamp: $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
echo "================================================"

APP_NAME="sparkline-staging"

echo ""
echo "Step 1: Checking Fly.io authentication..."
if ! fly auth whoami >/dev/null 2>&1; then
    echo "❌ ERROR: Not authenticated with Fly.io"
    echo "Please run: fly auth login"
    exit 1
fi
echo "✅ Authenticated with Fly.io"

echo ""
echo "Step 2: Checking application status..."
if ! fly status --app "$APP_NAME" >/dev/null 2>&1; then
    echo "❌ ERROR: Cannot access app $APP_NAME"
    exit 1
fi
echo "✅ Application $APP_NAME is accessible"

echo ""
echo "Step 3: Checking DODO_WEBHOOK_SECRET configuration..."
SECRET_STATUS=$(fly secrets list --app "$APP_NAME" 2>/dev/null | grep -c "DODO_WEBHOOK_SECRET" || true)

if [ "$SECRET_STATUS" -eq "0" ]; then
    echo "❌ DODO_WEBHOOK_SECRET is NOT configured"
    echo ""
    echo "To fix, run:"
    echo "  fly secrets set DODO_WEBHOOK_SECRET=\"whsec_YOUR_SECRET_HERE\" --app $APP_NAME"
    exit 1
else
    echo "✅ DODO_WEBHOOK_SECRET is configured (value is redacted)"

    # Get digest for verification
    SECRET_INFO=$(fly secrets list --app "$APP_NAME" | grep "DODO_WEBHOOK_SECRET" | head -1)
    echo "   Secret info: $SECRET_INFO"
fi

echo ""
echo "Step 4: Checking webhook endpoint health..."
HEALTH_STATUS=$(curl -s -o /dev/null -w "%{http_code}" https://sparkline-staging.fly.dev/webhooks/health)

if [ "$HEALTH_STATUS" = "200" ]; then
    echo "✅ Webhook health endpoint responding (HTTP $HEALTH_STATUS)"
else
    echo "⚠️  Webhook health endpoint returned HTTP $HEALTH_STATUS"
fi

echo ""
echo "Step 5: Checking recent logs for webhook errors..."
echo "Fetching last 50 log entries..."

# Create temporary file for logs
TEMP_LOG="/tmp/dodo_webhook_logs_$$.txt"
fly logs --app "$APP_NAME" --limit 50 2>/dev/null | grep -i "dodo\|webhook" > "$TEMP_LOG" || true

ERROR_COUNT=$(grep -c "webhook.*fail\|invalid_signature\|DODO_WEBHOOK_SECRET not configured" "$TEMP_LOG" 2>/dev/null || echo "0")
SUCCESS_COUNT=$(grep -c "webhook.*verified\|webhook.*success" "$TEMP_LOG" 2>/dev/null || echo "0")

if [ "$ERROR_COUNT" -gt "0" ]; then
    echo "⚠️  Found $ERROR_COUNT webhook error(s) in recent logs"
    echo "   Recent errors:"
    grep "webhook.*fail\|invalid_signature\|DODO_WEBHOOK_SECRET not configured" "$TEMP_LOG" | head -3 || true
fi

if [ "$SUCCESS_COUNT" -gt "0" ]; then
    echo "✅ Found $SUCCESS_COUNT successful webhook verification(s) in recent logs"
fi

if [ "$ERROR_COUNT" -eq "0" ] && [ "$SUCCESS_COUNT" -eq "0" ]; then
    echo "ℹ️  No recent webhook activity found in logs"
fi

# Cleanup
rm -f "$TEMP_LOG"

echo ""
echo "================================================"
echo "Verification Summary:"
echo "================================================"

if [ "$SECRET_STATUS" -eq "0" ]; then
    echo "❌ CRITICAL: DODO_WEBHOOK_SECRET not configured"
    echo ""
    echo "ACTION REQUIRED:"
    echo "1. Get the webhook secret from Dodo (format: whsec_***... [43 chars])"
    echo "2. Set it using:"
    echo "   fly secrets set DODO_WEBHOOK_SECRET=\"whsec_YOUR_SECRET_HERE\" --app $APP_NAME"
    echo "3. Re-run this verification script"
    exit 1
elif [ "$ERROR_COUNT" -gt "0" ]; then
    echo "⚠️  WARNING: Webhook secret may be incorrectly configured"
    echo "Recent errors detected. Please verify the secret value is correct."
    exit 1
else
    echo "✅ Webhook secret appears to be correctly configured"
    echo ""
    echo "To perform end-to-end testing:"
    echo "1. Use Dodo's webhook testing interface"
    echo "2. Monitor logs: fly logs --app $APP_NAME | grep -i dodo"
    echo "3. Verify credits are added to workspace"
fi

echo ""
echo "================================================"
echo "Script completed at $(date -u +"%Y-%m-%dT%H:%M:%SZ")"
echo "================================================"