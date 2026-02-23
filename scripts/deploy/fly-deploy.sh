#!/bin/bash
# =============================================================================
# Fly.io Deployment Script for Prismatic Platform
# =============================================================================
# Enhanced Fly.io deployment with comprehensive error handling, rollback procedures,
# and health monitoring. Builds upon existing production deployment patterns.
#
# Usage:
#   ./scripts/deploy/fly-deploy.sh [environment] [options]
#
# Environments: development, staging, production
# Options: --dry-run, --verbose, --rollback, --no-health-check, --skip-tests, --skip-build
#
# Fly.io Resources:
# - App deployment with rolling updates
# - PostgreSQL database (managed)
# - Secrets management
# - Machine scaling
# - Health monitoring and logs
# =============================================================================

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')

# Fly.io Configuration
FLY_APP=""
FLY_CONFIG=""
FLY_REGION="${FLY_REGION:-fra}"
FLY_POSTGRES_APP=""

# Application Configuration
APP_NAME="prismatic"
ENVIRONMENT="${1:-development}"
DRY_RUN=false
VERBOSE=false
ROLLBACK=false
HEALTH_CHECK=true
SKIP_TESTS=false
SKIP_BUILD=false
POST_DEPLOY_MONITORING=180  # 3 minutes

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

# Logging functions
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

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

print_info() {
    echo -e "${CYAN}[INFO]${NC} $1"
}

print_header() {
    echo ""
    echo -e "${MAGENTA}=============================================================================${NC}"
    echo -e "${MAGENTA} $1${NC}"
    echo -e "${MAGENTA}=============================================================================${NC}"
    echo ""
}

# Parse command line options
parse_options() {
    while [[ $# -gt 1 ]]; do
        case $2 in
            --dry-run)
                DRY_RUN=true
                shift
                ;;
            --verbose)
                VERBOSE=true
                shift
                ;;
            --rollback)
                ROLLBACK=true
                shift
                ;;
            --no-health-check)
                HEALTH_CHECK=false
                shift
                ;;
            --skip-tests)
                SKIP_TESTS=true
                shift
                ;;
            --skip-build)
                SKIP_BUILD=true
                shift
                ;;
            --help)
                show_help
                exit 0
                ;;
            *)
                print_warning "Unknown option: $2"
                shift
                ;;
        esac
    done
}

# Show help information
show_help() {
    cat << 'EOF'
Fly.io Deployment Script for Prismatic Platform
===============================================

USAGE:
  ./scripts/deploy/fly-deploy.sh [environment] [options]

ENVIRONMENTS:
  development Local development (uses fly-local if available)
  staging     Fly.io staging environment (prismatic-staging)
  production  Fly.io production environment (prismatic-prod)

OPTIONS:
  --dry-run          Show what would be deployed without executing
  --verbose          Enable verbose fly command output
  --rollback         Rollback to previous deployment
  --no-health-check  Skip post-deployment health checks
  --skip-tests       Skip test suite execution
  --skip-build       Skip build verification
  --help             Show this help information

PREREQUISITES:
  - Fly.io CLI installed and authenticated
  - Proper Fly.io app and database configured
  - Required secrets set in Fly.io

EXAMPLES:
  ./scripts/deploy/fly-deploy.sh staging
  ./scripts/deploy/fly-deploy.sh production --verbose
  ./scripts/deploy/fly-deploy.sh development --dry-run

FLY.IO RESOURCES:
  - App: prismatic-{environment}
  - Database: prismatic-{environment}-db
  - Region: fra (Frankfurt)
EOF
}

# Initialize Fly.io configuration
initialize_fly_config() {
    print_step "Initializing Fly.io configuration..."

    # Set app and config names based on environment
    case "$ENVIRONMENT" in
        production)
            FLY_APP="prismatic-prod"
            FLY_CONFIG="fly.prod.toml"
            FLY_POSTGRES_APP="prismatic-prod-db"
            ;;
        staging)
            FLY_APP="prismatic-staging"
            FLY_CONFIG="fly.staging.toml"
            FLY_POSTGRES_APP="prismatic-staging-db"
            ;;
        development)
            FLY_APP="prismatic-dev"
            FLY_CONFIG="fly.dev.toml"
            FLY_POSTGRES_APP="prismatic-dev-db"
            ;;
        *)
            print_error "Unknown environment: $ENVIRONMENT"
            print_info "Supported environments: development, staging, production"
            return 1
            ;;
    esac

    # Check if config file exists
    if [[ ! -f "$PROJECT_ROOT/$FLY_CONFIG" ]]; then
        print_warning "Fly.io config not found: $FLY_CONFIG"
        print_info "Using default configuration"
        FLY_CONFIG="fly.toml"
    fi

    print_info "Fly.io App: $FLY_APP"
    print_info "Fly.io Config: $FLY_CONFIG"
    print_info "Fly.io Region: $FLY_REGION"

    print_success "Fly.io configuration initialized"
}

