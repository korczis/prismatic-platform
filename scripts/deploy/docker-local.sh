#!/bin/bash
# =============================================================================
# Docker Local Deployment Script for Prismatic Platform
# =============================================================================
# Local Docker Compose deployment with comprehensive development environment
# setup, including PostgreSQL, Redis, Meilisearch, and all required services.
#
# Usage:
#   ./scripts/deploy/docker-local.sh [environment] [options]
#
# Environments: development, staging, testing
# Options: --dry-run, --verbose, --rollback, --no-health-check, --skip-tests, --skip-build
#
# Docker Services:
# - Phoenix application with hot reload
# - PostgreSQL database with persistent data
# - Redis for caching and sessions
# - Meilisearch for search functionality
# - Tailwind CSS watcher
# - Log aggregation and monitoring
# =============================================================================

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')

# Docker Configuration
DOCKER_COMPOSE_FILE="docker-compose.yml"
DOCKER_COMPOSE_OVERRIDE=""
COMPOSE_PROJECT_NAME=""
DOCKER_NETWORK=""

# Application Configuration
APP_NAME="prismatic"
ENVIRONMENT="${1:-development}"
DRY_RUN=false
VERBOSE=false
ROLLBACK=false
HEALTH_CHECK=true
SKIP_TESTS=false
SKIP_BUILD=false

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
Docker Local Deployment Script for Prismatic Platform
=====================================================

USAGE:
  ./scripts/deploy/docker-local.sh [environment] [options]

ENVIRONMENTS:
  development Local development with hot reload (default)
  staging     Local staging environment
  testing     Testing environment with test database

OPTIONS:
  --dry-run          Show what would be deployed without executing
  --verbose          Enable verbose docker-compose output
  --rollback         Stop and remove all containers (cleanup)
  --no-health-check  Skip post-deployment health checks
  --skip-tests       Skip test suite execution
  --skip-build       Skip image building (use existing images)
  --help             Show this help information

PREREQUISITES:
  - Docker and Docker Compose installed
  - Sufficient disk space for images and volumes
  - Ports 4000, 5432, 6379, 7700 available

EXAMPLES:
  ./scripts/deploy/docker-local.sh                    # Development environment
  ./scripts/deploy/docker-local.sh development        # Same as above
  ./scripts/deploy/docker-local.sh staging --verbose  # Local staging
  ./scripts/deploy/docker-local.sh --rollback         # Cleanup all containers

DOCKER SERVICES:
  - app: Phoenix application (port 4000)
  - db: PostgreSQL database (port 5432)
  - redis: Redis cache (port 6379)
  - search: Meilisearch (port 7700)
  - tailwind: CSS watcher (development only)
EOF
}

# Initialize Docker configuration
initialize_docker_config() {
    print_step "Initializing Docker configuration..."

    # Set configuration based on environment
    case "$ENVIRONMENT" in
        development)
            DOCKER_COMPOSE_OVERRIDE="docker-compose.dev.yml"
            COMPOSE_PROJECT_NAME="prismatic-dev"
            ;;
        staging)
            DOCKER_COMPOSE_OVERRIDE="docker-compose.staging.yml"
            COMPOSE_PROJECT_NAME="prismatic-staging"
            ;;
        testing)
            DOCKER_COMPOSE_OVERRIDE="docker-compose.test.yml"
            COMPOSE_PROJECT_NAME="prismatic-test"
            ;;
        *)
            print_error "Unsupported environment for Docker deployment: $ENVIRONMENT"
            print_info "Supported environments: development, staging, testing"
            return 1
            ;;
    esac

    DOCKER_NETWORK="${COMPOSE_PROJECT_NAME}_default"

    print_info "Docker Compose Project: $COMPOSE_PROJECT_NAME"
    print_info "Docker Compose File: $DOCKER_COMPOSE_FILE"
    print_info "Docker Compose Override: $DOCKER_COMPOSE_OVERRIDE"
    print_info "Docker Network: $DOCKER_NETWORK"

    # Export environment variables for Docker Compose
    export COMPOSE_PROJECT_NAME
    export MIX_ENV="$([[ "$ENVIRONMENT" == "testing" ]] && echo "test" || echo "dev")"
    export NODE_ENV="development"
    export PHX_HOST="localhost"

    print_success "Docker configuration initialized"
}

