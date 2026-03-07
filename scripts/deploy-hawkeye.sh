#!/bin/bash
set -euo pipefail
# =============================================================================
# HAWKEYE Deployment Script - ONLY hawkeye-app.fly.dev
# =============================================================================
# Usage: ./scripts/deploy-hawkeye.sh
#
# CRITICAL: This script ONLY deploys to hawkeye-app.fly.dev
# For prismatic-prod deployments, use: fly deploy --config fly.toml
# =============================================================================

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}=============================================${NC}"
echo -e "${GREEN}HAWKEYE Deployment to hawkeye-app.fly.dev${NC}"
echo -e "${GREEN}=============================================${NC}"
echo ""

# Confirm deployment target
echo -e "${YELLOW}Target:${NC} hawkeye-app.fly.dev"
echo -e "${YELLOW}Config:${NC} fly.hawkeye.toml"
echo ""

read -p "Deploy to hawkeye-app? (yes/no): " confirm
if [ "$confirm" != "yes" ]; then
  echo -e "${RED}Deployment cancelled.${NC}"
  exit 1
fi

# Check if fly.hawkeye.toml exists
if [ ! -f "fly.hawkeye.toml" ]; then
  echo -e "${RED}ERROR: fly.hawkeye.toml not found!${NC}"
  exit 1
fi

# Deploy
echo -e "${GREEN}Deploying to hawkeye-app...${NC}"
fly deploy --config fly.hawkeye.toml --app hawkeye-app

echo ""
echo -e "${GREEN}=============================================${NC}"
echo -e "${GREEN}Deployment Complete!${NC}"
echo -e "${GREEN}=============================================${NC}"
echo ""
echo -e "${YELLOW}URL:${NC} https://hawkeye-app.fly.dev"
echo ""
echo "Check status:"
echo "  fly status --app hawkeye-app"
echo "  fly logs --app hawkeye-app"
