#!/bin/bash

# Sparkline Mailgun Email Setup Script
# Configures Mailgun email provider for production deployment on Fly.io

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}═══════════════════════════════════════════════════════${NC}"
echo -e "${BLUE}    Sparkline Mailgun Email Configuration Setup        ${NC}"
echo -e "${BLUE}═══════════════════════════════════════════════════════${NC}"
echo

# Function to check if fly CLI is installed
check_fly_cli() {
    if ! command -v fly &> /dev/null; then
        echo -e "${RED}✗ Fly CLI is not installed${NC}"
        echo "Please install it from: https://fly.io/docs/hands-on/install-flyctl/"
        exit 1
    fi
    echo -e "${GREEN}✓ Fly CLI is installed${NC}"
}

# Function to check if logged into Fly.io
check_fly_auth() {
    if ! fly auth whoami &> /dev/null; then
        echo -e "${YELLOW}! Not logged into Fly.io${NC}"
        echo "Running: fly auth login"
        fly auth login
    else
        echo -e "${GREEN}✓ Logged into Fly.io${NC}"
    fi
}

# Function to validate app exists
check_app_exists() {
    local app_name=$1
    if ! fly apps list | grep -q "$app_name"; then
        echo -e "${RED}✗ App '$app_name' not found${NC}"
        echo "Available apps:"
        fly apps list
        exit 1
    fi
    echo -e "${GREEN}✓ App '$app_name' exists${NC}"
}

# Main setup function
setup_mailgun() {
    # Default app name
    APP_NAME="${FLY_APP:-sparkline}"

    echo -e "${YELLOW}Setting up Mailgun for app: $APP_NAME${NC}"
    echo

    # Check prerequisites
    check_fly_cli
    check_fly_auth
    check_app_exists "$APP_NAME"

    echo
    echo -e "${BLUE}══════════════════════════════════════════${NC}"
    echo -e "${BLUE}  Mailgun Account Setup Instructions       ${NC}"
    echo -e "${BLUE}══════════════════════════════════════════${NC}"
    echo
    echo "1. Go to https://signup.mailgun.com/"
    echo "2. Create a free account (1,000 emails/month free)"
    echo "3. Choose your domain strategy:"
    echo "   a) Sandbox domain (quick start, testing only)"
    echo "   b) Custom domain (production ready)"
    echo
    echo -e "${YELLOW}Press Enter when you have your Mailgun account ready...${NC}"
    read

    # Collect Mailgun credentials
    echo
    echo -e "${BLUE}Enter your Mailgun credentials:${NC}"
    echo

    # API Key
    echo -n "Mailgun API Key (starts with 'key-'): "
    read -s MAILGUN_API_KEY
    echo

    # Validate API key format
    if [[ ! "$MAILGUN_API_KEY" =~ ^key- ]]; then
        echo -e "${RED}✗ Invalid API key format. Should start with 'key-'${NC}"
        exit 1
    fi

    # Domain
    echo -n "Mailgun Domain (e.g., mg.sparkline.app or sandbox*.mailgun.org): "
    read MAILGUN_DOMAIN

    # Region
    echo
    echo "Select Mailgun region:"
    echo "1) US (api.mailgun.net) - Default"
    echo "2) EU (api.eu.mailgun.net)"
    echo -n "Choice [1]: "
    read REGION_CHOICE

    MAILGUN_BASE_URL="https://api.mailgun.net/v3"
    if [ "$REGION_CHOICE" = "2" ]; then
        MAILGUN_BASE_URL="https://api.eu.mailgun.net/v3"
    fi

    # Confirmation
    echo
    echo -e "${YELLOW}Configuration Summary:${NC}"
    echo "  App: $APP_NAME"
    echo "  Domain: $MAILGUN_DOMAIN"
    echo "  Region: $([ "$REGION_CHOICE" = "2" ] && echo "EU" || echo "US")"
    echo "  API Key: key-****${MAILGUN_API_KEY: -4}"
    echo
    echo -n "Is this correct? [y/N]: "
    read CONFIRM

    if [[ ! "$CONFIRM" =~ ^[Yy]$ ]]; then
        echo -e "${RED}Setup cancelled${NC}"
        exit 1
    fi

    # Set Fly.io secrets
    echo
    echo -e "${BLUE}Setting Fly.io secrets...${NC}"

    fly secrets set \
        MAILGUN_API_KEY="$MAILGUN_API_KEY" \
        MAILGUN_DOMAIN="$MAILGUN_DOMAIN" \
        MAILGUN_BASE_URL="$MAILGUN_BASE_URL" \
        --app "$APP_NAME"

    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Secrets successfully set${NC}"
    else
        echo -e "${RED}✗ Failed to set secrets${NC}"
        exit 1
    fi

    # Show current secrets
    echo
    echo -e "${BLUE}Current secrets for $APP_NAME:${NC}"
    fly secrets list --app "$APP_NAME"

    # Deployment prompt
    echo
    echo -e "${YELLOW}═══════════════════════════════════════════${NC}"
    echo -e "${YELLOW}  Next Steps                                ${NC}"
    echo -e "${YELLOW}═══════════════════════════════════════════${NC}"
    echo
    echo "1. Deploy the application to apply changes:"
    echo -e "   ${GREEN}fly deploy --app $APP_NAME${NC}"
    echo
    echo "2. Monitor deployment:"
    echo -e "   ${GREEN}fly logs --app $APP_NAME${NC}"
    echo
    echo "3. Test email delivery:"
    echo "   - Register a new account"
    echo "   - Check for confirmation email"
    echo "   - Verify in Mailgun dashboard: https://app.mailgun.com"
    echo

    # Optional: Immediate deployment
    echo -n "Would you like to deploy now? [y/N]: "
    read DEPLOY_NOW

    if [[ "$DEPLOY_NOW" =~ ^[Yy]$ ]]; then
        echo
        echo -e "${BLUE}Deploying $APP_NAME...${NC}"
        fly deploy --app "$APP_NAME"

        if [ $? -eq 0 ]; then
            echo
            echo -e "${GREEN}✓ Deployment successful!${NC}"
            echo
            echo "Your email system is now configured!"
            echo "Test it at: https://$APP_NAME.fly.dev"
        else
            echo -e "${RED}✗ Deployment failed${NC}"
            echo "Check logs with: fly logs --app $APP_NAME"
            exit 1
        fi
    else
        echo
        echo -e "${YELLOW}Remember to deploy when ready:${NC}"
        echo -e "  ${GREEN}fly deploy --app $APP_NAME${NC}"
    fi

    echo
    echo -e "${GREEN}═══════════════════════════════════════════${NC}"
    echo -e "${GREEN}  Mailgun setup complete!                   ${NC}"
    echo -e "${GREEN}═══════════════════════════════════════════${NC}"
}

