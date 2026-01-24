#!/bin/bash
# E2E Tests for JWT Extensions Decision Layer
# Testing both text and combined (vision) inputs

echo "🎯 JWT EXTENSIONS DECISION LAYER - E2E VALIDATION"
echo "=================================================="

# NOTE: Using sparkline-staging.fly.dev (permanent staging URL)
# api.viral.expert points to PRODUCTION (sparkline.fly.dev)
STAGING_URL="https://sparkline-staging.fly.dev"
API_KEY="***REMOVED***"

# Test 1: Text-only payload
echo ""
echo "📝 TEST 1: Text-only payload"
echo "----------------------------"
RESPONSE1=$(curl -s -X POST "${STAGING_URL}/api/v1/analyze_jwt" \
  -H "Content-Type: application/json" \
  -H "x-api-key: ${API_KEY}" \
  -d '{
    "description": "Check this viral content about AI breakthrough",
    "type": "tweet",
    "input_type": "text"
  }')

echo "Status: $(echo $RESPONSE1 | jq -r '.status // "No status"')"
echo "Decision: $(echo $RESPONSE1 | jq -r '.analysis.decision // "No decision"')"
echo "Extensions present: $(echo $RESPONSE1 | jq -r 'has("extensions")')"
echo "Decision layer present: $(echo $RESPONSE1 | jq -r '.extensions.decision_layer // "No decision_layer"')"
echo ""
echo "Full extensions:"
echo $RESPONSE1 | jq -r '.extensions // {}'

# Test 2: Combined payload with image
echo ""
echo "🖼️ TEST 2: Combined payload with image"
echo "------------------------------------"
RESPONSE2=$(curl -s -X POST "${STAGING_URL}/api/v1/analyze_jwt" \
  -H "Content-Type: application/json" \
  -H "x-api-key: ${API_KEY}" \
  -d '{
    "description": "AI breakthrough image post",
    "type": "post",
    "input_type": "combined",
    "image_url": "https://example.com/ai-image.jpg"
  }')

echo "Status: $(echo $RESPONSE2 | jq -r '.status // "No status"')"
echo "Decision: $(echo $RESPONSE2 | jq -r '.analysis.decision // "No decision"')"
echo "Extensions present: $(echo $RESPONSE2 | jq -r 'has("extensions")')"
echo "Decision layer present: $(echo $RESPONSE2 | jq -r '.extensions.decision_layer // "No decision_layer"')"
echo ""
echo "Full extensions:"
echo $RESPONSE2 | jq -r '.extensions // {}'

# Test 3: Polarizing content
echo ""
echo "⚡ TEST 3: Polarizing one-liner"
echo "-----------------------------"
RESPONSE3=$(curl -s -X POST "${STAGING_URL}/api/v1/analyze_jwt" \
  -H "Content-Type: application/json" \
  -H "x-api-key: ${API_KEY}" \
  -d '{
    "description": "BREAKING: AI achieves consciousness",
    "type": "tweet",
    "input_type": "text"
  }')

echo "Status: $(echo $RESPONSE3 | jq -r '.status // "No status"')"
echo "Decision: $(echo $RESPONSE3 | jq -r '.analysis.decision // "No decision"')"
echo "Extensions present: $(echo $RESPONSE3 | jq -r 'has("extensions")')"
echo "Decision layer present: $(echo $RESPONSE3 | jq -r '.extensions.decision_layer // "No decision_layer"')"
echo ""
echo "Full extensions:"
echo $RESPONSE3 | jq -r '.extensions // {}'

# Test 4: Health check
echo ""
echo "🏥 TEST 4: Health check"
echo "---------------------"
HEALTH=$(curl -s "${STAGING_URL}/webhooks/health")
echo "Health: $HEALTH"

echo ""
echo "🎯 SUMMARY"
echo "=========="
echo "All tests completed. Check above for extensions.decision_layer presence."