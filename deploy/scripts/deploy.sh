#!/bin/bash

# Prismatic Storage Production Deployment Script
# Usage: ./deploy.sh [environment] [action]
# Environment: staging, production
# Action: deploy, rollback, status, logs

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
DEPLOY_DIR="$PROJECT_ROOT/deploy"

# Default values
ENVIRONMENT="${1:-production}"
ACTION="${2:-deploy}"
IMAGE_TAG="${3:-latest}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check if kubectl is installed and configured
    if ! command -v kubectl &> /dev/null; then
        log_error "kubectl is not installed or not in PATH"
        exit 1
    fi

    # Check if docker is installed (for building images)
    if ! command -v docker &> /dev/null; then
        log_error "docker is not installed or not in PATH"
        exit 1
    fi

    # Check if we can connect to Kubernetes cluster
    if ! kubectl cluster-info &> /dev/null; then
        log_error "Cannot connect to Kubernetes cluster"
        exit 1
    fi

    # Check if namespace exists
    if ! kubectl get namespace prismatic &> /dev/null; then
        log_warning "Namespace 'prismatic' does not exist. Creating..."
        kubectl apply -f "$DEPLOY_DIR/k8s/namespace.yaml"
    fi

    log_success "Prerequisites check passed"
}

# Build and push Docker image
build_and_push_image() {
    log_info "Building and pushing Docker image..."

    # Build the image
    docker build -f "$PROJECT_ROOT/Dockerfile.prod" -t "prismatic/web:$IMAGE_TAG" "$PROJECT_ROOT"

    # Tag for registry (adjust registry URL as needed)
    # docker tag "prismatic/web:$IMAGE_TAG" "your-registry.com/prismatic/web:$IMAGE_TAG"

    # Push to registry
    # docker push "your-registry.com/prismatic/web:$IMAGE_TAG"

    log_success "Docker image built and pushed: prismatic/web:$IMAGE_TAG"
}

# Deploy application
deploy_application() {
    log_info "Deploying Prismatic Storage to $ENVIRONMENT..."

    # Apply configurations
    log_info "Applying configurations..."
    kubectl apply -f "$DEPLOY_DIR/k8s/configmap.yaml"

    # Deploy PostgreSQL
    log_info "Deploying PostgreSQL..."
    kubectl apply -f "$DEPLOY_DIR/k8s/postgres.yaml"

    # Deploy Redis
    log_info "Deploying Redis..."
    kubectl apply -f "$DEPLOY_DIR/k8s/redis.yaml"

    # Deploy Meilisearch
    log_info "Deploying Meilisearch..."
    kubectl apply -f "$DEPLOY_DIR/k8s/meilisearch.yaml"

    # Deploy KuzuDB
    log_info "Deploying KuzuDB..."
    kubectl apply -f "$DEPLOY_DIR/k8s/kuzu.yaml"

    # Wait for databases to be ready
    log_info "Waiting for databases to be ready..."
    kubectl wait --for=condition=ready pod -l app=postgres -n prismatic --timeout=300s
    kubectl wait --for=condition=ready pod -l app=redis -n prismatic --timeout=300s
    kubectl wait --for=condition=ready pod -l app=meilisearch -n prismatic --timeout=300s

    # Run database migrations
    log_info "Running database migrations..."
    run_migrations

    # Deploy application
    log_info "Deploying application..."
    # Update image tag in deployment
    sed "s|prismatic/web:latest|prismatic/web:$IMAGE_TAG|g" "$DEPLOY_DIR/k8s/prismatic-web.yaml" | kubectl apply -f -

    # Wait for deployment to be ready
    log_info "Waiting for application deployment to be ready..."
    kubectl rollout status deployment/prismatic-web -n prismatic --timeout=600s

    # Deploy monitoring
    log_info "Deploying monitoring stack..."
    kubectl apply -f "$DEPLOY_DIR/k8s/monitoring.yaml"

    log_success "Deployment completed successfully"
}

# Run database migrations
run_migrations() {
    log_info "Running database migrations..."

    # Get the first available pod
    POD=$(kubectl get pods -n prismatic -l app=prismatic-web -o jsonpath="{.items[0].metadata.name}")

    if [ -z "$POD" ]; then
        log_error "No application pods found"
        return 1
    fi

    # Run migrations
    kubectl exec -n prismatic "$POD" -- /opt/app/bin/prismatic eval "Prismatic.Release.migrate"

    log_success "Database migrations completed"
}

# Rollback deployment
rollback_deployment() {
    log_info "Rolling back deployment..."

    # Rollback to previous version
    kubectl rollout undo deployment/prismatic-web -n prismatic

    # Wait for rollback to complete
    kubectl rollout status deployment/prismatic-web -n prismatic --timeout=600s

    log_success "Rollback completed"
}

