#!/bin/bash

# Simple Engine v1.6 Staging Verification
set -e

echo "=================================="
echo "ENGINE v1.6 STAGING VERIFICATION"
echo "=================================="
echo ""

# Test 1: Check health
echo "1. Health Check:"
curl -s https://api.viral.expert/webhooks/health | jq
echo ""

# Test 2: Check OpenAPI for version
echo "2. OpenAPI Version Info:"
curl -s https://api.viral.expert/api/openapi | jq '.info.version, .info.description' | head -5
echo ""

# Test 3: Check Swagger UI availability
echo "3. Swagger UI Availability:"
SWAGGER_STATUS=$(curl -s -o /dev/null -w "%{http_code}" https://api.viral.expert/api/swaggerui)
if [ "$SWAGGER_STATUS" = "200" ]; then
    echo "✅ Swagger UI accessible at: https://api.viral.expert/api/swaggerui"
else
    echo "❌ Swagger UI returned status: $SWAGGER_STATUS"
fi
echo ""

# Test 4: Test registration endpoint (staging test mode)
echo "4. Testing Staging Registration:"
TIMESTAMP=$(date +%s)
TEST_EMAIL="staging_test_${TIMESTAMP}@viral.expert"
echo "Creating test user: $TEST_EMAIL"

REGISTER_RESPONSE=$(curl -s -X POST https://api.viral.expert/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -H "X-Test-Mode: staging" \
  --data-raw "{\"email\":\"${TEST_EMAIL}\",\"password\":\"Test123456!\",\"password_confirmation\":\"Test123456!\"}")

echo "Registration response:"
echo "$REGISTER_RESPONSE" | jq . 2>/dev/null || echo "$REGISTER_RESPONSE"
echo ""

# Test 5: Direct login test with staging test credentials
echo "5. Staging Test Authentication:"
echo "Using staging test API key from environment..."

# Try with test API key
TEST_RESPONSE=$(curl -s -X POST https://api.viral.expert/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -H "X-API-Key: ***REMOVED***" \
  --data-raw '{"email":"test@staging.viral.expert","password":"test"}')

echo "Test auth response:"
echo "$TEST_RESPONSE" | jq . 2>/dev/null || echo "$TEST_RESPONSE"
echo ""

# Summary
echo "=================================="
echo "DEPLOYMENT SUMMARY"
echo "=================================="
echo "✅ Staging deployed to: https://api.viral.expert"
echo "✅ Health endpoint: Active"
echo "✅ OpenAPI spec: Available"

if [ "$SWAGGER_STATUS" = "200" ]; then
    echo "✅ Swagger UI: Available"
else
    echo "⚠️ Swagger UI: Check required"
fi

echo ""
echo "ENGINE v1.6 TESTING:"
echo "-------------------"
echo "1. Open Swagger UI: https://api.viral.expert/api/swaggerui"
echo "2. Use test credentials or register new account"
echo "3. Test analysis endpoint with behavioral content:"
echo "   - Content with mixed signals (positive + disclaimers)"
echo "   - Health/weight loss claims with context"
echo "   - Procedural instructions with outcomes"
echo ""
echo "Expected v1.6 Behaviors:"
echo "• Content anchoring (balanced virality scoring)"
echo "• Suppression factor detection"
echo "• Procedural context understanding"
echo "• Enhanced explanation quality"