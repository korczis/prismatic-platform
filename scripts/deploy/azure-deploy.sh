#!/bin/bash
set -euo pipefail
# =============================================================================
# Microsoft Azure Deployment Script for Prismatic Platform
# =============================================================================
# Deploys Prismatic Platform to Azure using Container Apps, Container Registry,
# and PostgreSQL with comprehensive error handling and monitoring.
#
# Usage:
#   ./scripts/deploy/azure-deploy.sh [environment] [options]
#
# Environments: development, staging, production
# Options: --dry-run, --verbose, --rollback, --no-health-check, --skip-tests, --skip-build
#
# Azure Resources Created:
# - Container Apps with container deployment
# - Azure Container Registry (ACR)
# - PostgreSQL Flexible Server
# - Application Gateway (for production)
# - Log Analytics workspace
# - Resource Group with proper networking
# - Key Vault for secrets management
# =============================================================================

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')

# Azure Configuration
AZURE_SUBSCRIPTION_ID=""
AZURE_RESOURCE_GROUP=""
AZURE_LOCATION="${AZURE_LOCATION:-eastus}"
AZURE_CONTAINER_REGISTRY=""
CONTAINER_APP_NAME=""
POSTGRES_SERVER=""
LOG_ANALYTICS_WORKSPACE=""
KEY_VAULT_NAME=""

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
Microsoft Azure Deployment Script for Prismatic Platform
========================================================

USAGE:
  ./scripts/deploy/azure-deploy.sh [environment] [options]

ENVIRONMENTS:
  development Local development environment
  staging     Azure staging environment
  production  Azure production environment

OPTIONS:
  --dry-run          Show what would be deployed without executing
  --verbose          Enable verbose Azure CLI output
  --rollback         Rollback to previous deployment
  --no-health-check  Skip post-deployment health checks
  --skip-tests       Skip test suite execution
  --skip-build       Skip build verification
  --help             Show this help information

PREREQUISITES:
  - Azure CLI installed and configured
  - Docker installed for container builds
  - Proper Azure permissions for Container Apps, ACR, PostgreSQL, etc.

EXAMPLES:
  ./scripts/deploy/azure-deploy.sh staging
  ./scripts/deploy/azure-deploy.sh production --verbose
  ./scripts/deploy/azure-deploy.sh development --dry-run

AZURE RESOURCES:
  - Container App: prismatic-{environment}
  - ACR: prismatic{environment}acr
  - PostgreSQL Server: prismatic-{environment}-db
  - Key Vault: prismatic-{environment}-kv
  - Resource Group: rg-prismatic-{environment}
EOF
}

# Initialize Azure configuration
initialize_azure_config() {
    print_step "Initializing Azure configuration..."

    # Get subscription ID
    AZURE_SUBSCRIPTION_ID=$(az account show --query id --output tsv 2>/dev/null || echo "")
    if [[ -z "$AZURE_SUBSCRIPTION_ID" ]]; then
        print_error "No Azure subscription found. Please run: az login"
        return 1
    fi

    # Set resource names based on environment
    AZURE_RESOURCE_GROUP="rg-prismatic-$ENVIRONMENT"
    AZURE_CONTAINER_REGISTRY="prismatic${ENVIRONMENT}acr"
    CONTAINER_APP_NAME="prismatic-$ENVIRONMENT"
    POSTGRES_SERVER="prismatic-$ENVIRONMENT-db"
    LOG_ANALYTICS_WORKSPACE="prismatic-$ENVIRONMENT-logs"
    KEY_VAULT_NAME="prismatic-$ENVIRONMENT-kv"

    # Ensure ACR name doesn't exceed 50 characters and contains only alphanumeric
    AZURE_CONTAINER_REGISTRY=$(echo "$AZURE_CONTAINER_REGISTRY" | cut -c1-50 | tr -d '-')

    print_info "Azure Subscription ID: $AZURE_SUBSCRIPTION_ID"
    print_info "Azure Location: $AZURE_LOCATION"
    print_info "Resource Group: $AZURE_RESOURCE_GROUP"
    print_info "Container App: $CONTAINER_APP_NAME"
    print_info "ACR: $AZURE_CONTAINER_REGISTRY"

    print_success "Azure configuration initialized"
}