# Check Docker prerequisites
check_docker_prerequisites() {
    print_step "Checking Docker prerequisites..."

    # Check Docker
    if ! command -v docker &> /dev/null; then
        print_error "Docker not installed"
        print_info "Install Docker from: https://docs.docker.com/get-docker/"
        return 1
    fi

    # Check if Docker is running
    if ! docker info &> /dev/null; then
        print_error "Docker is not running"
        print_info "Start Docker service or Docker Desktop"
        return 1
    fi

    # Check Docker Compose
    local compose_cmd=""
    if command -v docker-compose &> /dev/null; then
        compose_cmd="docker-compose"
    elif docker compose version &> /dev/null 2>&1; then
        compose_cmd="docker compose"
    else
        print_error "Docker Compose not available"
        print_info "Install Docker Compose or update Docker"
        return 1
    fi

    # Export compose command for later use
    export COMPOSE_CMD="$compose_cmd"

    # Check available disk space (at least 2GB)
    local available_space
    available_space=$(df "$PROJECT_ROOT" | awk 'NR==2 {print $4}')
    if [[ $available_space -lt 2097152 ]]; then  # 2GB in KB
        print_warning "Low disk space (less than 2GB available)"
    fi

    # Check port availability
    local required_ports=(4000 5432 6379 7700)
    for port in "${required_ports[@]}"; do
        if lsof -Pi ":$port" -sTCP:LISTEN -t &>/dev/null; then
            print_warning "Port $port is already in use"
        fi
    done

    print_success "Docker prerequisites check passed"
}

# Create Docker Compose configuration files
create_docker_compose_files() {
    print_step "Creating Docker Compose configuration..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create Docker Compose files"
        return 0
    fi

    cd "$PROJECT_ROOT"

    # Create main docker-compose.yml if it doesn't exist
    if [[ ! -f "$DOCKER_COMPOSE_FILE" ]]; then
        print_step "Creating main docker-compose.yml..."

        cat > "$DOCKER_COMPOSE_FILE" << 'EOF'
version: '3.8'

services:
  db:
    image: postgres:15-alpine
    environment:
      POSTGRES_DB: prismatic_dev
      POSTGRES_USER: prismatic
      POSTGRES_PASSWORD: prismatic
      PGDATA: /var/lib/postgresql/data/pgdata
    ports:
      - "5432:5432"
    volumes:
      - postgres_data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U prismatic -d prismatic_dev"]
      interval: 10s
      timeout: 5s
      retries: 5
    restart: unless-stopped

  redis:
    image: redis:7-alpine
    ports:
      - "6379:6379"
    volumes:
      - redis_data:/data
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5
    restart: unless-stopped

  search:
    image: getmeili/meilisearch:v1.5
    environment:
      MEILI_ENV: development
      MEILI_MASTER_KEY: prismatic_search_key_dev
    ports:
      - "7700:7700"
    volumes:
      - meilisearch_data:/meili_data
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:7700/health"]
      interval: 10s
      timeout: 5s
      retries: 5
    restart: unless-stopped

volumes:
  postgres_data:
  redis_data:
  meilisearch_data:

networks:
  default:
    driver: bridge
EOF
    fi

    # Create development override
    if [[ "$ENVIRONMENT" == "development" && ! -f "$DOCKER_COMPOSE_OVERRIDE" ]]; then
        print_step "Creating development docker-compose override..."

        cat > "$DOCKER_COMPOSE_OVERRIDE" << 'EOF'
version: '3.8'

services:
  app:
    build:
      context: .
      dockerfile: Dockerfile.dev
    environment:
      MIX_ENV: dev
      NODE_ENV: development
      PHX_HOST: localhost
      PHX_SERVER: "true"
      DATABASE_URL: postgres://prismatic:prismatic@db:5432/prismatic_dev
      REDIS_URL: redis://redis:6379/0
      MEILISEARCH_URL: http://search:7700
      MEILISEARCH_API_KEY: prismatic_search_key_dev
      SECRET_KEY_BASE: supersecretkeysupersecretkeysupersecretkeysupersecretkeysupersecretkeysupersecretkey
    ports:
      - "4000:4000"
    volumes:
      - .:/app
      - /app/deps
      - /app/_build
      - /app/node_modules
      - /app/priv/static
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy
      search:
        condition: service_healthy
    stdin_open: true
    tty: true
    restart: unless-stopped

  tailwind:
    build:
      context: .
      dockerfile: Dockerfile.dev
    command: npm run watch:css
    volumes:
      - .:/app
      - /app/node_modules
    working_dir: /app
    profiles: ["dev"]
    restart: unless-stopped

  db:
    environment:
      POSTGRES_DB: prismatic_dev
    volumes:
      - ./priv/repo/seeds.exs:/docker-entrypoint-initdb.d/seeds.exs:ro
EOF
    fi

    # Create staging override
    if [[ "$ENVIRONMENT" == "staging" && ! -f "$DOCKER_COMPOSE_OVERRIDE" ]]; then
        print_step "Creating staging docker-compose override..."

        cat > "$DOCKER_COMPOSE_OVERRIDE" << 'EOF'
version: '3.8'

services:
  app:
    build:
      context: .
      dockerfile: Dockerfile
    environment:
      MIX_ENV: prod
      NODE_ENV: production
      PHX_HOST: localhost
      PHX_SERVER: "true"
      DATABASE_URL: postgres://prismatic:prismatic@db:5432/prismatic_staging
      REDIS_URL: redis://redis:6379/1
      MEILISEARCH_URL: http://search:7700
      MEILISEARCH_API_KEY: prismatic_search_key_staging
      SECRET_KEY_BASE: supersecretkeysupersecretkeysupersecretkeysupersecretkeysupersecretkeysupersecretkey
    ports:
      - "4000:4000"
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy
      search:
        condition: service_healthy
    restart: unless-stopped

  db:
    environment:
      POSTGRES_DB: prismatic_staging
EOF
    fi

    # Create testing override
    if [[ "$ENVIRONMENT" == "testing" && ! -f "$DOCKER_COMPOSE_OVERRIDE" ]]; then
        print_step "Creating testing docker-compose override..."

        cat > "$DOCKER_COMPOSE_OVERRIDE" << 'EOF'
version: '3.8'

services:
  app:
    build:
      context: .
      dockerfile: Dockerfile.dev
    environment:
      MIX_ENV: test
      NODE_ENV: test
      DATABASE_URL: postgres://prismatic:prismatic@db:5432/prismatic_test
      REDIS_URL: redis://redis:6379/2
      SECRET_KEY_BASE: testsecretkeytestsecretkeytestsecretkeytestsecretkeytestsecretkeytestsecretkey
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy
    profiles: ["test"]
    restart: "no"

  db:
    environment:
      POSTGRES_DB: prismatic_test
EOF
    fi

    print_success "Docker Compose configuration created"
}

