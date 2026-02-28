#!/bin/bash
# Prismatic OSINT Platform Deployment Script for Fly.io
# ARCHER Command Center Strategic Deployment Automation

set -Eeuo pipefail

echo "🏛️ ARCHER COMMAND CENTER - PRISMATIC OSINT DEPLOYMENT"
echo "=========================================================="
echo "Strategic Objective: Deploy Prismatic OSINT Platform to Fly.io"
echo "Target Region: Frankfurt (fra)"
echo "Platform: Phoenix/Elixir Production Release"
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Check prerequisites
echo -e "${BLUE}Phase 1: Pre-deployment Validation${NC}"
echo "Checking prerequisites..."

# Check if fly CLI is installed
if ! command -v fly &> /dev/null; then
    echo -e "${RED}Error: Fly CLI not found. Please install with: brew install flyctl${NC}"
    exit 1
fi

# Check if logged in to Fly.io
if ! fly auth whoami &> /dev/null; then
    echo -e "${YELLOW}Warning: Not logged in to Fly.io. Please run: fly auth login${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Fly CLI installed and authenticated${NC}"

# Build and test application
echo -e "${BLUE}Phase 2: Application Build and Validation${NC}"
echo "Building and testing application..."

# Clean and fetch dependencies
echo "Fetching dependencies..."
mix deps.get --only prod

# Compile application
echo "Compiling application..."
MIX_ENV=prod mix compile

# Build web assets
echo "Building web assets..."
cd apps/prismatic_web && MIX_ENV=prod mix assets.deploy && cd ../..

echo -e "${GREEN}✓ Application built successfully${NC}"

# Generate secrets if needed
echo -e "${BLUE}Phase 3: Secret Key Generation${NC}"
if [ -z "$SECRET_KEY_BASE" ]; then
    echo "Generating SECRET_KEY_BASE..."
    SECRET_KEY_BASE=$(mix phx.gen.secret)
    echo "Generated SECRET_KEY_BASE (set this as environment variable):"
    echo "$SECRET_KEY_BASE"
else
    echo -e "${GREEN}✓ SECRET_KEY_BASE already set${NC}"
fi

# Deploy to Fly.io
echo -e "${BLUE}Phase 4: Fly.io Deployment${NC}"
echo "Deploying to Fly.io..."

# Set secrets
echo "Setting production secrets..."
fly secrets set SECRET_KEY_BASE="$SECRET_KEY_BASE" \
    MIX_ENV=prod \
    PHX_HOST=prismatic-osint-platform.fly.dev \
    PORT=8080

# Create PostgreSQL database if needed
echo "Checking for PostgreSQL database..."
if ! fly postgres list | grep -q "prismatic-osint-db"; then
    echo "Creating PostgreSQL database..."
    fly postgres create --name prismatic-osint-db --region fra

    # Attach database to app
    echo "Attaching database to application..."
    fly postgres attach prismatic-osint-db
else
    echo -e "${GREEN}✓ PostgreSQL database already exists${NC}"
fi

# Deploy the application
echo "Deploying application to Fly.io..."
fly deploy --dockerfile Dockerfile.prod --remote-only

# Check deployment status
echo -e "${BLUE}Phase 5: Deployment Verification${NC}"
echo "Verifying deployment..."

# Wait for deployment to be healthy
echo "Waiting for application to be healthy..."
sleep 30

# Check health endpoint
APP_URL="https://prismatic-osint-platform.fly.dev"
if curl -f "$APP_URL/health" > /dev/null 2>&1; then
    echo -e "${GREEN}✓ Application is healthy and responsive${NC}"
    echo ""
    echo "🎯 DEPLOYMENT SUCCESSFUL!"
    echo "=========================================="
    echo "Production URL: $APP_URL"
    echo "Health Check: $APP_URL/health"
    echo "OSINT Platform: $APP_URL/osint"
    echo "Dashboard: $APP_URL/dashboard"
    echo ""
    echo "🏛️ ARCHER Command Center: Mission accomplished."
    echo "Prismatic OSINT Platform is now operational."
else
    echo -e "${YELLOW}Warning: Health check failed. Checking status...${NC}"
    fly status
    echo ""
    echo "App URL: $APP_URL"
    echo "Check logs with: fly logs"
fi

echo ""
echo "Deployment script completed."