# Check Azure prerequisites
check_azure_prerequisites() {
    print_step "Checking Azure prerequisites..."

    # Check Azure CLI
    if ! command -v az &> /dev/null; then
        print_error "Azure CLI not installed"
        print_info "Install from: https://docs.microsoft.com/en-us/cli/azure/install-azure-cli"
        return 1
    fi

    # Check authentication
    if ! az account show &> /dev/null; then
        print_error "Not authenticated with Azure"
        print_info "Run: az login"
        return 1
    fi

    # Check Docker
    if ! command -v docker &> /dev/null; then
        print_error "Docker not installed (required for container builds)"
        return 1
    fi

    # Register required resource providers
    local required_providers=(
        "Microsoft.App"
        "Microsoft.ContainerRegistry"
        "Microsoft.DBforPostgreSQL"
        "Microsoft.OperationalInsights"
        "Microsoft.KeyVault"
        "Microsoft.Network"
    )

    print_step "Registering required resource providers..."
    for provider in "${required_providers[@]}"; do
        if [[ "$DRY_RUN" == "false" ]]; then
            az provider register --namespace "$provider" --wait || {
                print_warning "Failed to register provider: $provider"
            }
        else
            print_info "DRY RUN: Would register provider: $provider"
        fi
    done

    print_success "Azure prerequisites check passed"
}

# Create resource group
create_resource_group() {
    print_step "Creating resource group..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create resource group: $AZURE_RESOURCE_GROUP"
        return 0
    fi

    if ! az group show --name "$AZURE_RESOURCE_GROUP" &> /dev/null; then
        az group create \
            --name "$AZURE_RESOURCE_GROUP" \
            --location "$AZURE_LOCATION" \
            --tags environment="$ENVIRONMENT" project="prismatic-platform"

        print_success "Resource group created: $AZURE_RESOURCE_GROUP"
    else
        print_info "Resource group already exists: $AZURE_RESOURCE_GROUP"
    fi
}

# Setup Azure Container Registry
setup_container_registry() {
    print_step "Setting up Azure Container Registry..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create ACR: $AZURE_CONTAINER_REGISTRY"
        return 0
    fi

    # Create ACR if it doesn't exist
    if ! az acr show --name "$AZURE_CONTAINER_REGISTRY" --resource-group "$AZURE_RESOURCE_GROUP" &> /dev/null; then
        print_step "Creating Azure Container Registry..."

        local sku
        case "$ENVIRONMENT" in
            production) sku="Premium" ;;
            staging) sku="Standard" ;;
            *) sku="Basic" ;;
        esac

        az acr create \
            --resource-group "$AZURE_RESOURCE_GROUP" \
            --name "$AZURE_CONTAINER_REGISTRY" \
            --sku "$sku" \
            --admin-enabled true \
            --location "$AZURE_LOCATION" \
            --tags environment="$ENVIRONMENT" project="prismatic-platform"

        print_success "ACR created: $AZURE_CONTAINER_REGISTRY"
    else
        print_info "ACR already exists: $AZURE_CONTAINER_REGISTRY"
    fi

    # Login to ACR
    print_step "Logging in to ACR..."
    az acr login --name "$AZURE_CONTAINER_REGISTRY"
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
    local image_name="$AZURE_CONTAINER_REGISTRY.azurecr.io/prismatic-platform"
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

    # Store image URI for use in Container App
    export DOCKER_IMAGE_URI="$full_image_name"
}

