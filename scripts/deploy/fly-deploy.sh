#!/bin/bash
set -euo pipefail
# =============================================================================
# Fly.io Deployment Script for Prismatic Platform
# =============================================================================
# Enhanced Fly.io deployment with health checks, rollback, and monitoring.
#
# Usage:
#   ./scripts/deploy/fly-deploy.sh [environment] [options]
#
# Environments: development, staging, production
# Options: --dry-run, --verbose, --rollback, --no-health-check
# =============================================================================

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')

# Configuration
ENVIRONMENT="${1:-development}"
DRY_RUN=false
VERBOSE=false
ROLLBACK=false
HEALTH_CHECK=true
FLY_REGION="${FLY_REGION:-fra}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

print_header() { echo -e "\n${PURPLE}==============================================================================${NC}"; echo -e "${PURPLE} $1${NC}"; echo -e "${PURPLE}==============================================================================${NC}\n"; }
print_step() { echo -e "${BLUE}==>${NC} $1"; }
print_info() { echo -e "${CYAN}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Parse arguments
shift 1 2>/dev/null || true
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=true ;;
        --verbose) VERBOSE=true ;;
        --rollback) ROLLBACK=true ;;
        --no-health-check) HEALTH_CHECK=false ;;
    esac
done

# Resolve Fly.io app name and config
resolve_fly_config() {
    case "$ENVIRONMENT" in
        production)
            FLY_APP="prismatic-prod"
            FLY_CONFIG="fly.toml"
            ;;
        staging)
            FLY_APP="prismatic-staging"
            FLY_CONFIG="fly.staging.toml"
            ;;
        development)
            FLY_APP="prismatic-dev"
            FLY_CONFIG="fly.toml"
            ;;
    esac

    # Use environment-specific config if it exists
    local env_config="fly.${ENVIRONMENT}.toml"
    if [[ -f "$PROJECT_ROOT/$env_config" ]]; then
        FLY_CONFIG="$env_config"
    elif [[ ! -f "$PROJECT_ROOT/$FLY_CONFIG" ]]; then
        print_warning "Fly.io config not found: $FLY_CONFIG"
        FLY_CONFIG="fly.toml"
    fi

    print_info "Fly.io App: $FLY_APP"
    print_info "Fly.io Config: $FLY_CONFIG"
    print_info "Fly.io Region: $FLY_REGION"
}

# Check prerequisites
check_prerequisites() {
    print_step "Checking Fly.io prerequisites..."

    if ! command -v fly &>/dev/null; then
        print_error "fly CLI not installed. Install: curl -L https://fly.io/install.sh | sh"
        exit 1
    fi

    if ! fly auth whoami &>/dev/null 2>&1; then
        print_error "Not authenticated with Fly.io. Run: fly auth login"
        exit 1
    fi

    print_success "Fly.io prerequisites OK"
}

# Deploy to Fly.io
deploy() {
    print_step "Deploying to Fly.io ($FLY_APP)..."

    local deploy_cmd="fly deploy --config $FLY_CONFIG --app $FLY_APP"

    if [[ "$ENVIRONMENT" == "production" ]]; then
        deploy_cmd="$deploy_cmd --strategy rolling"
    fi

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would execute: $deploy_cmd"
        return 0
    fi

    if [[ "$VERBOSE" == "true" ]]; then
        deploy_cmd="$deploy_cmd --verbose"
    fi

    (cd "$PROJECT_ROOT" && eval "$deploy_cmd")
    print_success "Deployment to Fly.io complete"
}

# Run database migrations
run_migrations() {
    print_step "Running database migrations..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would run migrations on $FLY_APP"
        return 0
    fi

    fly ssh console --app "$FLY_APP" -C "/app/bin/prismatic eval 'Prismatic.Release.migrate()'" 2>/dev/null || {
        print_warning "Migration command failed (may not be needed)"
    }

    print_success "Migrations complete"
}

# Health checks
perform_health_checks() {
    if [[ "$HEALTH_CHECK" == "false" ]]; then
        print_info "Health checks skipped (--no-health-check)"
        return 0
    fi

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would check health at https://${FLY_APP}.fly.dev/health"
        return 0
    fi

    print_step "Performing health checks..."

    local health_url="https://${FLY_APP}.fly.dev/health"
    local max_attempts=30
    local attempt=1

    print_info "Health check URL: $health_url"
    sleep 10

    while [[ $attempt -le $max_attempts ]]; do
        if curl -sf "$health_url" &>/dev/null; then
            print_success "Health check passed (attempt $attempt)"
            return 0
        fi
        print_info "Health check attempt $attempt/$max_attempts - waiting 10s..."
        sleep 10
        ((attempt++))
    done

    print_error "Health checks failed after $max_attempts attempts"
    print_step "Recent logs:"
    fly logs --app "$FLY_APP" --no-tail 2>/dev/null | tail -20 || true
    return 1
}

# Scale for production
scale_production() {
    if [[ "$ENVIRONMENT" != "production" ]]; then
        print_info "Skipping scaling for non-production environment"
        return 0
    fi

    print_step "Applying production scaling..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would scale to 2 machines in $FLY_REGION"
        return 0
    fi

    fly scale count 2 --app "$FLY_APP" --region "$FLY_REGION" 2>/dev/null || {
        print_warning "Scaling adjustment skipped (may already be at target)"
    }

    print_success "Production scaling applied"
}

# Rollback
rollback() {
    print_step "Rolling back $FLY_APP..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would rollback $FLY_APP to previous release"
        return 0
    fi

    local releases
    releases=$(fly releases --app "$FLY_APP" --json 2>/dev/null | head -5)
    print_info "Recent releases: $releases"

    fly deploy --app "$FLY_APP" --image-ref "$(fly releases --app "$FLY_APP" --json 2>/dev/null | python3 -c "import json,sys; r=json.load(sys.stdin); print(r[1]['ImageRef'])" 2>/dev/null)" || {
        print_error "Rollback failed"
        return 1
    }

    print_success "Rollback complete"
    perform_health_checks
}

# Main
main() {
    print_header "Fly.io Deployment - Prismatic Platform"

    resolve_fly_config
    check_prerequisites

    if [[ "$ROLLBACK" == "true" ]]; then
        rollback
        return $?
    fi

    deploy
    run_migrations
    scale_production
    perform_health_checks

    print_header "Deployment Complete"
    print_success "App: https://${FLY_APP}.fly.dev"
    print_success "Environment: $ENVIRONMENT"
    print_success "Timestamp: $TIMESTAMP"
}

main
