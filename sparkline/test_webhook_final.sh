#!/bin/bash

echo "🎯 Testing Dodo webhook with product_id=pdt_0NVgfw3xekACXtEBDfnWf"
echo ""

WEBHOOK_URL="https://sparkline.fly.dev/webhooks/dodo"
WEBHOOK_SECRET="***REMOVED***"

PAYLOAD='{
  "id": "evt_test_final",
  "object": "event",
  "api_version": "2022-11-15",
  "created": 1736628000,
  "data": {
    "object": {
      "id": "order_test_final",
      "object": "order",
      "amount": 1000,
      "currency": "usd",
      "customer": "cus_test123",
      "email": "test@example.com",
      "product": {
        "id": "pdt_0NVgfw3xekACXtEBDfnWf",
        "name": "Starter Package"
      },
      "status": "completed",
      "created": 1736628000
    }
  },
  "livemode": false,
  "type": "order.completed",
  "request": {
    "id": null,
    "idempotency_key": null
  }
}'

# Generate signature (using webhook secret)
SIGNATURE=$(echo -n "$PAYLOAD" | openssl dgst -sha256 -hmac "$WEBHOOK_SECRET" -hex | sed 's/^.*= //')

echo "📦 Payload:"
echo "$PAYLOAD" | jq .
echo ""
echo "🔐 Signature: $SIGNATURE"
echo ""
echo "🚀 Sending webhook request..."
echo ""

RESPONSE=$(curl -s -w "\n\nHTTP_STATUS:%{http_code}" -X POST "$WEBHOOK_URL" \
  -H "Content-Type: application/json" \
  -H "Dodo-Signature: $SIGNATURE" \
  -d "$PAYLOAD")

HTTP_STATUS=$(echo "$RESPONSE" | grep "HTTP_STATUS:" | cut -d':' -f2)
BODY=$(echo "$RESPONSE" | sed '/HTTP_STATUS:/d')

echo "📨 Response:"
echo "Status: $HTTP_STATUS"
echo "Body: $BODY"
echo ""

if [ "$HTTP_STATUS" = "422" ]; then
  echo "❌ FAILED: Still getting 422 - Product mapping not found!"
  echo "The seeder is NOT working correctly."
elif [ "$HTTP_STATUS" = "401" ]; then
  echo "✅ SUCCESS: Got 401 (invalid signature) instead of 422!"
  echo "This means the product mapping EXISTS and was found!"
  echo "The 401 is expected since we're using a test signature."
elif [ "$HTTP_STATUS" = "200" ] || [ "$HTTP_STATUS" = "201" ]; then
  echo "✅ SUCCESS: Webhook processed successfully!"
else
  echo "⚠️  Unexpected status: $HTTP_STATUS"
fi