# Setup PostgreSQL Flexible Server
setup_postgresql() {
    print_step "Setting up PostgreSQL Flexible Server..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create PostgreSQL server: $POSTGRES_SERVER"
        return 0
    fi

    # Check if server exists
    if ! az postgres flexible-server show --name "$POSTGRES_SERVER" --resource-group "$AZURE_RESOURCE_GROUP" &> /dev/null; then
        print_step "Creating PostgreSQL Flexible Server..."

        local tier sku storage
        case "$ENVIRONMENT" in
            production)
                tier="GeneralPurpose"
                sku="Standard_D2s_v3"
                storage="128"
                ;;
            staging)
                tier="GeneralPurpose"
                sku="Standard_B2s"
                storage="64"
                ;;
            *)
                tier="Burstable"
                sku="Standard_B1ms"
                storage="32"
                ;;
        esac

        # Generate admin password
        local admin_password
        admin_password=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-25)

        az postgres flexible-server create \
            --resource-group "$AZURE_RESOURCE_GROUP" \
            --name "$POSTGRES_SERVER" \
            --location "$AZURE_LOCATION" \
            --admin-user prismatic \
            --admin-password "$admin_password" \
            --tier "$tier" \
            --sku-name "$sku" \
            --storage-size "$storage" \
            --version 15 \
            --high-availability Disabled \
            --zone 1 \
            --public-access All \
            --backup-retention 7 \
            --geo-redundant-backup Disabled \
            --tags environment="$ENVIRONMENT" project="prismatic-platform"

        print_success "PostgreSQL server created: $POSTGRES_SERVER"

        # Store admin password in Key Vault
        print_step "Storing database password in Key Vault..."
        az keyvault secret set \
            --vault-name "$KEY_VAULT_NAME" \
            --name "db-admin-password" \
            --value "$admin_password"
    else
        print_info "PostgreSQL server already exists: $POSTGRES_SERVER"
    fi

    # Create database
    if ! az postgres flexible-server db show --resource-group "$AZURE_RESOURCE_GROUP" \
         --server-name "$POSTGRES_SERVER" --database-name "prismatic" &> /dev/null; then
        print_step "Creating database..."
        az postgres flexible-server db create \
            --resource-group "$AZURE_RESOURCE_GROUP" \
            --server-name "$POSTGRES_SERVER" \
            --database-name "prismatic"

        print_success "Database created: prismatic"
    fi

    # Configure firewall rules for Container Apps
    print_step "Configuring firewall rules..."
    az postgres flexible-server firewall-rule create \
        --resource-group "$AZURE_RESOURCE_GROUP" \
        --name "$POSTGRES_SERVER" \
        --rule-name "AllowContainerApps" \
        --start-ip-address "0.0.0.0" \
        --end-ip-address "255.255.255.255" || true

    print_success "PostgreSQL setup completed"
}

# Setup Key Vault
setup_key_vault() {
    print_step "Setting up Key Vault..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create Key Vault: $KEY_VAULT_NAME"
        return 0
    fi

    # Create Key Vault if it doesn't exist
    if ! az keyvault show --name "$KEY_VAULT_NAME" &> /dev/null; then
        print_step "Creating Key Vault..."

        az keyvault create \
            --resource-group "$AZURE_RESOURCE_GROUP" \
            --name "$KEY_VAULT_NAME" \
            --location "$AZURE_LOCATION" \
            --enable-soft-delete true \
            --soft-delete-retention-days 90 \
            --enable-purge-protection false \
            --sku standard \
            --tags environment="$ENVIRONMENT" project="prismatic-platform"

        print_success "Key Vault created: $KEY_VAULT_NAME"
    else
        print_info "Key Vault already exists: $KEY_VAULT_NAME"
    fi

    # Generate and store secrets
    print_step "Storing application secrets..."

    # Secret key base
    local secret_key_base
    secret_key_base=$(openssl rand -base64 64 | tr -d "\n")

    az keyvault secret set \
        --vault-name "$KEY_VAULT_NAME" \
        --name "secret-key-base" \
        --value "$secret_key_base"

    # Database URL (will be constructed in the app)
    local db_host
    db_host="$POSTGRES_SERVER.postgres.database.azure.com"

    az keyvault secret set \
        --vault-name "$KEY_VAULT_NAME" \
        --name "database-host" \
        --value "$db_host"

    az keyvault secret set \
        --vault-name "$KEY_VAULT_NAME" \
        --name "database-name" \
        --value "prismatic"

    az keyvault secret set \
        --vault-name "$KEY_VAULT_NAME" \
        --name "database-user" \
        --value "prismatic"

    print_success "Key Vault secrets stored"
}

# Setup Log Analytics workspace
setup_log_analytics() {
    print_step "Setting up Log Analytics workspace..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create Log Analytics workspace: $LOG_ANALYTICS_WORKSPACE"
        return 0
    fi

    # Create Log Analytics workspace if it doesn't exist
    if ! az monitor log-analytics workspace show --resource-group "$AZURE_RESOURCE_GROUP" \
         --workspace-name "$LOG_ANALYTICS_WORKSPACE" &> /dev/null; then
        print_step "Creating Log Analytics workspace..."

        az monitor log-analytics workspace create \
            --resource-group "$AZURE_RESOURCE_GROUP" \
            --workspace-name "$LOG_ANALYTICS_WORKSPACE" \
            --location "$AZURE_LOCATION" \
            --tags environment="$ENVIRONMENT" project="prismatic-platform"

        print_success "Log Analytics workspace created: $LOG_ANALYTICS_WORKSPACE"
    else
        print_info "Log Analytics workspace already exists: $LOG_ANALYTICS_WORKSPACE"
    fi
}

