#!/bin/bash
set -euo pipefail
# =============================================================================
# Qdrant Vector Database Deployment Script for Fly.io
# =============================================================================
# Usage: ./scripts/deploy-qdrant.sh [create|deploy|status|destroy]
#
# Commands:
#   create  - Create Qdrant app and volumes (first-time setup)
#   deploy  - Deploy Qdrant to existing app
#   status  - Check deployment status
#   destroy - Remove Qdrant app and volumes (DESTRUCTIVE)
# =============================================================================

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
APP_NAME="prismatic-qdrant-prod"
REGION="fra"
DATA_VOLUME="qdrant_data"
SNAPSHOTS_VOLUME="qdrant_snapshots"
CONFIG_FILE="fly.qdrant.toml"

# Functions
print_header() {
    echo -e "${BLUE}=============================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}=============================================${NC}"
    echo ""
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

# Check if fly CLI is installed
check_fly_cli() {
    if ! command -v fly &> /dev/null; then
        print_error "Fly CLI not found. Install from: https://fly.io/docs/hands-on/install-flyctl/"
        exit 1
    fi
    print_success "Fly CLI found"
}

# Create Qdrant app and volumes
create_qdrant() {
    print_header "Creating Qdrant Vector Database"

    # Check if app already exists
    if fly apps list | grep -q "$APP_NAME"; then
        print_warning "App '$APP_NAME' already exists"
        read -p "Do you want to continue anyway? (yes/no): " confirm
        if [ "$confirm" != "yes" ]; then
            print_info "Cancelled"
            exit 0
        fi
    else
        print_info "Creating Fly.io app: $APP_NAME"
        fly apps create "$APP_NAME" --org personal
        print_success "App created"
    fi

    # Create data volume
    print_info "Creating data volume: $DATA_VOLUME (10GB)"
    if fly volumes list --app "$APP_NAME" | grep -q "$DATA_VOLUME"; then
        print_warning "Volume $DATA_VOLUME already exists"
    else
        fly volumes create "$DATA_VOLUME" \
            --app "$APP_NAME" \
            --region "$REGION" \
            --size 10 \
            --yes
        print_success "Data volume created"
    fi

    # Create snapshots volume
    print_info "Creating snapshots volume: $SNAPSHOTS_VOLUME (5GB)"
    if fly volumes list --app "$APP_NAME" | grep -q "$SNAPSHOTS_VOLUME"; then
        print_warning "Volume $SNAPSHOTS_VOLUME already exists"
    else
        fly volumes create "$SNAPSHOTS_VOLUME" \
            --app "$APP_NAME" \
            --region "$REGION" \
            --size 5 \
            --yes
        print_success "Snapshots volume created"
    fi

    print_success "Qdrant app and volumes created successfully"
    echo ""
    print_info "Next step: ./scripts/deploy-qdrant.sh deploy"
}

# Deploy Qdrant
deploy_qdrant() {
    print_header "Deploying Qdrant Vector Database"

    # Check if config file exists
    if [ ! -f "$CONFIG_FILE" ]; then
        print_error "Config file not found: $CONFIG_FILE"
        exit 1
    fi

    # Check if app exists
    if ! fly apps list | grep -q "$APP_NAME"; then
        print_error "App '$APP_NAME' does not exist. Run: ./scripts/deploy-qdrant.sh create"
        exit 1
    fi

    print_info "Deploying Qdrant from config: $CONFIG_FILE"
    fly deploy --config "$CONFIG_FILE" --app "$APP_NAME"

    print_success "Deployment complete"
    echo ""
    check_status
}

# Check deployment status
check_status() {
    print_header "Qdrant Deployment Status"

    print_info "App Status:"
    fly status --app "$APP_NAME"

    echo ""
    print_info "Volumes:"
    fly volumes list --app "$APP_NAME"

    echo ""
    print_info "Recent Logs:"
    fly logs --app "$APP_NAME" | tail -20

    echo ""
    print_success "Qdrant URL: https://$APP_NAME.fly.dev"
    print_info "Health Check: https://$APP_NAME.fly.dev/healthz"
    print_info "API Endpoint: https://$APP_NAME.fly.dev"
    print_info "gRPC Endpoint: grpc://$APP_NAME.fly.dev:6334"
}

# Destroy Qdrant app and volumes
destroy_qdrant() {
    print_header "Destroying Qdrant Vector Database"

    print_warning "⚠️  WARNING: This will PERMANENTLY delete all Qdrant data!"
    print_warning "⚠️  App: $APP_NAME"
    print_warning "⚠️  Volumes: $DATA_VOLUME, $SNAPSHOTS_VOLUME"
    echo ""
    read -p "Type 'DELETE' to confirm destruction: " confirm

    if [ "$confirm" != "DELETE" ]; then
        print_info "Cancelled - no changes made"
        exit 0
    fi

    # Delete volumes
    print_info "Deleting volumes..."
    fly volumes list --app "$APP_NAME" | grep -E "$DATA_VOLUME|$SNAPSHOTS_VOLUME" | awk '{print $1}' | while read volume_id; do
        fly volumes delete "$volume_id" --app "$APP_NAME" --yes
    done
    print_success "Volumes deleted"

    # Delete app
    print_info "Deleting app..."
    fly apps destroy "$APP_NAME" --yes
    print_success "App deleted"

    print_success "Qdrant completely destroyed"
}

# Show usage
show_usage() {
    echo "Usage: $0 [create|deploy|status|destroy]"
    echo ""
    echo "Commands:"
    echo "  create   Create Qdrant app and volumes (first-time setup)"
    echo "  deploy   Deploy Qdrant to existing app"
    echo "  status   Check deployment status and logs"
    echo "  destroy  Remove Qdrant app and volumes (DESTRUCTIVE)"
    echo ""
    echo "Examples:"
    echo "  $0 create   # First-time setup"
    echo "  $0 deploy   # Deploy after create"
    echo "  $0 status   # Check status"
}

# Main script
check_fly_cli

case "${1:-}" in
    create)
        create_qdrant
        ;;
    deploy)
        deploy_qdrant
        ;;
    status)
        check_status
        ;;
    destroy)
        destroy_qdrant
        ;;
    *)
        show_usage
        exit 1
        ;;
esac
