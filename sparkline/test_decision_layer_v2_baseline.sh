#!/bin/bash

# Test script for Decision Layer V2 baseline (NO HEADER)
# Usage: ./test_decision_layer_v2_baseline.sh "Test message"

set -e

CONTENT="${1:-Test WITHOUT header - baseline}"
# NOTE: Using sparkline-staging.fly.dev (permanent staging URL)
# api.viral.expert points to PRODUCTION (sparkline.fly.dev)
STAGING_URL="https://sparkline-staging.fly.dev"
LOGIN_FILE="/tmp/sparkline_login.json"

echo "🧪 Testing Decision Layer V2 BASELINE (NO X-Decision-Layer header)"
echo "📝 Content: $CONTENT"
echo

# Login first to get JWT token
echo "🔐 Authenticating..."
curl -s -X POST "$STAGING_URL/api/v1/auth/login" \
  -H "Content-Type: application/json" \
  -d '{"email":"linh+3@futuretics.com","password":"claudius.game.PROCTOR.hotshot999"}' \
  -o "$LOGIN_FILE"

# Extract token
TOKEN=$(cat "$LOGIN_FILE" | jq -r '.data.tokens.access_token')
if [ "$TOKEN" = "null" ] || [ -z "$TOKEN" ]; then
  echo "❌ Authentication failed"
  cat "$LOGIN_FILE"
  exit 1
fi

echo "✅ Authentication successful"
echo

# Make the analyze_jwt request WITHOUT X-Decision-Layer header
echo "🚀 Making analyze_jwt request WITHOUT Decision Layer V2 header (baseline)..."
curl -s -X POST "$STAGING_URL/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "'"$CONTENT"'",
    "platform": "linkedin",
    "wait": true
  }' | jq '.'

# Cleanup
rm -f "$LOGIN_FILE"

echo
echo "🏁 Baseline test completed"