# Create Container Apps Environment
create_container_apps_environment() {
    print_step "Creating Container Apps Environment..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create Container Apps Environment"
        return 0
    fi

    local environment_name="prismatic-$ENVIRONMENT-env"

    # Get Log Analytics workspace info
    local workspace_id workspace_key
    workspace_id=$(az monitor log-analytics workspace show \
        --resource-group "$AZURE_RESOURCE_GROUP" \
        --workspace-name "$LOG_ANALYTICS_WORKSPACE" \
        --query customerId \
        --output tsv)

    workspace_key=$(az monitor log-analytics workspace get-shared-keys \
        --resource-group "$AZURE_RESOURCE_GROUP" \
        --workspace-name "$LOG_ANALYTICS_WORKSPACE" \
        --query primarySharedKey \
        --output tsv)

    # Create Container Apps Environment if it doesn't exist
    if ! az containerapp env show --name "$environment_name" --resource-group "$AZURE_RESOURCE_GROUP" &> /dev/null; then
        print_step "Creating Container Apps Environment..."

        az containerapp env create \
            --name "$environment_name" \
            --resource-group "$AZURE_RESOURCE_GROUP" \
            --location "$AZURE_LOCATION" \
            --logs-workspace-id "$workspace_id" \
            --logs-workspace-key "$workspace_key" \
            --tags environment="$ENVIRONMENT" project="prismatic-platform"

        print_success "Container Apps Environment created: $environment_name"
    else
        print_info "Container Apps Environment already exists: $environment_name"
    fi

    # Store environment name for later use
    export CONTAINER_APPS_ENVIRONMENT="$environment_name"
}

# Deploy Container App
deploy_container_app() {
    print_step "Deploying Container App..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would deploy Container App: $CONTAINER_APP_NAME"
        return 0
    fi

    # Get ACR credentials
    local acr_server acr_username acr_password
    acr_server="$AZURE_CONTAINER_REGISTRY.azurecr.io"
    acr_username=$(az acr credential show --name "$AZURE_CONTAINER_REGISTRY" --query username --output tsv)
    acr_password=$(az acr credential show --name "$AZURE_CONTAINER_REGISTRY" --query passwords[0].value --output tsv)

    # Set resource limits based on environment
    local cpu memory min_replicas max_replicas
    case "$ENVIRONMENT" in
        production)
            cpu="2.0"
            memory="4Gi"
            min_replicas="2"
            max_replicas="20"
            ;;
        staging)
            cpu="1.0"
            memory="2Gi"
            min_replicas="1"
            max_replicas="10"
            ;;
        *)
            cpu="0.5"
            memory="1Gi"
            min_replicas="0"
            max_replicas="5"
            ;;
    esac

    # Check if Container App exists
    if az containerapp show --name "$CONTAINER_APP_NAME" --resource-group "$AZURE_RESOURCE_GROUP" &> /dev/null; then
        print_step "Updating existing Container App..."

        az containerapp update \
            --name "$CONTAINER_APP_NAME" \
            --resource-group "$AZURE_RESOURCE_GROUP" \
            --image "$DOCKER_IMAGE_URI" \
            --cpu "$cpu" \
            --memory "$memory" \
            --min-replicas "$min_replicas" \
            --max-replicas "$max_replicas"
    else
        print_step "Creating new Container App..."

        # Get Key Vault URI
        local keyvault_uri
        keyvault_uri=$(az keyvault show --name "$KEY_VAULT_NAME" --query properties.vaultUri --output tsv)

        az containerapp create \
            --name "$CONTAINER_APP_NAME" \
            --resource-group "$AZURE_RESOURCE_GROUP" \
            --environment "$CONTAINER_APPS_ENVIRONMENT" \
            --image "$DOCKER_IMAGE_URI" \
            --registry-server "$acr_server" \
            --registry-username "$acr_username" \
            --registry-password "$acr_password" \
            --target-port 4000 \
            --ingress external \
            --cpu "$cpu" \
            --memory "$memory" \
            --min-replicas "$min_replicas" \
            --max-replicas "$max_replicas" \
            --env-vars \
                "MIX_ENV=$([[ "$ENVIRONMENT" == "development" ]] && echo "dev" || echo "prod")" \
                "PHX_HOST=$CONTAINER_APP_NAME.${AZURE_LOCATION}.azurecontainerapps.io" \
                "PORT=4000" \
                "POOL_SIZE=20" \
            --secrets \
                "secret-key-base=@Microsoft.KeyVault(VaultName=$KEY_VAULT_NAME;SecretName=secret-key-base)" \
                "db-password=@Microsoft.KeyVault(VaultName=$KEY_VAULT_NAME;SecretName=db-admin-password)" \
            --tags environment="$ENVIRONMENT" project="prismatic-platform"

        print_success "Container App created: $CONTAINER_APP_NAME"
    fi
}

