#!/bin/bash

# Test CORS configuration for Lovable integration
# This script simulates the browser's CORS preflight request

echo "Testing CORS for Lovable integration..."
echo "========================================"

# Start server if needed (optional, comment out if already running)
# mix phx.server &
# SERVER_PID=$!
# sleep 5

API_URL="http://localhost:4000"
LOVABLE_ORIGIN="https://1e316acd-3789-4da6-aa1e-e26c3a0fe4b9.lovableproject.com"

echo ""
echo "1. Testing OPTIONS preflight for /api/v1/workspaces/123/api_keys"
echo "-----------------------------------------------------------------"
curl -i -X OPTIONS \
  -H "Origin: $LOVABLE_ORIGIN" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: authorization,content-type,x-workspace-id" \
  "$API_URL/api/v1/workspaces/123/api_keys"

echo ""
echo ""
echo "2. Testing OPTIONS preflight for /api/v1/workspaces"
echo "----------------------------------------------------"
curl -i -X OPTIONS \
  -H "Origin: $LOVABLE_ORIGIN" \
  -H "Access-Control-Request-Method: GET" \
  -H "Access-Control-Request-Headers: authorization" \
  "$API_URL/api/v1/workspaces"

echo ""
echo ""
echo "3. Testing POST without auth (should return 401 with CORS headers)"
echo "-------------------------------------------------------------------"
curl -i -X POST \
  -H "Origin: $LOVABLE_ORIGIN" \
  -H "Content-Type: application/json" \
  -d '{"name": "test"}' \
  "$API_URL/api/v1/workspaces/123/api_keys"

echo ""
echo ""
echo "Expected Results:"
echo "- OPTIONS should return 200 OK with CORS headers"
echo "- POST should return 401 but still include CORS headers"
echo "- Access-Control-Allow-Origin should match the request origin"
echo "- Access-Control-Allow-Headers should include x-workspace-id"
echo "- NO Access-Control-Allow-Credentials header (JWT-only auth)"

# Kill server if we started it
# kill $SERVER_PID 2>/dev/null