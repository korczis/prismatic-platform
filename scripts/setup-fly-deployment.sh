#!/usr/bin/env bash
set -euo pipefail
# =============================================================================
# Fly.io Deployment Setup Script
# =============================================================================
# Automates initial deployment setup for Prismatic Perimeter
#
# Usage:
#   ./scripts/setup-fly-deployment.sh [staging|production]
#
# Prerequisites:
#   - Fly.io CLI installed (https://fly.io/install.sh)
#   - Authenticated: fly auth login
# =============================================================================

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Environment argument
ENVIRONMENT="${1:-staging}"

if [[ "$ENVIRONMENT" != "staging" && "$ENVIRONMENT" != "production" ]]; then
  echo -e "${RED}Error: Environment must be 'staging' or 'production'${NC}"
  echo "Usage: $0 [staging|production]"
  exit 1
fi

echo -e "${GREEN}===============================================${NC}"
echo -e "${GREEN}Fly.io Deployment Setup - ${ENVIRONMENT}${NC}"
echo -e "${GREEN}===============================================${NC}"
echo ""

# Configuration based on environment
if [[ "$ENVIRONMENT" == "staging" ]]; then
  APP_NAME="prismatic-staging"
  DB_NAME="prismatic-staging-db"
  CONFIG_FILE="fly.staging.toml"
  DB_VM_SIZE="shared-cpu-1x"
  DB_VOLUME_SIZE="10"
else
  APP_NAME="prismatic-production"
  DB_NAME="prismatic-production-db"
  CONFIG_FILE="fly.production.toml"
  DB_VM_SIZE="dedicated-cpu-2x"
  DB_VOLUME_SIZE="50"
fi

echo -e "${YELLOW}Configuration:${NC}"
echo "  App Name: $APP_NAME"
echo "  Database: $DB_NAME"
echo "  Config: $CONFIG_FILE"
echo ""

# Check if flyctl is installed
if ! command -v flyctl &> /dev/null; then
  echo -e "${RED}Error: flyctl CLI not found${NC}"
  echo "Install: curl -L https://fly.io/install.sh | sh"
  exit 1
fi

# Check if authenticated
if ! flyctl auth whoami &> /dev/null; then
  echo -e "${RED}Error: Not authenticated with Fly.io${NC}"
  echo "Run: flyctl auth login"
  exit 1
fi

echo -e "${GREEN}[1/6] Creating Fly.io application...${NC}"
if flyctl apps list | grep -q "$APP_NAME"; then
  echo -e "${YELLOW}App already exists: $APP_NAME${NC}"
else
  flyctl apps create "$APP_NAME" --org personal
  echo -e "${GREEN}✅ App created: $APP_NAME${NC}"
fi
echo ""

echo -e "${GREEN}[2/6] Provisioning PostgreSQL database...${NC}"
if flyctl postgres list | grep -q "$DB_NAME"; then
  echo -e "${YELLOW}Database already exists: $DB_NAME${NC}"
else
  flyctl postgres create \
    --name "$DB_NAME" \
    --region fra \
    --vm-size "$DB_VM_SIZE" \
    --volume-size "$DB_VOLUME_SIZE"
  echo -e "${GREEN}✅ Database created: $DB_NAME${NC}"
fi
echo ""

echo -e "${GREEN}[3/6] Attaching database to application...${NC}"
flyctl postgres attach \
  --app "$APP_NAME" \
  "$DB_NAME" || echo -e "${YELLOW}Database already attached${NC}"
echo ""

echo -e "${GREEN}[4/6] Generating secrets...${NC}"
SECRET_KEY_BASE=$(openssl rand -base64 48)
RELEASE_COOKIE=$(openssl rand -base64 48)

if [[ "$ENVIRONMENT" == "production" ]]; then
  JWT_SECRET=$(openssl rand -base64 48)
  MCP_TOKEN=$(openssl rand -base64 48)
else
  JWT_SECRET="staging-jwt-secret-change-in-production"
  MCP_TOKEN="staging-mcp-token-change-in-production"
fi

echo -e "${GREEN}✅ Secrets generated${NC}"
echo ""

echo -e "${GREEN}[5/6] Setting secrets...${NC}"
flyctl secrets set \
  --app "$APP_NAME" \
  SECRET_KEY_BASE="$SECRET_KEY_BASE" \
  RELEASE_COOKIE="$RELEASE_COOKIE" \
  JWT_SECRET="$JWT_SECRET" \
  MCP_TOKEN="$MCP_TOKEN"
echo -e "${GREEN}✅ Secrets configured${NC}"
echo ""

echo -e "${GREEN}[6/6] Deployment ready!${NC}"
echo ""
echo -e "${YELLOW}Next steps:${NC}"
echo ""
echo "1. Set additional secrets (optional):"
echo "   flyctl secrets set --app $APP_NAME ANTHROPIC_API_KEY=\"your-key\""
echo "   flyctl secrets set --app $APP_NAME OPENAI_API_KEY=\"your-key\""
echo "   flyctl secrets set --app $APP_NAME MAXMIND_LICENSE_KEY=\"your-key\""
echo ""
echo "2. Deploy the application:"
echo "   flyctl deploy --config $CONFIG_FILE"
echo ""
echo "3. Run database migrations:"
echo "   flyctl ssh console --app $APP_NAME -C \"/app/bin/prismatic eval 'Prismatic.Release.migrate()'\""
echo ""
echo "4. Verify deployment:"
echo "   curl https://$APP_NAME.fly.dev/health/ready"
echo ""
echo -e "${GREEN}===============================================${NC}"
echo -e "${GREEN}Setup complete! 🎉${NC}"
echo -e "${GREEN}===============================================${NC}"
