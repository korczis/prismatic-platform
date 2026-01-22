#!/bin/bash
# Test production email whitelist functionality

BASE_URL="https://sparkline.fly.dev"
API_KEY="${SPARKLINE_TEST_API_KEY:-sk_test_xxxxx}"

echo "=== Testing Production Email Whitelist ==="
echo "Base URL: $BASE_URL"
echo ""

# Test 1: Register with @futuretics.com (should send email)
echo "1. Testing registration with @futuretics.com (whitelisted)..."
response=$(curl -s -X POST "$BASE_URL/api/v1/auth/register" \
  -H "Content-Type: application/json" \
  -d '{
    "user": {
      "email": "test_'$(date +%s)'@futuretics.com",
      "password": "TestPass123!",
      "password_confirmation": "TestPass123!"
    }
  }')

if echo "$response" | grep -q "error"; then
  echo "   ❌ Registration failed: $response"
else
  echo "   ✅ Registration succeeded (email should be sent)"
fi

echo ""

# Test 2: Register with @gmail.com (should NOT send email)
echo "2. Testing registration with @gmail.com (not whitelisted)..."
response=$(curl -s -X POST "$BASE_URL/api/v1/auth/register" \
  -H "Content-Type: application/json" \
  -d '{
    "user": {
      "email": "test_'$(date +%s)'@gmail.com",
      "password": "TestPass123!",
      "password_confirmation": "TestPass123!"
    }
  }')

if echo "$response" | grep -q "error"; then
  echo "   ❌ Registration failed: $response"
else
  echo "   ✅ Registration succeeded (email should be blocked)"
fi

echo ""

# Test 3: Password reset with @futuretics.com (should send email)
echo "3. Testing password reset with @futuretics.com (whitelisted)..."
response=$(curl -s -X POST "$BASE_URL/api/v1/auth/forgot_password" \
  -H "Content-Type: application/json" \
  -d '{
    "email": "existing@futuretics.com"
  }')

echo "   Response: $response"

echo ""
echo "=== Production Email Test Complete ==="
echo ""
echo "Check production logs for email delivery status:"
echo "fly logs --app sparkline | grep -E 'Email|Staging'"