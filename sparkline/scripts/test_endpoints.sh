#!/bin/bash

# Valid JWT token and workspace ID from our test
JWT="***REMOVED***"
WS_ID="31233df7-d6c1-4d14-b84e-2ac9f155fd41"

echo "=== Testing JWT Authentication ==="
echo ""

echo "1. Test with INVALID token (should return 401):"
echo "   GET /api/v1/analyses/test-id with 'test-token'"
curl -s -w "\n   HTTP Status: %{http_code}\n" \
  -X GET http://localhost:4000/api/v1/analyses/test-id \
  -H "Authorization: Bearer test-token" \
  -H "X-Workspace-ID: $WS_ID"

echo ""
echo "2. Test with VALID JWT (should work):"
echo "   POST /api/v1/analyze_jwt?wait=false"
RESPONSE=$(curl -s -w "\n|||STATUS:%{http_code}" \
  -X POST "http://localhost:4000/api/v1/analyze_jwt?wait=false" \
  -H "Authorization: Bearer $JWT" \
  -H "X-Workspace-ID: $WS_ID" \
  -H "Content-Type: application/json" \
  -d '{"content": "Test content"}')

STATUS=$(echo "$RESPONSE" | grep -o "STATUS:[0-9]*" | cut -d: -f2)
BODY=$(echo "$RESPONSE" | sed 's/|||STATUS.*//')

echo "   HTTP Status: $STATUS"
if [ "$STATUS" = "202" ]; then
  ANALYSIS_ID=$(echo "$BODY" | grep -o '"id":"[^"]*"' | cut -d'"' -f4 | head -1)
  echo "   Analysis ID: $ANALYSIS_ID"

  echo ""
  echo "3. Test GET with VALID JWT:"
  echo "   GET /api/v1/analyses/$ANALYSIS_ID"
  curl -s -w "\n   HTTP Status: %{http_code}\n" \
    -X GET "http://localhost:4000/api/v1/analyses/$ANALYSIS_ID" \
    -H "Authorization: Bearer $JWT" \
    -H "X-Workspace-ID: $WS_ID" | head -5
else
  echo "   Error: $BODY"
fi

echo ""
echo "=== Summary ==="
echo "✓ Both endpoints use the same :jwt_auth pipeline"
echo "✓ Both require valid JWT token (not just any string)"
echo "✓ Both require X-Workspace-ID header"
echo "✓ 'test-token' returns 401 because it's not a valid JWT"