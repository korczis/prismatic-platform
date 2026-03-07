#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# =============================================================================
# ARCHER SUPREME: Complete Fly.io Redeployment Script
# =============================================================================
# Account: linhbadass
# Services: PostgreSQL + TimescaleDB, Meilisearch, Prismatic
# Author: ARCHER SUPREME
# Date: 2025-11-04
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# App names
POSTGRES_APP="linhbadass-prismatic-db"
MEILISEARCH_APP="linhbadass-prismatic-meilisearch"
PRISMATIC_APP="linhbadass-prismatic"

log() {
    echo -e "${BLUE}[ARCHER SUPREME]${NC} $1"
}

success() {
    echo -e "${GREEN}✅ $1${NC}"
}

warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

error() {
    echo -e "${RED}❌ $1${NC}"
    exit 1
}

check_auth() {
    log "Checking Fly.io authentication..."
    if ! flyctl auth whoami &>/dev/null; then
        error "Not authenticated to Fly.io. Please run: flyctl auth login"
    fi
    
    CURRENT_EMAIL=$(flyctl auth whoami 2>/dev/null || echo "unknown")
    warning "Current account: $CURRENT_EMAIL"
    warning "Expected: linhbadass account"
    
    read -p "Continue with current account? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        error "Please authenticate with linhbadass account first"
    fi
}

destroy_existing_apps() {
    log "Destroying existing applications..."
    
    for app in "$POSTGRES_APP" "$MEILISEARCH_APP" "$PRISMATIC_APP"; do
        if flyctl apps list | grep -q "$app"; then
            warning "Destroying existing app: $app"
            flyctl apps destroy "$app" --yes || warning "App $app might not exist"
        else
            success "App $app doesn't exist, skipping"
        fi
    done
}

create_postgres_with_timescale() {
    log "Creating PostgreSQL with TimescaleDB..."
    
    cd "$PROJECT_ROOT"
    
    # Update fly.postgres.toml with new app name
    sed -i.bak "s/app = 'prismatic-db'/app = '$POSTGRES_APP'/" fly.postgres.toml
    
    # Create the PostgreSQL app
    flyctl apps create "$POSTGRES_APP" || warning "App might already exist"
    
    # Create volume for PostgreSQL data
    flyctl volumes create postgres_data --region fra --size 20 --app "$POSTGRES_APP" || warning "Volume might exist"
    
    # Set database password
    DB_PASSWORD=$(openssl rand -base64 32)
    flyctl secrets set POSTGRES_PASSWORD="$DB_PASSWORD" --app "$POSTGRES_APP"
    
    # Deploy PostgreSQL
    log "Deploying PostgreSQL with TimescaleDB..."
    flyctl deploy -c fly.postgres.toml --app "$POSTGRES_APP"
    
    # Wait for PostgreSQL to be ready
    log "Waiting for PostgreSQL to be ready..."
    sleep 30
    
    success "PostgreSQL with TimescaleDB deployed: $POSTGRES_APP"
    echo "Database Password: $DB_PASSWORD"
}

create_meilisearch() {
    log "Creating Meilisearch service..."
    
    cd "$PROJECT_ROOT"
    
    # Update fly.meilisearch.toml with new app name
    sed -i.bak "s/app = 'prismatic-meilisearch'/app = '$MEILISEARCH_APP'/" fly.meilisearch.toml
    
    # Create the Meilisearch app
    flyctl apps create "$MEILISEARCH_APP" || warning "App might already exist"
    
    # Create volume for Meilisearch data
    flyctl volumes create meilisearch_data --region fra --size 10 --app "$MEILISEARCH_APP" || warning "Volume might exist"
    
    # Set Meilisearch master key
    MEILI_MASTER_KEY=$(openssl rand -base64 32)
    flyctl secrets set MEILI_MASTER_KEY="$MEILI_MASTER_KEY" --app "$MEILISEARCH_APP"
    
    # Deploy Meilisearch
    log "Deploying Meilisearch..."
    flyctl deploy -c fly.meilisearch.toml --app "$MEILISEARCH_APP"
    
    # Wait for Meilisearch to be ready
    log "Waiting for Meilisearch to be ready..."
    sleep 20
    
    success "Meilisearch deployed: $MEILISEARCH_APP"
    echo "Meilisearch Master Key: $MEILI_MASTER_KEY"
}

