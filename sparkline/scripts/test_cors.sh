#!/bin/bash

# Test CORS for viral.expert frontend on staging
# This script sends preflight and actual requests to verify CORS headers

STAGING_API="https://sparkline-staging.fly.dev"
ORIGIN="https://viral.expert"

echo "==========================================="
echo "CORS Testing for viral.expert on Staging"
echo "==========================================="
echo ""

echo "1. Testing OPTIONS preflight request for /api/v1/auth/forgot_password"
echo "----------------------------------------------------------------------"
curl -X OPTIONS "$STAGING_API/api/v1/auth/forgot_password" \
  -H "Origin: $ORIGIN" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: content-type" \
  -v 2>&1 | grep -E "< HTTP|< access-control"

echo ""
echo ""

echo "2. Testing OPTIONS preflight request for /api/v1/auth/reset_password"
echo "----------------------------------------------------------------------"
curl -X OPTIONS "$STAGING_API/api/v1/auth/reset_password" \
  -H "Origin: $ORIGIN" \
  -H "Access-Control-Request-Method: POST" \
  -H "Access-Control-Request-Headers: content-type, authorization" \
  -v 2>&1 | grep -E "< HTTP|< access-control"

echo ""
echo ""

echo "3. Testing actual POST request headers (forgot_password)"
echo "---------------------------------------------------------"
curl -X POST "$STAGING_API/api/v1/auth/forgot_password" \
  -H "Origin: $ORIGIN" \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com"}' \
  -v 2>&1 | grep -E "< HTTP|< access-control"

echo ""
echo ""

echo "==========================================="
echo "CORS Test Complete"
echo "==========================================="
echo ""
echo "Expected results:"
echo "- access-control-allow-origin: $ORIGIN"
echo "- access-control-allow-methods: GET, POST, PUT, PATCH, DELETE, OPTIONS"
echo "- access-control-allow-headers: Should include content-type and authorization"
echo "- HTTP status 200 for OPTIONS requests"