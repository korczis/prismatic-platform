#!/bin/bash
# =============================================================================
# Universal Deployment Script for Prismatic Platform
# =============================================================================
# Master deployment orchestrator that detects environment and routes to
# appropriate cloud provider deployment scripts.
#
# Usage:
#   ./scripts/deploy/universal-deploy.sh [provider] [environment] [options]
#
# Providers: auto, aws, gcp, azure, fly, docker, kubernetes, vercel
# Environments: development, staging, production
# Options: --dry-run, --verbose, --rollback, --health-check
#
# Integration: Called by `/quickstart` command for deployment workflows
# =============================================================================

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
DEPLOY_LOG_DIR="$PROJECT_ROOT/.claude/deploy-logs"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
LOG_FILE="$DEPLOY_LOG_DIR/universal-deploy_${TIMESTAMP}.log"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m' # No Color

# Default configuration
PROVIDER="${1:-auto}"
ENVIRONMENT="${2:-development}"
DRY_RUN=false
VERBOSE=false
ROLLBACK=false
HEALTH_CHECK=true
SKIP_TESTS=false
SKIP_BUILD=false

# Create log directory
mkdir -p "$DEPLOY_LOG_DIR"

# Logging functions
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

print_step() {
    echo -e "${BLUE}==>${NC} $1" | tee -a "$LOG_FILE"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1" | tee -a "$LOG_FILE"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
}

print_info() {
    echo -e "${CYAN}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

print_header() {
    echo "" | tee -a "$LOG_FILE"
    echo -e "${MAGENTA}=============================================================================${NC}" | tee -a "$LOG_FILE"
    echo -e "${MAGENTA} $1${NC}" | tee -a "$LOG_FILE"
    echo -e "${MAGENTA}=============================================================================${NC}" | tee -a "$LOG_FILE"
    echo "" | tee -a "$LOG_FILE"
}

# Parse command line options
parse_options() {
    while [[ $# -gt 2 ]]; do
        case $3 in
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
                print_warning "Unknown option: $3"
                shift
                ;;
        esac
    done
}

# Show help information
show_help() {
    cat << 'EOF'
Universal Deployment Script for Prismatic Platform
=================================================

USAGE:
  ./scripts/deploy/universal-deploy.sh [provider] [environment] [options]

PROVIDERS:
  auto        Automatically detect best provider (default)
  aws         Amazon Web Services (ECS/ECR/RDS)
  gcp         Google Cloud Platform (Cloud Run/Cloud SQL)
  azure       Microsoft Azure (Container Apps/PostgreSQL)
  fly         Fly.io deployment (current production)
  docker      Local Docker Compose deployment
  kubernetes  Kubernetes deployment with Helm charts
  vercel      Vercel deployment (frontend/static only)

ENVIRONMENTS:
  development Local development environment
  staging     Staging environment for testing
  production  Production environment (requires confirmation)

OPTIONS:
  --dry-run          Show what would be deployed without executing
  --verbose          Enable verbose logging and output
  --rollback         Perform rollback to previous version
  --no-health-check  Skip post-deployment health checks
  --skip-tests       Skip test suite execution
  --skip-build       Skip build verification
  --help             Show this help information

EXAMPLES:
  ./scripts/deploy/universal-deploy.sh                    # Auto-detect, development
  ./scripts/deploy/universal-deploy.sh fly production     # Fly.io production deployment
  ./scripts/deploy/universal-deploy.sh aws staging --verbose
  ./scripts/deploy/universal-deploy.sh docker development --dry-run
  ./scripts/deploy/universal-deploy.sh kubernetes production --rollback

QUICKSTART INTEGRATION:
  This script is automatically called by the `/quickstart` command for
  deployment workflows and environment setup.

LOG FILES:
  Deployment logs are saved to: .claude/deploy-logs/
EOF
}

# Detect optimal provider automatically
detect_provider() {
    print_step "Auto-detecting optimal deployment provider..."

    # Check for existing cloud configurations
    if [[ -f "$PROJECT_ROOT/fly.toml" || -f "$PROJECT_ROOT/fly.prod.toml" ]]; then
        if command -v fly &> /dev/null && fly auth whoami &> /dev/null 2>&1; then
            print_success "Detected Fly.io configuration and authentication"
            echo "fly"
            return 0
        fi
    fi

    if [[ -f "$PROJECT_ROOT/.aws/config" || -n "${AWS_PROFILE:-}" ]]; then
        if command -v aws &> /dev/null; then
            print_success "Detected AWS configuration"
            echo "aws"
            return 0
        fi
    fi

    if [[ -f "$PROJECT_ROOT/cloudbuild.yaml" || -n "${GOOGLE_APPLICATION_CREDENTIALS:-}" ]]; then
        if command -v gcloud &> /dev/null; then
            print_success "Detected Google Cloud configuration"
            echo "gcp"
            return 0
        fi
    fi

    if [[ -f "$PROJECT_ROOT/azure-pipelines.yml" || -n "${AZURE_SUBSCRIPTION_ID:-}" ]]; then
        if command -v az &> /dev/null; then
            print_success "Detected Azure configuration"
            echo "azure"
            return 0
        fi
    fi

    if [[ -f "$PROJECT_ROOT/docker-compose.yml" || -f "$PROJECT_ROOT/Dockerfile" ]]; then
        if command -v docker &> /dev/null; then
            print_success "Detected Docker configuration"
            echo "docker"
            return 0
        fi
    fi

    if [[ -d "$PROJECT_ROOT/helm" || -f "$PROJECT_ROOT/k8s.yaml" ]]; then
        if command -v kubectl &> /dev/null; then
            print_success "Detected Kubernetes configuration"
            echo "kubernetes"
            return 0
        fi
    fi

    if [[ -f "$PROJECT_ROOT/vercel.json" || -f "$PROJECT_ROOT/sites/promo/package.json" ]]; then
        if command -v vercel &> /dev/null; then
            print_success "Detected Vercel configuration"
            echo "vercel"
            return 0
        fi
    fi

    # Default to docker for development
    print_warning "No cloud provider detected, defaulting to Docker"
    echo "docker"
}

# Validate provider and environment combination
validate_configuration() {
    print_step "Validating deployment configuration..."

    case "$PROVIDER" in
        aws|gcp|azure|fly|kubernetes)
            if [[ "$ENVIRONMENT" == "development" ]]; then
                print_warning "Using cloud provider for development environment"
                print_info "Consider using 'docker' provider for local development"
            fi
            ;;
        docker)
            if [[ "$ENVIRONMENT" == "production" ]]; then
                print_error "Docker provider not recommended for production environment"
                print_info "Consider using cloud providers: aws, gcp, azure, fly, or kubernetes"
                return 1
            fi
            ;;
        vercel)
            if [[ "$ENVIRONMENT" == "production" ]] && [[ "$PROJECT_ROOT/sites/promo" ]]; then
                print_info "Vercel deployment for promo site only"
            else
                print_error "Vercel provider only supports frontend/static deployments"
                return 1
            fi
            ;;
    esac

    print_success "Configuration validation passed"
}

