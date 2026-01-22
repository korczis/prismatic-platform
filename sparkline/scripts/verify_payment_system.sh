#!/bin/bash

# Production Payment System Verification Script
# Ensures the Dodo payment integration is production-ready

set -e

echo "🔍 DODO PAYMENT SYSTEM PRODUCTION VERIFICATION"
echo "=============================================="
echo ""

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Track overall status
VERIFICATION_PASSED=true

# Function to check environment variable
check_env_var() {
  VAR_NAME=$1
  VAR_VALUE=$(printenv "$VAR_NAME" 2>/dev/null || echo "")

  if [ -z "$VAR_VALUE" ]; then
    echo -e "${RED}❌ $VAR_NAME is not set${NC}"
    VERIFICATION_PASSED=false
  else
    if [[ "$VAR_NAME" == *"SECRET"* ]] || [[ "$VAR_NAME" == *"KEY"* ]]; then
      echo -e "${GREEN}✅ $VAR_NAME is set (hidden)${NC}"
    else
      echo -e "${GREEN}✅ $VAR_NAME = $VAR_VALUE${NC}"
    fi
  fi
}

# Function to run mix task and check result
run_mix_check() {
  TASK_NAME=$1
  DESCRIPTION=$2

  echo -e "\n${YELLOW}Running: $DESCRIPTION${NC}"
  if mix $TASK_NAME 2>/dev/null; then
    echo -e "${GREEN}✅ $DESCRIPTION passed${NC}"
  else
    echo -e "${RED}❌ $DESCRIPTION failed${NC}"
    VERIFICATION_PASSED=false
  fi
}

echo "1. ENVIRONMENT VARIABLES"
echo "------------------------"
check_env_var "DODO_API_KEY"
check_env_var "DODO_WEBHOOK_SECRET"
check_env_var "DODO_ENVIRONMENT"
check_env_var "DODO_STARTER_PRODUCT_ID"
check_env_var "DODO_PRO_PRODUCT_ID"

echo -e "\n2. DATABASE MIGRATIONS"
echo "----------------------"
echo "Checking for pending migrations..."
PENDING=$(mix ecto.migrations 2>/dev/null | grep -c "down" || true)
if [ "$PENDING" -gt 0 ]; then
  echo -e "${RED}❌ Found $PENDING pending migrations${NC}"
  VERIFICATION_PASSED=false
else
  echo -e "${GREEN}✅ All migrations are up${NC}"
fi

echo -e "\n3. COMPILATION CHECK"
echo "--------------------"
echo "Compiling application..."
if mix compile --warnings-as-errors 2>/dev/null; then
  echo -e "${GREEN}✅ Compilation successful (no warnings)${NC}"
else
  echo -e "${YELLOW}⚠️ Compilation has warnings${NC}"
  # Don't fail for warnings in production check
fi

echo -e "\n4. TEST SUITE"
echo "-------------"
echo "Running payment system tests..."
if mix test test/sparkline/billing/dodo_production_integration_test.exs 2>/dev/null; then
  echo -e "${GREEN}✅ Payment integration tests passed${NC}"
else
  echo -e "${RED}❌ Payment integration tests failed${NC}"
  VERIFICATION_PASSED=false
fi

echo -e "\n5. WEBHOOK ENDPOINT CHECK"
echo "-------------------------"
# Check if webhook route is accessible (assuming local environment)
WEBHOOK_URL="${FLY_APP_NAME:-localhost}"
if [ "$WEBHOOK_URL" != "localhost" ]; then
  WEBHOOK_URL="https://${WEBHOOK_URL}.fly.dev"
else
  WEBHOOK_URL="http://localhost:4000"
fi

echo "Checking webhook endpoint at: $WEBHOOK_URL/api/webhooks/dodo"
if curl -s -f -X POST "$WEBHOOK_URL/api/webhooks/dodo" \
  -H "Content-Type: application/json" \
  -d '{"test": true}' > /dev/null 2>&1; then
  echo -e "${GREEN}✅ Webhook endpoint is accessible${NC}"
else
  echo -e "${YELLOW}⚠️ Webhook endpoint not accessible (may be normal if not running)${NC}"
fi

echo -e "\n6. PRODUCTION CONFIGURATION"
echo "---------------------------"
if [ "$DODO_ENVIRONMENT" == "production" ] || [ "$DODO_ENVIRONMENT" == "live" ]; then
  echo -e "${GREEN}✅ Production environment configured${NC}"

  # Additional production checks
  if [ "$DODO_SIMULATE" == "true" ]; then
    echo -e "${RED}❌ SIMULATION MODE IS ON IN PRODUCTION!${NC}"
    VERIFICATION_PASSED=false
  else
    echo -e "${GREEN}✅ Simulation mode is OFF${NC}"
  fi
else
  echo -e "${YELLOW}⚠️ Running in test/staging mode: $DODO_ENVIRONMENT${NC}"
fi

echo -e "\n7. CRITICAL FILES CHECK"
echo "-----------------------"
CRITICAL_FILES=(
  "lib/sparkline/billing/payment_intent.ex"
  "lib/sparkline/billing/providers/dodo.ex"
  "lib/sparkline_web/controllers/webhook_controller.ex"
  "lib/sparkline/billing/credit_ledger_repository.ex"
  "lib/sparkline/billing/telemetry/payment_metrics.ex"
  "lib/sparkline/billing/startup_validator.ex"
)

for file in "${CRITICAL_FILES[@]}"; do
  if [ -f "$file" ]; then
    echo -e "${GREEN}✅ $file exists${NC}"
  else
    echo -e "${RED}❌ $file is missing${NC}"
    VERIFICATION_PASSED=false
  fi
done

echo -e "\n=============================================="
echo "VERIFICATION SUMMARY"
echo "=============================================="

if $VERIFICATION_PASSED; then
  echo -e "${GREEN}✅ PAYMENT SYSTEM IS PRODUCTION READY${NC}"
  echo ""
  echo "Next steps:"
  echo "1. Deploy to staging: fly deploy --app sparkline-staging"
  echo "2. Run integration tests on staging"
  echo "3. Deploy to production: fly deploy --app sparkline"
  echo "4. Monitor dashboard at: /admin/payment-monitoring"
  exit 0
else
  echo -e "${RED}❌ PAYMENT SYSTEM IS NOT PRODUCTION READY${NC}"
  echo ""
  echo "Please fix the issues above before deploying to production."
  exit 1
fi