create_prismatic_app() {
    log "Creating Prismatic application..."
    
    cd "$PROJECT_ROOT"
    
    # Update fly.toml with new app name and service URLs
    sed -i.bak "s/app = 'prismatic'/app = '$PRISMATIC_APP'/" fly.toml
    sed -i.bak "s/PHX_HOST = '.fly.dev'/PHX_HOST = '$PRISMATIC_APP.fly.dev'/" fly.toml
    sed -i.bak "s/MEILISEARCH_URL = 'http:\/\/prismatic-meilisearch.internal:7700'/MEILISEARCH_URL = 'http:\/\/$MEILISEARCH_APP.internal:7700'/" fly.toml
    
    # Create the Prismatic app
    flyctl apps create "$PRISMATIC_APP" || warning "App might already exist"
    
    # Create volume for application data
    flyctl volumes create prismatic_data --region fra --size 5 --app "$PRISMATIC_APP" || warning "Volume might exist"
    
    # Set application secrets
    SECRET_KEY_BASE=$(mix phx.gen.secret)
    DATABASE_URL="postgres://prismatic:$DB_PASSWORD@$POSTGRES_APP.internal:5432/prismatic"
    
    flyctl secrets set \
        SECRET_KEY_BASE="$SECRET_KEY_BASE" \
        DATABASE_URL="$DATABASE_URL" \
        MEILISEARCH_MASTER_KEY="$MEILI_MASTER_KEY" \
        --app "$PRISMATIC_APP"
    
    # Deploy Prismatic
    log "Deploying Prismatic application..."
    flyctl deploy --app "$PRISMATIC_APP"
    
    success "Prismatic application deployed: $PRISMATIC_APP"
    success "Application URL: https://$PRISMATIC_APP.fly.dev"
}

run_smoke_tests() {
    log "Running smoke tests..."
    
    # Wait for all services to be fully ready
    sleep 60
    
    # Test PostgreSQL connectivity
    log "Testing PostgreSQL connectivity..."
    if flyctl ssh console -a "$POSTGRES_APP" -C "pg_isready -U prismatic" &>/dev/null; then
        success "PostgreSQL is responding"
    else
        error "PostgreSQL is not responding"
    fi
    
    # Test Meilisearch health
    log "Testing Meilisearch health..."
    if curl -f "https://$MEILISEARCH_APP.fly.dev/health" &>/dev/null; then
        success "Meilisearch is responding"
    else
        error "Meilisearch is not responding"
    fi
    
    # Test Prismatic application
    log "Testing Prismatic application..."
    if curl -f "https://$PRISMATIC_APP.fly.dev/health" &>/dev/null; then
        success "Prismatic application is responding"
    else
        error "Prismatic application is not responding"
    fi
    
    success "All smoke tests passed!"
}

cleanup_temp_files() {
    log "Cleaning up temporary files..."
    cd "$PROJECT_ROOT"
    rm -f fly.toml.bak fly.postgres.toml.bak fly.meilisearch.toml.bak
}

main() {
    log "🏹 ARCHER SUPREME: Complete Fly.io Redeployment"
    log "Target Account: linhbadass"
    log "Services: PostgreSQL+TimescaleDB, Meilisearch, Prismatic"
    echo
    
    check_auth
    destroy_existing_apps
    create_postgres_with_timescale
    create_meilisearch
    create_prismatic_app
    run_smoke_tests
    cleanup_temp_files
    
    echo
    success "🎯 DEPLOYMENT COMPLETE!"
    echo
    echo "📋 Deployment Summary:"
    echo "├── PostgreSQL+TimescaleDB: https://$POSTGRES_APP.fly.dev"
    echo "├── Meilisearch: https://$MEILISEARCH_APP.fly.dev"
    echo "└── Prismatic: https://$PRISMATIC_APP.fly.dev"
    echo
    echo "🔑 Credentials saved in Fly.io secrets"
    echo "🏹 ARCHER SUPREME: MISSION ACCOMPLISHED"
}

# Execute main function
main "$@"