# Check Fly.io prerequisites
check_fly_prerequisites() {
    print_step "Checking Fly.io prerequisites..."

    # Check Fly.io CLI
    if ! command -v fly &> /dev/null; then
        print_error "Fly.io CLI not installed"
        print_info "Install with: curl -L https://fly.io/install.sh | sh"
        return 1
    fi

    # Check authentication
    if ! fly auth whoami &> /dev/null 2>&1; then
        print_error "Not authenticated with Fly.io"
        print_info "Run: fly auth login"
        return 1
    fi

    # Check if app exists
    if ! fly apps show "$FLY_APP" &> /dev/null; then
        print_warning "Fly.io app does not exist: $FLY_APP"
        print_info "You may need to create it first or check the app name"
    fi

    print_success "Fly.io prerequisites check passed"
}

# Verify secrets configuration
verify_secrets() {
    print_step "Verifying secrets configuration..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would verify secrets"
        return 0
    fi

    local required_secrets=("SECRET_KEY_BASE" "DATABASE_URL")

    if [[ "$ENVIRONMENT" == "production" ]]; then
        required_secrets+=("LIVE_VIEW_SIGNING_SALT" "PHX_HOST")
    fi

    local secrets_list
    secrets_list=$(fly secrets list --app "$FLY_APP" 2>/dev/null | tail -n +2 | awk '{print $1}' || echo "")

    for secret in "${required_secrets[@]}"; do
        if ! echo "$secrets_list" | grep -q "^$secret$"; then
            print_error "Required secret not found: $secret"
            print_info "Set with: fly secrets set $secret=VALUE --app $FLY_APP"
            return 1
        fi
    done

    print_success "Required secrets verified"
}

# Run pre-deployment checks
run_pre_deployment_checks() {
    print_step "Running pre-deployment checks..."

    cd "$PROJECT_ROOT"

    # Check git status for production
    if [[ "$ENVIRONMENT" == "production" ]] && [[ -d .git ]]; then
        if ! git diff --quiet; then
            print_error "Production deployments require clean git status"
            print_info "Commit or stash your changes first"
            return 1
        fi

        # Get current branch and commit
        CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD)
        CURRENT_COMMIT=$(git rev-parse --short HEAD)
        print_info "Deploying branch: $CURRENT_BRANCH (commit: $CURRENT_COMMIT)"

        # Warn if not on main branch for production
        if [[ "$CURRENT_BRANCH" != "main" ]]; then
            print_warning "Deploying to production from branch: $CURRENT_BRANCH (not main)"
            read -p "Continue? (y/N): " -r
            if [[ ! $REPLY =~ ^[Yy]$ ]]; then
                print_info "Deployment cancelled"
                exit 0
            fi
        fi
    fi

    # Run tests if not skipped
    if [[ "$SKIP_TESTS" == "false" ]]; then
        print_step "Running test suite..."
        if ! mix test --max-failures 5 2>&1 | tail -20; then
            if [[ "$ENVIRONMENT" == "production" ]]; then
                print_error "Tests must pass for production deployment"
                return 1
            else
                print_warning "Tests failed, but continuing with non-production deployment"
            fi
        fi
    fi

    # Verify build if not skipped
    if [[ "$SKIP_BUILD" == "false" ]]; then
        print_step "Verifying build..."
        if ! mix compile --warnings-as-errors 2>&1; then
            if [[ "$ENVIRONMENT" == "production" ]]; then
                print_error "Build must be clean for production deployment"
                return 1
            else
                print_warning "Build has warnings, but continuing with non-production deployment"
            fi
        fi
    fi

    # Check quality gates for production
    if [[ "$ENVIRONMENT" == "production" ]] && command -v mix &> /dev/null; then
        print_step "Running quality gates..."
        if ! mix quality.gates 2>&1; then
            print_error "Quality gates must pass for production deployment"
            return 1
        fi
    fi

    print_success "Pre-deployment checks passed"
}

