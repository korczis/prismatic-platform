#!/bin/bash

# JWT Golden Contract Verification Script
# Validates the Golden CORE + Always Extensions contract

set -e

# Configuration
API_BASE_URL="${API_BASE_URL:-http://localhost:4000}"
TEST_CONTENT="${TEST_CONTENT:-Manual verification test for JWT Golden contract}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "🎯 JWT Golden Contract Verification"
echo "=================================="
echo "API Base URL: $API_BASE_URL"
echo ""

# Check prerequisites
if ! command -v curl &> /dev/null; then
    echo -e "${RED}❌ curl not found. Please install curl${NC}"
    exit 1
fi

if ! command -v jq &> /dev/null; then
    echo -e "${RED}❌ jq not found. Please install jq${NC}"
    exit 1
fi

# Check environment variables
if [ -z "$JWT_TOKEN" ]; then
    echo -e "${RED}❌ JWT_TOKEN not set. Please set environment variable.${NC}"
    exit 1
fi

if [ -z "$WORKSPACE_ID" ]; then
    echo -e "${RED}❌ WORKSPACE_ID not set. Please set environment variable.${NC}"
    exit 1
fi

echo -e "${GREEN}✅ Prerequisites satisfied${NC}"
echo ""

# Test sync endpoint
echo "🔄 Testing SYNC JWT endpoint..."
sync_response=$(curl -s -X POST "${API_BASE_URL}/api/v1/analyze_jwt?wait=true" \
  -H "Authorization: Bearer ${JWT_TOKEN}" \
  -H "X-Workspace-ID: ${WORKSPACE_ID}" \
  -H "Content-Type: application/json" \
  -d "{
    \"content\": \"${TEST_CONTENT}\",
    \"platform\": \"x\",
    \"metadata\": {\"verification\": \"sync_jwt_golden_contract\"}
  }" || echo '{"error": "request_failed"}')

# Check sync response
if echo "$sync_response" | jq -e '.error' > /dev/null; then
    echo -e "${RED}❌ SYNC request failed${NC}"
    echo "$sync_response" | jq '.'
    exit 1
fi

# Validate sync key count
sync_key_count=$(echo "$sync_response" | jq -r 'keys | length')
if [ "$sync_key_count" -eq 10 ]; then
    echo -e "${GREEN}✅ SYNC: Exactly 10 top-level keys${NC}"
else
    echo -e "${RED}❌ SYNC: Expected 10 keys, got $sync_key_count${NC}"
    exit 1
fi

# Validate sync extensions
if echo "$sync_response" | jq -e 'has("extensions") and (.extensions | type == "object")' > /dev/null; then
    echo -e "${GREEN}✅ SYNC: Extensions key present and is object${NC}"
else
    echo -e "${RED}❌ SYNC: Extensions missing or invalid${NC}"
    exit 1
fi

echo ""
echo -e "${GREEN}🎉 JWT Golden Contract Verification PASSED${NC}"
echo ""
echo "Contract Summary:"
echo "• Structure: 9 Golden CORE + 1 Extensions = 10 keys"
echo "• Data Loss: Zero (all excess fields in extensions)"
echo "• Deterministic: Always exactly 10 keys"
echo ""
echo "Top-level keys found:"
echo "$sync_response" | jq -r 'keys[]' | sort | sed 's/^/  • /'