# Check prerequisites for deployment
check_prerequisites() {
    print_step "Checking deployment prerequisites..."

    # Check if we're in the right directory
    if [[ ! -f "$PROJECT_ROOT/mix.exs" ]]; then
        print_error "Not in Prismatic Platform root directory"
        return 1
    fi

    # Check for required tools based on provider
    case "$PROVIDER" in
        aws)
            if ! command -v aws &> /dev/null; then
                print_error "AWS CLI not installed. Install with: pip install awscli"
                return 1
            fi
            ;;
        gcp)
            if ! command -v gcloud &> /dev/null; then
                print_error "Google Cloud SDK not installed"
                return 1
            fi
            ;;
        azure)
            if ! command -v az &> /dev/null; then
                print_error "Azure CLI not installed"
                return 1
            fi
            ;;
        fly)
            if ! command -v fly &> /dev/null; then
                print_error "Fly.io CLI not installed. Install with: curl -L https://fly.io/install.sh | sh"
                return 1
            fi
            ;;
        docker)
            if ! command -v docker &> /dev/null; then
                print_error "Docker not installed"
                return 1
            fi
            if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null; then
                print_error "Docker Compose not available"
                return 1
            fi
            ;;
        kubernetes)
            if ! command -v kubectl &> /dev/null; then
                print_error "kubectl not installed"
                return 1
            fi
            if ! command -v helm &> /dev/null; then
                print_error "Helm not installed"
                return 1
            fi
            ;;
        vercel)
            if ! command -v vercel &> /dev/null; then
                print_error "Vercel CLI not installed. Install with: npm i -g vercel"
                return 1
            fi
            ;;
    esac

    # Check for common required tools
    if ! command -v jq &> /dev/null; then
        print_warning "jq not installed (recommended for JSON processing)"
    fi

    if ! command -v curl &> /dev/null; then
        print_error "curl not installed (required for health checks)"
        return 1
    fi

    print_success "Prerequisites check passed"
}

