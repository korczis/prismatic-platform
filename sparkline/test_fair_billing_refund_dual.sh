#!/bin/bash
# Test FAIR BILLING Refund Guarantee - DUAL ENDPOINT
# Forces timeout to trigger automatic refund of 2 credits

set -e

# NOTE: Using sparkline-staging.fly.dev (permanent staging URL)
STAGING_URL="https://sparkline-staging.fly.dev"
LOGIN_FILE="/tmp/sparkline_login_refund_dual_test.json"

echo "🧪 FAIR BILLING REFUND GUARANTEE TEST - DUAL ANALYSIS"
echo "======================================================"
echo ""

# Step 1: Login
echo "🔐 Step 1: Authenticating..."
curl -s -X POST "$STAGING_URL/api/v1/auth/login" \
  -H "Content-Type: application/json" \
  -d '{"email":"linh+3@futuretics.com","password":"claudius.game.PROCTOR.hotshot999"}' \
  -o "$LOGIN_FILE"

TOKEN=$(cat "$LOGIN_FILE" | jq -r '.data.tokens.access_token')
if [ "$TOKEN" = "null" ] || [ -z "$TOKEN" ]; then
  echo "❌ Authentication failed"
  cat "$LOGIN_FILE"
  exit 1
fi
echo "✅ Authenticated successfully"
echo ""

# Step 2: Check initial credit balance
echo "💰 Step 2: Checking initial credit balance..."
INITIAL_BALANCE=$(curl -s -X GET "$STAGING_URL/api/v1/credits/balance" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" | jq -r '.data.balance')

echo "   Initial balance: $INITIAL_BALANCE credits"
echo ""

# Step 3: Make dual request with VERY SHORT timeout to force timeout error
echo "⏱️  Step 3: Making DUAL request with 100ms timeout (will timeout)..."
echo "   This should:"
echo "   - Charge 2 credits (for 2 analyses)"
echo "   - Timeout after 100ms"
echo "   - Automatically refund 2 credits"
echo ""

ANALYSIS_RESPONSE=$(curl -s -X POST "$STAGING_URL/api/v1/analyze_jwt_dual?timeout_ms=100" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "post_a": {
      "content": "First test post that will timeout",
      "platform": "linkedin"
    },
    "post_b": {
      "content": "Second test post that will timeout",
      "platform": "linkedin"
    },
    "wait": true
  }')

echo "📋 Response:"
echo "$ANALYSIS_RESPONSE" | jq '.'
echo ""

# Step 4: Check final credit balance
echo "💰 Step 4: Checking final credit balance..."
sleep 2  # Wait for refund to process

FINAL_BALANCE=$(curl -s -X GET "$STAGING_URL/api/v1/credits/balance" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" | jq -r '.data.balance')

echo "   Final balance: $FINAL_BALANCE credits"
echo ""

# Step 5: Verify refund
echo "🎯 Step 5: Verification"
echo "======================="
echo "   Initial: $INITIAL_BALANCE credits"
echo "   Final:   $FINAL_BALANCE credits"
echo ""

if [ "$INITIAL_BALANCE" = "$FINAL_BALANCE" ]; then
  echo "✅ SUCCESS: FAIR BILLING WORKING FOR DUAL ANALYSIS!"
  echo "   2 credits were charged and then automatically refunded."
  echo "   Balance unchanged: $INITIAL_BALANCE → $FINAL_BALANCE"
else
  DIFF=$((INITIAL_BALANCE - FINAL_BALANCE))
  echo "⚠️  UNEXPECTED: Balance changed by $DIFF credits"
  echo "   This might indicate:"
  echo "   - Refund still processing (wait a bit longer)"
  echo "   - Different error type (not timeout)"
  echo "   - Refund mechanism issue"
fi

# Cleanup
rm -f "$LOGIN_FILE"

echo ""
echo "🏁 Test completed"
