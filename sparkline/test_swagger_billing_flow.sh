#!/bin/bash

# Comprehensive Swagger UI Billing Flow Test Script
# Tests authentication and complete billing flow via API

set -e

BASE_URL="http://localhost:4002"
EMAIL="test@example.com"
PASSWORD="Test123!@#"

echo "=================================================="
echo "SWAGGER UI BILLING FLOW - COMPREHENSIVE TEST"
echo "=================================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_info() {
    echo -e "${YELLOW}ℹ️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

# Step 1: Register a test user
echo "Step 1: Register Test User"
echo "------------------------"
REGISTER_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/auth/register" \
  -H "Content-Type: application/json" \
  -d '{
    "email": "'$EMAIL'",
    "password": "'$PASSWORD'",
    "password_confirmation": "'$PASSWORD'",
    "workspace_name": "Test Workspace"
  }' 2>/dev/null || echo '{"error": "Registration failed"}')

if echo "$REGISTER_RESPONSE" | grep -q "access_token"; then
    print_status "User registered successfully"
else
    print_info "User might already exist, attempting login..."
fi

echo ""

# Step 2: Login
echo "Step 2: Authenticate User"
echo "------------------------"
LOGIN_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/auth/login" \
  -H "Content-Type: application/json" \
  -d '{
    "email": "'$EMAIL'",
    "password": "'$PASSWORD'"
  }')

ACCESS_TOKEN=$(echo "$LOGIN_RESPONSE" | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)

if [ -n "$ACCESS_TOKEN" ]; then
    print_status "Authentication successful"
    print_info "Token: ${ACCESS_TOKEN:0:20}..."
else
    print_error "Authentication failed"
    echo "$LOGIN_RESPONSE"
    exit 1
fi

echo ""

# Step 3: Get test credit cards
echo "Step 3: Get Test Credit Cards"
echo "------------------------"
CARDS_RESPONSE=$(curl -s -X GET "$BASE_URL/api/v1/dev/billing/test_cards")

if echo "$CARDS_RESPONSE" | grep -q "4242424242424242"; then
    print_status "Test cards retrieved"
    echo "$CARDS_RESPONSE" | jq '.cards[0]' 2>/dev/null || echo "$CARDS_RESPONSE"
else
    print_error "Failed to get test cards"
fi

echo ""

# Step 4: Get available plans
echo "Step 4: Get Available Plans"
echo "------------------------"
PLANS_RESPONSE=$(curl -s -X GET "$BASE_URL/api/v1/billing/plans" \
  -H "Authorization: Bearer $ACCESS_TOKEN")

if echo "$PLANS_RESPONSE" | grep -q "plans"; then
    print_status "Plans retrieved successfully"
    echo "$PLANS_RESPONSE" | jq '.plans[] | {id: .id, name: .name, price: .price}' 2>/dev/null || echo "Plans available"
else
    print_info "Plans endpoint returned: $PLANS_RESPONSE"
fi

echo ""

# Step 5: Check current subscription
echo "Step 5: Check Current Subscription"
echo "------------------------"
SUB_RESPONSE=$(curl -s -X GET "$BASE_URL/api/v1/billing/subscription" \
  -H "Authorization: Bearer $ACCESS_TOKEN")

if echo "$SUB_RESPONSE" | grep -q "subscription"; then
    print_status "Subscription status retrieved"
    echo "$SUB_RESPONSE" | jq '{status: .subscription.status, plan: .subscription.plan_id}' 2>/dev/null || echo "$SUB_RESPONSE"
else
    print_info "No active subscription"
fi

echo ""

# Step 6: Create checkout session
echo "Step 6: Create Checkout Session"
echo "------------------------"
CHECKOUT_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/billing/checkout" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "plan_id": "professional",
    "success_url": "http://localhost:4002/billing/success",
    "cancel_url": "http://localhost:4002/billing/cancel"
  }')

SESSION_ID=$(echo "$CHECKOUT_RESPONSE" | grep -o '"session_id":"[^"]*' | cut -d'"' -f4)

if [ -n "$SESSION_ID" ]; then
    print_status "Checkout session created"
    print_info "Session ID: $SESSION_ID"
    CHECKOUT_URL=$(echo "$CHECKOUT_RESPONSE" | grep -o '"url":"[^"]*' | cut -d'"' -f4)
    print_info "Checkout URL: $CHECKOUT_URL"
else
    print_info "Checkout response: $CHECKOUT_RESPONSE"
fi

echo ""