# Create development Dockerfile
create_development_dockerfile() {
    print_step "Creating development Dockerfile..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create development Dockerfile"
        return 0
    fi

    cd "$PROJECT_ROOT"

    if [[ ! -f "Dockerfile.dev" ]]; then
        print_step "Creating Dockerfile.dev..."

        cat > "Dockerfile.dev" << 'EOF'
FROM elixir:1.19-alpine

# Install build dependencies
RUN apk add --no-cache \
    build-base \
    git \
    nodejs \
    npm \
    curl \
    inotify-tools \
    postgresql-client

# Set working directory
WORKDIR /app

# Install hex and rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# Copy dependency files
COPY mix.exs mix.lock ./
COPY config config
COPY apps apps

# Install Elixir dependencies
RUN mix deps.get

# Install Node.js dependencies
COPY package.json package-lock.json* ./
COPY assets assets
RUN npm install

# Copy application code
COPY . .

# Compile dependencies and application
RUN mix deps.compile
RUN mix compile

# Generate static assets
RUN npm run deploy --prefix assets
RUN mix phx.digest

# Expose port
EXPOSE 4000

# Start command with hot reloading
CMD ["mix", "phx.server"]
EOF
    fi

    print_success "Development Dockerfile created"
}

# Build Docker images
build_docker_images() {
    if [[ "$SKIP_BUILD" == "true" ]]; then
        print_info "Skipping Docker image build"
        return 0
    fi

    print_step "Building Docker images..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would build Docker images"
        return 0
    fi

    cd "$PROJECT_ROOT"

    local compose_files=()
    compose_files+=("-f" "$DOCKER_COMPOSE_FILE")

    if [[ -f "$DOCKER_COMPOSE_OVERRIDE" ]]; then
        compose_files+=("-f" "$DOCKER_COMPOSE_OVERRIDE")
    fi

    local build_options=()
    if [[ "$VERBOSE" == "true" ]]; then
        build_options+=("--verbose")
    fi

    # Build images
    $COMPOSE_CMD "${compose_files[@]}" build "${build_options[@]}"

    print_success "Docker images built successfully"
}

