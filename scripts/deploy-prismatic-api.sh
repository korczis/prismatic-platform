#!/bin/bash
set -euo pipefail
# =============================================================================
# Deploy Prismatic API to Fly.io
# =============================================================================
# This script deploys the Prismatic API service to Fly.io platform
# Usage: ./scripts/deploy-prismatic-api.sh [staging|production]
# =============================================================================

set -euo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default environment
ENVIRONMENT="${1:-staging}"

echo -e "${BLUE}==============================================================================${NC}"
echo -e "${BLUE}Deploying Prismatic API to Fly.io (${ENVIRONMENT})${NC}"
echo -e "${BLUE}==============================================================================${NC}"

# Check if Fly CLI is installed
if ! command -v fly &> /dev/null; then
    echo -e "${RED}Error: Fly CLI is not installed. Please install it first:${NC}"
    echo "curl -L https://fly.io/install.sh | sh"
    exit 1
fi

# Set app name based on environment
if [ "$ENVIRONMENT" = "production" ]; then
    APP_NAME="prismatic-api"
    CONFIG_FILE="fly-api.toml"
    echo -e "${YELLOW}⚠️  Production deployment - are you sure? (y/N)${NC}"
    read -r confirm
    if [ "$confirm" != "y" ] && [ "$confirm" != "Y" ]; then
        echo -e "${YELLOW}Deployment cancelled.${NC}"
        exit 0
    fi
elif [ "$ENVIRONMENT" = "staging" ]; then
    APP_NAME="prismatic-api-staging"
    CONFIG_FILE="fly-api.toml"
else
    echo -e "${RED}Error: Invalid environment. Use 'staging' or 'production'.${NC}"
    exit 1
fi

# Step 1: Check if app exists, create if not
echo -e "${BLUE}Step 1: Checking Fly app '${APP_NAME}'...${NC}"
if fly apps list | grep -q "^${APP_NAME}"; then
    echo -e "${GREEN}✓ App '${APP_NAME}' exists${NC}"
else
    echo -e "${YELLOW}Creating new app '${APP_NAME}'...${NC}"
    fly apps create "${APP_NAME}" --org personal
    echo -e "${GREEN}✓ App created${NC}"
fi

# Step 2: Set secrets (only if not already set)
echo -e "${BLUE}Step 2: Configuring secrets...${NC}"

# Check if SECRET_KEY_BASE is set
if ! fly secrets list --app "${APP_NAME}" | grep -q "SECRET_KEY_BASE"; then
    echo -e "${YELLOW}Setting SECRET_KEY_BASE...${NC}"
    SECRET_KEY_BASE=$(openssl rand -hex 64)
    fly secrets set SECRET_KEY_BASE="${SECRET_KEY_BASE}" --app "${APP_NAME}"
    echo -e "${GREEN}✓ SECRET_KEY_BASE set${NC}"
else
    echo -e "${GREEN}✓ SECRET_KEY_BASE already configured${NC}"
fi

# Check if DATABASE_URL is set (if needed for caching)
if ! fly secrets list --app "${APP_NAME}" | grep -q "DATABASE_URL"; then
    echo -e "${YELLOW}Note: DATABASE_URL not set. API will run in stateless mode.${NC}"
fi

# Step 3: Create/attach PostgreSQL database (optional, for metadata storage)
echo -e "${BLUE}Step 3: Database configuration...${NC}"
if [ "$ENVIRONMENT" = "production" ]; then
    if ! fly postgres list --app "${APP_NAME}" 2>/dev/null | grep -q "prismatic-api-db"; then
        echo -e "${YELLOW}Would you like to create a PostgreSQL database for metadata? (y/N)${NC}"
        read -r create_db
        if [ "$create_db" = "y" ] || [ "$create_db" = "Y" ]; then
            fly postgres create --name "prismatic-api-db" --region fra --initial-cluster-size 1 --vm-size shared-cpu-1x --volume-size 1
            fly postgres attach prismatic-api-db --app "${APP_NAME}"
            echo -e "${GREEN}✓ Database created and attached${NC}"
        fi
    else
        echo -e "${GREEN}✓ Database already configured${NC}"
    fi
