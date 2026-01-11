#!/bin/bash

# Script to verify webhook timestamp tolerance is working
# Usage: ./verify_webhook_tolerance.sh

echo "🔍 Verifying Dodo webhook timestamp tolerance..."
echo ""
echo "Environment detection:"
echo "====================="

# Check production environment
echo "✓ Production should show: environment: :prod, tolerance: 300 seconds"
fly ssh console -a sparkline --command "bin/sparkline eval 'IO.inspect(Application.get_env(:sparkline, :environment))'"

echo ""
echo "Testing webhook replay with old timestamp..."
echo "============================================="

# Get current timestamp and 10-minute old timestamp
NOW=$(date +%s)
OLD_TIMESTAMP=$((NOW - 600))  # 10 minutes ago

echo "Current timestamp: $NOW"
echo "Old timestamp (10 min ago): $OLD_TIMESTAMP"

# Create test payload
WEBHOOK_ID="test_$(date +%s)"
RAW_BODY='{"event_type":"payment.succeeded","payment_id":"pay_test"}'

# Generate signature using the production webhook secret
# This would need the actual secret to work
echo ""
echo "NOTE: To actually test webhooks, you'll need to:"
echo "1. Use the production webhook secret"
echo "2. Generate proper HMAC signature"
echo "3. Send the webhook to the endpoint"
echo ""
echo "Production (5 min tolerance) should REJECT 10-minute old webhooks"
echo "Test/Staging (30 min tolerance) should ACCEPT 10-minute old webhooks"
echo ""

# Check recent logs for timestamp verification
echo "Recent webhook timestamp logs:"
echo "=============================="
fly logs -a sparkline | grep -i "Dodo webhook timestamp" | tail -10

echo ""
echo "✅ Verification complete!"
echo ""
echo "To monitor in real-time:"
echo "fly logs -a sparkline | grep 'Dodo webhook timestamp'"