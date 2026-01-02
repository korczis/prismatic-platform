#!/bin/bash

# Test Swagger UI rendering for billing endpoints

echo "Testing Billing API Endpoints Schema Compliance..."
echo "================================================="

# Start server in background
echo "Starting Phoenix server..."
MIX_ENV=dev mix phx.server > /dev/null 2>&1 &
SERVER_PID=$!
sleep 10

# Function to test endpoint
test_endpoint() {
    local method=$1
    local path=$2
    local description=$3

    echo -n "Testing $method $path ($description)... "

    # Check if endpoint exists in OpenAPI spec
    response=$(curl -s http://localhost:4000/api/v1/openapi | jq ".paths[\"$path\"][\"$(echo $method | tr '[:upper:]' '[:lower:]')\"]")

    if [ "$response" != "null" ]; then
        echo "✓ FOUND in OpenAPI spec"

        # Check for required schemas
        if echo "$response" | jq -e '.requestBody' > /dev/null 2>&1; then
            schema=$(echo "$response" | jq -r '.requestBody.content["application/json"].schema["$ref"]' 2>/dev/null)
            if [ "$schema" != "null" ]; then
                echo "  └─ Request schema: $schema"
            fi
        fi

        # Check responses
        if echo "$response" | jq -e '.responses' > /dev/null 2>&1; then
            echo "$response" | jq -r '.responses | to_entries[] | "  └─ Response \(.key): \(.value.content["application/json"].schema["$ref"] // "inline")"' 2>/dev/null | head -3
        fi
    else
        echo "✗ NOT FOUND in OpenAPI spec"
    fi
    echo
}

# Test target endpoints
echo "Target Endpoints:"
echo "-----------------"
test_endpoint "POST" "/api/v1/billing/checkout" "Create checkout session"
test_endpoint "POST" "/api/v1/billing/portal" "Create portal session"
test_endpoint "GET" "/api/v1/billing/subscription" "Get subscription"
test_endpoint "GET" "/api/v1/billing/usage" "Get usage metrics"
test_endpoint "GET" "/api/v1/billing/quota/{event_type}" "Check quota"

# Check if schemas are properly defined
echo "Schema Definitions:"
echo "-------------------"
curl -s http://localhost:4000/api/v1/openapi | jq '.components.schemas | keys[] | select(contains("Billing") or contains("Portal") or contains("Checkout") or contains("Quota") or contains("Usage") or contains("Subscription"))' 2>/dev/null | while read schema; do
    echo "  ✓ $schema"
done

# Kill server
kill $SERVER_PID 2>/dev/null

echo
echo "================================================="
echo "Test Complete"