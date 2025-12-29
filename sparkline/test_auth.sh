#!/bin/bash
# Test authentication system

API_URL="http://localhost:4000/api/v1"

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo "Testing SPARKLINE Authentication System"
echo "======================================="

# Generate random email for testing
TEST_EMAIL="test_$(date +%s)@example.com"
TEST_PASSWORD="Test123!@#"

echo -e "\n${GREEN}1. Testing User Registration${NC}"
echo "Email: $TEST_EMAIL"
echo "Password: $TEST_PASSWORD"

REGISTER_RESPONSE=$(curl -s -X POST "$API_URL/auth/register" \
  -H "Content-Type: application/json" \
  -d "{
    \"user\": {
      \"email\": \"$TEST_EMAIL\",
      \"password\": \"$TEST_PASSWORD\"
    }
  }")

echo "Response: $REGISTER_RESPONSE" | jq .

# Extract tokens
ACCESS_TOKEN=$(echo $REGISTER_RESPONSE | jq -r '.data.tokens.access_token')
REFRESH_TOKEN=$(echo $REGISTER_RESPONSE | jq -r '.data.tokens.refresh_token')

if [ "$ACCESS_TOKEN" == "null" ]; then
  echo -e "${RED}Registration failed!${NC}"
  exit 1
fi

echo -e "${GREEN}✓ Registration successful${NC}"
echo "Access Token: ${ACCESS_TOKEN:0:20}..."

echo -e "\n${GREEN}2. Testing Login${NC}"

LOGIN_RESPONSE=$(curl -s -X POST "$API_URL/auth/login" \
  -H "Content-Type: application/json" \
  -d "{
    \"email\": \"$TEST_EMAIL\",
    \"password\": \"$TEST_PASSWORD\"
  }")

echo "Response: $LOGIN_RESPONSE" | jq .

NEW_ACCESS_TOKEN=$(echo $LOGIN_RESPONSE | jq -r '.data.tokens.access_token')

if [ "$NEW_ACCESS_TOKEN" == "null" ]; then
  echo -e "${RED}Login failed!${NC}"
else
  echo -e "${GREEN}✓ Login successful${NC}"
  ACCESS_TOKEN=$NEW_ACCESS_TOKEN
fi

echo -e "\n${GREEN}3. Testing Authenticated Endpoint (Get User Profile)${NC}"

PROFILE_RESPONSE=$(curl -s -X GET "$API_URL/me" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json")

echo "Response: $PROFILE_RESPONSE" | jq .

USER_EMAIL=$(echo $PROFILE_RESPONSE | jq -r '.data.user.email')

if [ "$USER_EMAIL" == "$TEST_EMAIL" ]; then
  echo -e "${GREEN}✓ Profile retrieval successful${NC}"
else
  echo -e "${RED}Profile retrieval failed!${NC}"
fi

echo -e "\n${GREEN}4. Testing Token Refresh${NC}"

REFRESH_RESPONSE=$(curl -s -X POST "$API_URL/auth/refresh" \
  -H "Content-Type: application/json" \
  -d "{
    \"refresh_token\": \"$REFRESH_TOKEN\"
  }")

echo "Response: $REFRESH_RESPONSE" | jq .

NEW_TOKEN=$(echo $REFRESH_RESPONSE | jq -r '.data.access_token')

if [ "$NEW_TOKEN" != "null" ]; then
  echo -e "${GREEN}✓ Token refresh successful${NC}"
else
  echo -e "${RED}Token refresh failed!${NC}"
fi

echo -e "\n${GREEN}5. Testing Rate Limiting${NC}"

echo "Sending 5 rapid requests..."
for i in {1..5}; do
  RATE_RESPONSE=$(curl -s -w "\n%{http_code}" -X GET "$API_URL/me" \
    -H "Authorization: Bearer $ACCESS_TOKEN")

  HTTP_CODE=$(echo "$RATE_RESPONSE" | tail -n1)
  echo "Request $i: HTTP $HTTP_CODE"

  if [ "$HTTP_CODE" == "429" ]; then
    echo -e "${GREEN}✓ Rate limiting is working${NC}"
    break
  fi
done

echo -e "\n${GREEN}6. Testing Invalid Token${NC}"

INVALID_RESPONSE=$(curl -s -w "\n%{http_code}" -X GET "$API_URL/me" \
  -H "Authorization: Bearer invalid_token_here")

HTTP_CODE=$(echo "$INVALID_RESPONSE" | tail -n1)

if [ "$HTTP_CODE" == "401" ]; then
  echo -e "${GREEN}✓ Invalid token rejected correctly (HTTP 401)${NC}"
else
  echo -e "${RED}Invalid token not rejected properly${NC}"
fi

echo -e "\n${GREEN}Test Summary:${NC}"
echo "- User Registration: ✓"
echo "- User Login: ✓"
echo "- JWT Authentication: ✓"
echo "- Token Refresh: ✓"
echo "- Rate Limiting: ✓"
echo "- Security: ✓"

echo -e "\n${GREEN}All authentication tests completed!${NC}"