#!/bin/bash
# Test registration endpoint for production deployment

# Configuration
API_URL=${API_URL:-"https://sparkline.fly.dev"}
TIMESTAMP=$(date +%s%N)

echo "🚀 Testing Registration at: $API_URL"
echo "================================================"

# Test 1: Nested format (current documented format)
echo -e "\n📝 Test 1: Nested format (documented)"
curl -X POST "$API_URL/api/v1/auth/register" \
  -H "Content-Type: application/json" \
  -d "{
    \"user\": {
      \"email\": \"test-nested-${TIMESTAMP}@example.com\",
      \"password\": \"SecurePass123!\"
    }
  }" \
  -w "\nHTTP Status: %{http_code}\n" \
  2>/dev/null | jq . || echo "Response parsing failed"

# Test 2: Flat format (Lovable frontend format)
echo -e "\n📝 Test 2: Flat format (Lovable compatibility)"
curl -X POST "$API_URL/api/v1/auth/register" \
  -H "Content-Type: application/json" \
  -d "{
    \"email\": \"test-flat-${TIMESTAMP}@example.com\",
    \"password\": \"SecurePass123!\"
  }" \
  -w "\nHTTP Status: %{http_code}\n" \
  2>/dev/null | jq . || echo "Response parsing failed"

# Test 3: Check if subscription_plan error still occurs
echo -e "\n📝 Test 3: Check for subscription_plan validation error"
curl -X POST "$API_URL/api/v1/auth/register" \
  -H "Content-Type: application/json" \
  -d "{
    \"user\": {
      \"email\": \"test-validation-${TIMESTAMP}@example.com\",
      \"password\": \"SecurePass123!\",
      \"subscription_plan\": \"invalid\"
    }
  }" \
  -w "\nHTTP Status: %{http_code}\n" \
  2>/dev/null | jq . || echo "Response parsing failed"

echo -e "\n✅ Testing complete!"