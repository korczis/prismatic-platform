#!/bin/bash

# Production Parity Fix and Test Script
# Purpose: Fix production to match staging (packages + credit gating)

set -e

echo "================================"
echo "PRODUCTION PARITY FIX MISSION"
echo "================================"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 1. RUN THE FIX SCRIPT ON PRODUCTION
echo -e "\n${YELLOW}PHASE 1: APPLYING FIXES TO PRODUCTION${NC}"
echo "Running fix script on production..."
fly ssh console -a sparkline < scripts/fix_production_parity.exs 2>/dev/null

# 2. TEST CHECKOUT ENDPOINT ON PRODUCTION
echo -e "\n${YELLOW}PHASE 2: TESTING CHECKOUT ON PRODUCTION${NC}"
echo "Testing /api/v1/credits/purchase with starter package..."

# Get a test token (you'll need to replace this with a real token)
TOKEN="${SPARKLINE_TEST_TOKEN:-your-test-token-here}"

CHECKOUT_RESPONSE=$(curl -s -X POST https://sparkline.fly.dev/api/v1/credits/purchase \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"package_id":"starter"}' 2>/dev/null || echo '{"error":"curl_failed"}')

if echo "$CHECKOUT_RESPONSE" | grep -q "checkout_url"; then
  echo -e "${GREEN}✅ Checkout endpoint working!${NC}"
  echo "Response: $CHECKOUT_RESPONSE" | head -c 200
elif echo "$CHECKOUT_RESPONSE" | grep -q "product_mapping_not_found"; then
  echo -e "${RED}❌ Product mapping still missing!${NC}"
  echo "Response: $CHECKOUT_RESPONSE"
else
  echo -e "${YELLOW}⚠️  Unexpected response${NC}"
  echo "Response: $CHECKOUT_RESPONSE" | head -c 200
fi

# 3. TEST CREDIT GATING ON PRODUCTION
echo -e "\n${YELLOW}PHASE 3: TESTING CREDIT GATING${NC}"
echo "Testing analysis endpoint with insufficient credits..."

ANALYSIS_RESPONSE=$(curl -s -X POST https://sparkline.fly.dev/api/sparkline/v1/analyze \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"content":"test","platform":"x"}' 2>/dev/null || echo '{"error":"curl_failed"}')

if echo "$ANALYSIS_RESPONSE" | grep -q "insufficient_credits"; then
  echo -e "${GREEN}✅ Credit gating is working!${NC}"
  echo "Response confirms credit check enforcement"
elif echo "$ANALYSIS_RESPONSE" | grep -q "virality_score"; then
  echo -e "${RED}❌ Credit gating NOT working - analysis succeeded with 0 balance!${NC}"
  echo "Response shows analysis completed without credits"
else
  echo -e "${YELLOW}⚠️  Unexpected response${NC}"
  echo "Response: $ANALYSIS_RESPONSE" | head -c 200
fi

# 4. COMPARE WITH STAGING
echo -e "\n${YELLOW}PHASE 4: COMPARING WITH STAGING${NC}"

echo "Testing staging checkout..."
STAGING_CHECKOUT=$(curl -s -X POST https://api.viral.expert/api/v1/credits/purchase \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"package_id":"starter"}' 2>/dev/null || echo '{"error":"curl_failed"}')

if echo "$STAGING_CHECKOUT" | grep -q "checkout_url"; then
  echo -e "${GREEN}✅ Staging checkout working${NC}"
else
  echo -e "${YELLOW}⚠️  Staging checkout issue${NC}"
fi

# 5. SUMMARY
echo -e "\n${YELLOW}================================${NC}"
echo -e "${YELLOW}MISSION SUMMARY${NC}"
echo -e "${YELLOW}================================${NC}"

echo -e "\nCHECKLIST:"
echo "[ ] Product mappings configured in production database"
echo "[ ] Checkout endpoint returns checkout_url"
echo "[ ] Credit gating enforces 0 balance restriction"
echo "[ ] Production behavior matches staging"

echo -e "\nNEXT STEPS:"
echo "1. If mappings are missing, check DODO_ENVIRONMENT env var"
echo "2. If credit gating bypassed, check feature flags or config"
echo "3. Run this script again after fixes to verify"

echo -e "\n${GREEN}Mission complete. Check results above.${NC}"