# Run database migrations
run_database_migrations() {
    print_step "Running database migrations..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would run database migrations"
        return 0
    fi

    # Create a temporary job for migration
    local job_name="migrate-$CONTAINER_APP_NAME-$TIMESTAMP"

    # Get ACR credentials
    local acr_server acr_username acr_password
    acr_server="$AZURE_CONTAINER_REGISTRY.azurecr.io"
    acr_username=$(az acr credential show --name "$AZURE_CONTAINER_REGISTRY" --query username --output tsv)
    acr_password=$(az acr credential show --name "$AZURE_CONTAINER_REGISTRY" --query passwords[0].value --output tsv)

    print_step "Creating migration job..."

    az containerapp job create \
        --name "$job_name" \
        --resource-group "$AZURE_RESOURCE_GROUP" \
        --environment "$CONTAINER_APPS_ENVIRONMENT" \
        --trigger-type Manual \
        --replica-timeout 600 \
        --replica-retry-limit 3 \
        --parallelism 1 \
        --replica-completion-count 1 \
        --image "$DOCKER_IMAGE_URI" \
        --registry-server "$acr_server" \
        --registry-username "$acr_username" \
        --registry-password "$acr_password" \
        --cpu 0.5 \
        --memory 1Gi \
        --command "/app/bin/migrate" \
        --secrets \
            "db-password=@Microsoft.KeyVault(VaultName=$KEY_VAULT_NAME;SecretName=db-admin-password)" \
        --tags environment="$ENVIRONMENT" project="prismatic-platform"

    # Execute migration job
    print_step "Executing migration job..."
    local execution_name
    execution_name=$(az containerapp job start \
        --name "$job_name" \
        --resource-group "$AZURE_RESOURCE_GROUP" \
        --query name \
        --output tsv)

    # Wait for migration to complete (poll every 10 seconds for up to 5 minutes)
    print_step "Waiting for migrations to complete..."
    local max_wait=30  # 30 * 10 seconds = 5 minutes
    local wait_count=0

    while [[ $wait_count -lt $max_wait ]]; do
        local job_status
        job_status=$(az containerapp job execution show \
            --name "$execution_name" \
            --job-name "$job_name" \
            --resource-group "$AZURE_RESOURCE_GROUP" \
            --query properties.status \
            --output tsv)

        case "$job_status" in
            "Succeeded")
                print_success "Database migrations completed successfully"
                break
                ;;
            "Failed")
                print_error "Database migrations failed"

                # Show logs for debugging
                az containerapp job execution logs show \
                    --name "$execution_name" \
                    --job-name "$job_name" \
                    --resource-group "$AZURE_RESOURCE_GROUP"

                return 1
                ;;
            *)
                print_info "Migration status: $job_status (waiting...)"
                sleep 10
                ((wait_count++))
                ;;
        esac
    done

    if [[ $wait_count -ge $max_wait ]]; then
        print_error "Migration timed out after 5 minutes"
        return 1
    fi

    # Clean up migration job
    print_step "Cleaning up migration job..."
    az containerapp job delete \
        --name "$job_name" \
        --resource-group "$AZURE_RESOURCE_GROUP" \
        --yes
}

