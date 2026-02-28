#!/bin/bash
# Prismatic Platform Migration Script for Fly.io Deployment
# Enhanced with comprehensive error handling, logging, and health checks

set -e  # Exit immediately if a command exits with a non-zero status
set -u  # Treat unset variables as an error
set -o pipefail  # Pipeline fails if any command fails

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $(date -u +"%Y-%m-%d %H:%M:%S UTC") - $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $(date -u +"%Y-%m-%d %H:%M:%S UTC") - $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $(date -u +"%Y-%m-%d %H:%M:%S UTC") - $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $(date -u +"%Y-%m-%d %H:%M:%S UTC") - $1"
}

# Error handler
error_exit() {
    log_error "$1"
    log_error "Migration failed. Exiting with status 1."
    exit 1
}

# Trap errors and call error_exit
trap 'error_exit "Unexpected error on line $LINENO"' ERR

# Header
echo "========================================================================"
log_info "Prismatic Platform Migration Script"
log_info "Environment: ${MIX_ENV:-production}"
log_info "Timestamp: $(date -u +"%Y-%m-%d %H:%M:%S UTC")"
echo "========================================================================"

# Function to create database if it doesn't exist
create_database() {
    log_info "Creating prismatic database and enabling extensions..."

    # Run database setup task
    if ./bin/prismatic eval "Mix.Tasks.Prismatic.Db.Setup.run([])" 2>&1; then
        log_success "Database created and extensions enabled"
        return 0
    else
        error_exit "Database creation failed"
    fi
}

# Function to wait for database with timeout
wait_for_database() {
    local max_attempts=60  # 2 minutes total (60 * 2 seconds)
    local attempt=1

    log_info "Waiting for database connection (max ${max_attempts} attempts)..."

    while [ $attempt -le $max_attempts ]; do
        if ./bin/prismatic eval "Prismatic.Repo.query!(\"SELECT 1\")" > /dev/null 2>&1; then
            log_success "Database connection established (attempt $attempt)"
            return 0
        fi

        if [ $attempt -eq 1 ] || [ $((attempt % 10)) -eq 0 ]; then
            log_info "Attempt $attempt/$max_attempts - Database not ready, waiting 2 seconds..."
        fi

        sleep 2
        attempt=$((attempt + 1))
    done

    local total_seconds=$((max_attempts * 2))
    error_exit "Database connection failed after $max_attempts attempts ($total_seconds seconds total)"
}

# Function to check if repo exists and is accessible
check_repo() {
    local repo_name=$1
    log_info "Checking $repo_name availability..."

    if ./bin/prismatic eval "Code.ensure_loaded?(${repo_name})" > /dev/null 2>&1; then
        log_success "$repo_name is available"
        return 0
    else
        log_warn "$repo_name is not available, skipping migrations"
        return 1
    fi
}