# Step 7: Simulate payment (dev only)
echo "Step 7: Simulate Payment Completion"
echo "------------------------"
if [ -n "$SESSION_ID" ]; then
    PAYMENT_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/dev/billing/simulate_payment" \
      -H "Authorization: Bearer $ACCESS_TOKEN" \
      -H "Content-Type: application/json" \
      -d '{
        "session_id": "'$SESSION_ID'",
        "payment_status": "succeeded"
      }')

    if echo "$PAYMENT_RESPONSE" | grep -q "success"; then
        print_status "Payment simulated successfully"
        echo "$PAYMENT_RESPONSE" | jq '.subscription' 2>/dev/null || echo "$PAYMENT_RESPONSE"
    else
        print_error "Payment simulation failed"
        echo "$PAYMENT_RESPONSE"
    fi
else
    print_info "Skipping payment simulation (no session ID)"
fi

echo ""

# Step 8: Check usage
echo "Step 8: Check Usage Metrics"
echo "------------------------"
USAGE_RESPONSE=$(curl -s -X GET "$BASE_URL/api/v1/billing/usage" \
  -H "Authorization: Bearer $ACCESS_TOKEN")

if echo "$USAGE_RESPONSE" | grep -q "usage"; then
    print_status "Usage metrics retrieved"
    echo "$USAGE_RESPONSE" | jq '.usage' 2>/dev/null || echo "Usage data available"
else
    print_info "Usage response: $USAGE_RESPONSE"
fi

echo ""

# Step 9: Check quota
echo "Step 9: Check Analysis Quota"
echo "------------------------"
QUOTA_RESPONSE=$(curl -s -X GET "$BASE_URL/api/v1/billing/quota/analysis" \
  -H "Authorization: Bearer $ACCESS_TOKEN")

if echo "$QUOTA_RESPONSE" | grep -q "available"; then
    print_status "Quota check successful"
    echo "$QUOTA_RESPONSE" | jq '{available: .available, limit: .limit, used: .used}' 2>/dev/null || echo "$QUOTA_RESPONSE"
else
    print_info "Quota response: $QUOTA_RESPONSE"
fi

echo ""

# Step 10: Generate test invoice
echo "Step 10: Generate Test Invoice"
echo "------------------------"
INVOICE_RESPONSE=$(curl -s -X POST "$BASE_URL/api/v1/dev/billing/generate_invoice" \
  -H "Authorization: Bearer $ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{
    "amount": 9900,
    "plan": "professional"
  }')

if echo "$INVOICE_RESPONSE" | grep -q "inv_sandbox"; then
    print_status "Test invoice generated"
    echo "$INVOICE_RESPONSE" | jq '{id: .id, amount: .amount_due, status: .status}' 2>/dev/null || echo "$INVOICE_RESPONSE"
else
    print_info "Invoice response: $INVOICE_RESPONSE"
fi

echo ""

# Step 11: List invoices
echo "Step 11: List Invoices"
echo "------------------------"
INVOICES_RESPONSE=$(curl -s -X GET "$BASE_URL/api/v1/billing/invoices" \
  -H "Authorization: Bearer $ACCESS_TOKEN")

if echo "$INVOICES_RESPONSE" | grep -q "invoices"; then
    print_status "Invoices retrieved"
    echo "$INVOICES_RESPONSE" | jq '.invoices[0]' 2>/dev/null || echo "Invoices available"
else
    print_info "Invoices response: $INVOICES_RESPONSE"
fi

echo ""

# Summary
echo "=================================================="
echo "TEST SUMMARY"
echo "=================================================="
print_info "Base URL: $BASE_URL"
print_info "Test User: $EMAIL"
if [ -n "$ACCESS_TOKEN" ]; then
    print_status "Authentication: SUCCESS"
    print_info "Bearer Token: ${ACCESS_TOKEN:0:30}..."
    echo ""
    echo "To test in Swagger UI:"
    echo "1. Open: $BASE_URL/api/swaggerui"
    echo "2. Click 'Authorize' button"
    echo "3. Enter token in 'BearerAuth' field: $ACCESS_TOKEN"
    echo "4. Click 'Authorize' and 'Close'"
    echo "5. All API endpoints are now authenticated!"
else
    print_error "Authentication: FAILED"
fi

echo ""
echo "Available Test Cards:"
echo "- 4242 4242 4242 4242 (Success)"
echo "- 4000 0000 0000 0002 (Decline)"
echo "- 4000 0025 0000 3155 (3D Secure)"
echo ""
echo "=================================================="
echo "✨ Test Complete!"