# Deploy to Fly.io
deploy_to_fly() {
    print_step "Deploying to Fly.io ($FLY_APP)..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would deploy with: fly deploy --config $FLY_CONFIG --app $FLY_APP"
        return 0
    fi

    # Confirm production deployment
    if [[ "$ENVIRONMENT" == "production" ]]; then
        echo ""
        print_warning "You are about to deploy to PRODUCTION!"
        echo "App: $FLY_APP"
        echo "Config: $FLY_CONFIG"
        echo "Region: $FLY_REGION"
        echo ""
        read -p "Press ENTER to continue or Ctrl+C to abort..." -r
    fi

    # Set deployment options
    local deploy_options=()
    deploy_options+=("--config" "$FLY_CONFIG")
    deploy_options+=("--app" "$FLY_APP")
    deploy_options+=("--strategy" "rolling")
    deploy_options+=("--wait-timeout" "300s")

    if [[ "$VERBOSE" == "true" ]]; then
        deploy_options+=("--verbose")
    fi

    # Execute deployment
    fly deploy "${deploy_options[@]}"

    print_success "Deployment to Fly.io completed"
}

# Scale application after deployment
scale_application() {
    if [[ "$ENVIRONMENT" != "production" ]]; then
        print_info "Skipping scaling for non-production environment"
        return 0
    fi

    print_step "Scaling production application..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would scale to 2 machines for high availability"
        return 0
    fi

    # Scale to 2 machines for production HA
    fly scale count 2 --app "$FLY_APP" --region "$FLY_REGION" || {
        print_warning "Failed to scale application, continuing..."
    }

    print_success "Application scaling completed"
}

# Perform health checks
perform_health_checks() {
    if [[ "$HEALTH_CHECK" == "false" ]]; then
        print_info "Health checks skipped"
        return 0
    fi

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would perform health checks against https://${FLY_APP}.fly.dev/health"
        return 0
    fi

    print_step "Performing health checks..."

    local health_url="https://${FLY_APP}.fly.dev/health"
    local max_attempts=30
    local attempt=1

    print_info "Health check URL: $health_url"

    # Wait for deployment to be ready
    sleep 15

    while [[ $attempt -le $max_attempts ]]; do
        if curl -sf "$health_url" &> /dev/null; then
            print_success "Health check passed"
            return 0
        fi

        print_info "Health check attempt $attempt/$max_attempts failed, waiting..."
        sleep 10
        ((attempt++))
    done

    print_error "Health checks failed after $max_attempts attempts"

    # Show recent logs for debugging
    print_step "Showing recent logs for debugging..."
    fly logs --app "$FLY_APP" -n 20 2>/dev/null || true

    return 1
}

# Monitor deployment post-deployment
monitor_deployment() {
    print_step "Post-deployment monitoring for $POST_DEPLOY_MONITORING seconds..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would monitor deployment"
        return 0
    fi

    local errors=0
    local checks=0
    local interval=30
    local health_url="https://${FLY_APP}.fly.dev/health"

    while [[ $((checks * interval)) -lt $POST_DEPLOY_MONITORING ]]; do
        ((checks++))

        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 10 "$health_url" || echo "000")

        if [[ "$HTTP_CODE" == "200" ]]; then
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

    if [[ $errors -gt 0 ]]; then
        print_warning "Detected $errors errors during monitoring period"
    else
        print_success "No errors detected during monitoring period"
    fi
}

