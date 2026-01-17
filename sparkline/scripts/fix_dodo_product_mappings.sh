#!/bin/bash
# Fix Dodo product mappings on staging
# Date: 2026-01-17
# Issue: Wrong product IDs in database causing 422 errors

set -e

echo "🏹 ARCHER SUPREME - Fixing Dodo Product Mappings on Staging"
echo "=============================================="
echo ""

# Check if we're targeting the right app
APP_NAME="${1:-sparkline}"
echo "Target app: $APP_NAME"
echo ""

# Create the SQL fix commands
SQL_FIX=$(cat <<'EOF'
-- Fix starter package product ID
UPDATE provider_product_mappings
SET external_product_id = 'pdt_0NVgfw3xekACXtEBDfnWf',
    updated_at = NOW()
WHERE provider = 'dodo'
  AND environment = 'test'
  AND internal_package_id = 'starter';

-- Fix pro package product ID
UPDATE provider_product_mappings
SET external_product_id = 'pdt_0NW0UkePdYk623AZeRwpZ',
    updated_at = NOW()
WHERE provider = 'dodo'
  AND environment = 'test'
  AND internal_package_id = 'pro';

-- Verify the fix
SELECT
  internal_package_id as package,
  external_product_id as product_id,
  environment,
  enabled,
  updated_at
FROM provider_product_mappings
WHERE provider = 'dodo'
  AND environment = 'test'
ORDER BY internal_package_id;
EOF
)

echo "SQL to execute:"
echo "$SQL_FIX"
echo ""
echo "Connecting to database..."
echo ""

# Execute via fly postgres
fly postgres connect -a "${APP_NAME}-db" -c "$SQL_FIX"

echo ""
echo "✅ Product mappings fixed!"
echo ""
echo "Testing checkout endpoint..."
echo ""

# Test if JWT_TOKEN is set
if [ -z "$JWT_TOKEN" ]; then
  echo "⚠️  JWT_TOKEN not set. Skipping checkout test."
  echo "Set JWT_TOKEN and run:"
  echo "  curl -X POST https://api.viral.expert/api/v1/billing/checkout \\"
  echo "    -H 'Authorization: Bearer \$JWT_TOKEN' \\"
  echo "    -H 'Content-Type: application/json' \\"
  echo "    -d '{\"package_id\": \"starter\"}'"
else
  # Test the checkout endpoint
  RESPONSE=$(curl -s -X POST https://api.viral.expert/api/v1/billing/checkout \
    -H "Authorization: Bearer $JWT_TOKEN" \
    -H "Content-Type: application/json" \
    -d '{"package_id": "starter"}' | jq '.')

  echo "$RESPONSE"

  # Check if successful
  if echo "$RESPONSE" | grep -q "checkout_url"; then
    echo ""
    echo "✅ CHECKOUT WORKING!"
  else
    echo ""
    echo "❌ Checkout still failing. Check the response above."
  fi
fi

echo ""
echo "🏹 ARCHER SUPREME - Mission Complete!"