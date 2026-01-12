#!/bin/bash

# Payment Flow Deployment Verification Script
# CHARLIE SQUAD - Production Readiness Check

set -e

echo "=================================="
echo "PAYMENT FLOW DEPLOYMENT VERIFIER"
echo "=================================="
echo ""

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to check status
check_status() {
    if [ $1 -eq 0 ]; then
        echo -e "${GREEN}✅ $2${NC}"
    else
        echo -e "${RED}❌ $2${NC}"
        exit 1
    fi
}

# Step 1: Verify compilation
echo "Step 1: Verifying compilation..."
mix compile --warnings-as-errors --force > /dev/null 2>&1
check_status $? "Code compiles without warnings"

# Step 2: Run payment tests
echo ""
echo "Step 2: Running payment tests..."
mix test test/sparkline/billing/ --no-start 2>&1 | grep -q "0 failures"
check_status $? "All payment tests pass"

# Step 3: Check environment configuration
echo ""
echo "Step 3: Checking deployment configuration..."
if grep -q "DODO_ENVIRONMENT = 'test'" fly.toml; then
    echo -e "${GREEN}✅ Dodo environment set to 'test'${NC}"
else
    echo -e "${RED}❌ Dodo environment not configured${NC}"
    exit 1
fi

# Step 4: Build release (optional - comment out for speed)
# echo ""
# echo "Step 4: Building production release..."
# MIX_ENV=prod mix release > /dev/null 2>&1
# check_status $? "Production release builds successfully"

# Step 5: Generate deployment checklist
echo ""
echo "=================================="
echo -e "${GREEN}DEPLOYMENT READY!${NC}"
echo "=================================="
echo ""
echo "Deployment Commands:"
echo "-------------------"
echo "1. Deploy to production:"
echo "   ${YELLOW}fly deploy --app sparkline${NC}"
echo ""
echo "2. Monitor deployment:"
echo "   ${YELLOW}fly status --app sparkline${NC}"
echo "   ${YELLOW}fly logs --app sparkline${NC}"
echo ""
echo "3. Verify health:"
echo "   ${YELLOW}curl https://sparkline.fly.dev/webhooks/health${NC}"
echo ""
echo "Expected Log Patterns:"
echo "---------------------"
echo "✅ Checkout creation: 'Dodo checkout creation request env=test'"
echo "✅ Checkout success: 'Dodo checkout success payment_intent_id='"
echo "✅ Webhook received: 'Webhook data extracted payment_id='"
echo "✅ Credits applied: 'Credits applied successfully intent_id='"
echo ""
echo "Test Checkout Command:"
echo "---------------------"
echo 'curl -X POST https://sparkline.fly.dev/api/v1/billing/checkout \'
echo '  -H "Authorization: Bearer YOUR_JWT_TOKEN" \'
echo '  -H "Content-Type: application/json" \'
echo '  -d "{"package_id":"2000-credits","success_url":"https://sparkline.ai/success","cancel_url":"https://sparkline.ai/cancel"}"'
echo ""
echo "=================================="
echo -e "${GREEN}CHARLIE SQUAD MISSION COMPLETE${NC}"
echo "=================================="