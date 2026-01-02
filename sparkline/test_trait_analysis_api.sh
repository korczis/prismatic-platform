#!/bin/bash

echo "=== Testing Trait Analysis in API Endpoints ==="
echo ""

BASE_URL="http://localhost:4000"

# Test 1: Public Sparkline Analyze Endpoint
echo "1. Testing POST /api/sparkline/v1/analyze for analysis_traits field"
echo "Request payload:"
echo '{"content": "This is an exciting breakthrough in AI technology that will revolutionize how we work!", "platform": "linkedin", "target_audience": "professionals", "content_goal": "engagement"}'
echo ""

RESPONSE1=$(curl -s -X POST "${BASE_URL}/api/sparkline/v1/analyze" \
  -H "Content-Type: application/json" \
  -d '{"content": "This is an exciting breakthrough in AI technology that will revolutionize how we work!", "platform": "linkedin", "target_audience": "professionals", "content_goal": "engagement"}')

echo "Response status: $?"
echo "Checking for analysis_traits field in response..."

# Check if analysis_traits exists
if echo "$RESPONSE1" | jq -e '.data.analysis_traits' > /dev/null 2>&1; then
  echo "✅ analysis_traits field found!"
  echo "Analysis traits structure:"
  echo "$RESPONSE1" | jq '.data.analysis_traits'
else
  echo "❌ analysis_traits field not found"
  echo "Response structure:"
  echo "$RESPONSE1" | jq '.data | keys'
  echo ""
  echo "Full response:"
  echo "$RESPONSE1" | jq '.'
fi

echo ""
echo "========================================="
echo ""

# Test 2: Check OpenAPI endpoint for schemas
echo "2. Testing OpenAPI spec generation"
echo "Checking if AnalysisTraits schema is included in OpenAPI spec..."
echo ""

OPENAPI_RESPONSE=$(curl -s "${BASE_URL}/api/openapi")

if echo "$OPENAPI_RESPONSE" | jq -e '.components.schemas.AnalysisTraits' > /dev/null 2>&1; then
  echo "✅ AnalysisTraits schema found in OpenAPI!"
  echo "Schema properties:"
  echo "$OPENAPI_RESPONSE" | jq '.components.schemas.AnalysisTraits.properties | keys'
else
  echo "❌ AnalysisTraits schema not found in OpenAPI"
  echo "Available schemas:"
  echo "$OPENAPI_RESPONSE" | jq '.components.schemas | keys'
fi

echo ""
echo "========================================="
echo ""
echo "Test completed!"