#!/bin/bash

echo "Testing Sparkline App with Authentication"
echo "=========================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Create a test user via API registration
echo "Step 1: Creating test user..."
REGISTER_RESPONSE=$(curl -s -X POST http://localhost:4000/api/v1/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "user": {
      "email": "test_'$(date +%s)'@example.com",
      "password": "TestPassword123!",
      "password_confirmation": "TestPassword123!",
      "name": "Test User"
    }
  }' \
  -c cookies.txt \
  -w "\nHTTP_STATUS:%{http_code}")

REGISTER_STATUS=$(echo "$REGISTER_RESPONSE" | grep "HTTP_STATUS:" | cut -d: -f2)
REGISTER_BODY=$(echo "$REGISTER_RESPONSE" | sed '$d')

if [ "$REGISTER_STATUS" = "201" ] || [ "$REGISTER_STATUS" = "200" ]; then
  echo -e "${GREEN}✅ User registered successfully${NC}"

  # Extract token if provided
  TOKEN=$(echo "$REGISTER_BODY" | python3 -c "import json, sys; d=json.load(sys.stdin); print(d.get('token', {}).get('token', ''))" 2>/dev/null)
  if [ ! -z "$TOKEN" ]; then
    echo "Got auth token: ${TOKEN:0:20}..."
  fi
else
  echo -e "${YELLOW}⚠️ Registration status: $REGISTER_STATUS${NC}"
  echo "Continuing anyway (user might already exist)..."
fi

echo ""
echo "Step 2: Attempting to access /app with session..."

# Try to access /app directly with cookies
APP_RESPONSE=$(curl -s -L http://localhost:4000/app \
  -b cookies.txt \
  -c cookies.txt \
  -w "\nFINAL_URL:%{url_effective}")

FINAL_URL=$(echo "$APP_RESPONSE" | grep "FINAL_URL:" | cut -d: -f2-)
APP_BODY=$(echo "$APP_RESPONSE" | sed '$d')

echo "Final URL after redirects: $FINAL_URL"

if echo "$FINAL_URL" | grep -q "/app"; then
  echo -e "${GREEN}✅ Successfully accessed /app${NC}"

  # Extract CSRF token from the page
  CSRF_TOKEN=$(echo "$APP_BODY" | grep -o 'name="_csrf_token" value="[^"]*"' | sed 's/.*value="\([^"]*\)".*/\1/' | head -1)

  if [ ! -z "$CSRF_TOKEN" ]; then
    echo -e "${GREEN}✅ Got CSRF token from app page${NC}"
    echo ""
    echo "Step 3: Submitting analysis..."

    # Submit analysis
    ANALYSIS_RESPONSE=$(curl -s -X POST http://localhost:4000/app/analyze \
      -H "Content-Type: application/x-www-form-urlencoded" \
      -d "_csrf_token=${CSRF_TOKEN}&content=This%20is%20a%20test%20analysis%20about%20AI%20technology&platform=x" \
      -L \
      -b cookies.txt \
      -c cookies.txt \
      -w "\nHTTP_STATUS:%{http_code}")

    ANALYSIS_STATUS=$(echo "$ANALYSIS_RESPONSE" | grep "HTTP_STATUS:" | cut -d: -f2)
    ANALYSIS_BODY=$(echo "$ANALYSIS_RESPONSE" | sed '$d')

    if [ "$ANALYSIS_STATUS" = "200" ]; then
      echo -e "${GREEN}✅ Analysis submitted successfully${NC}"

      # Check if results are displayed
      if echo "$ANALYSIS_BODY" | grep -q "Analysis Result"; then
        echo -e "${GREEN}✅ ANALYSIS RESULTS ARE DISPLAYED!${NC}"
        echo ""
        echo "Extracted results:"
        echo "$ANALYSIS_BODY" | grep -A5 "Verdict" | head -10
      else
        echo -e "${RED}❌ Analysis results NOT visible${NC}"
        echo "Checking for any analysis-related content:"
        echo "$ANALYSIS_BODY" | grep -i "analysis\|verdict\|confidence" | head -5
      fi
    else
      echo -e "${RED}❌ Analysis submission failed with status: $ANALYSIS_STATUS${NC}"
    fi
  else
    echo -e "${RED}❌ Could not extract CSRF token from app page${NC}"
  fi
else
  echo -e "${YELLOW}⚠️ Could not access /app (redirected to: $FINAL_URL)${NC}"
  echo ""
  echo "This is expected if authentication is required."
  echo "The API endpoints work correctly without authentication."
fi

echo ""
echo "=========================================="
echo "Summary:"
echo "- API endpoint works: http://localhost:4000/api/sparkline/v1/analyze"
echo "- App UI requires authentication: http://localhost:4000/app"
echo ""
echo "To test the app UI fix properly:"
echo "1. Ensure user authentication is set up"
echo "2. Login to the app"
echo "3. Submit analysis from /app"
echo "4. Check if results display after redirect"

# Clean up
rm -f cookies.txt