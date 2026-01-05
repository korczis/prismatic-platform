#!/bin/bash
# Production Email Setup Script for Sparkline on Fly.io
# This script helps configure email providers for production deployment

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Get app name from fly.toml or use default
APP_NAME="${FLY_APP_NAME:-sparkline}"

echo -e "${BLUE}================================${NC}"
echo -e "${BLUE}Sparkline Production Email Setup${NC}"
echo -e "${BLUE}================================${NC}"
echo

# Check if fly CLI is installed
if ! command -v fly &> /dev/null; then
    echo -e "${RED}Error: Fly CLI is not installed${NC}"
    echo "Please install it from: https://fly.io/docs/hands-on/install-flyctl/"
    exit 1
fi

# Check if logged in to Fly
if ! fly auth whoami &> /dev/null; then
    echo -e "${YELLOW}Not logged in to Fly.io${NC}"
    echo "Please run: fly auth login"
    exit 1
fi

echo -e "${GREEN}Select Email Provider:${NC}"
echo "1) Mailgun (RECOMMENDED - 1,000 emails/month free)"
echo "2) SendGrid (100 emails/day free)"
echo "3) Gmail SMTP (Personal use)"
echo "4) Generic SMTP (Any provider)"
echo "5) Skip (Keep current configuration)"
echo

read -p "Enter choice [1-5]: " choice

