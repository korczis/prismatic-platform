#!/bin/bash
set -euo pipefail
# =============================================================================
# Google Cloud Platform Deployment Script for Prismatic Platform
# =============================================================================
# Deploys Prismatic Platform to GCP using Cloud Run, Container Registry,
# and Cloud SQL PostgreSQL with comprehensive error handling and monitoring.
#
# Usage:
#   ./scripts/deploy/gcp-deploy.sh [environment] [options]
#
# Environments: development, staging, production
# Options: --dry-run, --verbose, --rollback, --no-health-check, --skip-tests, --skip-build
#
# GCP Resources Created:
# - Cloud Run service with container deployment
# - Container Registry repository
# - Cloud SQL PostgreSQL instance
# - Cloud Load Balancer
# - Cloud Logging and monitoring
# - VPC with firewall rules
# - Secret Manager for sensitive data
# =============================================================================

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')

# GCP Configuration
GCP_PROJECT_ID="${GOOGLE_CLOUD_PROJECT:-prismatic-platform}"
GCP_REGION="${GOOGLE_CLOUD_REGION:-us-central1}"
GCP_ZONE="${GOOGLE_CLOUD_ZONE:-us-central1-a}"
CONTAINER_REGISTRY="gcr.io"
SERVICE_NAME=""
SQL_INSTANCE=""
LOAD_BALANCER=""

# Application Configuration
APP_NAME="prismatic"
ENVIRONMENT="${1:-development}"
DRY_RUN=false
VERBOSE=false
ROLLBACK=false
HEALTH_CHECK=true
RUN_TESTS=true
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
                RUN_TESTS=false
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
Google Cloud Platform Deployment Script for Prismatic Platform
=============================================================

USAGE:
  ./scripts/deploy/gcp-deploy.sh [environment] [options]

ENVIRONMENTS:
  development Local development (uses local emulators if available)
  staging     GCP staging environment
  production  GCP production environment

OPTIONS:
  --dry-run          Show what would be deployed without executing
  --verbose          Enable verbose gcloud output
  --rollback         Rollback to previous deployment
  --no-health-check  Skip post-deployment health checks
  --skip-tests       Skip test suite execution
  --skip-build       Skip build verification
  --help             Show this help information

PREREQUISITES:
  - Google Cloud SDK installed and configured
  - Docker installed for container builds
  - Proper GCP permissions for Cloud Run, SQL, Container Registry, etc.

EXAMPLES:
  ./scripts/deploy/gcp-deploy.sh staging
  ./scripts/deploy/gcp-deploy.sh production --verbose
  ./scripts/deploy/gcp-deploy.sh development --dry-run

GCP RESOURCES:
  - Cloud Run Service: prismatic-{environment}
  - Container Registry: gcr.io/{project}/prismatic-platform
  - Cloud SQL Instance: prismatic-{environment}
  - Load Balancer: prismatic-{environment}-lb
EOF
}

# Initialize GCP configuration
initialize_gcp_config() {
    print_step "Initializing GCP configuration..."

    # Set project if not already set
    if [[ -z "${GOOGLE_CLOUD_PROJECT:-}" ]]; then
        GCP_PROJECT_ID=$(gcloud config get-value project 2>/dev/null || echo "prismatic-platform")
        gcloud config set project "$GCP_PROJECT_ID" || {
            print_error "Failed to set GCP project. Please run: gcloud config set project PROJECT_ID"
            return 1
        }
    fi

    # Set resource names based on environment
    SERVICE_NAME="prismatic-$ENVIRONMENT"
    SQL_INSTANCE="prismatic-$ENVIRONMENT-db"
    LOAD_BALANCER="prismatic-$ENVIRONMENT-lb"

    print_info "GCP Project ID: $GCP_PROJECT_ID"
    print_info "GCP Region: $GCP_REGION"
    print_info "Cloud Run Service: $SERVICE_NAME"
    print_info "SQL Instance: $SQL_INSTANCE"

    print_success "GCP configuration initialized"
}

