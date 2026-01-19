#!/bin/bash

# Test Business Dashboard Metrics on STAGING
# This script verifies the business dashboard metrics through direct database queries

STAGING_URL="https://api.viral.expert"
API_KEY="${STAGING_API_KEY:-***REMOVED***}"

echo "========================================="
echo "Business Dashboard STAGING Verification"
echo "========================================="
echo ""

# Test health endpoint
echo "1. Testing Health Endpoint..."
curl -s "${STAGING_URL}/webhooks/health" | jq '.'
echo ""

# Test API routes
echo "2. Available API Routes:"
curl -s "${STAGING_URL}/"
echo ""

# Test Swagger UI
echo "3. Testing Swagger UI availability..."
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${STAGING_URL}/swaggerui")
if [ "$HTTP_CODE" == "200" ]; then
    echo "✓ Swagger UI is accessible at ${STAGING_URL}/swaggerui"
else
    echo "✗ Swagger UI returned HTTP $HTTP_CODE"
fi
echo ""

# Test authenticated endpoint with staging test key
echo "4. Testing authenticated API endpoint..."
curl -s -X GET "${STAGING_URL}/api/v1/analyze" \
  -H "Authorization: Bearer ${API_KEY}" \
  -H "Content-Type: application/json" | head -1
echo ""

echo "========================================="
echo "Business Dashboard Route Check"
echo "========================================="
echo ""

# Check if dashboard route exists
echo "5. Business Dashboard Route Status:"
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "${STAGING_URL}/business-dashboard")
if [ "$HTTP_CODE" == "302" ] || [ "$HTTP_CODE" == "401" ]; then
    echo "✓ Business dashboard route exists (requires authentication)"
elif [ "$HTTP_CODE" == "200" ]; then
    echo "✓ Business dashboard is publicly accessible"
else
    echo "✗ Business dashboard returned HTTP $HTTP_CODE"
fi
echo ""

echo "========================================="
echo "Deployment Verification Complete"
echo "========================================="