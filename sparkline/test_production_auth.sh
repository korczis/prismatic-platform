#!/bin/bash
set -e

echo "=== Testing Sparkline Production API Authentication ==="
echo ""

# Production endpoint
API_URL="https://sparkline.fly.dev/api/sparkline/v1/analyze"

echo "1. Test WITHOUT Authorization header (expecting 401):"
RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$API_URL" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test security check", "platform": "linkedin"}')
echo "   Response code: $RESPONSE"

if [ "$RESPONSE" = "200" ]; then
  echo "   ⚠️  SECURITY ISSUE: Endpoint returned 200 without auth!"
elif [ "$RESPONSE" = "401" ]; then
  echo "   ✅ Good: Endpoint requires authentication"
else
  echo "   Response code: $RESPONSE"
fi

echo ""
echo "2. Test with INVALID Authorization header (expecting 401):"
RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$API_URL" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ***REMOVED***" \
  -d '{"content": "Test security check", "platform": "linkedin"}')
echo "   Response code: $RESPONSE"

echo ""
echo "3. Full response body without auth:"
curl -s -X POST "$API_URL" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test security check", "platform": "linkedin"}' | jq . || true

echo ""
echo "=== Authentication Test Complete ==="
