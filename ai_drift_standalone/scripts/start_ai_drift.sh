#!/bin/bash

################################################################################
# AI Drift Standalone Server Startup Script
#
# Purpose: Launch and verify AI Drift standalone Phoenix application
# Port: 4005
# Database: ai_drift_standalone_dev
# API: http://localhost:4005/api/v1/*
# OpenAPI: http://localhost:4005/api/drift/openapi
#
# Created: 2026-02-03
# Author: ARCHER SUPREME
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
PORT=4005
DATABASE="ai_drift_standalone_dev"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper functions
print_header() {
    echo -e "${BLUE}=======================================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}=======================================================${NC}"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

# Step 1: Verify we're in the right directory
verify_directory() {
    print_header "Step 1/6: Verifying Directory Structure"

    if [ ! -f "$PROJECT_ROOT/mix.exs" ]; then
        print_error "mix.exs not found. Not in AI Drift standalone directory!"
        exit 1
    fi

    if [ ! -d "$PROJECT_ROOT/lib/ai_drift_web" ]; then
        print_error "lib/ai_drift_web not found. Invalid project structure!"
        exit 1
    fi

    # Count Elixir files
    local file_count=$(find "$PROJECT_ROOT" -type f \( -name "*.ex" -o -name "*.exs" \) 2>/dev/null | wc -l | tr -d ' ')
    print_success "Directory verified: $PROJECT_ROOT"
    print_info "Found $file_count Elixir files"
}

# Step 2: Check database connectivity
check_database() {
    print_header "Step 2/6: Database Connectivity Check"

    # Check if PostgreSQL is running
    if ! pg_isready -h localhost -U postgres >/dev/null 2>&1; then
        print_error "PostgreSQL is not running!"
        print_info "Start PostgreSQL with: pg_ctl start"
        exit 1
    fi

    print_success "PostgreSQL is running"

    # Check if database exists
    if psql -h localhost -U postgres -lqt 2>/dev/null | cut -d \| -f 1 | grep -qw "$DATABASE"; then
        # Count tables in database
        local table_count=$(psql -h localhost -U postgres -d "$DATABASE" -t -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'public';" 2>/dev/null | tr -d ' ')
        print_success "Database '$DATABASE' exists with $table_count tables"
    else
        print_warning "Database '$DATABASE' does not exist. Will be created on first run."
    fi
}

# Step 3: Install dependencies and compile
setup_project() {
    print_header "Step 3/6: Project Setup and Compilation"

    cd "$PROJECT_ROOT"

    # Get dependencies
    print_info "Fetching dependencies..."
    mix deps.get --quiet

    # Compile
    print_info "Compiling project..."
    mix compile --warnings-as-errors 2>/dev/null || {
        print_warning "Compilation had warnings, continuing anyway..."
        mix compile 2>/dev/null
    }

    print_success "Project compiled successfully"

    # Setup database if needed
    if ! psql -h localhost -U postgres -lqt 2>/dev/null | cut -d \| -f 1 | grep -qw "$DATABASE"; then
        print_info "Creating and migrating database..."
        mix ecto.create
        mix ecto.migrate
        print_success "Database created and migrated"
    else
        print_info "Running migrations..."
        mix ecto.migrate
        print_success "Migrations complete"
    fi
}

# Step 4: Kill any existing process on port
kill_existing_server() {
    print_header "Step 4/6: Checking for Existing Server"

    local pid=$(lsof -ti:$PORT 2>/dev/null)
    if [ ! -z "$pid" ]; then
        print_warning "Found existing process on port $PORT (PID: $pid)"
        print_info "Killing existing process..."
        kill -9 $pid 2>/dev/null || true
        sleep 2
        print_success "Existing process terminated"
    else
        print_success "Port $PORT is available"
    fi
}

# Step 5: Start the server
start_server() {
    print_header "Step 5/6: Starting AI Drift Server"

    cd "$PROJECT_ROOT"

    print_info "Starting Phoenix server on port $PORT..."
    print_info "Server will run in the background..."

    # Start server in background
    PORT=$PORT mix phx.server > /tmp/ai_drift_server.log 2>&1 &
    local server_pid=$!

    print_info "Server starting with PID: $server_pid"
    print_info "Waiting for server to be ready..."

    # Wait for server to start (max 30 seconds)
    local count=0
    while [ $count -lt 30 ]; do
        if curl -s http://localhost:$PORT/health >/dev/null 2>&1; then
            print_success "Server is running!"
            return 0
        fi
        sleep 1
        count=$((count + 1))
        echo -n "."
    done

    print_error "Server failed to start within 30 seconds"
    print_info "Check logs at: /tmp/ai_drift_server.log"
    tail -20 /tmp/ai_drift_server.log
    return 1
}

# Step 6: Verify all endpoints
verify_endpoints() {
    print_header "Step 6/6: Endpoint Verification"

    local all_passed=true

    # Test health endpoint
    print_info "Testing health endpoint..."
    local health_response=$(curl -s http://localhost:$PORT/health 2>/dev/null)
    if echo "$health_response" | grep -q "healthy"; then
        print_success "Health check: $health_response"
    else
        print_error "Health check failed"
        all_passed=false
    fi

    # Test API endpoints
    print_info "Testing API endpoints..."

    # Test events API
    local events_response=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:$PORT/api/v1/events 2>/dev/null)
    if [ "$events_response" = "200" ]; then
        print_success "GET /api/v1/events: 200 OK"
    else
        print_error "GET /api/v1/events: $events_response"
        all_passed=false
    fi

    # Test risk API
    local risk_response=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:$PORT/api/v1/risk 2>/dev/null)
    if [ "$risk_response" = "200" ]; then
        print_success "GET /api/v1/risk: 200 OK"
    else
        print_error "GET /api/v1/risk: $risk_response"
        all_passed=false
    fi

    # Test OpenAPI spec
    local openapi_response=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:$PORT/api/drift/openapi 2>/dev/null)
    if [ "$openapi_response" = "200" ]; then
        print_success "GET /api/drift/openapi: 200 OK"
    else
        print_error "GET /api/drift/openapi: $openapi_response"
        all_passed=false
    fi

    # Test Swagger UI
    local swagger_response=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:$PORT/api/drift/docs 2>/dev/null)
    if [ "$swagger_response" = "200" ] || [ "$swagger_response" = "302" ]; then
        print_success "GET /api/drift/docs: $swagger_response"
    else
        print_error "GET /api/drift/docs: $swagger_response"
        all_passed=false
    fi

    if [ "$all_passed" = true ]; then
        print_success "All endpoint verifications passed!"
    else
        print_warning "Some endpoints failed verification"
    fi
}

