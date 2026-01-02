#!/bin/bash

# Manual test script to verify Content-Type bug fix for GET requests
# This simulates Swagger UI behavior

echo "=== Testing Content-Type Bug Fix ==="
echo ""

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Test GET request without Content-Type (should succeed now)
echo "Test 1: GET request without Content-Type header (simulating Swagger UI)"
echo "--------------------------------------------------------------"

# Using curl to simulate GET request without Content-Type
response=$(curl -s -o /dev/null -w "%{http_code}" \
    -X GET http://localhost:4000/api/v1/billing/plans \
    -H "Accept: application/json")

if [ "$response" = "401" ] || [ "$response" = "200" ]; then
    echo -e "${GREEN}✓ PASS${NC}: GET request accepted without Content-Type (Status: $response)"
    echo "  Note: 401 is expected if JWT auth is required, 200 if auth disabled"
else
    echo -e "${RED}✗ FAIL${NC}: GET request rejected (Status: $response)"
    echo "  Expected: 200 or 401, Got: $response"
fi

echo ""
echo "Test 2: POST request without Content-Type (should fail)"
echo "--------------------------------------------------------"

response=$(curl -s -o /dev/null -w "%{http_code}" \
    -X POST http://localhost:4000/api/v1/analyze \
    -H "Accept: application/json" \
    -d '{"data":"test"}')

if [ "$response" = "400" ]; then
    echo -e "${GREEN}✓ PASS${NC}: POST without Content-Type rejected (Status: $response)"
else
    echo -e "${RED}✗ FAIL${NC}: POST without Content-Type not properly rejected (Status: $response)"
    echo "  Expected: 400, Got: $response"
fi

echo ""
echo "Test 3: POST request with Content-Type (should succeed)"
echo "--------------------------------------------------------"

response=$(curl -s -o /dev/null -w "%{http_code}" \
    -X POST http://localhost:4000/api/v1/analyze \
    -H "Accept: application/json" \
    -H "Content-Type: application/json" \
    -d '{"data":"test"}')

if [ "$response" = "401" ] || [ "$response" = "200" ] || [ "$response" = "422" ]; then
    echo -e "${GREEN}✓ PASS${NC}: POST with Content-Type accepted (Status: $response)"
    echo "  Note: 401 if auth required, 422 if validation fails, 200 if success"
else
    echo -e "${RED}✗ FAIL${NC}: POST with Content-Type rejected (Status: $response)"
fi

echo ""
echo "Test 4: DELETE request without Content-Type (should succeed)"
echo "-------------------------------------------------------------"

response=$(curl -s -o /dev/null -w "%{http_code}" \
    -X DELETE http://localhost:4000/api/v1/analyses/123 \
    -H "Accept: application/json")

if [ "$response" = "401" ] || [ "$response" = "404" ] || [ "$response" = "200" ]; then
    echo -e "${GREEN}✓ PASS${NC}: DELETE request accepted without Content-Type (Status: $response)"
    echo "  Note: 401 if auth required, 404 if not found, 200 if success"
else
    echo -e "${RED}✗ FAIL${NC}: DELETE request rejected (Status: $response)"
    echo "  Expected: 200/401/404, Got: $response"
fi

echo ""
echo "=== Test Complete ==="
echo ""
echo "To test with Swagger UI:"
echo "1. Start Phoenix server: mix phx.server"
echo "2. Navigate to: http://localhost:4000/api/swaggerui"
echo "3. Try the GET /api/v1/billing/plans endpoint"
echo "4. Should now work without '400 Bad Request: Unsupported content type'"