# Function to run migrations for a specific repo
run_migrations() {
    local repo_name=$1
    log_info "Running migrations for $repo_name..."

    # Check if there are pending migrations
    local migrations_output
    migrations_output=$(./bin/prismatic eval "
        case Ecto.Migrator.migrations(${repo_name}) do
          [] -> \"No migrations found\"
          migrations ->
            pending = Enum.filter(migrations, fn {status, _, _} -> status == :down end)
            \"Found #{length(migrations)} total migrations, #{length(pending)} pending\"
        end
    " 2>&1)

    log_info "$repo_name: $migrations_output"

    # Run migrations
    if ./bin/prismatic eval "Ecto.Migrator.run(${repo_name}, :up, all: true)" 2>&1; then
        log_success "$repo_name migrations completed successfully"
        return 0
    else
        error_exit "$repo_name migrations failed"
    fi
}

# Function to enable PostgreSQL extensions
enable_extensions() {
    log_info "Enabling PostgreSQL extensions..."

    # TimescaleDB extension (for time-series data)
    if ./bin/prismatic eval "
        Prismatic.Repo.query!(\"CREATE EXTENSION IF NOT EXISTS timescaledb\")
        :ok
    " > /dev/null 2>&1; then
        log_success "TimescaleDB extension enabled"
    else
        log_warn "TimescaleDB extension failed to enable (may already exist or not available)"
    fi

    # pg_stat_statements (for query performance monitoring)
    if ./bin/prismatic eval "
        Prismatic.Repo.query!(\"CREATE EXTENSION IF NOT EXISTS pg_stat_statements\")
        :ok
    " > /dev/null 2>&1; then
        log_success "pg_stat_statements extension enabled"
    else
        log_warn "pg_stat_statements extension failed to enable (may already exist or not available)"
    fi
}

# Function to initialize OSINT sources
initialize_osint_sources() {
    log_info "Initializing OSINT sources (27K+ sources)..."

    # Check if SourcesInitializer exists
    if ./bin/prismatic eval "Code.ensure_loaded?(Prismatic.OSINT.SourcesInitializer)" > /dev/null 2>&1; then
        # Run synchronous initialization
        if ./bin/prismatic eval "
            case Prismatic.OSINT.SourcesInitializer.initialize_sync() do
              {:ok, count} -> IO.puts(\"Initialized #{count} OSINT sources\")
              {:error, reason} -> IO.puts(\"Error: #{inspect(reason)}\"); System.halt(1)
            end
        " 2>&1; then
            log_success "OSINT sources initialized successfully"
        else
            log_warn "OSINT sources initialization failed (non-critical)"
        fi
    else
        log_warn "OSINT SourcesInitializer not available, skipping"
    fi
}

# Function to seed reference data
seed_reference_data() {
    log_info "Seeding reference data (countries, IP geolocation, etc.)..."

    # Check if ReferenceData.Loader exists
    if ./bin/prismatic eval "Code.ensure_loaded?(Prismatic.ReferenceData.Loader)" > /dev/null 2>&1; then
        if ./bin/prismatic eval "
            case Prismatic.ReferenceData.Loader.load_all() do
              :ok -> IO.puts(\"Reference data loaded successfully\")
              {:error, reason} -> IO.puts(\"Error: #{inspect(reason)}\"); System.halt(1)
            end
        " 2>&1; then
            log_success "Reference data seeded successfully"
        else
            log_warn "Reference data seeding failed (non-critical)"
        fi
    else
        log_warn "ReferenceData.Loader not available, skipping"
    fi
}

# Function to verify migration success
verify_migrations() {
    log_info "Verifying migration status..."

    # Check Prismatic.Repo migrations
    if check_repo "Prismatic.Repo"; then
        local prismatic_status
        prismatic_status=$(./bin/prismatic eval "
            case Ecto.Migrator.migrations(Prismatic.Repo) do
              [] -> \"No migrations found\"
              migrations ->
                pending = Enum.filter(migrations, fn {status, _, _} -> status == :down end)
                if length(pending) == 0 do
                  \"All #{length(migrations)} migrations applied\"
                else
                  \"WARNING: #{length(pending)} pending migrations\"
                end
            end
        " 2>&1)
        log_info "Prismatic.Repo: $prismatic_status"
    fi

    # Check PrismaticWeb.Repo migrations
    if check_repo "PrismaticWeb.Repo"; then
        local web_status
        web_status=$(./bin/prismatic eval "
            case Ecto.Migrator.migrations(PrismaticWeb.Repo) do
              [] -> \"No migrations found\"
              migrations ->
                pending = Enum.filter(migrations, fn {status, _, _} -> status == :down end)
                if length(pending) == 0 do
                  \"All #{length(migrations)} migrations applied\"
                else
                  \"WARNING: #{length(pending)} pending migrations\"
                end
            end
        " 2>&1)
        log_info "PrismaticWeb.Repo: $web_status"
    fi
}

# Main execution flow
main() {
    log_info "Starting migration process..."

    # Step 0: Create database (must happen before waiting for connection)
    create_database

    # Step 1: Wait for database
    wait_for_database

    # Step 2: Enable PostgreSQL extensions (already done in create_database, but keeping for safety)
    enable_extensions

    # Step 3: Run Prismatic migrations
    if check_repo "Prismatic.Repo"; then
        run_migrations "Prismatic.Repo"
    fi

    # Step 4: Run PrismaticWeb migrations
    if check_repo "PrismaticWeb.Repo"; then
        run_migrations "PrismaticWeb.Repo"
    fi

    # Step 5: Initialize OSINT sources
    initialize_osint_sources

    # Step 6: Seed reference data
    seed_reference_data

    # Step 7: Verify migrations
    verify_migrations

    log_success "Migration process completed successfully!"
    echo "========================================================================"
}

# Run main function
main

exit 0