# Start Docker services
start_docker_services() {
    print_step "Starting Docker services..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would start Docker services"
        return 0
    fi

    cd "$PROJECT_ROOT"

    local compose_files=()
    compose_files+=("-f" "$DOCKER_COMPOSE_FILE")

    if [[ -f "$DOCKER_COMPOSE_OVERRIDE" ]]; then
        compose_files+=("-f" "$DOCKER_COMPOSE_OVERRIDE")
    fi

    # Stop any existing services first
    $COMPOSE_CMD "${compose_files[@]}" down || true

    # Start services
    if [[ "$ENVIRONMENT" == "development" ]]; then
        # Start with dev profile for development
        $COMPOSE_CMD "${compose_files[@]}" --profile dev up -d
    else
        $COMPOSE_CMD "${compose_files[@]}" up -d
    fi

    print_success "Docker services started"
}

# Wait for services to be healthy
wait_for_services() {
    print_step "Waiting for services to be healthy..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would wait for services"
        return 0
    fi

    local compose_files=()
    compose_files+=("-f" "$DOCKER_COMPOSE_FILE")

    if [[ -f "$DOCKER_COMPOSE_OVERRIDE" ]]; then
        compose_files+=("-f" "$DOCKER_COMPOSE_OVERRIDE")
    fi

    local max_attempts=60  # 5 minutes
    local attempt=1

    while [[ $attempt -le $max_attempts ]]; do
        local unhealthy_services
        unhealthy_services=$($COMPOSE_CMD "${compose_files[@]}" ps --filter "health=unhealthy" --format "table {{.Service}}" | tail -n +2 || echo "")

        if [[ -z "$unhealthy_services" ]]; then
            print_success "All services are healthy"
            return 0
        fi

        print_info "Waiting for services to be healthy (attempt $attempt/$max_attempts)..."
        print_info "Unhealthy services: $(echo "$unhealthy_services" | tr '\n' ' ')"

        sleep 5
        ((attempt++))
    done

    print_error "Some services are still unhealthy after 5 minutes"

    # Show service status for debugging
    $COMPOSE_CMD "${compose_files[@]}" ps

    return 1
}

# Run database migrations
run_database_migrations() {
    print_step "Running database migrations..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would run database migrations"
        return 0
    fi

    cd "$PROJECT_ROOT"

    local compose_files=()
    compose_files+=("-f" "$DOCKER_COMPOSE_FILE")

    if [[ -f "$DOCKER_COMPOSE_OVERRIDE" ]]; then
        compose_files+=("-f" "$DOCKER_COMPOSE_OVERRIDE")
    fi

    # Check if app service exists
    if ! $COMPOSE_CMD "${compose_files[@]}" config --services | grep -q "^app$"; then
        print_info "No app service defined, skipping migrations"
        return 0
    fi

    # Run migrations
    $COMPOSE_CMD "${compose_files[@]}" exec -T app mix ecto.migrate || {
        print_warning "Migrations failed or not available"
        return 0
    }

    # Seed database for development
    if [[ "$ENVIRONMENT" == "development" ]]; then
        print_step "Seeding development database..."
        $COMPOSE_CMD "${compose_files[@]}" exec -T app mix run priv/repo/seeds.exs || {
            print_info "No seeds file found or seeding failed"
        }
    fi

    print_success "Database migrations completed"
}

# Perform health checks
perform_health_checks() {
    if [[ "$HEALTH_CHECK" == "false" ]]; then
        print_info "Health checks skipped"
        return 0
    fi

    print_step "Performing application health checks..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would perform health checks"
        return 0
    fi

    # Check if app service is running
    local compose_files=()
    compose_files+=("-f" "$DOCKER_COMPOSE_FILE")

    if [[ -f "$DOCKER_COMPOSE_OVERRIDE" ]]; then
        compose_files+=("-f" "$DOCKER_COMPOSE_OVERRIDE")
    fi

    if ! $COMPOSE_CMD "${compose_files[@]}" config --services | grep -q "^app$"; then
        print_info "No app service defined, skipping application health check"
        return 0
    fi

    local health_url="http://localhost:4000/health"
    local max_attempts=30
    local attempt=1

    print_info "Health check URL: $health_url"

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

    # Show container logs for debugging
    print_step "Showing container logs for debugging..."
    $COMPOSE_CMD "${compose_files[@]}" logs --tail=20 app || true

    return 1
}

