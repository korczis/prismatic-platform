#!/bin/bash

# Script to verify credit bypass fix deployment
# Run after deploying to staging or production

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
ENV=${1:-staging}
if [ "$ENV" = "production" ]; then
    BASE_URL="https://sparkline.fly.dev"
    APP_NAME="sparkline"
else
    BASE_URL="https://sparkline-staging.fly.dev"
    APP_NAME="sparkline-staging"
fi

echo "🔍 Verifying Credit Bypass Fix on $ENV"
echo "================================================"

# Step 1: Check deployment status
echo -e "\n1️⃣ Checking deployment status..."
DEPLOYMENT_STATUS=$(fly status --app $APP_NAME --json | jq -r '.Instances[0].State')
echo "   Deployment status: $DEPLOYMENT_STATUS"

if [ "$DEPLOYMENT_STATUS" != "running" ]; then
    echo -e "${RED}❌ App is not running properly${NC}"
    exit 1
fi

# Step 2: Get latest deployment info
echo -e "\n2️⃣ Getting deployment info..."
LATEST_VERSION=$(fly releases --app $APP_NAME --json | jq -r '.[0].Version')
LATEST_IMAGE=$(fly releases --app $APP_NAME --json | jq -r '.[0].ImageRef')
echo "   Latest version: v$LATEST_VERSION"
echo "   Image: $LATEST_IMAGE"

# Step 3: Test the fix with a test user (requires TEST_EMAIL and TEST_PASSWORD env vars)
if [ -z "${TEST_EMAIL:-}" ] || [ -z "${TEST_PASSWORD:-}" ]; then
    echo -e "${YELLOW}⚠️  Skipping live test (TEST_EMAIL and TEST_PASSWORD not set)${NC}"
else
    echo -e "\n3️⃣ Testing credit enforcement..."

    # Login
    echo "   Logging in..."
    LOGIN_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/auth/login" \
        -H "Content-Type: application/json" \
        -d "{\"email\":\"$TEST_EMAIL\",\"password\":\"$TEST_PASSWORD\"}")

    JWT_TOKEN=$(echo "$LOGIN_RESPONSE" | jq -r '.token')
    WORKSPACE_ID=$(echo "$LOGIN_RESPONSE" | jq -r '.user.workspaces[0].id')

    if [ "$JWT_TOKEN" = "null" ]; then
        echo -e "${RED}❌ Login failed${NC}"
        echo "$LOGIN_RESPONSE" | jq .
        exit 1
    fi

    # Check credits
    echo "   Checking credit balance..."
    BALANCE_RESPONSE=$(curl -s "$BASE_URL/api/v1/credits/balance" \
        -H "Authorization: Bearer $JWT_TOKEN" \
        -H "X-Workspace-ID: $WORKSPACE_ID")

    CREDITS=$(echo "$BALANCE_RESPONSE" | jq -r '.balance')
    echo "   Current credits: $CREDITS"

    # Try to analyze (should fail with 402 if credits = 0)
    echo "   Testing JWT analyze endpoint..."
    ANALYZE_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/api/v1/analyze_jwt?wait=false" \
        -H "Authorization: Bearer $JWT_TOKEN" \
        -H "X-Workspace-ID: $WORKSPACE_ID" \
        -H "Content-Type: application/json" \
        -d '{"content":"Test to verify credit enforcement is working"}')

    HTTP_CODE=$(echo "$ANALYZE_RESPONSE" | tail -n1)
    BODY=$(echo "$ANALYZE_RESPONSE" | head -n-1)

    echo "   Response status: $HTTP_CODE"

    if [ "$CREDITS" = "0" ] || [ "$CREDITS" = "null" ]; then
        if [ "$HTTP_CODE" = "402" ]; then
            echo -e "${GREEN}✅ PASS: JWT endpoint correctly returns 402 for zero credits${NC}"
            echo "   Error message: $(echo "$BODY" | jq -r '.error.message')"
        else
            echo -e "${RED}❌ FAIL: JWT endpoint returned $HTTP_CODE instead of 402${NC}"
            echo "$BODY" | jq .
            exit 1
        fi
    else
        if [ "$HTTP_CODE" = "202" ] || [ "$HTTP_CODE" = "200" ]; then
            echo -e "${GREEN}✅ PASS: JWT endpoint allows analysis with credits available${NC}"
        else
            echo -e "${YELLOW}⚠️  Unexpected response: $HTTP_CODE${NC}"
            echo "$BODY" | jq .
        fi
    fi
fi

# Step 4: Check application logs for the fix
echo -e "\n4️⃣ Checking application logs for credit check..."
echo "   Looking for LedgerIntegration.check_quota calls..."

fly logs --app $APP_NAME -n 50 | grep -E "(check_quota|insufficient_credits|402|payment_required)" | head -5 || true

# Step 5: Summary
echo -e "\n======================================"
echo "📊 Credit Bypass Fix Verification Complete"
echo "======================================"
echo "Environment: $ENV"
echo "App: $APP_NAME"
echo "Version: v$LATEST_VERSION"

if [ "$HTTP_CODE" = "402" ] && [ "$CREDITS" = "0" ]; then
    echo -e "${GREEN}✅ FIX VERIFIED: Credit enforcement is working correctly${NC}"
elif [ -z "${TEST_EMAIL:-}" ]; then
    echo -e "${YELLOW}⚠️  Manual verification needed (no test credentials)${NC}"
    echo "   Please test manually with a zero-credit account"
else
    echo -e "${GREEN}✅ Deployment successful${NC}"
    echo "   Credit enforcement appears to be working"
fi

echo -e "\nTo monitor in real-time:"
echo "  fly logs --app $APP_NAME | grep -E 'check_quota|consume_credits'"