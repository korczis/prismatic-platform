#!/bin/bash

echo "Testing Dodo Checkout URL Generation in Production"
echo "=================================================="

# Test with a sample API key (this will fail auth but show URL format)
response=$(curl -s -X POST \
  https://sparkline.fly.dev/api/v1/billing/checkout-session \
  -H "Content-Type: application/json" \
  -H "x-api-key: ***REMOVED***" \
  -d '{
    "package_id": "starter",
    "success_url": "https://example.com/success",
    "cancel_url": "https://example.com/cancel"
  }')

echo "Response from production:"
echo "$response" | jq '.' 2>/dev/null || echo "$response"

# Extract the error message if present
echo ""
echo "Checking error format..."
error_msg=$(echo "$response" | jq -r '.error' 2>/dev/null)
if [[ "$error_msg" != "null" && -n "$error_msg" ]]; then
  echo "Error message: $error_msg"
fi

# Check if URL field is present in response structure
echo ""
echo "Checking for URL field in error response..."
echo "$response" | grep -o '"url"' >/dev/null && echo "✓ URL field found in response structure" || echo "✗ URL field not found"