# Function to test email configuration
test_email() {
    local app_name="${1:-sparkline}"

    echo -e "${BLUE}Testing email configuration for $app_name...${NC}"
    echo

    # SSH into the app and test
    echo "Connecting to app console..."
    fly ssh console --app "$app_name" --command "bin/sparkline eval 'Sparkline.Mailer.deliver_confirmation_instructions(%{email: \"test@example.com\"}, \"https://test.example.com/confirm/test-token\")'"

    echo
    echo "Check Mailgun dashboard for sent email:"
    echo "https://app.mailgun.com/app/sending/domains/$MAILGUN_DOMAIN"
}

# Function to show status
show_status() {
    local app_name="${1:-sparkline}"

    echo -e "${BLUE}Email Configuration Status for $app_name${NC}"
    echo

    # Check if secrets are set
    echo "Checking secrets..."
    if fly secrets list --app "$app_name" | grep -q "MAILGUN_API_KEY"; then
        echo -e "${GREEN}✓ MAILGUN_API_KEY is set${NC}"
    else
        echo -e "${RED}✗ MAILGUN_API_KEY is not set${NC}"
    fi

    if fly secrets list --app "$app_name" | grep -q "MAILGUN_DOMAIN"; then
        echo -e "${GREEN}✓ MAILGUN_DOMAIN is set${NC}"
    else
        echo -e "${RED}✗ MAILGUN_DOMAIN is not set${NC}"
    fi

    echo
    echo "Full secrets list:"
    fly secrets list --app "$app_name"
}

# Parse command line arguments
case "${1:-setup}" in
    setup)
        setup_mailgun
        ;;
    test)
        test_email "${2:-sparkline}"
        ;;
    status)
        show_status "${2:-sparkline}"
        ;;
    *)
        echo "Usage: $0 [setup|test|status] [app-name]"
        echo
        echo "Commands:"
        echo "  setup   - Configure Mailgun for your Fly.io app"
        echo "  test    - Test email sending"
        echo "  status  - Show current configuration status"
        echo
        echo "Examples:"
        echo "  $0 setup"
        echo "  $0 test sparkline"
        echo "  $0 status sparkline"
        exit 1
        ;;
esac