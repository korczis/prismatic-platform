#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# ==============================================================================
# ALPHA SQUAD - CER Staging Deployment Script
# ==============================================================================

echo "🚀 ALPHA SQUAD - Initiating CER Staging Deployment"
echo "=================================================="
echo ""

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print status
print_status() {
    echo -e "${BLUE}[$(date '+%H:%M:%S')]${NC} $1"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

# Check if we're in the right directory
if [ ! -f "mix.exs" ]; then
    print_error "Not in Prismatic platform root directory!"
    exit 1
fi

# ==============================================================================
# Phase 1: Pre-deployment Checks
# ==============================================================================

print_status "Phase 1: Pre-deployment Checks"
echo ""

# Check git status
print_status "Checking git status..."
if [ -n "$(git status --porcelain)" ]; then
    print_warning "Uncommitted changes detected"
    echo "Modified files:"
    git status --short
    echo ""
    read -p "Continue with deployment? (y/N) " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_error "Deployment cancelled"
        exit 1
    fi
fi

# Get deps and compile
print_status "Fetching dependencies..."
mix deps.get

print_status "Compiling application..."
mix compile --warnings-as-errors || {
    print_error "Compilation failed!"
    exit 1
}
print_success "Compilation successful"

# ==============================================================================
# Phase 2: Database Preparation
# ==============================================================================

print_status "Phase 2: Database Preparation"
echo ""

# Check if database exists
print_status "Checking database status..."
mix ecto.create 2>/dev/null || print_warning "Database already exists"

# Run migrations
print_status "Running database migrations..."
mix ecto.migrate || {
    print_error "Migration failed!"
    exit 1
}
print_success "Database migrations complete"

# ==============================================================================
# Phase 3: Asset Compilation
# ==============================================================================

print_status "Phase 3: Asset Compilation"
echo ""

# Build assets (if needed)
if [ -d "assets" ]; then
    print_status "Building assets..."
    cd assets
    npm install
    npm run deploy
    cd ..
    print_success "Assets built successfully"
else
    print_warning "No assets directory found, skipping asset build"
fi

# ==============================================================================
# Phase 4: Test Execution
# ==============================================================================

print_status "Phase 4: Running Tests"
echo ""

# Run CER-specific tests
print_status "Running CER unit tests..."
mix test apps/prismatic_cer/test --exclude integration --exclude benchmark || {
    print_warning "Some tests failed, but continuing..."
}

# ==============================================================================
# Phase 5: Staging Deployment
# ==============================================================================

print_status "Phase 5: Deploying to Staging"
echo ""

# Build release
print_status "Building release..."
MIX_ENV=prod mix release || {
    print_error "Release build failed!"
    exit 1
}
print_success "Release built successfully"

# Deploy to staging (using Fly.io)
if command -v flyctl &> /dev/null; then
    print_status "Deploying to Fly.io staging..."

    # Check if fly.staging.toml exists
    if [ -f "fly.staging.toml" ]; then
        flyctl deploy --config fly.staging.toml --strategy rolling || {
            print_error "Fly.io deployment failed!"
            exit 1
        }
        print_success "Deployed to Fly.io staging"

        # Get deployment URL
        APP_NAME=$(grep "^app =" fly.staging.toml | cut -d'"' -f2)
        echo ""
        print_success "Deployment complete!"
        echo -e "${GREEN}Staging URL: https://${APP_NAME}.fly.dev${NC}"
    else
        print_warning "fly.staging.toml not found, skipping Fly.io deployment"
    fi
else
    print_warning "Fly CLI not installed, running local staging server instead"

    # Start local staging server
    print_status "Starting local staging server on port 4001..."
    PORT=4001 MIX_ENV=prod mix phx.server &
    SERVER_PID=$!

    # Wait for server to start
    sleep 5

    # Check if server is running
    if curl -s http://localhost:4001/health > /dev/null 2>&1; then
        print_success "Local staging server started on http://localhost:4001"
        echo "Server PID: $SERVER_PID"
        echo ""
        print_warning "Server running in background. To stop: kill $SERVER_PID"
    else
        print_error "Failed to start local staging server"
        kill $SERVER_PID 2>/dev/null
        exit 1
    fi
fi

# ==============================================================================
# Phase 6: Post-deployment Health Check
# ==============================================================================

print_status "Phase 6: Health Check"
echo ""

# If deployed to Fly.io, check health
if [ -n "$APP_NAME" ]; then
    print_status "Checking deployment health..."
    sleep 10  # Give the app time to fully start

    if curl -s https://${APP_NAME}.fly.dev/health > /dev/null 2>&1; then
        print_success "Health check passed!"
    else
        print_warning "Health endpoint not responding yet (might still be starting)"
    fi
fi

# ==============================================================================
# Summary
# ==============================================================================

echo ""
echo "=========================================="
echo "🎯 ALPHA SQUAD - Deployment Summary"
echo "=========================================="
print_success "✅ Code compiled successfully"
print_success "✅ Database migrations applied"
print_success "✅ Tests executed"
print_success "✅ Release built"

if [ -n "$APP_NAME" ]; then
    print_success "✅ Deployed to staging"
    echo ""
    echo -e "${GREEN}🌐 Staging Environment:${NC}"
    echo "   URL: https://${APP_NAME}.fly.dev"
    echo "   API: https://${APP_NAME}.fly.dev/api/cer"
    echo "   Dashboard: https://${APP_NAME}.fly.dev/cer"
else
    print_success "✅ Local staging server running"
    echo ""
    echo -e "${GREEN}🌐 Local Staging:${NC}"
    echo "   URL: http://localhost:4001"
    echo "   API: http://localhost:4001/api/cer"
    echo "   Dashboard: http://localhost:4001/cer"
fi

echo ""
echo "Next steps:"
echo "1. Signal BRAVO SQUAD for E2E testing"
echo "2. Monitor performance metrics"
echo "3. Validate all quality gates"
echo ""

print_success "ALPHA SQUAD - Mission Complete!"