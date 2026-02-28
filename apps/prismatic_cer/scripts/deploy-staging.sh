#!/bin/bash
# =============================================================================
# CER Platform - Staging Deployment Script
# =============================================================================
# Deploys CER platform to Fly.io staging environment
#
# Usage:
#   ./scripts/deploy-staging.sh [--setup|--deploy|--secrets|--status|--logs]
#
# Commands:
#   --setup   First-time setup (create app, database, volumes)
#   --deploy  Deploy application
#   --secrets Set required secrets
#   --status  Show deployment status
#   --logs    Show application logs
# =============================================================================

set -e

APP_NAME="prismatic-cer-staging"
REGION="fra"
CONFIG_FILE="apps/prismatic_cer/fly.staging.toml"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_fly_cli() {
    if ! command -v fly &> /dev/null; then
        log_error "Fly CLI not found. Install with: curl -L https://fly.io/install.sh | sh"
        exit 1
    fi

    if ! fly auth whoami &> /dev/null; then
        log_error "Not authenticated with Fly.io. Run: fly auth login"
        exit 1
    fi

    log_success "Fly CLI authenticated"
}

setup_app() {
    log_info "Setting up CER staging environment..."

    # Check if app exists
    if fly apps list | grep -q "$APP_NAME"; then
        log_warning "App $APP_NAME already exists"
    else
        log_info "Creating app $APP_NAME..."
        fly apps create "$APP_NAME" --org personal
        log_success "App created"
    fi

    # Create volume if not exists
    if fly volumes list --app "$APP_NAME" 2>/dev/null | grep -q "prismatic_cer_staging_data"; then
        log_warning "Volume already exists"
    else
        log_info "Creating volume..."
        fly volumes create prismatic_cer_staging_data \
            --app "$APP_NAME" \
            --region "$REGION" \
            --size 2
        log_success "Volume created"
    fi

    log_success "Setup complete"
}

set_secrets() {
    log_info "Setting secrets for $APP_NAME..."

    # Generate secrets if not provided
    SECRET_KEY_BASE=${SECRET_KEY_BASE:-$(openssl rand -base64 64 | tr -d '\n')}
    CER_API_KEY=${CER_API_KEY:-$(openssl rand -hex 32)}

    log_info "Setting SECRET_KEY_BASE..."
    fly secrets set SECRET_KEY_BASE="$SECRET_KEY_BASE" --app "$APP_NAME"

    log_info "Setting CER_API_KEY..."
    fly secrets set CER_API_KEY="$CER_API_KEY" --app "$APP_NAME"

    # Database connection (use existing prismatic-pg-prod or create new)
    if [ -n "$DATABASE_URL" ]; then
        log_info "Setting DATABASE_URL..."
        fly secrets set DATABASE_URL="$DATABASE_URL" --app "$APP_NAME"
    else
        log_warning "DATABASE_URL not set. Use: export DATABASE_URL='your-connection-string'"
    fi

    log_success "Secrets configured"
    log_info "CER API Key (save this): $CER_API_KEY"
}

deploy_app() {
    log_info "Deploying $APP_NAME..."

    cd "$(git rev-parse --show-toplevel)"

    if [ ! -f "$CONFIG_FILE" ]; then
        log_error "Config file not found: $CONFIG_FILE"
        exit 1
    fi

    fly deploy --config "$CONFIG_FILE" --app "$APP_NAME"

    log_success "Deployment complete"
    log_info "App URL: https://$APP_NAME.fly.dev"
    log_info "CER Dashboard: https://$APP_NAME.fly.dev/cer"
    log_info "CER API: https://$APP_NAME.fly.dev/api/cer"
    log_info "Health: https://$APP_NAME.fly.dev/api/cer/health"
}

show_status() {
    log_info "Status for $APP_NAME..."

    echo ""
    log_info "App Status:"
    fly status --app "$APP_NAME"

    echo ""
    log_info "Machines:"
    fly machines list --app "$APP_NAME"

    echo ""
    log_info "Volumes:"
    fly volumes list --app "$APP_NAME"

    echo ""
    log_info "Health Check:"
    curl -s "https://$APP_NAME.fly.dev/api/cer/health" | jq . 2>/dev/null || echo "Health check failed or jq not available"
}

show_logs() {
    log_info "Streaming logs for $APP_NAME..."
    fly logs --app "$APP_NAME"
}

# Main
check_fly_cli

case "${1:-}" in
    --setup)
        setup_app
        ;;
    --secrets)
        set_secrets
        ;;
    --deploy)
        deploy_app
        ;;
    --status)
        show_status
        ;;
    --logs)
        show_logs
        ;;
    *)
        echo "CER Platform - Staging Deployment"
        echo ""
        echo "Usage: $0 [command]"
        echo ""
        echo "Commands:"
        echo "  --setup   First-time setup (create app, volumes)"
        echo "  --secrets Set required secrets"
        echo "  --deploy  Deploy application"
        echo "  --status  Show deployment status"
        echo "  --logs    Show application logs"
        echo ""
        echo "First-time deployment:"
        echo "  1. $0 --setup"
        echo "  2. export DATABASE_URL='your-connection-string'"
        echo "  3. $0 --secrets"
        echo "  4. $0 --deploy"
        ;;
esac
