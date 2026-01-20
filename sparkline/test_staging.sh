#!/bin/bash

# Submit test analysis
response=$(curl -s -X POST "https://prismatic-staging.fly.dev/api/v1/analyses" \
  -H "Authorization: Bearer ***REMOVED***" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test post for contract validation", "platform": "x"}')

# Extract ID
id=$(echo "$response" | jq -r '.id')
echo "Analysis ID: $id"

# Wait for processing
sleep 3

# Fetch result
curl -s -X GET "https://prismatic-staging.fly.dev/api/v1/analyses/$id" \
  -H "Authorization: Bearer ***REMOVED***" \
  | jq '.extensions.counterfactuals.stratified' > staging_test.json

echo "Result saved to staging_test.json"
cat staging_test.json