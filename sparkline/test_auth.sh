#!/bin/bash
BASE_URL="http://localhost:4002"
EMAIL="test_billing_$(date +%s)@example.com"

echo "=== Testing Authentication Flow ==="
echo "1. Registering user with email: $EMAIL"

# Register
REGISTER_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/auth/register" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$EMAIL\",\"password\":\"TestPassword123!\"}")

echo "Register response: $REGISTER_RESPONSE"

# Login
echo -e "\n2. Logging in..."
LOGIN_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$EMAIL\",\"password\":\"TestPassword123!\"}")

TOKEN=$(echo "$LOGIN_RESPONSE" | jq -r '.access_token')
echo "Login successful. Token: ${TOKEN:0:20}..."

echo -e "\n=== Testing 5 Target Billing Endpoints ==="

# 1. POST /api/v1/billing/checkout
echo -e "\n1. Testing POST /api/v1/billing/checkout"
curl -s -X POST "$BASE_URL/api/v1/billing/checkout" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"plan_id":"professional"}' | jq '.'

# 2. POST /api/v1/billing/portal  
echo -e "\n2. Testing POST /api/v1/billing/portal"
curl -s -X POST "$BASE_URL/api/v1/billing/portal" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"return_url":"http://localhost:4002/dashboard"}' | jq '.'

# 3. GET /api/v1/billing/subscription
echo -e "\n3. Testing GET /api/v1/billing/subscription"
curl -s -X GET "$BASE_URL/api/v1/billing/subscription" \
  -H "Authorization: Bearer $TOKEN" | jq '.'

# 4. GET /api/v1/billing/usage
echo -e "\n4. Testing GET /api/v1/billing/usage"
curl -s -X GET "$BASE_URL/api/v1/billing/usage" \
  -H "Authorization: Bearer $TOKEN" | jq '.'

# 5. GET /api/v1/billing/quota/{event_type}
echo -e "\n5. Testing GET /api/v1/billing/quota/analysis"
curl -s -X GET "$BASE_URL/api/v1/billing/quota/analysis" \
  -H "Authorization: Bearer $TOKEN" | jq '.'

echo -e "\n5b. Testing GET /api/v1/billing/quota/image_analysis"
curl -s -X GET "$BASE_URL/api/v1/billing/quota/image_analysis" \
  -H "Authorization: Bearer $TOKEN" | jq '.'

echo -e "\n5c. Testing GET /api/v1/billing/quota/video_analysis"
curl -s -X GET "$BASE_URL/api/v1/billing/quota/video_analysis" \
  -H "Authorization: Bearer $TOKEN" | jq '.'