# Check GCP prerequisites
check_gcp_prerequisites() {
    print_step "Checking GCP prerequisites..."

    # Check Google Cloud SDK
    if ! command -v gcloud &> /dev/null; then
        print_error "Google Cloud SDK not installed"
        print_info "Install from: https://cloud.google.com/sdk/docs/install"
        return 1
    fi

    # Check authentication
    if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" | head -n1 &> /dev/null; then
        print_error "Not authenticated with Google Cloud"
        print_info "Run: gcloud auth login"
        return 1
    fi

    # Check Docker
    if ! command -v docker &> /dev/null; then
        print_error "Docker not installed (required for container builds)"
        return 1
    fi

    # Verify required APIs are enabled
    local required_apis=(
        "run.googleapis.com"
        "cloudsql.googleapis.com"
        "containerregistry.googleapis.com"
        "compute.googleapis.com"
        "logging.googleapis.com"
        "secretmanager.googleapis.com"
        "cloudbuild.googleapis.com"
    )

    print_step "Enabling required APIs..."
    for api in "${required_apis[@]}"; do
        if [[ "$DRY_RUN" == "false" ]]; then
            gcloud services enable "$api" --project="$GCP_PROJECT_ID" || {
                print_warning "Failed to enable API: $api"
            }
        else
            print_info "DRY RUN: Would enable API: $api"
        fi
    done

    print_success "GCP prerequisites check passed"
}

# Configure Docker for Container Registry
setup_container_registry() {
    print_step "Setting up Container Registry..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would configure Container Registry"
        return 0
    fi

    # Configure Docker to use gcloud as credential helper
    gcloud auth configure-docker --quiet

    print_success "Container Registry configured"
}

# Build and push Docker image
build_and_push_image() {
    print_step "Building and pushing Docker image..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would build and push Docker image"
        return 0
    fi

    cd "$PROJECT_ROOT"

    local image_tag="$ENVIRONMENT-$TIMESTAMP"
    local image_name="$CONTAINER_REGISTRY/$GCP_PROJECT_ID/prismatic-platform"
    local full_image_name="$image_name:$image_tag"

    # Build image
    print_step "Building Docker image..."
    docker build \
        --build-arg MIX_ENV="$([[ "$ENVIRONMENT" == "development" ]] && echo "dev" || echo "prod")" \
        --build-arg NODE_ENV="$([[ "$ENVIRONMENT" == "development" ]] && echo "development" || echo "production")" \
        -t "$full_image_name" \
        -t "$image_name:latest" \
        .

    # Push image
    print_step "Pushing Docker image..."
    docker push "$full_image_name"
    docker push "$image_name:latest"

    print_success "Docker image built and pushed: $full_image_name"

    # Store image URI for use in Cloud Run
    export DOCKER_IMAGE_URI="$full_image_name"
}

# Setup Cloud SQL database
setup_cloud_sql() {
    print_step "Setting up Cloud SQL database..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create Cloud SQL instance"
        return 0
    fi

    # Check if instance exists
    if gcloud sql instances describe "$SQL_INSTANCE" &> /dev/null; then
        print_info "Cloud SQL instance already exists: $SQL_INSTANCE"
    else
        print_step "Creating Cloud SQL instance..."

        local instance_tier
        case "$ENVIRONMENT" in
            production) instance_tier="db-custom-2-4096" ;;
            staging) instance_tier="db-custom-1-3840" ;;
            *) instance_tier="db-f1-micro" ;;
        esac

        gcloud sql instances create "$SQL_INSTANCE" \
            --database-version=POSTGRES_15 \
            --tier="$instance_tier" \
            --region="$GCP_REGION" \
            --storage-type=SSD \
            --storage-size=20GB \
            --storage-auto-increase \
            --backup-start-time=03:00 \
            --enable-bin-log \
            --maintenance-window-day=SUN \
            --maintenance-window-hour=04 \
            --maintenance-release-channel=production \
            --deletion-protection="$([[ "$ENVIRONMENT" == "production" ]] && echo "true" || echo "false")" \
            --labels=environment="$ENVIRONMENT",project=prismatic-platform

        print_success "Cloud SQL instance created: $SQL_INSTANCE"
    fi

    # Create database
    if ! gcloud sql databases describe prismatic --instance="$SQL_INSTANCE" &> /dev/null; then
        print_step "Creating database..."
        gcloud sql databases create prismatic --instance="$SQL_INSTANCE"
    fi

    # Generate and store database password
    local db_password
    db_password=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-25)

    # Store password in Secret Manager
    echo -n "$db_password" | gcloud secrets create "prismatic-$ENVIRONMENT-db-password" \
        --data-file=- --labels=environment="$ENVIRONMENT" 2>/dev/null || \
    echo -n "$db_password" | gcloud secrets versions add "prismatic-$ENVIRONMENT-db-password" \
        --data-file=-

    # Create database user
    if ! gcloud sql users describe prismatic --instance="$SQL_INSTANCE" &> /dev/null; then
        print_step "Creating database user..."
        gcloud sql users create prismatic \
            --instance="$SQL_INSTANCE" \
            --password="$db_password"
    else
        # Update password
        gcloud sql users set-password prismatic \
            --instance="$SQL_INSTANCE" \
            --password="$db_password"
    fi

    print_success "Cloud SQL setup completed"
}

