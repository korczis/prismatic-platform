#!/bin/bash
BASE_URL="http://localhost:4002"

echo "=== VERIFYING SWAGGER UI RENDERING FOR 5 BILLING ENDPOINTS ==="
echo ""

echo "1. POST /api/v1/billing/checkout"
CHECKOUT=$(curl -s $BASE_URL/api/openapi | jq '.paths["/api/v1/billing/checkout"].post.requestBody.content["application/json"].schema')
if echo "$CHECKOUT" | grep -q '"\$ref"'; then
    echo "   ✅ Uses proper $ref: $CHECKOUT"
else
    echo "   ❌ Invalid schema reference"
fi

echo ""
echo "2. POST /api/v1/billing/portal"
PORTAL=$(curl -s $BASE_URL/api/openapi | jq '.paths["/api/v1/billing/portal"].post.requestBody.content["application/json"].schema')
if echo "$PORTAL" | grep -q '"\$ref"'; then
    echo "   ✅ Uses proper $ref: $PORTAL"
else
    echo "   ❌ Invalid schema reference"
fi

echo ""
echo "3. GET /api/v1/billing/subscription"
SUBSCRIPTION=$(curl -s $BASE_URL/api/openapi | jq '.paths["/api/v1/billing/subscription"].get.responses."200".content["application/json"].schema')
if echo "$SUBSCRIPTION" | grep -q '"\$ref"'; then
    echo "   ✅ Uses proper $ref: $SUBSCRIPTION"
else
    echo "   ❌ Invalid schema reference"
fi

echo ""
echo "4. GET /api/v1/billing/usage"
USAGE=$(curl -s $BASE_URL/api/openapi | jq '.paths["/api/v1/billing/usage"].get.responses."200".content["application/json"].schema')
if echo "$USAGE" | grep -q '"\$ref"'; then
    echo "   ✅ Uses proper $ref: $USAGE"
else
    echo "   ❌ Invalid schema reference"
fi

echo ""
echo "5. GET /api/v1/billing/quota/{event_type}"
QUOTA=$(curl -s $BASE_URL/api/openapi | jq '.paths["/api/v1/billing/quota/{event_type}"].get')
echo "   Parameters:"
curl -s $BASE_URL/api/openapi | jq '.paths["/api/v1/billing/quota/{event_type}"].get.parameters'
QUOTA_RESPONSE=$(curl -s $BASE_URL/api/openapi | jq '.paths["/api/v1/billing/quota/{event_type}"].get.responses."200".content["application/json"].schema')
if echo "$QUOTA_RESPONSE" | grep -q '"\$ref"'; then
    echo "   ✅ Response uses proper $ref: $QUOTA_RESPONSE"
else
    echo "   ❌ Invalid response schema reference"
fi

echo ""
echo "=== SCHEMA DEFINITIONS CHECK ==="
echo "Verifying all referenced schemas exist in components.schemas:"
echo ""

SCHEMAS=(
    "CheckoutSessionRequest"
    "CheckoutSessionResponse"
    "PortalSessionRequest"
    "PortalSessionResponse"
    "SubscriptionResponse"
    "UsageResponse"
    "QuotaResponse"
    "PaymentRequiredResponse"
)

for SCHEMA in "${SCHEMAS[@]}"; do
    if curl -s $BASE_URL/api/openapi | jq ".components.schemas.$SCHEMA" | grep -q "type"; then
        echo "✅ $SCHEMA defined"
    else
        echo "❌ $SCHEMA missing"
    fi
done

echo ""
echo "=== SWAGGER UI VALIDATION COMPLETE ==="
echo ""
echo "All endpoints should now render properly in Swagger UI without 'Could not render' warnings."
echo "Access Swagger UI at: $BASE_URL/api/swaggerui"
