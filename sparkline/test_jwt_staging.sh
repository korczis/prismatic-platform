#!/bin/bash

# JWT Contract Test Script for Staging
# Tests the analyze endpoint to verify canonical decision values

echo "==================================================="
echo "JWT CONTRACT VERIFICATION TEST - STAGING"
echo "==================================================="
echo ""

# Test endpoint
API_URL="https://api.viral.expert"

# Check health first
echo "1. HEALTH CHECK:"
echo "----------------"
curl -s "${API_URL}/webhooks/health" | jq .
echo ""

# Test analyze endpoint without auth (should return auth error but not 500)
echo "2. TESTING ANALYZE ENDPOINT (No Auth):"
echo "---------------------------------------"
echo "Testing: POST ${API_URL}/api/v1/analyze_jwt"
RESPONSE=$(curl -s -X POST "${API_URL}/api/v1/analyze_jwt" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test content for JWT validation"}' \
  -w "\nHTTP_STATUS:%{http_code}")

HTTP_STATUS=$(echo "$RESPONSE" | grep -o "HTTP_STATUS:[0-9]*" | cut -d: -f2)
BODY=$(echo "$RESPONSE" | sed '/HTTP_STATUS:/d')

echo "HTTP Status: $HTTP_STATUS"

if [ "$HTTP_STATUS" -eq 500 ]; then
  echo "❌ ERROR: Got 500 - Checking for contract violation..."
  echo "$BODY" | jq .

  # Check if it's a JWT Contract Violation
  if echo "$BODY" | grep -q "JWT Contract Violation"; then
    echo ""
    echo "⚠️  JWT CONTRACT VIOLATION DETECTED!"
    echo "This indicates the fix may not be fully deployed."
  fi
else
  echo "✅ Response (Status: $HTTP_STATUS):"
  echo "$BODY" | jq .

  if [ "$HTTP_STATUS" -eq 401 ] || [ "$HTTP_STATUS" -eq 403 ]; then
    echo ""
    echo "✅ GOOD: Auth required as expected (not a contract violation)"
  fi
fi

echo ""
echo "3. CHECKING FOR ENGAGEMENT CONFIDENCE MODULE:"
echo "----------------------------------------------"
echo "Attempting to verify deployment..."

# Try to get deployment info
echo "Fetching deployment status..."
fly status -a sparkline-staging 2>/dev/null | grep -E "Version|Machine" | head -5

echo ""
echo "==================================================="
echo "TEST SUMMARY:"
echo "==================================================="

if [ "$HTTP_STATUS" -eq 500 ]; then
  echo "❌ FAILED: 500 error detected - possible contract violation"
  echo "   The JWT contract fix may not be deployed correctly."
  echo ""
  echo "RECOMMENDED ACTIONS:"
  echo "1. Check deployment logs: fly logs -a sparkline-staging"
  echo "2. Verify Decision.normalize_decision/1 is called"
  echo "3. Ensure EngagementConfidence module is not leaking values"
elif [ "$HTTP_STATUS" -eq 401 ] || [ "$HTTP_STATUS" -eq 403 ]; then
  echo "✅ PASSED: Auth error as expected (no contract violation)"
  echo "   The endpoint is protected and not throwing 500 errors."
  echo ""
  echo "NOTE: Full validation requires a valid staging API key."
  echo "With auth, the response should contain only canonical values:"
  echo "  - 'post'"
  echo "  - 'revise_content'"
  echo "  - 'do_not_post'"
else
  echo "⚠️  UNKNOWN: Unexpected status code $HTTP_STATUS"
  echo "   Manual investigation recommended."
fi

echo ""
echo "==================================================="
echo "To test with authentication, set STAGING_API_KEY and run:"
echo "curl -X POST ${API_URL}/api/v1/analyze_jwt \\"
echo "  -H 'Authorization: Bearer \$STAGING_API_KEY' \\"
echo "  -H 'Content-Type: application/json' \\"
echo "  -d '{\"content\": \"Test content\"}' | jq ."
echo "==================================================="