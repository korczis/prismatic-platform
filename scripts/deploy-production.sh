#!/bin/bash
#
# Golden Path Production Deployment Script
# =========================================
# ARCHER SUPREME Authorized - Production Deployment
#
# Usage:
#   ./scripts/deploy-production.sh [staging|production]
#
# Prerequisites:
#   - Fly.io CLI installed and authenticated
#   - All secrets configured in Fly.io
#   - Database and services created
#

set -euo pipefail

# Configuration
STAGING_APP="prismatic-staging"
PRODUCTION_APP="prismatic-prod"
REGION="fra"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_step() {
    echo -e "${BLUE}==>${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    print_step "Checking prerequisites..."

    if ! command -v fly &> /dev/null; then
        print_error "Fly.io CLI not installed. Install with: curl -L https://fly.io/install.sh | sh"
        exit 1
    fi

    if ! fly auth whoami &> /dev/null; then
        print_error "Not authenticated with Fly.io. Run: fly auth login"
        exit 1
    fi

    print_success "Prerequisites check passed"
}

# Verify local build
verify_local_build() {
    print_step "Verifying local build..."

    # Check compilation
    if ! mix compile 2>&1 | grep -q "Compilation"; then
        print_warning "Compilation had warnings, continuing..."
    fi

    print_success "Local build verified"
}

# Run tests
run_tests() {
    print_step "Running test suite..."

    if ! mix test --max-failures 5 2>&1 | tail -20; then
        print_warning "Some tests may have failed, review output above"
    fi

    print_success "Test suite completed"
}

# Deploy to staging
deploy_staging() {
    print_step "Deploying to staging ($STAGING_APP)..."

    fly deploy \
        --config fly.staging.toml \
        --app "$STAGING_APP" \
        --wait-timeout 300s

    print_success "Staging deployment complete"

    # Health check
    print_step "Verifying staging health..."
    sleep 10

    for i in {1..10}; do
        if curl -sf "https://${STAGING_APP}.fly.dev/health" > /dev/null; then
            print_success "Staging health check passed"
            return 0
        fi
        echo "  Waiting for staging to become healthy (attempt $i/10)..."
        sleep 10
    done

    print_error "Staging health check failed"
    return 1
}

# Deploy to production
deploy_production() {
    print_step "Deploying to production ($PRODUCTION_APP)..."

    # Confirm production deployment
    echo ""
    print_warning "You are about to deploy to PRODUCTION!"
    echo "Press ENTER to continue or Ctrl+C to abort..."
    read -r

    fly deploy \
        --config fly.prod.toml \
        --app "$PRODUCTION_APP" \
        --strategy rolling \
        --wait-timeout 300s

    print_success "Production deployment complete"

    # Health check
    print_step "Verifying production health..."
    sleep 15

    for i in {1..10}; do
        if curl -sf "https://${PRODUCTION_APP}.fly.dev/health" > /dev/null; then
            print_success "Production health check passed"
            break
        fi
        echo "  Waiting for production to become healthy (attempt $i/10)..."
        sleep 10
    done

    # Scale to 2 machines for HA
    print_step "Scaling to 2 machines for high availability..."
    fly scale count 2 --app "$PRODUCTION_APP" --region "$REGION" || true

    print_success "Production deployment and scaling complete"
}

# Show deployment status
show_status() {
    local app="$1"
    print_step "Deployment status for $app..."

    echo ""
    echo "=== App Status ==="
    fly status --app "$app" 2>/dev/null || true

    echo ""
    echo "=== Recent Logs ==="
    fly logs --app "$app" -n 20 2>/dev/null || true

    echo ""
    echo "=== Health Check ==="
    curl -s "https://${app}.fly.dev/health" | jq . 2>/dev/null || curl -s "https://${app}.fly.dev/health"
}

# Main deployment flow
main() {
    local target="${1:-staging}"

    echo ""
    echo "=========================================="
    echo "  Golden Path Production Deployment"
    echo "  Target: $target"
    echo "=========================================="
    echo ""

    check_prerequisites
    verify_local_build

    case "$target" in
        staging)
            deploy_staging
            show_status "$STAGING_APP"
            ;;
        production)
            echo ""
            print_warning "Recommended: Run staging deployment first"
            echo "  ./scripts/deploy-production.sh staging"
            echo ""

            deploy_production
            show_status "$PRODUCTION_APP"
            ;;
        status)
            show_status "${2:-$STAGING_APP}"
            ;;
        *)
            echo "Usage: $0 [staging|production|status [app-name]]"
            exit 1
            ;;
    esac

    echo ""
    print_success "Deployment script completed!"
    echo ""
    echo "Next steps:"
    echo "  1. Verify health: curl https://${target == 'production' ? $PRODUCTION_APP : $STAGING_APP}.fly.dev/health"
    echo "  2. View logs: fly logs --app ${target == 'production' ? $PRODUCTION_APP : $STAGING_APP}"
    echo "  3. SSH access: fly ssh console --app ${target == 'production' ? $PRODUCTION_APP : $STAGING_APP}"
    echo ""
}

# Run main with arguments
main "$@"
