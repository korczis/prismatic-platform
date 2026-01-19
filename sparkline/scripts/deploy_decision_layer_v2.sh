#!/bin/bash

# Decision Layer V2 Staging Deployment Script
# This script deploys the Decision Layer V2 feature to staging with safety checks

set -e  # Exit on error

echo "========================================="
echo "Decision Layer V2 - Staging Deployment"
echo "========================================="

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
APP_NAME="sparkline-staging"
STAGING_URL="https://api.viral.expert"

echo -e "\n${YELLOW}Step 1: Running tests...${NC}"
echo "----------------------------------------"

# Run Decision Layer V2 tests
echo "Running Decision Layer V2 unit tests..."
mix test test/sparkline/analysis/decision_layer_v2_test.exs

echo "Running Decision Layer V2 integration tests..."
mix test test/sparkline_web/controllers/api/v1/decision_layer_v2_integration_test.exs

echo -e "${GREEN}✓ All tests passed${NC}"

echo -e "\n${YELLOW}Step 2: Building release...${NC}"
echo "----------------------------------------"

# Ensure we're in production mode for the build
export MIX_ENV=prod

# Compile with optimizations
mix deps.get --only prod
mix compile

echo -e "${GREEN}✓ Build complete${NC}"

echo -e "\n${YELLOW}Step 3: Deploying to staging...${NC}"
echo "----------------------------------------"

# Deploy to Fly.io staging
echo "Deploying to ${APP_NAME} on Fly.io..."
fly deploy --config fly.staging.toml --app ${APP_NAME}

echo -e "${GREEN}✓ Deployment complete${NC}"

echo -e "\n${YELLOW}Step 4: Verifying deployment...${NC}"
echo "----------------------------------------"

# Wait for deployment to stabilize
echo "Waiting for deployment to stabilize (30 seconds)..."
sleep 30

# Test 1: Verify endpoint is responsive
echo "Testing endpoint availability..."
response=$(curl -s -o /dev/null -w "%{http_code}" "${STAGING_URL}/api/v1/health" || echo "000")

if [ "$response" = "200" ]; then
    echo -e "${GREEN}✓ Health check passed${NC}"
else
    echo -e "${RED}✗ Health check failed (HTTP $response)${NC}"
    exit 1
fi

# Test 2: Verify Decision Layer V2 is OFF by default
echo "Testing Decision Layer V2 default state (should be OFF)..."
test_response=$(curl -s -X POST "${STAGING_URL}/api/v1/analyze_jwt?wait=false" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer test-token" \
    -d '{"content": "Test"}' || echo "{}")

if echo "$test_response" | grep -q "decision_layer"; then
    echo -e "${RED}✗ Decision Layer V2 is ON by default (should be OFF)${NC}"
    exit 1
else
    echo -e "${GREEN}✓ Decision Layer V2 is OFF by default${NC}"
fi

echo -e "\n${YELLOW}Step 5: Feature flag verification...${NC}"
echo "----------------------------------------"

# Display feature flag instructions
cat << EOF
Feature Flag Control Methods:

1. PER-REQUEST CONTROL (highest priority):
   curl -X POST ${STAGING_URL}/api/v1/analyze_jwt \\
     -H "X-Decision-Layer: v2" \\
     -H "Authorization: Bearer <token>" \\
     -d '{"content": "..."}'

2. GLOBAL ENABLE (environment variable):
   fly secrets set DECISION_LAYER_V2=1 --app ${APP_NAME}

3. GLOBAL DISABLE (default):
   fly secrets unset DECISION_LAYER_V2 --app ${APP_NAME}

EOF

echo -e "\n${YELLOW}Step 6: Kill switch procedures...${NC}"
echo "----------------------------------------"

cat << EOF
KILL SWITCH PROCEDURES:

IMMEDIATE DISABLE (per-request):
- Stop sending X-Decision-Layer header
- Takes effect immediately

GLOBAL DISABLE (environment):
- Run: fly secrets unset DECISION_LAYER_V2 --app ${APP_NAME}
- Takes effect within 30 seconds

FULL ROLLBACK (if critical issues):
- Run: git revert HEAD && fly deploy --app ${APP_NAME}
- Reverts entire deployment

EOF

echo -e "\n${GREEN}=========================================${NC}"
echo -e "${GREEN}Deployment Successful!${NC}"
echo -e "${GREEN}=========================================${NC}"

echo -e "\n${YELLOW}Next Steps:${NC}"
echo "1. Test with Swagger UI at ${STAGING_URL}/api/swagger"
echo "2. Enable per-request with X-Decision-Layer: v2 header"
echo "3. Monitor logs: fly logs --app ${APP_NAME}"
echo "4. If stable, enable globally: fly secrets set DECISION_LAYER_V2=1 --app ${APP_NAME}"

echo -e "\n${YELLOW}Monitoring Commands:${NC}"
echo "- View logs: fly logs --app ${APP_NAME}"
echo "- SSH into app: fly ssh console --app ${APP_NAME}"
echo "- View metrics: fly dashboard --app ${APP_NAME}"

exit 0