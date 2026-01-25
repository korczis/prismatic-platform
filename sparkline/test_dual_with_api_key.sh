#!/bin/bash

# Use a known staging API key or test with the analyze endpoint first
API_URL="https://sparkline-staging.fly.dev"

# First test if the basic analyze endpoint works
echo "Testing basic analyze endpoint..."
BASIC_RESPONSE=$(curl -s -X POST "$API_URL/api/v1/analyze" \
  -H "Content-Type: application/json" \
  -H "X-Api-Key: test_key_staging" \
  -d '{
    "content": "Test post for staging",
    "platform": "x"
  }')

echo "Basic response:"
echo "$BASIC_RESPONSE" | jq -r '.error.message // "Success"'

# Try the public endpoint without auth
echo -e "\nTrying public analyze without auth..."
PUBLIC_RESPONSE=$(curl -s -X POST "$API_URL/api/v1/analyze" \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Test post for staging environment",
    "platform": "x"
  }')

echo "$PUBLIC_RESPONSE" | jq '.data.id // .error'
