#!/bin/bash
set -euo pipefail
# Nomad Services Management Script for Prismatic Platform
# Replaces launchctl services with Nomad-managed services

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
NOMAD_JOBS_DIR="$PROJECT_ROOT/nomad-jobs"
DATA_DIR="/opt/nomad/data"

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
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

# Function to check if a command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."

    if ! command_exists nomad; then
        print_error "Nomad is not installed or not in PATH"
        exit 1
    fi

    if ! command_exists vault; then
        print_warning "Vault is not installed - some features may not work"
    fi

    if ! command_exists docker; then
        print_error "Docker is not installed or not in PATH"
        exit 1
    fi

    # Check if Nomad is running
    if ! curl -s "$NOMAD_ADDR/v1/status/leader" >/dev/null 2>&1; then
        print_error "Nomad is not running or not accessible at $NOMAD_ADDR"
        print_status "Start Nomad with: sudo nomad agent -dev"
        exit 1
    fi

    print_success "Prerequisites check passed"
}

# Function to create necessary directories
create_directories() {
    print_status "Creating necessary directories..."

    # Create data directories with proper permissions
    sudo mkdir -p "$DATA_DIR"/{postgresql,meilisearch,redis,backups}
    sudo chown -R "$(whoami):$(whoami)" "$DATA_DIR" 2>/dev/null || true

    # Create host volume directories
    sudo mkdir -p "$DATA_DIR"/volumes/{postgresql-data,meilisearch-data,redis-data}
    sudo chown -R "$(whoami):$(whoami)" "$DATA_DIR"/volumes 2>/dev/null || true

    print_success "Directories created"
}

# Function to setup host volumes in Nomad
setup_host_volumes() {
    print_status "Setting up Nomad host volumes..."

    # Create host volume configuration
    cat > /tmp/nomad-host-volumes.hcl <<EOF
# Host volume configuration for Prismatic Platform services
client {
  host_volume "postgresql-data" {
    path      = "$DATA_DIR/volumes/postgresql-data"
    read_only = false
  }

  host_volume "meilisearch-data" {
    path      = "$DATA_DIR/volumes/meilisearch-data"
    read_only = false
  }

  host_volume "redis-data" {
    path      = "$DATA_DIR/volumes/redis-data"
    read_only = false
  }
}
EOF

    print_warning "Host volume configuration created at /tmp/nomad-host-volumes.hcl"
    print_warning "Add this configuration to your Nomad agent configuration and restart Nomad"
    print_warning "Typically in /etc/nomad.d/client.hcl or similar"

    print_success "Host volumes configuration ready"
}

# Function to stop launchctl services
stop_launchctl_services() {
    print_status "Stopping existing launchctl services..."

    # Common PostgreSQL launchctl services
    for service in postgresql postgres postgresql@15 postgresql@14 postgresql@13; do
        if launchctl list | grep -q "$service" 2>/dev/null; then
            print_status "Stopping launchctl service: $service"
            brew services stop "$service" 2>/dev/null || true
            launchctl unload -w ~/Library/LaunchAgents/homebrew.mxcl."$service".plist 2>/dev/null || true
        fi
    done

    # Common Meilisearch launchctl services
    for service in meilisearch; do
        if launchctl list | grep -q "$service" 2>/dev/null; then
            print_status "Stopping launchctl service: $service"
            brew services stop "$service" 2>/dev/null || true
            launchctl unload -w ~/Library/LaunchAgents/homebrew.mxcl."$service".plist 2>/dev/null || true
        fi
    done

    # Common Redis launchctl services
    for service in redis; do
        if launchctl list | grep -q "$service" 2>/dev/null; then
            print_status "Stopping launchctl service: $service"
            brew services stop "$service" 2>/dev/null || true
            launchctl unload -w ~/Library/LaunchAgents/homebrew.mxcl."$service".plist 2>/dev/null || true
        fi
    done

    print_success "Launchctl services stopped"
}

