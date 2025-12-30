#!/bin/bash

echo "Testing Sparkline CORE API..."

# Test payload
PAYLOAD='{
  "content": "Just launched our new AI-powered analytics platform! 🚀 Early bird discount for the first 100 users. Join the revolution! #AI #StartUp #Innovation",
  "platform": "linkedin"
}'

# Make the API call
curl -X POST http://localhost:4000/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d "$PAYLOAD" \
  2>/dev/null | jq '.'
