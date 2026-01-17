#!/bin/bash

# Test staging API interpretation field
echo "Testing Sparkline Staging API interpretation field..."

response=$(curl -s -X POST https://sparkline-staging.fly.dev/api/v1/insights \
  -H "Content-Type: application/json" \
  -d '{
    "api_key": "test_key",
    "content": "Bitcoin reached 100000 for the first time in history.",
    "author": "Test User"
  }')

echo "Full response:"
echo "$response" | jq '.' 2>/dev/null || echo "$response"

echo -e "\nInterpretation field type:"
echo "$response" | jq -r '.data.interpretation | type' 2>/dev/null || echo "Unable to determine type"

echo -e "\nInterpretation field structure:"
echo "$response" | jq '.data.interpretation' 2>/dev/null || echo "Unable to extract interpretation"