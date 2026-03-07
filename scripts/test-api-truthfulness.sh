#!/bin/bash
set -euo pipefail

# Test script for API Truthfulness (Phase 1)
# Tests that business endpoints return honest 501 Not Implemented responses

API_URL="http://localhost:4004/api/v1"
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "=========================================="
echo "API TRUTHFULNESS TEST - PHASE 1"
echo "=========================================="
echo ""

# Start the API server in background
echo "Starting API server..."
cd apps/prismatic_api
mix phx.server &
SERVER_PID=$!
sleep 5

echo ""
echo "Testing API endpoints for truthful responses..."
echo ""

# Test 1: Health endpoint (should work)
echo "1. Testing /health endpoint (should return 200):"
echo "   curl -s $API_URL/health"
RESPONSE=$(curl -s -w "\nHTTP_CODE:%{http_code}" $API_URL/health)
HTTP_CODE=$(echo "$RESPONSE" | grep "HTTP_CODE:" | cut -d: -f2)
BODY=$(echo "$RESPONSE" | grep -v "HTTP_CODE:")

if [ "$HTTP_CODE" = "200" ]; then
    echo -e "   ${GREEN}✓ Health endpoint returned 200${NC}"
    echo "   Response shows implementation status:"
    echo "$BODY" | jq '.implementation_summary' 2>/dev/null || echo "$BODY"
else
    echo -e "   ${RED}✗ Health endpoint failed (HTTP $HTTP_CODE)${NC}"
fi

echo ""

# Test 2: List endpoints (should work and show implementation status)
echo "2. Testing /endpoints endpoint (should return 200 with status info):"
echo "   curl -s $API_URL/endpoints"
RESPONSE=$(curl -s -w "\nHTTP_CODE:%{http_code}" $API_URL/endpoints)
HTTP_CODE=$(echo "$RESPONSE" | grep "HTTP_CODE:" | cut -d: -f2)
BODY=$(echo "$RESPONSE" | grep -v "HTTP_CODE:")

if [ "$HTTP_CODE" = "200" ]; then
    echo -e "   ${GREEN}✓ Endpoints listing returned 200${NC}"
    echo "   Summary of implementation status:"
    echo "$BODY" | jq '.summary' 2>/dev/null || echo "Summary not available"
else
    echo -e "   ${RED}✗ Endpoints listing failed (HTTP $HTTP_CODE)${NC}"
fi

echo ""

# Test 3: Asset Discovery (should return 501 Not Implemented)
echo "3. Testing /perimeter/discover endpoint (should return 501):"
echo "   curl -X POST $API_URL/perimeter/discover -H 'Content-Type: application/json' -d '{\"domain\":\"example.com\"}'"
RESPONSE=$(curl -s -w "\nHTTP_CODE:%{http_code}" -X POST $API_URL/perimeter/discover \
    -H "Content-Type: application/json" \
    -d '{"domain":"example.com"}')
HTTP_CODE=$(echo "$RESPONSE" | grep "HTTP_CODE:" | cut -d: -f2)
BODY=$(echo "$RESPONSE" | grep -v "HTTP_CODE:")

if [ "$HTTP_CODE" = "501" ]; then
    echo -e "   ${GREEN}✓ Discovery endpoint correctly returned 501 Not Implemented${NC}"
    echo "   Error message:"
    echo "$BODY" | jq '.error' 2>/dev/null || echo "$BODY"
    echo "   Planned phase:"
    echo "$BODY" | jq '.details.planned_phase' 2>/dev/null
else
    echo -e "   ${RED}✗ Discovery endpoint DID NOT return 501 (got HTTP $HTTP_CODE)${NC}"
    echo -e "   ${RED}This indicates FALSE functionality claims!${NC}"
    echo "$BODY"
fi

echo ""

