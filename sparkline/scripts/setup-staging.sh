#!/bin/bash

# Sparkline Staging Environment Setup Script
# This script creates a complete staging environment on Fly.io
# with full isolation from production

set -euo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
STAGING_APP="sparkline-staging"
STAGING_DB="sparkline-staging-db"
STAGING_VOLUME="sparkline_staging_data"
REGION="sjc"  # Same region as production for consistency
DB_SIZE="shared-cpu-1x"  # Smaller DB for staging
DB_MEMORY="256mb"

echo -e "${BLUE}=== Sparkline Staging Environment Setup ===${NC}"
echo -e "${BLUE}Creating isolated staging environment...${NC}\n"

# Check if flyctl is installed
if ! command -v flyctl &> /dev/null; then
    echo -e "${RED}Error: flyctl is not installed. Please install it first:${NC}"
    echo "curl -L https://fly.io/install.sh | sh"
    exit 1
fi

# Check if authenticated
if ! flyctl auth whoami &> /dev/null; then
    echo -e "${YELLOW}Not authenticated with Fly.io. Please login:${NC}"
    flyctl auth login
fi

# Function to check if app exists
app_exists() {
    flyctl apps list | grep -q "^$1\s" 2>/dev/null
}

# Function to check if database exists
db_exists() {
    flyctl postgres list | grep -q "^$1\s" 2>/dev/null
}

# 1. Create Staging App
echo -e "${BLUE}Step 1: Creating staging app...${NC}"
if app_exists "$STAGING_APP"; then
    echo -e "${YELLOW}App $STAGING_APP already exists. Skipping creation.${NC}"
else
    flyctl apps create "$STAGING_APP" --org personal
    echo -e "${GREEN}✓ Created app: $STAGING_APP${NC}"
fi

# 2. Create Staging Database
echo -e "\n${BLUE}Step 2: Creating staging database...${NC}"
if db_exists "$STAGING_DB"; then
    echo -e "${YELLOW}Database $STAGING_DB already exists. Skipping creation.${NC}"
else
    flyctl postgres create \
        --name "$STAGING_DB" \
        --org personal \
        --region "$REGION" \
        --vm-size "$DB_SIZE" \
        --initial-cluster-size 1 \
        --volume-size 1

    echo -e "${GREEN}✓ Created database: $STAGING_DB${NC}"

    # Wait for database to be ready
    echo "Waiting for database to be ready..."
    sleep 30
fi

# 3. Attach Database to Staging App
echo -e "\n${BLUE}Step 3: Attaching database to staging app...${NC}"
flyctl postgres attach "$STAGING_DB" --app "$STAGING_APP" || true
echo -e "${GREEN}✓ Database attached${NC}"

# 4. Create Volume for Staging App
echo -e "\n${BLUE}Step 4: Creating persistent volume for staging...${NC}"
if flyctl volumes list --app "$STAGING_APP" | grep -q "$STAGING_VOLUME"; then
    echo -e "${YELLOW}Volume $STAGING_VOLUME already exists. Skipping creation.${NC}"
else
    flyctl volumes create "$STAGING_VOLUME" \
        --app "$STAGING_APP" \
        --region "$REGION" \
        --size 1
    echo -e "${GREEN}✓ Created volume: $STAGING_VOLUME${NC}"
fi

# 5. Set Staging Secrets
echo -e "\n${BLUE}Step 5: Setting staging secrets...${NC}"
echo -e "${YELLOW}You'll need to set the following secrets for staging:${NC}"

# Generate a new secret key for staging
SECRET_KEY_BASE=$(openssl rand -hex 64)

cat << EOF > staging-secrets.txt
# Staging Environment Secrets
# Copy these to Fly.io secrets

SECRET_KEY_BASE=$SECRET_KEY_BASE

# Email Configuration (use test/sandbox accounts)
MAILGUN_API_KEY=your-staging-mailgun-key
MAILGUN_DOMAIN=sandbox.mailgun.org

# Vision API Keys (use test keys if available)
ANTHROPIC_API_KEY=your-staging-anthropic-key
OPENAI_API_KEY=your-staging-openai-key

