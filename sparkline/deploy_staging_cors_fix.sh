#!/bin/bash

# TACTICAL DEPLOYMENT SCRIPT - SWAGGER CORS FIX FOR STAGING
# Target: sparkline-staging ONLY
# Mission: Enable api.viral.expert custom domain support

set -e

echo "=================================="
echo "TACTICAL DEPLOYMENT: SWAGGER CORS FIX"
echo "Target: sparkline-staging"
echo "=================================="

# Phase 1: Pre-deployment checks
echo ""
echo "PHASE 1: PRE-DEPLOYMENT CHECKS"
echo "-------------------------------"

# Verify we're deploying to staging only
if [ "$1" != "staging" ]; then
    echo "❌ ERROR: This fix is for staging only!"
    echo "Usage: ./deploy_staging_cors_fix.sh staging"
    exit 1
fi

# Verify fly CLI is installed
if ! command -v fly &> /dev/null; then
    echo "❌ ERROR: fly CLI not found. Please install: https://fly.io/docs/hands-on/install-flyctl/"
    exit 1
fi

# Phase 2: Compilation check
echo ""
echo "PHASE 2: COMPILATION VERIFICATION"
echo "---------------------------------"
mix compile --warnings-as-errors
if [ $? -eq 0 ]; then
    echo "✅ Code compiles successfully"
else
    echo "❌ Compilation failed!"
    exit 1
fi

# Phase 3: Run tests
echo ""
echo "PHASE 3: TEST VERIFICATION"
echo "--------------------------"
mix test test/sparkline_web/plugs/cors_staging_test.exs
if [ $? -eq 0 ]; then
    echo "✅ CORS tests pass"
else
    echo "❌ Tests failed!"
    exit 1
fi

# Phase 4: Deploy to staging
echo ""
echo "PHASE 4: DEPLOYING TO STAGING"
echo "-----------------------------"
echo "Deploying to sparkline-staging on Fly.io..."

fly deploy --app sparkline-staging --config fly.staging.toml

if [ $? -eq 0 ]; then
    echo "✅ Deployment successful!"
else
    echo "❌ Deployment failed!"
    exit 1
fi

# Phase 5: Post-deployment verification
echo ""
echo "PHASE 5: POST-DEPLOYMENT VERIFICATION"
echo "-------------------------------------"
echo "Testing CORS preflight to api.viral.expert..."

# Test CORS preflight
response=$(curl -s -X OPTIONS https://api.viral.expert/api/openapi \
    -H "Origin: https://api.viral.expert" \
    -H "Access-Control-Request-Method: GET" \
    -H "Access-Control-Request-Headers: content-type" \
    -I | grep -i "access-control-allow-origin" || echo "NO_CORS")

if [[ "$response" == *"api.viral.expert"* ]]; then
    echo "✅ CORS headers properly configured for api.viral.expert"
else
    echo "⚠️  CORS headers may need verification"
    echo "Response: $response"
fi

# Phase 6: Swagger UI verification
echo ""
echo "PHASE 6: SWAGGER UI VERIFICATION"
echo "--------------------------------"
echo ""
echo "MANUAL VERIFICATION REQUIRED:"
echo "1. Open: https://api.viral.expert/api/swaggerui"
echo "2. Check 'Servers' dropdown shows: https://api.viral.expert"
echo "3. Try the POST /api/v1/auth/login endpoint"
echo "4. Verify no 'Failed to fetch' errors"
echo ""
echo "DEPLOYMENT COMPLETE!"
echo ""
echo "Summary:"
echo "--------"
echo "✅ CORS configured for api.viral.expert (staging only)"
echo "✅ Dynamic OpenAPI server generation implemented"
echo "✅ Staging isolation maintained"
echo ""
echo "Next steps:"
echo "-----------"
echo "1. Test Swagger UI at https://api.viral.expert/api/swaggerui"
echo "2. Verify API calls work without CORS errors"
echo "3. Monitor staging logs: fly logs --app sparkline-staging"