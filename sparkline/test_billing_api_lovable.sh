#!/bin/bash

# Test Billing API pro Lovable integraci
# Autor: Claude Code
# Datum: 2026-01-06

set -e

echo "🧪 Sparkline Billing API Test pro Lovable"
echo "=========================================="
echo ""

# Barvy pro výstup
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Konfigurace
if [ -f ".test_api_key" ]; then
    API_KEY=$(cat .test_api_key)
    echo -e "${GREEN}✓${NC} API Key loaded from .test_api_key"
else
    echo -e "${RED}✗${NC} .test_api_key soubor nenalezen. Spusť 'mix run priv/repo/seeds.exs'"
    exit 1
fi

# Base URL (localhost nebo production)
if [ "$1" == "prod" ]; then
    BASE_URL="https://sparkline.fly.dev/api/v1"
    echo -e "${BLUE}→${NC} Testing PRODUCTION: $BASE_URL"
else
    BASE_URL="http://localhost:4000/api/v1"
    echo -e "${BLUE}→${NC} Testing LOCALHOST: $BASE_URL"
fi

echo ""

# Funkce pro HTTP request
api_call() {
    local method=$1
    local endpoint=$2
    local data=$3
    
    echo -e "${BLUE}→${NC} $method $endpoint"
    
    if [ -z "$data" ]; then
        response=$(curl -s -w "\n%{http_code}" -X "$method" \
            "$BASE_URL$endpoint" \
            -H "Authorization: Bearer $API_KEY" \
            -H "Content-Type: application/json")
    else
        response=$(curl -s -w "\n%{http_code}" -X "$method" \
            "$BASE_URL$endpoint" \
            -H "Authorization: Bearer $API_KEY" \
            -H "Content-Type: application/json" \
            -d "$data")
    fi
    
    http_code=$(echo "$response" | tail -n1)
    body=$(echo "$response" | sed '$d')
    
    if [ "$http_code" -ge 200 ] && [ "$http_code" -lt 300 ]; then
        echo -e "${GREEN}✓${NC} Status: $http_code"
        echo "$body" | jq '.' 2>/dev/null || echo "$body"
    else
        echo -e "${RED}✗${NC} Status: $http_code"
        echo "$body" | jq '.' 2>/dev/null || echo "$body"
    fi
    
    echo ""
}

# Test 1: Získat subscription
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Test 1: GET /billing/subscription"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
api_call "GET" "/billing/subscription"

# Test 2: Získat balance
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Test 2: GET /billing/balance"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
api_call "GET" "/billing/balance"

# Test 3: Získat transactions
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Test 3: GET /billing/transactions"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
api_call "GET" "/billing/transactions"

# Test 4: Změnit plán na standard
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Test 4: PUT /billing/subscription (upgrade to standard)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
api_call "PUT" "/billing/subscription" '{"plan_id": "standard"}'

# Test 5: Checkout session
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Test 5: POST /billing/checkout"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
api_call "POST" "/billing/checkout" '{
  "plan_id": "standard",
  "success_url": "https://lovable.dev/success",
  "cancel_url": "https://lovable.dev/cancel"
}'

# Test 6: Vrátit plán zpět na basic
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Test 6: PUT /billing/subscription (downgrade to basic)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
api_call "PUT" "/billing/subscription" '{"plan_id": "basic"}'

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "${GREEN}✓ Všechny testy dokončeny${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "📝 Pro Lovable integraci použij:"
echo "   API Key: $API_KEY"
echo "   Base URL: $BASE_URL"
