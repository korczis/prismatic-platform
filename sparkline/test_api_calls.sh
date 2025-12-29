#!/bin/bash

# API Testing script for Sparkline backend (with dev bypass)

BASE_URL="http://localhost:4000"

echo "🧪 Testing Sparkline API (dev bypass mode)"
echo "==========================================="
echo ""

# Test 1: Health check
echo "1️⃣ Testing health endpoint..."
curl -s "${BASE_URL}/health" | jq '.' || echo "Failed"
echo ""

# Test 2: Analysis endpoint with POST
echo "2️⃣ Testing analysis endpoint (POST /api/v1/analyze)..."
RESPONSE=$(curl -s -X POST "${BASE_URL}/api/v1/analyze" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "This is a test post about artificial intelligence and machine learning trends in 2024. The technology is advancing rapidly!",
    "mode": "pro",
    "platform": "twitter",
    "metadata": {
      "source": "test_script",
      "timestamp": "'"$(date -u +"%Y-%m-%dT%H:%M:%SZ")"'"
    }
  }')

echo "$RESPONSE" | jq '.' || echo "$RESPONSE"
echo ""

# Extract analysis ID if available
ANALYSIS_ID=$(echo "$RESPONSE" | jq -r '.data.id' 2>/dev/null)

if [ "$ANALYSIS_ID" != "null" ] && [ -n "$ANALYSIS_ID" ]; then
  echo "✅ Analysis created with ID: $ANALYSIS_ID"
  echo ""

  # Test 3: Get analysis by ID
  echo "3️⃣ Testing GET analysis by ID..."
  sleep 2  # Give it a moment to process
  curl -s "${BASE_URL}/api/v1/analyses/${ANALYSIS_ID}" | jq '.' || echo "Failed"
  echo ""
fi

# Test 4: List analyses
echo "4️⃣ Testing list analyses endpoint..."
curl -s "${BASE_URL}/api/v1/analyses?page=1&per_page=5" | jq '.' || echo "Failed"
echo ""

# Test 5: Stats endpoint
echo "5️⃣ Testing stats endpoint..."
curl -s "${BASE_URL}/api/v1/analyses/stats" | jq '.' || echo "Failed"
echo ""

echo "🎉 Testing complete!"
echo ""
echo "Note: If you see authentication errors, make sure the server was started with:"
echo "  SPARKLINE_DEV_BYPASS_AUTH=true mix phx.server"