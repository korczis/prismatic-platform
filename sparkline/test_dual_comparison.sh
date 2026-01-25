#!/bin/bash

# STAGING TEST: vNext dual_comparison JSON contract fixes

API_URL="https://sparkline-staging.fly.dev/api/v1/analyze_jwt_dual"
API_KEY="***REMOVED***"

# Test dual comparison
echo "Testing dual comparison endpoint..."
RESPONSE=$(curl -s -X POST "$API_URL" \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "post_a": {
      "content": "Just launched my new AI startup! 🚀 We are building the future of social media analytics with machine learning. #startup #AI #innovation",
      "platform": "x"
    },
    "post_b": {
      "content": "Check out my new blog post about productivity tips. Link in bio.",
      "platform": "x"
    }
  }')

echo "$RESPONSE" > dual_response.json

# Test A: Check top-level engine_version
echo "TEST A: Top-level meta.engine_version"
TOP_ENGINE=$(echo "$RESPONSE" | jq -r '.meta.engine_version')
if [ "$TOP_ENGINE" = "1.6.1" ]; then
  echo "✅ PASS: Top-level engine_version = 1.6.1"
else
  echo "❌ FAIL: Top-level engine_version = $TOP_ENGINE (expected 1.6.1)"
fi

# Test B: Check post_a engine_version
echo -e "\nTEST B: post_a.data.result.meta.engine_version"
POST_A_ENGINE=$(echo "$RESPONSE" | jq -r '.post_a.data.result.meta.engine_version')
if [ "$POST_A_ENGINE" = "1.6.1" ]; then
  echo "✅ PASS: post_a engine_version = 1.6.1"
else
  echo "❌ FAIL: post_a engine_version = $POST_A_ENGINE (expected 1.6.1)"
fi

# Test C: Check post_b engine_version
echo -e "\nTEST C: post_b.data.result.meta.engine_version"
POST_B_ENGINE=$(echo "$RESPONSE" | jq -r '.post_b.data.result.meta.engine_version')
if [ "$POST_B_ENGINE" = "1.6.1" ]; then
  echo "✅ PASS: post_b engine_version = 1.6.1"
else
  echo "❌ FAIL: post_b engine_version = $POST_B_ENGINE (expected 1.6.1)"
fi

# Test D: Check for counterfactuals items
echo -e "\nTEST D: Counterfactuals population"
POST_A_ITEMS_COUNT=$(echo "$RESPONSE" | jq '.post_a.data.result.extensions.counterfactuals.items | length')
if [ "$POST_A_ITEMS_COUNT" -gt 0 ] || [ "$POST_A_ITEMS_COUNT" = "null" ]; then
  if [ "$POST_A_ITEMS_COUNT" = "null" ]; then
    echo "✅ PASS: Counterfactuals items field absent (acceptable)"
  else
    echo "✅ PASS: Counterfactuals items populated (count: $POST_A_ITEMS_COUNT)"
  fi
else
  echo "❌ FAIL: Empty items array when stratified has content"
fi

# Test E: Check build_sha is not null
echo -e "\nTEST E: Build metadata"
POST_A_BUILD_SHA=$(echo "$RESPONSE" | jq -r '.post_a.data.result.meta.build_sha')
if [ "$POST_A_BUILD_SHA" != "null" ] && [ -n "$POST_A_BUILD_SHA" ]; then
  echo "✅ PASS: build_sha is not null: $POST_A_BUILD_SHA"
else
  echo "❌ FAIL: build_sha is null"
fi

# Test F: Check processing_time_ms is integer
echo -e "\nTEST F: Processing time type"
PROCESSING_TIME=$(echo "$RESPONSE" | jq '.meta.processing_time_ms')
if [[ "$PROCESSING_TIME" =~ ^[0-9]+$ ]]; then
  echo "✅ PASS: processing_time_ms is integer: $PROCESSING_TIME"
else
  echo "❌ FAIL: processing_time_ms is not integer: $PROCESSING_TIME"
fi

# Test G: Check dual_features
echo -e "\nTEST G: Dual features"
DUAL_FEATURES=$(echo "$RESPONSE" | jq -r '.meta.dual_features[]' | tr '\n' ' ')
if [[ "$DUAL_FEATURES" == *"contract_compliant"* ]]; then
  echo "✅ PASS: dual_features includes contract_compliant"
else
  echo "❌ FAIL: dual_features missing contract_compliant"
fi

echo -e "\n--- SUMMARY ---"
echo "Full response saved to: dual_response.json"
echo "Response size: $(stat -f%z dual_response.json 2>/dev/null || stat -c%s dual_response.json) bytes"
