#!/bin/bash

# Test staging webhook with proper credits
# This simulates a payment webhook for a starter package

WORKSPACE_ID="47fc0244-426d-4ff4-abf4-f7667c029731"
PAYMENT_ID="test-payment-$(date +%s)"

echo "Testing staging webhook for workspace: $WORKSPACE_ID"
echo "Payment ID: $PAYMENT_ID"
echo ""

RESPONSE=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/credits/webhooks/credits \
  -H "Content-Type: application/json" \
  -d '{
    "event": "checkout.session.completed",
    "data": {
      "workspace_id": "'$WORKSPACE_ID'",
      "plan_id": "starter",
      "payment_id": "'$PAYMENT_ID'"
    }
  }')

echo "Response:"
echo $RESPONSE | jq .

echo ""
echo "Checking balance..."
# Note: This requires authentication, but we can see logs to verify
curl -s https://sparkline-staging.fly.dev/api/v1/credits/balance \
  -H "Authorization: Bearer YOUR_TOKEN" | jq .