# Function to validate Nomad job files
validate_jobs() {
    print_status "Validating Nomad job files..."

    for job_file in "$NOMAD_JOBS_DIR"/*.nomad.hcl; do
        if [ -f "$job_file" ]; then
            job_name=$(basename "$job_file" .nomad.hcl)
            print_status "Validating $job_name..."
            if nomad job validate "$job_file"; then
                print_success "$job_name validation passed"
            else
                print_error "$job_name validation failed"
                exit 1
            fi
        fi
    done

    print_success "All job validations passed"
}

# Function to deploy a service
deploy_service() {
    local service_name="$1"
    local job_file="$NOMAD_JOBS_DIR/$service_name.nomad.hcl"

    if [ ! -f "$job_file" ]; then
        print_error "Job file not found: $job_file"
        return 1
    fi

    print_status "Deploying $service_name..."

    # Plan the job first
    print_status "Planning deployment for $service_name..."
    if nomad job plan "$job_file"; then
        print_status "Plan successful, running job..."
        if nomad job run "$job_file"; then
            print_success "$service_name deployed successfully"
        else
            print_error "Failed to deploy $service_name"
            return 1
        fi
    else
        print_error "Planning failed for $service_name"
        return 1
    fi
}

# Function to check service status
check_service_status() {
    local service_name="$1"

    print_status "Checking status of $service_name..."

    if nomad job status "$service_name" >/dev/null 2>&1; then
        local status=$(nomad job status -short "$service_name" | grep Status | awk '{print $2}')
        if [ "$status" = "running" ]; then
            print_success "$service_name is running"
        else
            print_warning "$service_name status: $status"
        fi
    else
        print_error "$service_name is not deployed"
    fi
}

# Function to wait for service to be healthy
wait_for_service() {
    local service_name="$1"
    local timeout="${2:-300}" # 5 minutes default
    local elapsed=0

    print_status "Waiting for $service_name to become healthy..."

    while [ $elapsed -lt $timeout ]; do
        if nomad job status "$service_name" 2>/dev/null | grep -q "running"; then
            local healthy=$(nomad job status "$service_name" | grep "Health" | grep -c "healthy" || echo "0")
            if [ "$healthy" -gt 0 ]; then
                print_success "$service_name is healthy"
                return 0
            fi
        fi

        sleep 5
        elapsed=$((elapsed + 5))
        echo -n "."
    done

    print_error "$service_name did not become healthy within ${timeout}s"
    return 1
}

# Function to show service logs
show_logs() {
    local service_name="$1"

    print_status "Showing logs for $service_name..."

    # Get the allocation ID
    local alloc_id=$(nomad job status -short "$service_name" 2>/dev/null | grep running | head -1 | awk '{print $1}')

    if [ -n "$alloc_id" ]; then
        nomad alloc logs -stderr -f "$alloc_id"
    else
        print_error "No running allocation found for $service_name"
    fi
}

# Function to stop a service
stop_service() {
    local service_name="$1"

    print_status "Stopping $service_name..."

    if nomad job stop "$service_name"; then
        print_success "$service_name stopped"
    else
        print_error "Failed to stop $service_name"
    fi
}

# Function to deploy all services
deploy_all() {
    print_status "Deploying all Prismatic Platform services..."

    # Deploy in order of dependencies
    deploy_service "postgresql"
    wait_for_service "postgresql" 120

    deploy_service "meilisearch"
    wait_for_service "meilisearch" 60

    print_success "All services deployed successfully"
}

# Function to stop all services
stop_all() {
    print_status "Stopping all Prismatic Platform services..."

    for service in meilisearch postgresql; do
        if nomad job status "$service" >/dev/null 2>&1; then
            stop_service "$service"
        fi
    done

    print_success "All services stopped"
}

# Function to show status of all services
status_all() {
    print_status "Checking status of all services..."

    for service in postgresql meilisearch; do
        check_service_status "$service"
    done
}

# Function to show help
show_help() {
    cat << EOF
Nomad Services Management Script for Prismatic Platform

USAGE:
    $(basename "$0") <command> [options]

COMMANDS:
    setup                   - Setup directories and host volumes
    stop-launchctl         - Stop existing launchctl services
    validate               - Validate all Nomad job files
    deploy <service>       - Deploy a specific service
    deploy-all             - Deploy all services
    stop <service>         - Stop a specific service
    stop-all               - Stop all services
    status [service]       - Show status of service(s)
    logs <service>         - Show logs for a service
    wait <service> [timeout] - Wait for service to become healthy
    help                   - Show this help message

SERVICES:
    postgresql             - PostgreSQL database
    meilisearch           - Meilisearch search engine

EXAMPLES:
    $(basename "$0") setup
    $(basename "$0") stop-launchctl
    $(basename "$0") deploy postgresql
    $(basename "$0") deploy-all
    $(basename "$0") status
    $(basename "$0") logs postgresql
    $(basename "$0") stop-all

ENVIRONMENT VARIABLES:
    NOMAD_ADDR            - Nomad API address (default: http://localhost:4646)
    DATA_DIR              - Base directory for service data (default: /opt/nomad/data)

EOF
}

# Main script logic
main() {
    local command="${1:-help}"

    case "$command" in
        setup)
            check_prerequisites
            create_directories
            setup_host_volumes
            ;;
        stop-launchctl)
            stop_launchctl_services
            ;;
        validate)
            check_prerequisites
            validate_jobs
            ;;
        deploy)
            local service="$2"
            if [ -z "$service" ]; then
                print_error "Please specify a service to deploy"
                show_help
                exit 1
            fi
            check_prerequisites
            deploy_service "$service"
            ;;
        deploy-all)
            check_prerequisites
            deploy_all
            ;;
        stop)
            local service="$2"
            if [ -z "$service" ]; then
                print_error "Please specify a service to stop"
                show_help
                exit 1
            fi
            check_prerequisites
            stop_service "$service"
            ;;
        stop-all)
            check_prerequisites
            stop_all
            ;;
        status)
            local service="$2"
            check_prerequisites
            if [ -n "$service" ]; then
                check_service_status "$service"
            else
                status_all
            fi
            ;;
        logs)
            local service="$2"
            if [ -z "$service" ]; then
                print_error "Please specify a service to show logs for"
                show_help
                exit 1
            fi
            check_prerequisites
            show_logs "$service"
            ;;
        wait)
            local service="$2"
            local timeout="$3"
            if [ -z "$service" ]; then
                print_error "Please specify a service to wait for"
                show_help
                exit 1
            fi
            check_prerequisites
            wait_for_service "$service" "$timeout"
            ;;
        help|--help|-h)
            show_help
            ;;
        *)
            print_error "Unknown command: $command"
            show_help
            exit 1
            ;;
    esac
}

# Run main function with all arguments
main "$@"