# Run pre-deployment checks
run_pre_deployment_checks() {
    print_step "Running pre-deployment checks..."

    cd "$PROJECT_ROOT"

    # Check git status
    if [[ -d .git ]]; then
        if ! git diff --quiet; then
            print_warning "Uncommitted changes detected"
            if [[ "$ENVIRONMENT" == "production" ]]; then
                print_error "Production deployments require clean git status"
                return 1
            fi
        fi

        if ! git diff --cached --quiet; then
            print_warning "Staged changes detected"
        fi

        # Get current branch and commit
        CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD)
        CURRENT_COMMIT=$(git rev-parse --short HEAD)
        print_info "Deploying branch: $CURRENT_BRANCH (commit: $CURRENT_COMMIT)"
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

# Route to provider-specific deployment script
route_to_provider() {
    local provider_script="$SCRIPT_DIR/${PROVIDER}-deploy.sh"

    if [[ ! -f "$provider_script" ]]; then
        print_error "Provider script not found: $provider_script"
        return 1
    fi

    if [[ ! -x "$provider_script" ]]; then
        print_error "Provider script not executable: $provider_script"
        return 1
    fi

    print_header "Routing to $PROVIDER deployment script"

    # Build options array
    local options=()
    [[ "$DRY_RUN" == "true" ]] && options+=("--dry-run")
    [[ "$VERBOSE" == "true" ]] && options+=("--verbose")
    [[ "$ROLLBACK" == "true" ]] && options+=("--rollback")
    [[ "$HEALTH_CHECK" == "false" ]] && options+=("--no-health-check")
    [[ "$SKIP_TESTS" == "true" ]] && options+=("--skip-tests")
    [[ "$SKIP_BUILD" == "true" ]] && options+=("--skip-build")

    # Execute provider-specific script
    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would execute: $provider_script $ENVIRONMENT ${options[*]}"
        return 0
    else
        exec "$provider_script" "$ENVIRONMENT" "${options[@]}"
    fi
}

# Show deployment summary
show_deployment_summary() {
    print_header "Deployment Summary"

    echo "Provider: $PROVIDER" | tee -a "$LOG_FILE"
    echo "Environment: $ENVIRONMENT" | tee -a "$LOG_FILE"
    echo "Dry Run: $DRY_RUN" | tee -a "$LOG_FILE"
    echo "Verbose: $VERBOSE" | tee -a "$LOG_FILE"
    echo "Rollback: $ROLLBACK" | tee -a "$LOG_FILE"
    echo "Health Check: $HEALTH_CHECK" | tee -a "$LOG_FILE"
    echo "Skip Tests: $SKIP_TESTS" | tee -a "$LOG_FILE"
    echo "Skip Build: $SKIP_BUILD" | tee -a "$LOG_FILE"
    echo "Log File: $LOG_FILE" | tee -a "$LOG_FILE"
    echo "Timestamp: $(date)" | tee -a "$LOG_FILE"

    if [[ -d .git ]]; then
        echo "Git Branch: $(git rev-parse --abbrev-ref HEAD)" | tee -a "$LOG_FILE"
        echo "Git Commit: $(git rev-parse --short HEAD)" | tee -a "$LOG_FILE"
    fi
}

# Error handling and cleanup
cleanup_on_error() {
    local exit_code=$?
    print_error "Deployment failed with exit code: $exit_code"
    print_info "Log file: $LOG_FILE"

    # Provider-specific cleanup could be added here

    exit $exit_code
}

# Set up error handling
trap cleanup_on_error ERR

# Main execution function
main() {
    print_header "Prismatic Platform Universal Deployment"

    # Parse options
    parse_options "$@"

    # Show summary
    show_deployment_summary

    # Auto-detect provider if needed
    if [[ "$PROVIDER" == "auto" ]]; then
        PROVIDER=$(detect_provider)
        print_info "Auto-detected provider: $PROVIDER"
    fi

    # Validate configuration
    validate_configuration

    # Check prerequisites
    check_prerequisites

    # Run pre-deployment checks
    if [[ "$ROLLBACK" == "false" ]]; then
        run_pre_deployment_checks
    fi

    # Route to provider-specific script
    route_to_provider

    print_success "Universal deployment orchestration completed!"
}

# Execute main function with all arguments
main "$@"