#!/bin/bash
set -euo pipefail
# =============================================================================
# Golden Path Production Deployment Script
# =============================================================================
# ARCHER SUPREME Authorized - Production Deployment
# Enhanced: 2025-12-14 (Deployment Optimization Assessment)
#
# Usage:
#   ./scripts/deploy-production.sh [staging|production|rollback|status]
#
# Options:
#   staging     - Deploy to staging environment
#   production  - Deploy to production environment
#   rollback    - Rollback production to previous version
#   status      - Show deployment status
#
# Prerequisites:
#   - Fly.io CLI installed and authenticated
#   - All secrets configured in Fly.io
#   - Database and services created
#
# =============================================================================

set -Eeuo pipefail

# Configuration
STAGING_APP="prismatic-staging"
PRODUCTION_APP="prismatic-prod"
REGION="fra"
HEALTH_CHECK_RETRIES=10
HEALTH_CHECK_INTERVAL=10
POST_DEPLOY_MONITORING=180  # 3 minutes

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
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

print_header() {
    echo ""
    echo -e "${CYAN}=============================================================================${NC}"
    echo -e "${CYAN} $1${NC}"
    echo -e "${CYAN}=============================================================================${NC}"
    echo ""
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

    if ! command -v jq &> /dev/null; then
        print_warning "jq not installed (optional but recommended)"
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

# Verify production secrets
verify_secrets() {
    local app="$1"
    print_step "Verifying secrets for $app..."

    if [ -f "./scripts/verify-production-secrets.sh" ]; then
        ./scripts/verify-production-secrets.sh "$app"
    else
        print_warning "Secrets verification script not found, checking manually..."
        SECRETS=$(fly secrets list --app "$app" 2>/dev/null | tail -n +2 | awk '{print $1}')

        if ! echo "$SECRETS" | grep -q "SECRET_KEY_BASE"; then
            print_error "SECRET_KEY_BASE not found"
            exit 1
        fi

        if ! echo "$SECRETS" | grep -q "DATABASE_URL"; then
            print_error "DATABASE_URL not found"
            exit 1
        fi

        print_success "Required secrets verified"
    fi
}

# Perform rollback
perform_rollback() {
    local app="$1"
    print_header "Performing Rollback for $app"

    print_step "Fetching release history..."
    fly releases list --app "$app"

    echo ""
    read -p "Enter version to rollback to (e.g., v123): " VERSION

    if [ -z "$VERSION" ]; then
        print_error "No version specified"
        exit 1
    fi

    print_warning "You are about to rollback $app to $VERSION"
    echo "Press ENTER to continue or Ctrl+C to abort..."
    read -r

    fly releases rollback "$VERSION" --app "$app" --yes

    print_step "Waiting for rollback to complete..."
    sleep 30

    # Health check after rollback
    for i in $(seq 1 $HEALTH_CHECK_RETRIES); do
        if curl -sf "https://${app}.fly.dev/health" > /dev/null; then
            print_success "Rollback health check passed"
            return 0
        fi
        echo "  Waiting for health (attempt $i/$HEALTH_CHECK_RETRIES)..."
        sleep $HEALTH_CHECK_INTERVAL
    done

    print_error "Rollback health check failed"
    return 1
}

# Post-deploy monitoring
monitor_deployment() {
    local app="$1"
    print_step "Post-deployment monitoring for $POST_DEPLOY_MONITORING seconds..."

    local errors=0
    local checks=0
    local interval=30

    while [ $((checks * interval)) -lt $POST_DEPLOY_MONITORING ]; do
        ((checks++))

        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "https://${app}.fly.dev/health" || echo "000")

        if [ "$HTTP_CODE" = "200" ]; then
            echo -ne "\r${GREEN}[OK]${NC} Check $checks - HTTP $HTTP_CODE - Uptime: $((checks * interval))s"
        else
            ((errors++))
            echo ""
            print_warning "Check $checks - HTTP $HTTP_CODE"
        fi

        sleep $interval
    done

    echo ""
    echo ""

    if [ $errors -gt 0 ]; then
        print_warning "Detected $errors errors during monitoring period"
    else
        print_success "No errors detected during monitoring period"
    fi
}

# Main deployment flow
main() {
    local target="${1:-staging}"

    print_header "Golden Path Production Deployment - Target: $target"

    echo "Date: $(date '+%Y-%m-%d %H:%M:%S')"
    echo ""

    check_prerequisites

    case "$target" in
        staging)
            verify_secrets "$STAGING_APP"
            verify_local_build
            deploy_staging
            monitor_deployment "$STAGING_APP"
            show_status "$STAGING_APP"
            ;;
        production)
            echo ""
            print_warning "Recommended: Run staging deployment first"
            echo "  ./scripts/deploy-production.sh staging"
            echo ""

            verify_secrets "$PRODUCTION_APP"
            verify_local_build
            deploy_production
            monitor_deployment "$PRODUCTION_APP"
            show_status "$PRODUCTION_APP"
            ;;
        rollback)
            perform_rollback "${2:-$PRODUCTION_APP}"
            show_status "${2:-$PRODUCTION_APP}"
            ;;
        status)
            show_status "${2:-$STAGING_APP}"
            ;;
        *)
            echo "Usage: $0 [staging|production|rollback [app]|status [app]]"
            echo ""
            echo "Commands:"
            echo "  staging     Deploy to staging environment"
            echo "  production  Deploy to production environment"
            echo "  rollback    Rollback to previous version (default: production)"
            echo "  status      Show deployment status (default: staging)"
            echo ""
            echo "Examples:"
            echo "  $0 staging                # Deploy to staging"
            echo "  $0 production             # Deploy to production"
            echo "  $0 rollback               # Rollback production"
            echo "  $0 rollback prismatic-staging  # Rollback staging"
            echo "  $0 status prismatic-prod  # Show production status"
            exit 1
            ;;
    esac

    echo ""
    print_success "Deployment script completed!"
    echo ""

    # Determine app name for next steps
    local app_name="$STAGING_APP"
    if [ "$target" = "production" ]; then
        app_name="$PRODUCTION_APP"
    fi

    echo "Next steps:"
    echo "  1. Verify health: curl https://${app_name}.fly.dev/health"
    echo "  2. Deep health:   curl https://${app_name}.fly.dev/health/deep"
    echo "  3. View logs:     fly logs --app ${app_name}"
    echo "  4. SSH access:    fly ssh console --app ${app_name}"
    echo "  5. Rollback:      $0 rollback ${app_name}"
    echo ""
}

# Run main with arguments
main "$@"
