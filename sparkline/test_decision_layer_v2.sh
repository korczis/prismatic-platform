#!/bin/bash

# Test script for Decision Layer V2 header activation
# Usage: ./test_decision_layer_v2.sh "Test message"

set -e

CONTENT="${1:-Test WITH header - Decision Layer V2 activation}"
STAGING_URL="https://api.viral.expert"
LOGIN_FILE="/tmp/sparkline_login.json"

echo "🧪 Testing Decision Layer V2 activation with X-Decision-Layer: v2 header"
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

# Make the analyze_jwt request WITH X-Decision-Layer: v2 header
echo "🚀 Making analyze_jwt request with Decision Layer V2 header..."
curl -s -X POST "$STAGING_URL/api/v1/analyze_jwt" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -H "X-Decision-Layer: v2" \
  -d '{
    "content": "'"$CONTENT"'",
    "platform": "linkedin",
    "wait": true
  }' | jq '.'

# Cleanup
rm -f "$LOGIN_FILE"

echo
echo "🏁 Test completed"