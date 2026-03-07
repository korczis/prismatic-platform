#!/bin/bash
set -euo pipefail
# =============================================================================
# Ollama Local LLM Deployment Script for Fly.io
# =============================================================================
# ARCHER SUPREME - STEP 1: LOCAL LLM PRODUCTION DEPLOYMENT
# Date: 2026-01-21
# Classification: PRODUCTION INFRASTRUCTURE
#
# Usage: ./scripts/deploy-ollama.sh [create|deploy|status|models|destroy]
#
# Commands:
#   create   - Create Ollama app and GPU volume (first-time setup)
#   deploy   - Deploy Ollama to existing app
#   status   - Check deployment status and loaded models
#   models   - Install recommended models (qwen3, deepseek-coder, nomic-embed-text)
#   health   - Verify Ollama health and connectivity
#   destroy  - Remove Ollama app and volumes (DESTRUCTIVE)
# =============================================================================

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Configuration
APP_NAME="prismatic-ollama"
REGION="fra"
MODELS_VOLUME="ollama_models"
CONFIG_FILE="fly.ollama.toml"
VOLUME_SIZE="50"  # GB - enough for multiple large models

# Recommended models for production
RECOMMENDED_MODELS=(
    "qwen3:8b"           # Primary coding model
    "deepseek-coder:6.7b" # Specialized coding
    "nomic-embed-text"    # Embeddings model
)

# Functions
print_header() {
    echo -e "${CYAN}=============================================${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}=============================================${NC}"
    echo ""
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

# Check if fly CLI is installed
check_fly_cli() {
    if ! command -v fly &> /dev/null; then
        print_error "Fly CLI not found. Install from: https://fly.io/docs/hands-on/install-flyctl/"
        exit 1
    fi
    print_success "Fly CLI found"
}

# Check GPU availability in region
check_gpu_availability() {
    print_info "Checking GPU availability in $REGION..."

    # GPU availability varies by region
    # L40S: fra, ord, sjc
    # A100: ord, sjc
    case "$REGION" in
        fra|ord|sjc)
            print_success "L40S GPU available in $REGION"
            ;;
        *)
            print_warning "GPU may not be available in $REGION"
            print_info "Recommended GPU regions: fra, ord, sjc"
            ;;
    esac
}

# Create Ollama app and volumes
create_ollama() {
    print_header "Creating Ollama Local LLM Service"

    check_gpu_availability

    # Check if app already exists
    if fly apps list | grep -q "^$APP_NAME"; then
        print_warning "App '$APP_NAME' already exists"
        read -p "Do you want to continue anyway? (yes/no): " confirm
        if [ "$confirm" != "yes" ]; then
            print_info "Cancelled"
            exit 0
        fi
    else
        print_info "Creating Fly.io app: $APP_NAME"
        fly apps create "$APP_NAME" --org personal
        print_success "App created"
    fi

    # Create models volume (large for multiple models)
    print_info "Creating models volume: $MODELS_VOLUME (${VOLUME_SIZE}GB)"
    if fly volumes list --app "$APP_NAME" 2>/dev/null | grep -q "$MODELS_VOLUME"; then
        print_warning "Volume $MODELS_VOLUME already exists"
    else
        fly volumes create "$MODELS_VOLUME" \
            --app "$APP_NAME" \
            --region "$REGION" \
            --size "$VOLUME_SIZE" \
            --yes
        print_success "Models volume created (${VOLUME_SIZE}GB)"
    fi

    print_success "Ollama app and volume created successfully"
    echo ""
    print_info "Next steps:"
    print_info "  1. Deploy: ./scripts/deploy-ollama.sh deploy"
    print_info "  2. Install models: ./scripts/deploy-ollama.sh models"
}

# Deploy Ollama
deploy_ollama() {
    print_header "Deploying Ollama Local LLM Service"

    # Check if config file exists
    if [ ! -f "$CONFIG_FILE" ]; then
        print_error "Config file not found: $CONFIG_FILE"
        exit 1
    fi

    # Check if app exists
    if ! fly apps list | grep -q "^$APP_NAME"; then
        print_error "App '$APP_NAME' does not exist. Run: ./scripts/deploy-ollama.sh create"
        exit 1
    fi

    print_info "Deploying Ollama from config: $CONFIG_FILE"
    print_warning "GPU deployment may take 3-5 minutes..."

    fly deploy --config "$CONFIG_FILE" --app "$APP_NAME"

    print_success "Deployment complete"
    echo ""

    # Wait for service to be ready
    print_info "Waiting for Ollama service to be ready..."
    sleep 30

    check_status
}

# Install recommended models
install_models() {
    print_header "Installing Ollama Models"

    # Check if app is running
    if ! fly status --app "$APP_NAME" | grep -q "running"; then
        print_error "Ollama app is not running. Deploy first: ./scripts/deploy-ollama.sh deploy"
        exit 1
    fi

    print_info "Installing recommended models on Ollama..."
    echo ""

    for model in "${RECOMMENDED_MODELS[@]}"; do
        print_info "Pulling model: $model"
        print_warning "This may take several minutes for large models..."

        fly ssh console --app "$APP_NAME" -C "ollama pull $model" || {
            print_error "Failed to pull $model"
            continue
        }

        print_success "Model $model installed"
        echo ""
    done

    print_success "Model installation complete"
    echo ""

    # List installed models
    print_info "Installed models:"
    fly ssh console --app "$APP_NAME" -C "ollama list"
}

