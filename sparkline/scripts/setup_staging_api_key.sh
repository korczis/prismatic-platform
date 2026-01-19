#!/bin/bash
# Setup script for obtaining API key on staging (api.viral.expert)

API_URL="https://api.viral.expert"

echo "==================================================================="
echo "Sparkline Staging API Key Setup"
echo "==================================================================="
echo ""
echo "This script will help you obtain an API key for testing on staging."
echo ""

# Check if test mode is available
echo "Checking staging test mode availability..."
TEST_MODE_CHECK=$(curl -s -I "$API_URL/api/swaggerui" | grep "x-swagger-test-mode")

if [[ ! -z "$TEST_MODE_CHECK" ]]; then
    echo "✅ Test mode is available!"
    echo ""
    echo "You can use the following test API key immediately:"
    echo ""
    TEST_KEY=$(curl -s -I "$API_URL/api/swaggerui" | grep "x-swagger-test-api-key" | cut -d' ' -f2 | tr -d '\r')
    echo "   API Key: $TEST_KEY"
    echo ""
    echo "To use in Swagger UI:"
    echo "1. Go to $API_URL/api/swaggerui"
    echo "2. Click 'Authorize' button"
    echo "3. In 'ApiKeyBearerAuth' field, enter: ${TEST_KEY#Bearer }"
    echo "4. Click 'Authorize'"
    echo ""
else
    echo "Test mode not available. Setting up real API key..."
    echo ""

    # Step 1: Register user
    echo "Step 1: Creating test account..."
    echo -n "Enter email: "
    read EMAIL
    echo -n "Enter password (min 8 chars): "
    read -s PASSWORD
    echo ""

    REGISTER_RESPONSE=$(curl -s -X POST "$API_URL/api/v1/auth/register" \
        -H "Content-Type: application/json" \
        -d "{\"email\": \"$EMAIL\", \"password\": \"$PASSWORD\"}")

    if [[ "$REGISTER_RESPONSE" == *"error"* ]]; then
        echo "Account may already exist. Attempting login..."
    else
        echo "✅ Account created successfully!"
    fi

    # Step 2: Login to get JWT
    echo ""
    echo "Step 2: Logging in to get JWT token..."

    LOGIN_RESPONSE=$(curl -s -X POST "$API_URL/api/v1/auth/login" \
        -H "Content-Type: application/json" \
        -d "{\"email\": \"$EMAIL\", \"password\": \"$PASSWORD\"}")

    JWT_TOKEN=$(echo "$LOGIN_RESPONSE" | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)

    if [[ -z "$JWT_TOKEN" ]]; then
        echo "❌ Failed to login. Response:"
        echo "$LOGIN_RESPONSE"
        exit 1
    fi

    echo "✅ JWT token obtained!"

    # Step 3: Provision API key
    echo ""
    echo "Step 3: Provisioning API key..."

    API_KEY_RESPONSE=$(curl -s -X POST "$API_URL/api/v1/sparkline_api_key" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer $JWT_TOKEN" \
        -d "{}")

    API_KEY=$(echo "$API_KEY_RESPONSE" | grep -o '"api_key":"[^"]*' | cut -d'"' -f4)

    if [[ -z "$API_KEY" ]]; then
        echo "❌ Failed to provision API key. Response:"
        echo "$API_KEY_RESPONSE"
        exit 1
    fi

    echo "✅ API key provisioned successfully!"
    echo ""
    echo "==================================================================="
    echo "SUCCESS! Your API Key:"
    echo ""
    echo "   $API_KEY"
    echo ""
    echo "To use in Swagger UI:"
    echo "1. Go to $API_URL/api/swaggerui"
    echo "2. Click 'Authorize' button"
    echo "3. In 'ApiKeyBearerAuth' field, enter: ${API_KEY#sk_}"
    echo "4. Click 'Authorize'"
    echo ""
    echo "To use with curl:"
    echo "curl -H 'Authorization: Bearer $API_KEY' $API_URL/api/v1/analyze"
    echo ""
fi

echo "==================================================================="
echo "Testing API key with /analyze endpoint..."
echo ""

# Use the obtained key (either test or real)
FINAL_KEY="${API_KEY:-$TEST_KEY}"

TEST_RESPONSE=$(curl -s -X POST "$API_URL/api/v1/analyze" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer $FINAL_KEY" \
    -d '{"content": "Test content for API validation"}')

if [[ "$TEST_RESPONSE" == *"error"* ]]; then
    echo "❌ API test failed. Response:"
    echo "$TEST_RESPONSE"
else
    echo "✅ API test successful!"
    echo "Response preview:"
    echo "$TEST_RESPONSE" | head -3
fi

echo ""
echo "Setup complete!"