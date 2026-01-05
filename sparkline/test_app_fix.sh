#!/bin/bash

echo "Testing Sparkline App Analysis Fix"
echo "==================================="
echo ""

# First, get the app page to extract CSRF token
echo "Fetching CSRF token..."
APP_PAGE=$(curl -s http://localhost:4000/app \
  -c cookies.txt)

# Extract CSRF token
CSRF_TOKEN=$(echo "$APP_PAGE" | grep -o 'name="_csrf_token" value="[^"]*"' | sed 's/.*value="\([^"]*\)".*/\1/')

if [ -z "$CSRF_TOKEN" ]; then
  echo "❌ Could not extract CSRF token"
  echo "Trying to find any form on the page..."
  echo "$APP_PAGE" | grep -i "form" | head -5
  exit 1
fi

echo "✅ Got CSRF token: ${CSRF_TOKEN:0:20}..."
echo ""

# Test 1: Text-only analysis
echo "Test 1: Submitting text-only analysis..."
RESPONSE=$(curl -s -X POST http://localhost:4000/app/analyze \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "_csrf_token=${CSRF_TOKEN}&content=This%20is%20a%20test%20post%20about%20AI%20and%20technology%20revolution&platform=x" \
  -L \
  -b cookies.txt \
  -c cookies.txt \
  -w "\nHTTP_STATUS:%{http_code}")

HTTP_STATUS=$(echo "$RESPONSE" | grep "HTTP_STATUS:" | cut -d: -f2)
echo "HTTP Status: $HTTP_STATUS"

if [ "$HTTP_STATUS" = "200" ]; then
  echo "✅ Request successful!"

  # Check if we were redirected to /app and results are displayed
  if echo "$RESPONSE" | grep -q "Analysis Result"; then
    echo "✅ Analysis results are displayed!"
    echo ""
    echo "Extracting results:"
    echo "$RESPONSE" | grep -A10 "Analysis Result" | head -15
  else
    echo "⚠️ Page loaded but no analysis results visible"
    echo ""
    echo "Checking page content:"
    echo "$RESPONSE" | grep -E "(verdict|confidence|viral|analysis)" -i | head -10
  fi
else
  echo "❌ Request failed with status $HTTP_STATUS"
  echo "Response preview:"
  echo "$RESPONSE" | head -20
fi

echo ""
echo "Test complete!"
echo ""
echo "To manually test:"
echo "1. Open http://localhost:4000/app in your browser"
echo "2. Enter some text content"
echo "3. Click 'Analyze Content'"
echo "4. Results should appear immediately after redirect"

# Clean up
rm -f cookies.txt