# Rollback deployment
rollback_deployment() {
    print_header "Rolling back Fly.io deployment"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would perform rollback"
        return 0
    fi

    print_step "Fetching release history..."
    fly releases list --app "$FLY_APP"

    echo ""
    read -p "Enter version to rollback to (e.g., v123): " VERSION

    if [[ -z "$VERSION" ]]; then
        print_error "No version specified"
        return 1
    fi

    print_warning "You are about to rollback $FLY_APP to $VERSION"
    read -p "Press ENTER to continue or Ctrl+C to abort..." -r

    fly releases rollback "$VERSION" --app "$FLY_APP" --yes

    print_step "Waiting for rollback to complete..."
    sleep 30

    # Health check after rollback
    local health_url="https://${FLY_APP}.fly.dev/health"
    local max_attempts=10
    local attempt=1

    while [[ $attempt -le $max_attempts ]]; do
        if curl -sf "$health_url" &> /dev/null; then
            print_success "Rollback health check passed"
            return 0
        fi
        print_info "Waiting for health after rollback (attempt $attempt/$max_attempts)..."
        sleep 10
        ((attempt++))
    done

    print_error "Rollback health check failed"
    return 1
}

# Show deployment status
show_deployment_status() {
    print_step "Deployment status for $FLY_APP..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would show deployment status"
        return 0
    fi

    echo ""
    echo "=== App Status ==="
    fly status --app "$FLY_APP" 2>/dev/null || print_warning "Could not fetch app status"

    echo ""
    echo "=== Recent Logs ==="
    fly logs --app "$FLY_APP" -n 20 2>/dev/null || print_warning "Could not fetch logs"

    echo ""
    echo "=== Health Check ==="
    local health_url="https://${FLY_APP}.fly.dev/health"
    curl -s "$health_url" | jq . 2>/dev/null || curl -s "$health_url" || print_warning "Health check failed"
}

# Show deployment information
show_deployment_info() {
    print_header "Fly.io Deployment Information"

    echo "Environment: $ENVIRONMENT"
    echo "Fly.io App: $FLY_APP"
    echo "Fly.io Config: $FLY_CONFIG"
    echo "Fly.io Region: $FLY_REGION"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN mode - no actual deployment performed"
        return 0
    fi

    echo "Application URL: https://${FLY_APP}.fly.dev"
    echo "Health Check: https://${FLY_APP}.fly.dev/health"

    echo ""
    echo "Next steps:"
    echo "  1. Verify health: curl https://${FLY_APP}.fly.dev/health"
    echo "  2. Deep health:   curl https://${FLY_APP}.fly.dev/health/deep"
    echo "  3. View logs:     fly logs --app ${FLY_APP}"
    echo "  4. SSH access:    fly ssh console --app ${FLY_APP}"
    echo "  5. Rollback:      $0 $ENVIRONMENT --rollback"
    echo ""
}

# Run database migrations (if applicable)
run_database_migrations() {
    print_step "Running database migrations..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would run database migrations"
        return 0
    fi

    # Check if migration script exists
    if [[ ! -f "$PROJECT_ROOT/rel/overlays/bin/migrate" ]]; then
        print_info "No migration script found, skipping migrations"
        return 0
    fi

    # Run migrations via SSH
    print_step "Executing migrations on Fly.io..."

    if ! fly ssh console --app "$FLY_APP" --command "/app/bin/migrate" 2>/dev/null; then
        print_warning "Migration failed or not available"
    else
        print_success "Database migrations completed"
    fi
}

# Main execution function
main() {
    print_header "Fly.io Deployment for Prismatic Platform"

    # Parse options
    parse_options "$@"

    # Initialize configuration
    initialize_fly_config

    # Check prerequisites
    check_fly_prerequisites

    if [[ "$ROLLBACK" == "true" ]]; then
        rollback_deployment
        show_deployment_status
        exit 0
    fi

    # Pre-deployment checks
    verify_secrets
    run_pre_deployment_checks

    # Deploy application
    deploy_to_fly
    scale_application
    run_database_migrations
    perform_health_checks
    monitor_deployment

    # Show deployment status and info
    show_deployment_status
    show_deployment_info

    print_success "Fly.io deployment completed successfully!"
}

# Error handling
cleanup_on_error() {
    local exit_code=$?
    print_error "Fly.io deployment failed with exit code: $exit_code"

    if [[ "$DRY_RUN" == "false" ]]; then
        print_info "Check deployment logs with: fly logs --app $FLY_APP"
        print_info "Check app status with: fly status --app $FLY_APP"
        print_info "Rollback with: $0 $ENVIRONMENT --rollback"
    fi

    exit $exit_code
}

trap cleanup_on_error ERR

# Execute main function with all arguments
main "$@"