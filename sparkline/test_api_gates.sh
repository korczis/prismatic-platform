#!/bin/bash

echo "🔍 BRAVO SQUAD: Testing Decision Gates via API"
echo "============================================="

# Make API request with instrumentation enabled
response=$(curl -s -X POST http://localhost:4000/api/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Amazing viral content about technology trends",
    "platform": "twitter",
    "input_metadata": {
      "follower_count": 5000
    }
  }')

# Check if we got a response
if [ -z "$response" ]; then
  echo "❌ No response from server - is it running?"
  exit 1
fi

# Extract key fields using jq
echo "$response" | jq '{
  decision_gates_available: .platform_intelligence.decision_gates_available,
  platform_gates_mode: .platform_intelligence.platform_gates_mode,
  best_platform: .platform_intelligence.decision_gates_summary.best_platform,
  has_gates: (.platform_intelligence.decision_gates | length > 0)
}'

echo ""
echo "Full decision_gates_summary:"
echo "$response" | jq '.platform_intelligence.decision_gates_summary'