# Main execution
main() {
    print_header "AI DRIFT STANDALONE SERVER LAUNCHER"
    echo -e "${BLUE}Port: $PORT | Database: $DATABASE${NC}"
    echo ""

    verify_directory
    check_database
    setup_project
    kill_existing_server
    start_server
    verify_endpoints

    echo ""
    print_header "SERVER READY"
    echo -e "${GREEN}AI Drift Standalone is running!${NC}"
    echo ""
    echo "Access points:"
    echo "  • Health Check:  http://localhost:$PORT/health"
    echo "  • API Base:      http://localhost:$PORT/api/v1"
    echo "  • Swagger UI:    http://localhost:$PORT/api/drift/docs"
    echo "  • OpenAPI Spec:  http://localhost:$PORT/api/drift/openapi"
    echo "  • LiveView:      http://localhost:$PORT/"
    echo ""
    echo "API Endpoints available:"
    echo "  • Events:        /api/v1/events"
    echo "  • Baselines:     /api/v1/baselines"
    echo "  • Drift:         /api/v1/drift/*"
    echo "  • Risk:          /api/v1/risk"
    echo "  • Analytics:     /api/v1/analytics/*"
    echo "  • Alerts:        /api/v1/alerts"
    echo "  • Governance:    /api/v1/governance/*"
    echo ""
    echo "Server logs: /tmp/ai_drift_server.log"
    echo "To stop: kill $(lsof -ti:$PORT 2>/dev/null || echo '[PID]')"
    echo ""
}

# Run main function
main "$@"