# Rollback (cleanup) deployment
rollback_deployment() {
    print_header "Rolling back Docker deployment (cleanup)"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would stop and remove all containers and volumes"
        return 0
    fi

    cd "$PROJECT_ROOT"

    local compose_files=()
    compose_files+=("-f" "$DOCKER_COMPOSE_FILE")

    if [[ -f "$DOCKER_COMPOSE_OVERRIDE" ]]; then
        compose_files+=("-f" "$DOCKER_COMPOSE_OVERRIDE")
    fi

    print_step "Stopping and removing containers..."
    $COMPOSE_CMD "${compose_files[@]}" down --volumes --remove-orphans

    print_step "Removing Docker images..."
    docker image prune -f --filter "label=com.docker.compose.project=$COMPOSE_PROJECT_NAME" || true

    print_step "Removing Docker networks..."
    docker network rm "$DOCKER_NETWORK" 2>/dev/null || true

    print_success "Docker deployment cleanup completed"
}

# Show deployment information
show_deployment_info() {
    print_header "Docker Local Deployment Information"

    echo "Environment: $ENVIRONMENT"
    echo "Compose Project: $COMPOSE_PROJECT_NAME"
    echo "Compose File: $DOCKER_COMPOSE_FILE"
    echo "Compose Override: $DOCKER_COMPOSE_OVERRIDE"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN mode - no actual deployment performed"
        return 0
    fi

    cd "$PROJECT_ROOT"

    local compose_files=()
    compose_files+=("-f" "$DOCKER_COMPOSE_FILE")

    if [[ -f "$DOCKER_COMPOSE_OVERRIDE" ]]; then
        compose_files+=("-f" "$DOCKER_COMPOSE_OVERRIDE")
    fi

    echo ""
    echo "=== Service Status ==="
    $COMPOSE_CMD "${compose_files[@]}" ps 2>/dev/null || true

    echo ""
    echo "Access URLs:"
    echo "  Application: http://localhost:4000"
    echo "  Health Check: http://localhost:4000/health"
    echo "  PostgreSQL: localhost:5432 (prismatic/prismatic)"
    echo "  Redis: localhost:6379"
    echo "  Meilisearch: http://localhost:7700"

    echo ""
    echo "Useful commands:"
    echo "  View logs: $COMPOSE_CMD ${compose_files[*]} logs -f [service]"
    echo "  Shell access: $COMPOSE_CMD ${compose_files[*]} exec app sh"
    echo "  Run tests: $COMPOSE_CMD ${compose_files[*]} exec app mix test"
    echo "  Stop services: $COMPOSE_CMD ${compose_files[*]} down"
    echo "  Restart service: $COMPOSE_CMD ${compose_files[*]} restart [service]"
    echo "  Cleanup: $0 $ENVIRONMENT --rollback"
    echo ""
}

# Main execution function
main() {
    print_header "Docker Local Deployment for Prismatic Platform"

    # Parse options
    parse_options "$@"

    # Initialize configuration
    initialize_docker_config

    # Check prerequisites
    check_docker_prerequisites

    if [[ "$ROLLBACK" == "true" ]]; then
        rollback_deployment
        exit 0
    fi

    # Create configuration files
    create_docker_compose_files
    create_development_dockerfile

    # Build and deploy
    build_docker_images
    start_docker_services
    wait_for_services
    run_database_migrations
    perform_health_checks

    # Show deployment info
    show_deployment_info

    print_success "Docker local deployment completed successfully!"
}

# Error handling
cleanup_on_error() {
    local exit_code=$?
    print_error "Docker deployment failed with exit code: $exit_code"

    if [[ "$DRY_RUN" == "false" ]]; then
        print_info "Check service logs with: $COMPOSE_CMD logs"
        print_info "Check service status with: $COMPOSE_CMD ps"
        print_info "Cleanup with: $0 $ENVIRONMENT --rollback"
    fi

    exit $exit_code
}

trap cleanup_on_error ERR

# Execute main function with all arguments
main "$@"