# Check deployment status
check_status() {
    print_header "Ollama Deployment Status"

    print_info "App Status:"
    fly status --app "$APP_NAME"

    echo ""
    print_info "Volumes:"
    fly volumes list --app "$APP_NAME"

    echo ""
    print_info "Recent Logs (last 20 lines):"
    fly logs --app "$APP_NAME" | tail -20 || true

    echo ""
    print_success "Ollama Internal URL: http://$APP_NAME.internal:11434"
    print_info "Use from prismatic apps: OLLAMA_BASE_URL=http://$APP_NAME.internal:11434"
    echo ""
    print_info "For local testing, run: fly proxy 11434:11434 --app $APP_NAME"
}

# Health check
health_check() {
    print_header "Ollama Health Check"

    print_info "Checking Ollama API health..."

    # Try to reach the API via proxy
    print_info "Starting temporary proxy for health check..."

    # Start proxy in background
    fly proxy 11434:11434 --app "$APP_NAME" &
    PROXY_PID=$!
    sleep 5

    # Check health
    if curl -s http://localhost:11434/api/tags > /dev/null 2>&1; then
        print_success "Ollama API is healthy"

        print_info "Loaded models:"
        curl -s http://localhost:11434/api/tags | jq -r '.models[].name' 2>/dev/null || echo "No models loaded"
    else
        print_error "Ollama API is not responding"
    fi

    # Kill proxy
    kill $PROXY_PID 2>/dev/null || true

    echo ""
    print_info "Internal connectivity test:"
    print_info "From prismatic-staging/production, run:"
    print_info "  curl http://$APP_NAME.internal:11434/api/tags"
}

# Update main app configuration
show_config_instructions() {
    print_header "Configuration Instructions"

    echo "Add the following to your Fly.io secrets for prismatic-staging/production:"
    echo ""
    echo "fly secrets set OLLAMA_BASE_URL=http://$APP_NAME.internal:11434 --app prismatic-staging"
    echo "fly secrets set OLLAMA_BASE_URL=http://$APP_NAME.internal:11434 --app prismatic-production"
    echo ""
    print_info "The internal URL allows direct communication within Fly.io's private network"
    print_info "No external exposure required - fully secure internal traffic"
}

# Destroy Ollama app and volumes
destroy_ollama() {
    print_header "Destroying Ollama Local LLM Service"

    print_warning "⚠️  WARNING: This will PERMANENTLY delete Ollama and all downloaded models!"
    print_warning "⚠️  App: $APP_NAME"
    print_warning "⚠️  Volume: $MODELS_VOLUME (${VOLUME_SIZE}GB of models)"
    echo ""
    read -p "Type 'DELETE' to confirm destruction: " confirm

    if [ "$confirm" != "DELETE" ]; then
        print_info "Cancelled - no changes made"
        exit 0
    fi

    # Delete volumes
    print_info "Deleting volumes..."
    fly volumes list --app "$APP_NAME" | grep "$MODELS_VOLUME" | awk '{print $1}' | while read volume_id; do
        if [ -n "$volume_id" ]; then
            fly volumes delete "$volume_id" --app "$APP_NAME" --yes
        fi
    done
    print_success "Volumes deleted"

    # Delete app
    print_info "Deleting app..."
    fly apps destroy "$APP_NAME" --yes
    print_success "App deleted"

    print_success "Ollama completely destroyed"
}

# Show usage
show_usage() {
    echo "Ollama Local LLM Deployment Script"
    echo ""
    echo "Usage: $0 [command]"
    echo ""
    echo "Commands:"
    echo "  create   Create Ollama app and GPU volume (first-time setup)"
    echo "  deploy   Deploy Ollama to existing app (requires GPU)"
    echo "  status   Check deployment status and logs"
    echo "  models   Install recommended models (qwen3, deepseek-coder, nomic-embed-text)"
    echo "  health   Verify Ollama health and connectivity"
    echo "  config   Show configuration instructions for main app"
    echo "  destroy  Remove Ollama app and volumes (DESTRUCTIVE)"
    echo ""
    echo "Examples:"
    echo "  $0 create    # First-time setup"
    echo "  $0 deploy    # Deploy to Fly.io"
    echo "  $0 models    # Install coding models"
    echo "  $0 status    # Check status"
    echo "  $0 health    # Verify API health"
    echo ""
    echo "Production workflow:"
    echo "  1. $0 create"
    echo "  2. $0 deploy"
    echo "  3. $0 models"
    echo "  4. $0 health"
    echo "  5. $0 config"
}

# Main script
check_fly_cli

case "${1:-}" in
    create)
        create_ollama
        ;;
    deploy)
        deploy_ollama
        ;;
    status)
        check_status
        ;;
    models)
        install_models
        ;;
    health)
        health_check
        ;;
    config)
        show_config_instructions
        ;;
    destroy)
        destroy_ollama
        ;;
    *)
        show_usage
        exit 1
        ;;
esac