# Check deployment status
check_status() {
    log_info "Checking deployment status..."

    echo ""
    echo "=== Namespace ==="
    kubectl get namespace prismatic

    echo ""
    echo "=== Pods ==="
    kubectl get pods -n prismatic

    echo ""
    echo "=== Services ==="
    kubectl get services -n prismatic

    echo ""
    echo "=== Deployments ==="
    kubectl get deployments -n prismatic

    echo ""
    echo "=== Ingress ==="
    kubectl get ingress -n prismatic

    echo ""
    echo "=== Storage ==="
    kubectl get pvc -n prismatic

    echo ""
    echo "=== Application Health ==="
    APP_SERVICE=$(kubectl get service -n prismatic prismatic-web-service -o jsonpath='{.spec.clusterIP}')
    if [ -n "$APP_SERVICE" ]; then
        kubectl run --rm -i --tty --restart=Never health-check --image=curlimages/curl -- curl -f "http://$APP_SERVICE/api/health" || true
    fi
}

# Show logs
show_logs() {
    local component="${1:-prismatic-web}"
    log_info "Showing logs for $component..."

    case $component in
        "app"|"prismatic-web")
            kubectl logs -f deployment/prismatic-web -n prismatic
            ;;
        "postgres")
            kubectl logs -f statefulset/postgres -n prismatic
            ;;
        "redis")
            kubectl logs -f deployment/redis -n prismatic
            ;;
        "meilisearch")
            kubectl logs -f deployment/meilisearch -n prismatic
            ;;
        "kuzu")
            kubectl logs -f deployment/kuzu -n prismatic
            ;;
        *)
            log_error "Unknown component: $component"
            log_info "Available components: app, postgres, redis, meilisearch, kuzu"
            exit 1
            ;;
    esac
}

# Health check
health_check() {
    log_info "Performing health check..."

    # Check if all pods are running
    NOT_READY=$(kubectl get pods -n prismatic --no-headers | grep -v Running | wc -l)
    if [ "$NOT_READY" -gt 0 ]; then
        log_warning "$NOT_READY pods are not in Running state"
        kubectl get pods -n prismatic | grep -v Running
    fi

    # Check application health endpoint
    if kubectl get service -n prismatic prismatic-web-service &> /dev/null; then
        log_info "Testing application health endpoint..."
        kubectl run --rm -i --tty --restart=Never health-check --image=curlimages/curl -- curl -f "http://prismatic-web-service.prismatic.svc.cluster.local/api/health"
    fi

    log_success "Health check completed"
}

# Cleanup resources
cleanup() {
    log_warning "This will delete all Prismatic resources. Are you sure? (y/N)"
    read -r confirmation
    if [[ $confirmation == [yY] || $confirmation == [yY][eE][sS] ]]; then
        log_info "Cleaning up resources..."
        kubectl delete namespace prismatic
        log_success "Cleanup completed"
    else
        log_info "Cleanup cancelled"
    fi
}

# Scale deployment
scale_deployment() {
    local replicas="${1:-3}"
    log_info "Scaling application to $replicas replicas..."

    kubectl scale deployment prismatic-web --replicas="$replicas" -n prismatic
    kubectl rollout status deployment/prismatic-web -n prismatic

    log_success "Scaling completed"
}

# Main function
main() {
    case $ACTION in
        "deploy")
            check_prerequisites
            build_and_push_image
            deploy_application
            health_check
            ;;
        "build")
            build_and_push_image
            ;;
        "migrate")
            run_migrations
            ;;
        "rollback")
            rollback_deployment
            ;;
        "status")
            check_status
            ;;
        "logs")
            show_logs "${3:-app}"
            ;;
        "health")
            health_check
            ;;
        "scale")
            scale_deployment "${3:-3}"
            ;;
        "cleanup")
            cleanup
            ;;
        *)
            echo "Usage: $0 [environment] [action] [options]"
            echo ""
            echo "Environment: staging, production (default: production)"
            echo ""
            echo "Actions:"
            echo "  deploy    - Full deployment (default)"
            echo "  build     - Build and push Docker image only"
            echo "  migrate   - Run database migrations only"
            echo "  rollback  - Rollback to previous version"
            echo "  status    - Show deployment status"
            echo "  logs      - Show logs [component]"
            echo "  health    - Run health checks"
            echo "  scale     - Scale deployment [replicas]"
            echo "  cleanup   - Delete all resources"
            echo ""
            echo "Examples:"
            echo "  $0 production deploy v1.2.3"
            echo "  $0 staging logs app"
            echo "  $0 production scale 5"
            exit 1
            ;;
    esac
}

# Run main function
main "$@"