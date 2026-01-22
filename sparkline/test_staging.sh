#!/bin/bash

echo "Testing Sparkline Staging Deployment..."
echo "URL: https://sparkline-staging.fly.dev/api/v1/analyze_jwt"
echo ""

# Test with a simple payload (will fail auth but confirms deployment)
response=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/analyze_jwt \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer test_token" \
  -d '{"content":"Test content for compliance check","platform":"x"}')

echo "Response (first 500 chars):"
echo "$response" | head -c 500
echo ""
echo ""

# Check if stratified counterfactuals are enabled via Swagger
echo "Checking Swagger UI availability:"
swagger_status=$(curl -s -o /dev/null -w "%{http_code}" https://sparkline-staging.fly.dev/api/swagger)
echo "Swagger HTTP Status: $swagger_status"

if [ "$swagger_status" = "200" ]; then
    echo "✅ Swagger UI is accessible at: https://sparkline-staging.fly.dev/api/swagger"
else
    echo "⚠️ Swagger UI may not be accessible"
fi

echo ""
echo "Deployment test complete!"