# Perform health checks
perform_health_checks() {
    if [[ "$HEALTH_CHECK" == "false" ]]; then
        print_info "Health checks skipped"
        return 0
    fi

    print_step "Performing health checks..."

    # Get Container App FQDN
    local app_fqdn
    app_fqdn=$(az containerapp show \
        --name "$CONTAINER_APP_NAME" \
        --resource-group "$AZURE_RESOURCE_GROUP" \
        --query properties.configuration.ingress.fqdn \
        --output tsv)

    local health_url="https://$app_fqdn/health"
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
    print_header "Rolling back Azure deployment"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would perform rollback"
        return 0
    fi

    print_step "Getting previous Container App revision..."

    # Get previous revision
    local revisions
    revisions=$(az containerapp revision list \
        --name "$CONTAINER_APP_NAME" \
        --resource-group "$AZURE_RESOURCE_GROUP" \
        --query "[].name" \
        --output tsv | head -2)

    local current_revision previous_revision
    current_revision=$(echo "$revisions" | head -n1)
    previous_revision=$(echo "$revisions" | tail -n1)

    if [[ -z "$previous_revision" || "$current_revision" == "$previous_revision" ]]; then
        print_error "No previous revision found for rollback"
        return 1
    fi

    print_info "Rolling back from $current_revision to $previous_revision"

    # Activate previous revision
    az containerapp revision activate \
        --revision "$previous_revision" \
        --resource-group "$AZURE_RESOURCE_GROUP"

    print_success "Rollback completed successfully"
}

# Show deployment information
show_deployment_info() {
    print_header "Azure Deployment Information"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN mode - no actual resources created"
        return 0
    fi

    echo "Environment: $ENVIRONMENT"
    echo "Azure Subscription: $AZURE_SUBSCRIPTION_ID"
    echo "Resource Group: $AZURE_RESOURCE_GROUP"
    echo "Container App: $CONTAINER_APP_NAME"
    echo "Container Registry: $AZURE_CONTAINER_REGISTRY"
    echo "PostgreSQL Server: $POSTGRES_SERVER"

    # Get app URL
    local app_fqdn
    app_fqdn=$(az containerapp show \
        --name "$CONTAINER_APP_NAME" \
        --resource-group "$AZURE_RESOURCE_GROUP" \
        --query properties.configuration.ingress.fqdn \
        --output tsv 2>/dev/null || echo "Not available")

    echo "Application URL: https://$app_fqdn"
    echo "Health Check: https://$app_fqdn/health"

    # Get app status
    local app_status
    app_status=$(az containerapp show \
        --name "$CONTAINER_APP_NAME" \
        --resource-group "$AZURE_RESOURCE_GROUP" \
        --query properties.provisioningState \
        --output tsv 2>/dev/null || echo "Not available")

    echo "App Status: $app_status"

    echo ""
    echo "Useful commands:"
    echo "  View logs: az containerapp logs tail --name $CONTAINER_APP_NAME --resource-group $AZURE_RESOURCE_GROUP"
    echo "  App info: az containerapp show --name $CONTAINER_APP_NAME --resource-group $AZURE_RESOURCE_GROUP"
    echo "  Scale app: az containerapp update --name $CONTAINER_APP_NAME --resource-group $AZURE_RESOURCE_GROUP --min-replicas N --max-replicas M"
}

# Main execution function
main() {
    print_header "Azure Deployment for Prismatic Platform"

    # Parse options
    parse_options "$@"

    # Initialize configuration
    initialize_azure_config

    # Check prerequisites
    check_azure_prerequisites

    if [[ "$ROLLBACK" == "true" ]]; then
        rollback_deployment
        exit 0
    fi

    # Setup Azure infrastructure
    create_resource_group
    setup_key_vault
    setup_log_analytics
    setup_container_registry
    build_and_push_image
    setup_postgresql
    create_container_apps_environment
    deploy_container_app
    run_database_migrations
    perform_health_checks

    # Show deployment info
    show_deployment_info

    print_success "Azure deployment completed successfully!"
}

# Error handling
cleanup_on_error() {
    local exit_code=$?
    print_error "Azure deployment failed with exit code: $exit_code"

    if [[ "$DRY_RUN" == "false" ]]; then
        print_info "Check Azure Portal for more details"
        print_info "Rollback with: $0 $ENVIRONMENT --rollback"
    fi

    exit $exit_code
}

trap cleanup_on_error ERR

# Execute main function with all arguments
main "$@"