# Payment Provider (Dodo test environment)
DODO_API_KEY=your-test-dodo-key
DODO_WEBHOOK_SECRET=your-test-webhook-secret

# Product IDs for staging
DODO_STARTER_PRODUCT_ID=test-starter-id
DODO_PRO_PRODUCT_ID=test-pro-id
DODO_ENTERPRISE_PRODUCT_ID=test-enterprise-id

# Monitoring (optional for staging)
DATADOG_API_KEY=your-staging-datadog-key
PAGERDUTY_KEY=your-staging-pagerduty-key
SLACK_WEBHOOK_URL=your-staging-slack-webhook

# Cloudinary (optional)
CLOUDINARY_CLOUD_NAME=your-staging-cloud
EOF

echo -e "${GREEN}✓ Generated staging-secrets.txt${NC}"
echo -e "${YELLOW}Please edit staging-secrets.txt with your actual staging credentials${NC}"

# 6. Set basic secrets that we can generate
echo -e "\n${BLUE}Step 6: Setting generated secrets...${NC}"
flyctl secrets set SECRET_KEY_BASE="$SECRET_KEY_BASE" --app "$STAGING_APP"
echo -e "${GREEN}✓ Set SECRET_KEY_BASE${NC}"

# 7. Create deployment script
echo -e "\n${BLUE}Step 7: Creating deployment helper script...${NC}"
cat << 'EOF' > deploy-staging.sh
#!/bin/bash

# Quick deployment script for staging
set -euo pipefail

echo "Deploying to Sparkline Staging..."

# Deploy using staging configuration
flyctl deploy --remote-only \
    --config fly.staging.toml \
    --app sparkline-staging

# Run migrations
echo "Running database migrations..."
flyctl ssh console --app sparkline-staging \
    --command "/app/bin/sparkline eval 'Sparkline.Release.migrate()'"

# Check health
echo "Checking deployment health..."
curl -s https://sparkline-staging.fly.dev/webhooks/health

echo "✅ Staging deployment complete!"
echo "URL: https://sparkline-staging.fly.dev"
EOF

chmod +x deploy-staging.sh
echo -e "${GREEN}✓ Created deploy-staging.sh helper script${NC}"

# 8. Create seed data script
echo -e "\n${BLUE}Step 8: Creating seed data script...${NC}"
cat << 'EOF' > seed-staging.sh
#!/bin/bash

# Seed staging database with test data
set -euo pipefail

echo "Seeding staging database with test data..."

flyctl ssh console --app sparkline-staging \
    --command "/app/bin/sparkline eval 'Sparkline.Release.seed()'"

echo "✅ Staging database seeded!"
EOF

chmod +x seed-staging.sh
echo -e "${GREEN}✓ Created seed-staging.sh helper script${NC}"

# 9. Summary
echo -e "\n${GREEN}=== Staging Environment Setup Complete ===${NC}"
echo -e "${BLUE}Summary:${NC}"
echo -e "  • App: ${GREEN}$STAGING_APP${NC} (https://sparkline-staging.fly.dev)"
echo -e "  • Database: ${GREEN}$STAGING_DB${NC}"
echo -e "  • Volume: ${GREEN}$STAGING_VOLUME${NC}"
echo -e "  • Region: ${GREEN}$REGION${NC}"

echo -e "\n${YELLOW}Next Steps:${NC}"
echo -e "1. Edit ${BLUE}staging-secrets.txt${NC} with your actual staging credentials"
echo -e "2. Set secrets with: ${BLUE}flyctl secrets import --app $STAGING_APP < staging-secrets.txt${NC}"
echo -e "3. Deploy with: ${BLUE}./deploy-staging.sh${NC}"
echo -e "4. (Optional) Seed database with: ${BLUE}./seed-staging.sh${NC}"

echo -e "\n${YELLOW}GitHub Actions:${NC}"
echo -e "1. Add ${BLUE}FLY_API_TOKEN_STAGING${NC} secret to GitHub repository"
echo -e "2. Create ${BLUE}staging${NC} branch: ${BLUE}git checkout -b staging${NC}"
echo -e "3. Push to trigger deployment: ${BLUE}git push origin staging${NC}"

echo -e "\n${GREEN}✨ Staging environment is ready for deployment!${NC}"