#!/bin/bash

# Test script for production webhook with systemic product mapping
# This script demonstrates the webhook format that would work in production

WEBHOOK_URL="https://sparkline.fly.dev/api/v1/billing/webhooks/dodo"

# Real Dodo webhook payload structure (based on our implementation)
WEBHOOK_PAYLOAD='{
  "type": "payment.succeeded",
  "data": {
    "payment_id": "pay_test_12345",
    "product_cart": [
      {
        "product_id": "pdt_0NVgfw3xekACXtEBDfnWf",
        "quantity": 1,
        "price_cents": 1000
      }
    ],
    "customer_id": "test_customer_123",
    "amount_cents": 1000,
    "metadata": {
      "workspace_id": "test_workspace_456",
      "package_id": "starter"
    }
  },
  "webhook_id": "msg_test_67890",
  "timestamp": 1736611200
}'

echo "Testing webhook with product mapping system..."
echo "Payload: $WEBHOOK_PAYLOAD"
echo ""
echo "Expected behavior:"
echo "1. Webhook validates signature (would fail without real secret)"
echo "2. Extracts product_id: pdt_0NVgfw3xekACXtEBDfnWf"
echo "3. Looks up in database: dodo + production environment"
echo "4. Maps to starter package with correct credits"
echo "5. Returns 200 + applies credits"
echo ""
echo "Note: This will return 401 (invalid signature) but demonstrates the flow"

# This would return 401 since we don't have the real webhook secret, but shows the structure
curl -X POST "$WEBHOOK_URL" \
  -H "Content-Type: application/json" \
  -H "webhook-id: msg_test_67890" \
  -H "webhook-timestamp: 1736611200" \
  -H "webhook-signature: v1=test_signature" \
  -d "$WEBHOOK_PAYLOAD" \
  -v

echo ""
echo ""
echo "To test with real webhooks:"
echo "1. Use the actual Dodo webhook secret in production"
echo "2. Generate proper HMAC-SHA256 signature"
echo "3. The system will now correctly:"
echo "   - Map pdt_0NVgfw3xekACXtEBDfnWf → starter (6 credits)"
echo "   - Map pdt_0NW0UkePdYk623AZeRwpZ → pro (25 credits)"
echo "   - Return 422 for unknown product IDs"
echo "   - Return 2xx for successful credit application"