#!/bin/bash

# Get JWT token from staging
API_URL="https://sparkline-staging.fly.dev"
EMAIL="test@example.com"
PASSWORD="password123"

echo "Getting JWT token from staging..."

# Login to get JWT
RESPONSE=$(curl -s -X POST "$API_URL/api/v1/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")

TOKEN=$(echo "$RESPONSE" | jq -r '.data.token')

if [ "$TOKEN" != "null" ] && [ -n "$TOKEN" ]; then
  echo "Got token: $TOKEN"
  echo "$TOKEN" > jwt_token.txt
else
  echo "Failed to get token. Response:"
  echo "$RESPONSE" | jq .
fi
