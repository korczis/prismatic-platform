#!/bin/bash

# CRITICAL PRODUCTION FIX: Dodo Checkout Simulation Bug
# This script deploys the fix for the Dodo checkout simulation issue
# where production was creating simulated sessions despite having a valid API key

set -e

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🚨 CRITICAL PRODUCTION FIX: Dodo Checkout Simulation Bug"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "PROBLEM: Production creating simulated sessions despite valid Dodo API key"
echo "ROOT CAUSE: DodoClient falling back to simulation for test environment"
echo "FIX: Only simulate when DODO_SIMULATE=true OR no API key exists"
echo ""
echo "Files modified:"
echo "  - lib/sparkline/billing/providers/dodo_client.ex"
echo "  - test/sparkline/billing/providers/dodo_client_integration_test.exs"
echo ""

# Check current branch
BRANCH=$(git branch --show-current)
echo "Current branch: $BRANCH"
echo ""

# Show modified files
echo "Modified files:"
git diff --name-only
echo ""

# Run tests for the fixed module
echo "Running integration tests..."
mix test test/sparkline/billing/providers/dodo_client_integration_test.exs || {
    echo "❌ Tests failed. Please review the test output above."
    exit 1
}
echo "✅ Integration tests passed"
echo ""

# Compile with warnings as errors
echo "Compiling with strict warnings..."
mix compile --warnings-as-errors || {
    echo "❌ Compilation failed. Please fix the warnings above."
    exit 1
}
echo "✅ Compilation successful"
echo ""

# Deploy to staging first
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📦 DEPLOYMENT STEPS"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "1. Deploy to STAGING first:"
echo "   fly deploy --app prismatic-staging"
echo ""
echo "2. Verify in staging logs that simulation stops:"
echo "   fly logs --app prismatic-staging | grep -i 'dodo\|checkout\|simulated'"
echo ""
echo "3. Test checkout in staging:"
echo "   curl -X POST https://prismatic-staging.fly.dev/api/v1/billing/checkout \\"
echo "     -H 'Authorization: Bearer YOUR_TOKEN' \\"
echo "     -H 'Content-Type: application/json' \\"
echo "     -d '{\"package_id\": \"starter\"}'"
echo ""
echo "4. If staging is OK, deploy to PRODUCTION:"
echo "   fly deploy --app prismatic"
echo ""
echo "5. Monitor production logs:"
echo "   fly logs --app prismatic | grep -i 'dodo\|checkout\|simulated'"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🔍 VERIFICATION CHECKLIST"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "After deployment, verify:"
echo "  [ ] No more 'Creating simulated Dodo checkout session' in logs"
echo "  [ ] Real API calls being made (may see connection errors if API down)"
echo "  [ ] 'DodoClient configuration status' shows api_key_configured: true"
echo "  [ ] Checkout URLs point to real Dodo domains (not simulated)"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Press ENTER to confirm you're ready to deploy to staging..."
read -r

# Deploy to staging
echo "Deploying to staging..."
fly deploy --app prismatic-staging

echo ""
echo "✅ Deployment to staging complete!"
echo ""
echo "Please verify staging is working correctly before deploying to production."
echo "When ready, run: fly deploy --app prismatic"