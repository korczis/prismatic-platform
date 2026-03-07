#!/bin/bash
set -euo pipefail
# =============================================================================
# Universal Deployment Script for Prismatic Platform
# =============================================================================
# Master router that detects environment and delegates to provider-specific scripts.
#
# Usage:
#   ./scripts/deploy/universal-deploy.sh [provider] [environment] [options]
#
# Providers: auto, fly, docker, kubernetes
# Environments: development, staging, production
# Options: --dry-run, --verbose, --rollback
# =============================================================================

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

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
PROVIDER="${1:-auto}"
ENVIRONMENT="${2:-development}"
DRY_RUN=false
VERBOSE=false
ROLLBACK=false

shift 2 2>/dev/null || true
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=true ;;
        --verbose) VERBOSE=true ;;
        --rollback) ROLLBACK=true ;;
        --help|-h) show_help; exit 0 ;;
    esac
done

show_help() {
    echo "Universal Deployment Script for Prismatic Platform"
    echo ""
    echo "Usage: $0 [provider] [environment] [options]"
    echo ""
    echo "Providers:"
    echo "  auto         Auto-detect best provider (default)"
    echo "  fly          Fly.io deployment"
    echo "  docker       Local Docker Compose"
    echo "  kubernetes   Kubernetes with Helm"
    echo ""
    echo "Environments:"
    echo "  development  Local dev (default)"
    echo "  staging      Staging environment"
    echo "  production   Production deployment"
    echo ""
    echo "Options:"
    echo "  --dry-run    Show what would be done without executing"
    echo "  --verbose    Enable verbose output"
    echo "  --rollback   Rollback to previous deployment"
    echo "  --help       Show this help message"
}

# Auto-detect best provider
detect_provider() {
    print_step "Auto-detecting deployment provider..."

    # Check for Fly.io
    if command -v fly &>/dev/null && [[ -f "$PROJECT_ROOT/fly.toml" ]]; then
        print_info "Detected: Fly.io (fly CLI + fly.toml present)"
        echo "fly"
        return
    fi

    # Check for Kubernetes
    if command -v kubectl &>/dev/null && kubectl cluster-info &>/dev/null 2>&1; then
        print_info "Detected: Kubernetes cluster available"
        echo "kubernetes"
        return
    fi

    # Check for Docker
    if command -v docker &>/dev/null && docker info &>/dev/null 2>&1; then
        print_info "Detected: Docker available"
        echo "docker"
        return
    fi

    print_error "No deployment provider detected"
    print_info "Install one of: fly CLI, kubectl, docker"
    exit 1
}

# Validate environment
validate_environment() {
    case "$ENVIRONMENT" in
        development|staging|production) ;;
        *)
            print_error "Invalid environment: $ENVIRONMENT"
            print_info "Valid: development, staging, production"
            exit 1
            ;;
    esac
}

# Pre-deployment checks
pre_deploy_checks() {
    print_step "Running pre-deployment checks..."

    # Check git status
    if [[ "$ENVIRONMENT" == "production" ]]; then
        local uncommitted
        uncommitted=$(git -C "$PROJECT_ROOT" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
        if [[ "$uncommitted" -gt 0 ]]; then
            print_error "Production deployment requires clean git state ($uncommitted uncommitted changes)"
            exit 1
        fi
        print_success "Git state is clean"
    fi

    # Check compilation
    if [[ "$DRY_RUN" == "false" ]]; then
        print_info "Checking compilation..."
        if ! (cd "$PROJECT_ROOT" && mix compile --warnings-as-errors 2>/dev/null); then
            print_error "Compilation failed - fix warnings before deploying"
            exit 1
        fi
        print_success "Compilation clean"
    else
        print_info "DRY RUN: Would check compilation"
    fi

    print_success "Pre-deployment checks passed"
}

# Delegate to provider script
delegate_deploy() {
    local provider="$1"
    local script="$SCRIPT_DIR/${provider}-deploy.sh"

    if [[ ! -f "$script" ]]; then
        print_error "Provider script not found: $script"
        exit 1
    fi

    if [[ ! -x "$script" ]]; then
        chmod +x "$script"
    fi

    local args=("$ENVIRONMENT")
    [[ "$DRY_RUN" == "true" ]] && args+=("--dry-run")
    [[ "$VERBOSE" == "true" ]] && args+=("--verbose")
    [[ "$ROLLBACK" == "true" ]] && args+=("--rollback")

    print_step "Delegating to $provider deployment..."
    exec "$script" "${args[@]}"
}

# Main
main() {
    print_header "Prismatic Platform - Universal Deployment"

    validate_environment

    # Resolve provider
    local resolved_provider="$PROVIDER"
    if [[ "$resolved_provider" == "auto" ]]; then
        resolved_provider=$(detect_provider)
    fi

    print_info "Provider: $resolved_provider"
    print_info "Environment: $ENVIRONMENT"
    print_info "Dry Run: $DRY_RUN"
    [[ "$ROLLBACK" == "true" ]] && print_info "Mode: ROLLBACK"

    # Pre-deployment checks
    pre_deploy_checks

    # Delegate
    delegate_deploy "$resolved_provider"
}

main