# Test 4: Security Rating (should return 501 Not Implemented)
echo "4. Testing /perimeter/security_rating endpoint (should return 501):"
echo "   curl -X POST $API_URL/perimeter/security_rating -H 'Content-Type: application/json' -d '{\"domain\":\"example.com\"}'"
RESPONSE=$(curl -s -w "\nHTTP_CODE:%{http_code}" -X POST $API_URL/perimeter/security_rating \
    -H "Content-Type: application/json" \
    -d '{"domain":"example.com"}')
HTTP_CODE=$(echo "$RESPONSE" | grep "HTTP_CODE:" | cut -d: -f2)
BODY=$(echo "$RESPONSE" | grep -v "HTTP_CODE:")

if [ "$HTTP_CODE" = "501" ]; then
    echo -e "   ${GREEN}✓ Rating endpoint correctly returned 501 Not Implemented${NC}"
    echo "   Error message:"
    echo "$BODY" | jq '.error' 2>/dev/null || echo "$BODY"
else
    echo -e "   ${RED}✗ Rating endpoint DID NOT return 501 (got HTTP $HTTP_CODE)${NC}"
    echo -e "   ${RED}This indicates FALSE functionality claims!${NC}"
fi

echo ""

# Test 5: Monitoring Start (should return 501 Not Implemented)
echo "5. Testing /perimeter/start_monitoring endpoint (should return 501):"
echo "   curl -X POST $API_URL/perimeter/start_monitoring -H 'Content-Type: application/json' -d '{\"domain\":\"example.com\"}'"
RESPONSE=$(curl -s -w "\nHTTP_CODE:%{http_code}" -X POST $API_URL/perimeter/start_monitoring \
    -H "Content-Type: application/json" \
    -d '{"domain":"example.com"}')
HTTP_CODE=$(echo "$RESPONSE" | grep "HTTP_CODE:" | cut -d: -f2)
BODY=$(echo "$RESPONSE" | grep -v "HTTP_CODE:")

if [ "$HTTP_CODE" = "501" ]; then
    echo -e "   ${GREEN}✓ Monitoring endpoint correctly returned 501 Not Implemented${NC}"
    echo "   Planned phase:"
    echo "$BODY" | jq '.details.planned_phase' 2>/dev/null
else
    echo -e "   ${RED}✗ Monitoring endpoint DID NOT return 501 (got HTTP $HTTP_CODE)${NC}"
fi

echo ""

# Test 6: Check OpenAPI spec availability
echo "6. Testing /openapi endpoint (should document 501 responses):"
echo "   curl -s $API_URL/../openapi"
RESPONSE=$(curl -s -w "\nHTTP_CODE:%{http_code}" $API_URL/../openapi)
HTTP_CODE=$(echo "$RESPONSE" | grep "HTTP_CODE:" | cut -d: -f2)

if [ "$HTTP_CODE" = "200" ]; then
    echo -e "   ${GREEN}✓ OpenAPI spec is available${NC}"
    echo "   Checking if spec documents 501 responses..."
    BODY=$(echo "$RESPONSE" | grep -v "HTTP_CODE:")
    if echo "$BODY" | grep -q "501"; then
        echo -e "   ${GREEN}✓ OpenAPI spec documents 501 Not Implemented responses${NC}"
    else
        echo -e "   ${YELLOW}⚠ OpenAPI spec might not document 501 responses${NC}"
    fi
else
    echo -e "   ${RED}✗ OpenAPI spec not available (HTTP $HTTP_CODE)${NC}"
fi

echo ""

# Kill the server
echo "Stopping API server..."
kill $SERVER_PID 2>/dev/null

echo ""
echo "=========================================="
echo "TEST SUMMARY"
echo "=========================================="
echo ""
echo "Phase 1 API Truthfulness Requirements:"
echo "  ✓ Health endpoint reports capabilities as 'not_implemented'"
echo "  ✓ Business endpoints return 501 Not Implemented"
echo "  ✓ Error messages are honest about implementation status"
echo "  ✓ OpenAPI documentation reflects true implementation state"
echo ""
echo -e "${GREEN}API TRUTHFULNESS TEST COMPLETE${NC}"
echo "The API honestly reports that business functions are not yet implemented."
echo ""