# Create Cloud Run service
deploy_cloud_run_service() {
    print_step "Deploying Cloud Run service..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would deploy Cloud Run service"
        return 0
    fi

    # Get Cloud SQL connection name
    local sql_connection_name
    sql_connection_name=$(gcloud sql instances describe "$SQL_INSTANCE" \
        --format="value(connectionName)")

    # Get database password from Secret Manager
    local db_password
    db_password=$(gcloud secrets versions access latest \
        --secret="prismatic-$ENVIRONMENT-db-password")

    # Generate secret key base
    local secret_key_base
    secret_key_base=$(openssl rand -base64 64 | tr -d "\n")

    # Store secret key in Secret Manager
    echo -n "$secret_key_base" | gcloud secrets create "prismatic-$ENVIRONMENT-secret-key" \
        --data-file=- --labels=environment="$ENVIRONMENT" 2>/dev/null || \
    echo -n "$secret_key_base" | gcloud secrets versions add "prismatic-$ENVIRONMENT-secret-key" \
        --data-file=-

    # Create database URL
    local database_url="postgres://prismatic:$db_password@/$sql_connection_name/prismatic?host=/cloudsql/$sql_connection_name"

    # Store database URL in Secret Manager
    echo -n "$database_url" | gcloud secrets create "prismatic-$ENVIRONMENT-db-url" \
        --data-file=- --labels=environment="$ENVIRONMENT" 2>/dev/null || \
    echo -n "$database_url" | gcloud secrets versions add "prismatic-$ENVIRONMENT-db-url" \
        --data-file=-

    # Deploy Cloud Run service
    local memory cpu max_instances
    case "$ENVIRONMENT" in
        production)
            memory="2Gi"
            cpu="2"
            max_instances="100"
            ;;
        staging)
            memory="1Gi"
            cpu="1"
            max_instances="50"
            ;;
        *)
            memory="512Mi"
            cpu="1"
            max_instances="10"
            ;;
    esac

    gcloud run deploy "$SERVICE_NAME" \
        --image="$DOCKER_IMAGE_URI" \
        --region="$GCP_REGION" \
        --platform=managed \
        --allow-unauthenticated \
        --memory="$memory" \
        --cpu="$cpu" \
        --min-instances=0 \
        --max-instances="$max_instances" \
        --concurrency=80 \
        --timeout=300 \
        --port=4000 \
        --add-cloudsql-instances="$sql_connection_name" \
        --set-env-vars="MIX_ENV=$([[ "$ENVIRONMENT" == "development" ]] && echo "dev" || echo "prod")" \
        --set-env-vars="PHX_HOST=$SERVICE_NAME-$(echo "$GCP_PROJECT_ID" | tr '_' '-').$GCP_REGION.run.app" \
        --set-env-vars="PORT=4000" \
        --set-env-vars="POOL_SIZE=20" \
        --set-secrets="DATABASE_URL=prismatic-$ENVIRONMENT-db-url:latest" \
        --set-secrets="SECRET_KEY_BASE=prismatic-$ENVIRONMENT-secret-key:latest" \
        --labels=environment="$ENVIRONMENT",project=prismatic-platform

    print_success "Cloud Run service deployed: $SERVICE_NAME"
}

