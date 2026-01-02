#!/bin/bash

echo "Testing Swagger UI API endpoint fix..."
echo

echo "1. Checking OpenAPI spec structure:"
curl -s http://localhost:4000/api/openapi | jq '.paths["/api/sparkline/v1/analyze"].post | {
  summary: .summary,
  hasRequestBody: (.requestBody != null),
  requestBodySchema: .requestBody.content["application/json"].schema,
  response200Schema: .responses["200"].content["application/json"].schema
}'

echo
echo "2. Checking if schema references are valid:"
curl -s http://localhost:4000/api/openapi | jq '.components.schemas | keys' | grep -E "SparklineAnalyzeRequest|SparklineAnalyzeResponse"

echo
echo "3. Testing the actual API endpoint:"
curl -X POST http://localhost:4000/api/sparkline/v1/analyze \
  -H "Content-Type: application/json" \
  -d '{
    "content": "Testing Swagger UI fix. This is a test post about AI and machine learning.",
    "platform": "x"
  }' | jq '.analysis.decision'

echo
echo "4. Validating OpenAPI spec format:"
# Check if all requestBody schemas are proper references
curl -s http://localhost:4000/api/openapi | jq '
  .paths | to_entries | map(
    select(.value.post.requestBody.content["application/json"].schema | type == "object" and has("$ref"))
    | .key
  ) | if length > 0 then "✅ Found \(length) endpoints with proper schema references" else "❌ No proper schema references found" end
'

echo
echo "Test complete!"