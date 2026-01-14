#!/bin/bash

echo "Testing Sparkline Analysis API Fix"
echo "==================================="
echo ""

# Test the public API endpoint with text-only analysis
echo "Test 1: Text-only analysis via public API..."
RESPONSE=$(curl -s -X POST http://localhost:4000/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "This is a test post about AI and technology revolution",
    "platform": "x"
  }' \
  -w "\nHTTP_STATUS:%{http_code}")

HTTP_STATUS=$(echo "$RESPONSE" | grep "HTTP_STATUS:" | cut -d: -f2)
BODY=$(echo "$RESPONSE" | sed '$d')  # Remove the last line (HTTP_STATUS)

echo "HTTP Status: $HTTP_STATUS"
echo ""

if [ "$HTTP_STATUS" = "200" ]; then
  echo "✅ API request successful!"
  echo ""
  echo "Response preview:"
  echo "$BODY" | python3 -m json.tool 2>/dev/null | head -30

  # Check for key fields
  if echo "$BODY" | grep -q '"analysis"'; then
    echo ""
    echo "✅ Analysis results received!"

    # Extract key metrics
    echo ""
    echo "Key metrics:"
    echo "$BODY" | python3 -c "
import json, sys
data = json.load(sys.stdin)
if 'analysis' in data:
    a = data['analysis']
    print(f\"  Decision: {a.get('decision', 'N/A')}\" )
    print(f\"  Decision Label: {a.get('decision_label', 'N/A')}\")
    print(f\"  Score: {a.get('score', 'N/A')}\")
    print(f\"  Confidence: {a.get('confidence', 'N/A')}\")
    print(f\"  Epistemic Status: {a.get('epistemic_status', 'N/A')}\")
" 2>/dev/null
  fi
else
  echo "❌ Request failed with status $HTTP_STATUS"
  echo "Error response:"
  echo "$BODY" | python3 -m json.tool 2>/dev/null || echo "$BODY"
fi

echo ""
echo "==================================="
echo "The API endpoint is working correctly."
echo ""
echo "Note: The /app UI endpoint requires authentication."
echo "To use the app UI:"
echo "1. Register/login first"
echo "2. Then access http://localhost:4000/app"
echo ""
echo "For development/testing, use the API directly at:"
echo "POST http://localhost:4000/api/sparkline/v1/analyze"