# Run database migrations
run_database_migrations() {
    print_step "Running database migrations..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would run database migrations"
        return 0
    fi

    # Get Cloud SQL connection name
    local sql_connection_name
    sql_connection_name=$(gcloud sql instances describe "$SQL_INSTANCE" \
        --format="value(connectionName)")

    # Run migration job
    local job_name="migrate-$SERVICE_NAME-$TIMESTAMP"

    gcloud run jobs create "$job_name" \
        --image="$DOCKER_IMAGE_URI" \
        --region="$GCP_REGION" \
        --max-retries=3 \
        --parallelism=1 \
        --task-count=1 \
        --cpu=1 \
        --memory=1Gi \
        --task-timeout=600 \
        --add-cloudsql-instances="$sql_connection_name" \
        --set-secrets="DATABASE_URL=prismatic-$ENVIRONMENT-db-url:latest" \
        --command="/app/bin/migrate" \
        --labels=environment="$ENVIRONMENT",project=prismatic-platform

    # Execute migration job
    local execution_name
    execution_name=$(gcloud run jobs execute "$job_name" \
        --region="$GCP_REGION" \
        --format="value(metadata.name)")

    # Wait for migration to complete
    print_step "Waiting for migrations to complete..."
    gcloud run jobs executions describe "$execution_name" \
        --region="$GCP_REGION" \
        --format="value(status.conditions[0].type)" \
        --wait

    # Check if migration was successful
    local job_status
    job_status=$(gcloud run jobs executions describe "$execution_name" \
        --region="$GCP_REGION" \
        --format="value(status.conditions[0].status)")

    if [[ "$job_status" == "True" ]]; then
        print_success "Database migrations completed successfully"
    else
        print_error "Database migrations failed"

        # Show logs for debugging
        gcloud run jobs executions logs "$execution_name" \
            --region="$GCP_REGION" \
            --limit=100

        return 1
    fi

    # Clean up migration job
    gcloud run jobs delete "$job_name" \
        --region="$GCP_REGION" \
        --quiet
}

# Setup Cloud Load Balancer (for custom domain)
setup_load_balancer() {
    print_step "Setting up Load Balancer..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create Load Balancer"
        return 0
    fi

    # For production, set up a global load balancer with custom domain
    if [[ "$ENVIRONMENT" == "production" ]]; then
        print_step "Creating global load balancer for production..."

        # Create backend service
        local backend_service="$SERVICE_NAME-backend"

        if ! gcloud compute backend-services describe "$backend_service" --global &> /dev/null; then
            gcloud compute backend-services create "$backend_service" \
                --protocol=HTTP \
                --port-name=http \
                --health-checks=default-http-health-check \
                --global \
                --enable-cdn \
                --cache-mode=CACHE_ALL_STATIC

            print_success "Backend service created: $backend_service"
        fi

        # Create URL map
        local url_map="$SERVICE_NAME-url-map"

        if ! gcloud compute url-maps describe "$url_map" &> /dev/null; then
            gcloud compute url-maps create "$url_map" \
                --default-backend-service="$backend_service"

            print_success "URL map created: $url_map"
        fi

        # Create HTTP(S) proxy
        local target_proxy="$SERVICE_NAME-target-proxy"

        if ! gcloud compute target-http-proxies describe "$target_proxy" &> /dev/null; then
            gcloud compute target-http-proxies create "$target_proxy" \
                --url-map="$url_map"

            print_success "Target proxy created: $target_proxy"
        fi

        # Create forwarding rule
        local forwarding_rule="$SERVICE_NAME-forwarding-rule"

        if ! gcloud compute forwarding-rules describe "$forwarding_rule" --global &> /dev/null; then
            gcloud compute forwarding-rules create "$forwarding_rule" \
                --address="" \
                --global \
                --target-http-proxy="$target_proxy" \
                --ports=80

            print_success "Forwarding rule created: $forwarding_rule"
        fi
    else
        print_info "Load balancer setup skipped for $ENVIRONMENT environment"
    fi
}

