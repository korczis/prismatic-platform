#!/bin/bash
# Test script to verify subscription page functionality

echo "=== Subscription Page Manual Test ==="
echo ""
echo "Testing the /app/subscription LiveView implementation"
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${YELLOW}Prerequisites:${NC}"
echo "1. Server running: mix phx.server"
echo "2. Database setup: mix ecto.setup"
echo ""

echo -e "${YELLOW}Test Steps:${NC}"
echo ""

echo "1. Navigate to http://localhost:4000/app/subscription"
echo "   - Should redirect to /auth/log-in if not authenticated"
echo ""

echo "2. Register a new user at /auth/sign-up"
echo "   - Use a strong password (e.g., Password123!@#)"
echo ""

echo "3. After login, go to /app/subscription"
echo "   - Should see 'Subscription Management' header"
echo "   - Should see 'Current Plan' section with Free Plan details"
echo "   - Should see 'Available Plans' section with pricing"
echo "   - Should see 'Billing & Payment' section"
echo ""

echo "4. Test 'Manage Billing' button"
echo "   - Click the button"
echo "   - Should redirect to external billing portal URL (Dodo placeholder)"
echo ""

echo "5. Test 'Change Plan' buttons"
echo "   - Click on a plan upgrade button"
echo "   - Should redirect to external checkout URL (Dodo placeholder)"
echo ""

echo -e "${GREEN}Expected Results:${NC}"
echo "✓ Page loads with subscription data"
echo "✓ Shows current plan (Free by default)"
echo "✓ Displays available plans from LedgerIntegration"
echo "✓ Manage Billing creates portal session"
echo "✓ Change Plan creates checkout session"
echo ""

echo -e "${YELLOW}API Endpoints Used:${NC}"
echo "• Billing.get_or_create_subscription/1 - Load subscription"
echo "• LedgerIntegration.get_plans/0 - Load available plans"
echo "• Dodo.create_portal_session/2 - Billing management"
echo "• Dodo.create_checkout_session/4 - Plan changes"
echo ""

echo "Run tests with: mix test test/sparkline_web/live/app/subscription_live_test.exs"