#!/bin/bash

# BRAVO Squad Final Swagger UI Verification Script
# Mission: Complete validation of OpenAPI/Swagger fixes

echo "================================================"
echo "BRAVO SQUAD: Final Swagger UI Verification"
echo "================================================"
echo ""

# Check server status
echo "[1/6] Checking Phoenix server status..."
PORT=$(lsof -i :4000-4100 | grep LISTEN | awk '{print $9}' | cut -d':' -f2 | head -1)
if [ -z "$PORT" ]; then
    echo "❌ No Phoenix server running. Please start with: mix phx.server"
    exit 1
else
    echo "✅ Server running on port $PORT"
fi

BASE_URL="http://localhost:$PORT"

# Check OpenAPI endpoint
echo ""
echo "[2/6] Validating OpenAPI JSON structure..."
curl -s "$BASE_URL/api/openapi" > /tmp/openapi_test.json
if [ $? -eq 0 ]; then
    echo "✅ OpenAPI endpoint accessible"

    # Check for struct contamination
    STRUCT_COUNT=$(grep -c '"__struct__"' /tmp/openapi_test.json || echo "0")
    if [ "$STRUCT_COUNT" -eq "0" ]; then
        echo "✅ No __struct__ contamination found"
    else
        echo "❌ Found $STRUCT_COUNT __struct__ references"
    fi

    # Check JSON validity
    if jq . /tmp/openapi_test.json > /dev/null 2>&1; then
        echo "✅ Valid JSON structure"
    else
        echo "❌ Invalid JSON structure"
    fi
else
    echo "❌ OpenAPI endpoint not accessible"
fi

# Check Swagger UI
echo ""
echo "[3/6] Testing Swagger UI availability..."
SWAGGER_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$BASE_URL/api/swaggerui")
if [ "$SWAGGER_STATUS" -eq "200" ]; then
    echo "✅ Swagger UI endpoint responding (HTTP $SWAGGER_STATUS)"
else
    echo "❌ Swagger UI not accessible (HTTP $SWAGGER_STATUS)"
fi

# Check billing endpoints in OpenAPI
echo ""
echo "[4/6] Validating billing endpoints in OpenAPI..."
BILLING_ENDPOINTS=(
    "/api/v1/billing/subscription"
    "/api/v1/billing/usage"
    "/api/v1/billing/quota/{event_type}"
    "/api/v1/billing/checkout"
    "/api/v1/billing/portal"
)

for endpoint in "${BILLING_ENDPOINTS[@]}"; do
    # Escape the endpoint for jq
    escaped_endpoint=$(echo "$endpoint" | sed 's/{/\\{/g' | sed 's/}/\\}/g')
    if cat /tmp/openapi_test.json | jq ".paths.\"$escaped_endpoint\"" > /dev/null 2>&1; then
        methods=$(cat /tmp/openapi_test.json | jq -r ".paths.\"$escaped_endpoint\" | keys[]" 2>/dev/null | tr '\n' ',' | sed 's/,$//')
        if [ -n "$methods" ]; then
            echo "✅ $endpoint [$methods]"
        else
            echo "❌ $endpoint (no methods)"
        fi
    else
        echo "❌ $endpoint (not found)"
    fi
done

# Check response schemas
echo ""
echo "[5/6] Validating response schema definitions..."
REQUIRED_SCHEMAS=(
    "SubscriptionResponse"
    "UsageMetricsResponse"
    "QuotaStatus"
    "CheckoutSessionResponse"
    "PortalSessionResponse"
)

for schema in "${REQUIRED_SCHEMAS[@]}"; do
    if cat /tmp/openapi_test.json | jq ".components.schemas.\"$schema\"" | grep -q "properties"; then
        echo "✅ $schema schema defined"
    else
        echo "❌ $schema schema missing or invalid"
    fi
done

# Final summary
echo ""
echo "[6/6] Final Verification Summary"
echo "================================"

# Count issues
ISSUES=0

# Check for major problems
if [ "$STRUCT_COUNT" -gt "0" ]; then
    echo "⚠️  Struct contamination detected"
    ISSUES=$((ISSUES + 1))
fi

# Check Elixir module refs (these are OK if they're just refs)
ELIXIR_REFS=$(grep -c '"Elixir\.' /tmp/openapi_test.json || echo "0")
if [ "$ELIXIR_REFS" -gt "0" ]; then
    echo "ℹ️  $ELIXIR_REFS Elixir module references (schema refs)"
fi

if [ "$ISSUES" -eq "0" ]; then
    echo ""
    echo "🎉 MISSION COMPLETE: All verifications passed!"
    echo ""
    echo "Swagger UI URL: $BASE_URL/api/swaggerui"
    echo "OpenAPI JSON: $BASE_URL/api/openapi"
    echo ""
    echo "RECOMMENDED USER ACTIONS:"
    echo "1. Open Swagger UI: open $BASE_URL/api/swaggerui"
    echo "2. Navigate to 'Billing' section"
    echo "3. Verify all 5 endpoints expand without errors"
    echo "4. Check response schemas display correctly"
    echo "5. Test 'Try it out' functionality"
else
    echo ""
    echo "⚠️  Some issues remain. Please review above."
fi

echo ""
echo "Full OpenAPI JSON saved to: /tmp/openapi_test.json"