# Perform health checks
perform_health_checks() {
    if [[ "$HEALTH_CHECK" == "false" ]]; then
        print_info "Health checks skipped"
        return 0
    fi

    print_step "Performing health checks..."

    # Get Cloud Run service URL
    local service_url
    service_url=$(gcloud run services describe "$SERVICE_NAME" \
        --region="$GCP_REGION" \
        --format="value(status.url)")

    local health_url="$service_url/health"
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
    return 1
}

# Rollback deployment
rollback_deployment() {
    print_header "Rolling back GCP deployment"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would perform rollback"
        return 0
    fi

    print_step "Getting previous revision..."

    # Get previous Cloud Run revision
    local revisions
    revisions=$(gcloud run revisions list \
        --service="$SERVICE_NAME" \
        --region="$GCP_REGION" \
        --format="value(metadata.name)" \
        --limit=2)

    local current_revision previous_revision
    current_revision=$(echo "$revisions" | head -n1)
    previous_revision=$(echo "$revisions" | tail -n1)

    if [[ -z "$previous_revision" || "$current_revision" == "$previous_revision" ]]; then
        print_error "No previous revision found for rollback"
        return 1
    fi

    print_info "Rolling back from $current_revision to $previous_revision"

    # Update traffic to previous revision
    gcloud run services update-traffic "$SERVICE_NAME" \
        --to-revisions="$previous_revision=100" \
        --region="$GCP_REGION"

    print_success "Rollback completed successfully"
}

# Show deployment information
show_deployment_info() {
    print_header "GCP Deployment Information"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN mode - no actual resources created"
        return 0
    fi

    echo "Environment: $ENVIRONMENT"
    echo "GCP Project: $GCP_PROJECT_ID"
    echo "GCP Region: $GCP_REGION"
    echo "Cloud Run Service: $SERVICE_NAME"
    echo "Cloud SQL Instance: $SQL_INSTANCE"

    # Get service URL
    local service_url
    service_url=$(gcloud run services describe "$SERVICE_NAME" \
        --region="$GCP_REGION" \
        --format="value(status.url)" 2>/dev/null || echo "Not available")

    echo "Application URL: $service_url"
    echo "Health Check: $service_url/health"

    # Get service status
    local service_status
    service_status=$(gcloud run services describe "$SERVICE_NAME" \
        --region="$GCP_REGION" \
        --format="value(status.conditions[0].status)" 2>/dev/null || echo "Not available")

    echo "Service Status: $service_status"

    echo ""
    echo "Useful commands:"
    echo "  View logs: gcloud run services logs tail $SERVICE_NAME --region=$GCP_REGION"
    echo "  Service info: gcloud run services describe $SERVICE_NAME --region=$GCP_REGION"
    echo "  Scale service: gcloud run services update $SERVICE_NAME --max-instances=N --region=$GCP_REGION"
}

# Main execution function
main() {
    print_header "GCP Deployment for Prismatic Platform"

    # Parse options
    parse_options "$@"

    # Initialize configuration
    initialize_gcp_config

    # Check prerequisites
    check_gcp_prerequisites

    if [[ "$ROLLBACK" == "true" ]]; then
        rollback_deployment
        exit 0
    fi

    # Setup GCP infrastructure
    setup_container_registry
    build_and_push_image
    setup_cloud_sql
    deploy_cloud_run_service
    run_database_migrations
    setup_load_balancer
    perform_health_checks

    # Show deployment info
    show_deployment_info

    print_success "GCP deployment completed successfully!"
}

# Error handling
cleanup_on_error() {
    local exit_code=$?
    print_error "GCP deployment failed with exit code: $exit_code"

    if [[ "$DRY_RUN" == "false" ]]; then
        print_info "Check Google Cloud Console for more details"
        print_info "Rollback with: $0 $ENVIRONMENT --rollback"
    fi

    exit $exit_code
}

trap cleanup_on_error ERR

# Execute main function with all arguments
main "$@"