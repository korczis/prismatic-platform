#!/bin/bash

echo "=== Testing Billing Subscription Endpoint ==="

# Step 1: Login and get token
echo -e "\n1. Logging in..."
LOGIN_RESPONSE=$(curl -s -X POST http://localhost:4002/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{
    "email": "existing@example.com",
    "password": "Password123!"
  }')

echo "Login Response: $LOGIN_RESPONSE"

# Extract token
TOKEN=$(echo $LOGIN_RESPONSE | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)

if [ -z "$TOKEN" ]; then
  echo "Error: Failed to get token from login response"
  exit 1
fi

echo "Token obtained: ${TOKEN:0:20}..."

# Step 2: Call subscription endpoint
echo -e "\n2. Getting subscription..."
SUBSCRIPTION_RESPONSE=$(curl -s -X GET http://localhost:4002/api/v1/billing/subscription \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json")

echo "Subscription Response: $SUBSCRIPTION_RESPONSE"

# Pretty print if jq is available
if command -v jq &> /dev/null; then
  echo -e "\n=== Pretty-printed Response ==="
  echo $SUBSCRIPTION_RESPONSE | jq '.'
fi

echo -e "\n=== Test Complete ==="