case $choice in
    1)
        echo -e "\n${BLUE}Setting up Mailgun...${NC}"
        echo "Please have your Mailgun API key and domain ready."
        echo "Get them from: https://app.mailgun.com/app/account/security/api_keys"
        echo

        read -p "Enter Mailgun API Key (starts with 'key-'): " MAILGUN_API_KEY
        read -p "Enter Mailgun Domain (e.g., mg.yourdomain.com or sandbox*.mailgun.org): " MAILGUN_DOMAIN
        read -p "Are you using EU region? (y/N): " USE_EU

        if [[ -z "$MAILGUN_API_KEY" || -z "$MAILGUN_DOMAIN" ]]; then
            echo -e "${RED}Error: API key and domain are required${NC}"
            exit 1
        fi

        echo -e "\n${YELLOW}Setting Fly.io secrets...${NC}"
        if [[ "$USE_EU" == "y" || "$USE_EU" == "Y" ]]; then
            fly secrets set MAILGUN_API_KEY="$MAILGUN_API_KEY" \
                            MAILGUN_DOMAIN="$MAILGUN_DOMAIN" \
                            MAILGUN_BASE_URL="https://api.eu.mailgun.net/v3" \
                            --app "$APP_NAME"
        else
            fly secrets set MAILGUN_API_KEY="$MAILGUN_API_KEY" \
                            MAILGUN_DOMAIN="$MAILGUN_DOMAIN" \
                            --app "$APP_NAME"
        fi

        # Clear other provider secrets if they exist
        fly secrets unset SENDGRID_API_KEY GMAIL_USERNAME GMAIL_PASSWORD SMTP_SERVER SMTP_USERNAME SMTP_PASSWORD --app "$APP_NAME" 2>/dev/null || true

        echo -e "${GREEN}✓ Mailgun configured successfully${NC}"
        ;;

    2)
        echo -e "\n${BLUE}Setting up SendGrid...${NC}"
        echo "Please have your SendGrid API key ready."
        echo "Get it from: https://app.sendgrid.com/settings/api_keys"
        echo

        read -p "Enter SendGrid API Key (starts with 'SG.'): " SENDGRID_API_KEY

        if [[ -z "$SENDGRID_API_KEY" ]]; then
            echo -e "${RED}Error: API key is required${NC}"
            exit 1
        fi

        echo -e "\n${YELLOW}Setting Fly.io secrets...${NC}"
        fly secrets set SENDGRID_API_KEY="$SENDGRID_API_KEY" --app "$APP_NAME"

        # Clear other provider secrets
        fly secrets unset MAILGUN_API_KEY MAILGUN_DOMAIN GMAIL_USERNAME GMAIL_PASSWORD SMTP_SERVER SMTP_USERNAME SMTP_PASSWORD --app "$APP_NAME" 2>/dev/null || true

        echo -e "${GREEN}✓ SendGrid configured successfully${NC}"
        ;;

    3)
        echo -e "\n${BLUE}Setting up Gmail SMTP...${NC}"
        echo "Requirements:"
        echo "1. 2-Factor Authentication must be enabled"
        echo "2. You need an App Password (not your regular password)"
        echo "Get App Password from: https://myaccount.google.com/apppasswords"
        echo

        read -p "Enter Gmail address: " GMAIL_USERNAME
        read -sp "Enter App Password (hidden): " GMAIL_PASSWORD
        echo

        if [[ -z "$GMAIL_USERNAME" || -z "$GMAIL_PASSWORD" ]]; then
            echo -e "${RED}Error: Email and app password are required${NC}"
            exit 1
        fi

        echo -e "\n${YELLOW}Setting Fly.io secrets...${NC}"
        fly secrets set GMAIL_USERNAME="$GMAIL_USERNAME" \
                        GMAIL_PASSWORD="$GMAIL_PASSWORD" \
                        --app "$APP_NAME"

        # Clear other provider secrets
        fly secrets unset MAILGUN_API_KEY MAILGUN_DOMAIN SENDGRID_API_KEY SMTP_SERVER SMTP_USERNAME SMTP_PASSWORD --app "$APP_NAME" 2>/dev/null || true

        echo -e "${GREEN}✓ Gmail SMTP configured successfully${NC}"
        ;;

    4)
        echo -e "\n${BLUE}Setting up Generic SMTP...${NC}"

        read -p "Enter SMTP Server (e.g., smtp.provider.com): " SMTP_SERVER
        read -p "Enter SMTP Username: " SMTP_USERNAME
        read -sp "Enter SMTP Password (hidden): " SMTP_PASSWORD
        echo
        read -p "Enter SMTP Port (default: 465): " SMTP_PORT
        SMTP_PORT=${SMTP_PORT:-465}
        read -p "Use SSL? (Y/n): " SMTP_SSL
        SMTP_SSL=${SMTP_SSL:-Y}
        read -p "TLS setting (always/if_available) [always]: " SMTP_TLS
        SMTP_TLS=${SMTP_TLS:-always}

        if [[ -z "$SMTP_SERVER" || -z "$SMTP_USERNAME" || -z "$SMTP_PASSWORD" ]]; then
            echo -e "${RED}Error: Server, username, and password are required${NC}"
            exit 1
        fi

        SSL_VALUE="true"
        if [[ "$SMTP_SSL" == "n" || "$SMTP_SSL" == "N" ]]; then
            SSL_VALUE="false"
        fi

        echo -e "\n${YELLOW}Setting Fly.io secrets...${NC}"
        fly secrets set SMTP_SERVER="$SMTP_SERVER" \
                        SMTP_USERNAME="$SMTP_USERNAME" \
                        SMTP_PASSWORD="$SMTP_PASSWORD" \
                        SMTP_PORT="$SMTP_PORT" \
                        SMTP_SSL="$SSL_VALUE" \
                        SMTP_TLS="$SMTP_TLS" \
                        --app "$APP_NAME"

        # Clear other provider secrets
        fly secrets unset MAILGUN_API_KEY MAILGUN_DOMAIN SENDGRID_API_KEY GMAIL_USERNAME GMAIL_PASSWORD --app "$APP_NAME" 2>/dev/null || true

        echo -e "${GREEN}✓ SMTP configured successfully${NC}"
        ;;

    5)
        echo -e "${YELLOW}Skipping email configuration${NC}"
        ;;

    *)
        echo -e "${RED}Invalid choice${NC}"
        exit 1
        ;;
esac

if [[ $choice -ne 5 ]]; then
    echo
    echo -e "${BLUE}Next steps:${NC}"
    echo "1. Deploy your application:"
    echo "   ${GREEN}fly deploy --app $APP_NAME${NC}"
    echo
    echo "2. Test email sending:"
    echo "   ${GREEN}fly ssh console --app $APP_NAME${NC}"
    echo "   ${GREEN}./bin/sparkline remote${NC}"
    echo
    echo "3. Monitor logs:"
    echo "   ${GREEN}fly logs --app $APP_NAME${NC}"
    echo
    echo -e "${YELLOW}For detailed instructions, see: PRODUCTION_EMAIL_SETUP.md${NC}"
fi

echo
echo -e "${GREEN}✓ Email setup complete!${NC}"