fi

# Step 4: Create volume for cache/telemetry data
echo -e "${BLUE}Step 4: Creating persistent volume...${NC}"
if ! fly volumes list --app "${APP_NAME}" | grep -q "prismatic_api_cache"; then
    fly volumes create prismatic_api_cache --app "${APP_NAME}" --region fra --size 1
    echo -e "${GREEN}✓ Volume created${NC}"
else
    echo -e "${GREEN}✓ Volume already exists${NC}"
fi

# Step 5: Build and deploy
echo -e "${BLUE}Step 5: Building and deploying application...${NC}"

# Ensure we're in the project root
cd "$(dirname "$0")/.."

# Run tests first
echo -e "${YELLOW}Running API tests...${NC}"
if mix test apps/prismatic_api/test --warnings-as-errors; then
    echo -e "${GREEN}✓ Tests passed${NC}"
else
    echo -e "${RED}✗ Tests failed. Fix issues before deployment.${NC}"
    exit 1
fi

# Deploy to Fly
echo -e "${YELLOW}Deploying to Fly.io...${NC}"
if [ "$ENVIRONMENT" = "staging" ]; then
    # For staging, modify the config on the fly
    cp "${CONFIG_FILE}" "${CONFIG_FILE}.tmp"
    sed -i.bak "s/app = 'prismatic-api'/app = 'prismatic-api-staging'/" "${CONFIG_FILE}.tmp"
    sed -i.bak "s/PHX_HOST = 'prismatic-api.fly.dev'/PHX_HOST = 'prismatic-api-staging.fly.dev'/" "${CONFIG_FILE}.tmp"
    fly deploy --config "${CONFIG_FILE}.tmp" --app "${APP_NAME}"
    rm "${CONFIG_FILE}.tmp" "${CONFIG_FILE}.tmp.bak"
else
    fly deploy --config "${CONFIG_FILE}" --app "${APP_NAME}"
fi

# Step 6: Verify deployment
echo -e "${BLUE}Step 6: Verifying deployment...${NC}"

# Wait for deployment to stabilize
echo -e "${YELLOW}Waiting for service to start...${NC}"
sleep 10

# Check health endpoint
API_URL="https://${APP_NAME}.fly.dev"
if curl -s "${API_URL}/api/v1/health" | grep -q "ok"; then
    echo -e "${GREEN}✓ Health check passed${NC}"
else
    echo -e "${RED}✗ Health check failed${NC}"
    echo -e "${YELLOW}Checking logs...${NC}"
    fly logs --app "${APP_NAME}" --instance 1 --lines 50
fi

# Check endpoint discovery
echo -e "${YELLOW}Checking endpoint discovery...${NC}"
ENDPOINTS=$(curl -s "${API_URL}/api/v1/endpoints" | jq '.count // 0')
echo -e "${GREEN}✓ Discovered ${ENDPOINTS} API endpoints${NC}"

# Print summary
echo -e "${BLUE}==============================================================================${NC}"
echo -e "${GREEN}Deployment Complete!${NC}"
echo -e "${BLUE}==============================================================================${NC}"
echo -e "App Name:    ${APP_NAME}"
echo -e "Environment: ${ENVIRONMENT}"
echo -e "API URL:     ${API_URL}"
echo -e "Swagger UI:  ${API_URL}/api/swaggerui"
echo -e "Health:      ${API_URL}/api/v1/health"
echo -e "Endpoints:   ${API_URL}/api/v1/endpoints"
echo ""
echo -e "${BLUE}Useful commands:${NC}"
echo -e "  fly logs --app ${APP_NAME}           # View logs"
echo -e "  fly status --app ${APP_NAME}         # Check status"
echo -e "  fly ssh console --app ${APP_NAME}    # SSH into container"
echo -e "  fly scale count 2 --app ${APP_NAME}  # Scale to 2 instances"
echo ""
echo -e "${YELLOW}To test the API:${NC}"
echo "  curl ${API_URL}/api/v1/health"
echo "  curl ${API_URL}/api/v1/endpoints | jq ."
echo ""
echo -e "${GREEN}Visit Swagger UI at: ${API_URL}/api/swaggerui${NC}"