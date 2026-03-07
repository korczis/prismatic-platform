#!/bin/bash
set -euo pipefail
# =============================================================================
# Kubernetes Deployment Script for Prismatic Platform
# =============================================================================
# Deploys Prismatic Platform to Kubernetes using Helm charts with comprehensive
# configuration management, scaling, and monitoring capabilities.
#
# Usage:
#   ./scripts/deploy/kubernetes-deploy.sh [environment] [options]
#
# Environments: development, staging, production
# Options: --dry-run, --verbose, --rollback, --no-health-check, --skip-tests, --skip-build
#
# Kubernetes Resources:
# - Helm chart deployment
# - Namespace isolation
# - ConfigMaps and Secrets
# - Services and Ingress
# - Persistent Volumes for data
# - HorizontalPodAutoscaler
# - NetworkPolicies for security
# =============================================================================

set -Eeuo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')

# Kubernetes Configuration
KUBE_NAMESPACE=""
HELM_RELEASE=""
HELM_CHART_PATH="$PROJECT_ROOT/helm/prismatic"
INGRESS_HOST=""
STORAGE_CLASS=""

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
Kubernetes Deployment Script for Prismatic Platform
===================================================

USAGE:
  ./scripts/deploy/kubernetes-deploy.sh [environment] [options]

ENVIRONMENTS:
  development Local development cluster (kind/minikube)
  staging     Staging Kubernetes cluster
  production  Production Kubernetes cluster

OPTIONS:
  --dry-run          Show what would be deployed without executing
  --verbose          Enable verbose kubectl and helm output
  --rollback         Rollback to previous Helm release
  --no-health-check  Skip post-deployment health checks
  --skip-tests       Skip test suite execution
  --skip-build       Skip Docker image building
  --help             Show this help information

PREREQUISITES:
  - kubectl installed and configured
  - Helm 3.x installed
  - Docker (for image building)
  - Access to Kubernetes cluster

EXAMPLES:
  ./scripts/deploy/kubernetes-deploy.sh staging
  ./scripts/deploy/kubernetes-deploy.sh production --verbose
  ./scripts/deploy/kubernetes-deploy.sh development --dry-run

KUBERNETES RESOURCES:
  - Namespace: prismatic-{environment}
  - Helm Release: prismatic-{environment}
  - Services: app, postgresql, redis, meilisearch
  - Ingress: prismatic-{environment}.example.com
  - PVCs: Database and search data persistence
EOF
}

# Initialize Kubernetes configuration
initialize_kubernetes_config() {
    print_step "Initializing Kubernetes configuration..."

    # Set configuration based on environment
    KUBE_NAMESPACE="prismatic-$ENVIRONMENT"
    HELM_RELEASE="prismatic-$ENVIRONMENT"

    case "$ENVIRONMENT" in
        production)
            INGRESS_HOST="prismatic.example.com"
            STORAGE_CLASS="fast-ssd"
            ;;
        staging)
            INGRESS_HOST="prismatic-staging.example.com"
            STORAGE_CLASS="standard"
            ;;
        development)
            INGRESS_HOST="prismatic-dev.local"
            STORAGE_CLASS="standard"
            ;;
        *)
            print_error "Unknown environment: $ENVIRONMENT"
            return 1
            ;;
    esac

    print_info "Kubernetes Namespace: $KUBE_NAMESPACE"
    print_info "Helm Release: $HELM_RELEASE"
    print_info "Helm Chart Path: $HELM_CHART_PATH"
    print_info "Ingress Host: $INGRESS_HOST"
    print_info "Storage Class: $STORAGE_CLASS"

    print_success "Kubernetes configuration initialized"
}

# Check Kubernetes prerequisites
check_kubernetes_prerequisites() {
    print_step "Checking Kubernetes prerequisites..."

    # Check kubectl
    if ! command -v kubectl &> /dev/null; then
        print_error "kubectl not installed"
        print_info "Install from: https://kubernetes.io/docs/tasks/tools/"
        return 1
    fi

    # Check kubectl access
    if ! kubectl cluster-info &> /dev/null; then
        print_error "kubectl not configured or cluster not accessible"
        print_info "Configure kubectl to access your cluster"
        return 1
    fi

    # Check Helm
    if ! command -v helm &> /dev/null; then
        print_error "Helm not installed"
        print_info "Install from: https://helm.sh/docs/intro/install/"
        return 1
    fi

    # Check Docker (for building images)
    if [[ "$SKIP_BUILD" == "false" ]] && ! command -v docker &> /dev/null; then
        print_error "Docker not installed (required for image building)"
        return 1
    fi

    # Get cluster info
    local cluster_context
    cluster_context=$(kubectl config current-context)
    print_info "Current cluster context: $cluster_context"

    # Check if we have necessary permissions
    if ! kubectl auth can-i create pods --namespace="$KUBE_NAMESPACE" &> /dev/null; then
        print_warning "May not have sufficient permissions for namespace: $KUBE_NAMESPACE"
    fi

    print_success "Kubernetes prerequisites check passed"
}

# Create Helm chart structure
create_helm_chart() {
    print_step "Creating Helm chart structure..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create Helm chart structure"
        return 0
    fi

    # Create chart directory if it doesn't exist
    if [[ ! -d "$HELM_CHART_PATH" ]]; then
        print_step "Creating Helm chart directory..."
        mkdir -p "$HELM_CHART_PATH"
        cd "$PROJECT_ROOT"
        helm create helm/prismatic
    fi

    cd "$HELM_CHART_PATH"

    # Create or update Chart.yaml
    cat > Chart.yaml << EOF
apiVersion: v2
name: prismatic
description: Prismatic Platform - AI-driven data processing and intelligence
type: application
version: 1.0.0
appVersion: "latest"
keywords:
  - prismatic
  - ai
  - data-processing
  - intelligence
home: https://github.com/korczis/prismatic-platform
sources:
  - https://github.com/korczis/prismatic-platform
maintainers:
  - name: Tomáš Korcak
    email: korczis@gmail.com
    url: https://github.com/korczis
dependencies:
  - name: postgresql
    version: 12.x.x
    repository: https://charts.bitnami.com/bitnami
    condition: postgresql.enabled
  - name: redis
    version: 18.x.x
    repository: https://charts.bitnami.com/bitnami
    condition: redis.enabled
EOF

    # Create values.yaml with environment-specific defaults
    cat > "values-$ENVIRONMENT.yaml" << EOF
# Environment-specific values for $ENVIRONMENT
global:
  environment: $ENVIRONMENT
  storageClass: $STORAGE_CLASS

replicaCount: $([[ "$ENVIRONMENT" == "production" ]] && echo "3" || echo "2")

image:
  repository: prismatic-platform
  pullPolicy: IfNotPresent
  tag: "latest"

nameOverride: ""
fullnameOverride: ""

service:
  type: ClusterIP
  port: 4000

ingress:
  enabled: true
  className: nginx
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
    cert-manager.io/cluster-issuer: letsencrypt-prod
  hosts:
    - host: $INGRESS_HOST
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: prismatic-$ENVIRONMENT-tls
      hosts:
        - $INGRESS_HOST

resources:
  limits:
    cpu: $([[ "$ENVIRONMENT" == "production" ]] && echo "2000m" || echo "1000m")
    memory: $([[ "$ENVIRONMENT" == "production" ]] && echo "4Gi" || echo "2Gi")
  requests:
    cpu: $([[ "$ENVIRONMENT" == "production" ]] && echo "1000m" || echo "500m")
    memory: $([[ "$ENVIRONMENT" == "production" ]] && echo "2Gi" || echo "1Gi")

autoscaling:
  enabled: $([[ "$ENVIRONMENT" == "production" ]] && echo "true" || echo "false")
  minReplicas: $([[ "$ENVIRONMENT" == "production" ]] && echo "3" || echo "2")
  maxReplicas: $([[ "$ENVIRONMENT" == "production" ]] && echo "20" || echo "10")
  targetCPUUtilizationPercentage: 70
  targetMemoryUtilizationPercentage: 80

# Database configuration
postgresql:
  enabled: true
  auth:
    username: prismatic
    password: prismatic
    database: prismatic_$ENVIRONMENT
  primary:
    persistence:
      enabled: true
      size: $([[ "$ENVIRONMENT" == "production" ]] && echo "100Gi" || echo "20Gi")
      storageClass: $STORAGE_CLASS
    resources:
      limits:
        cpu: $([[ "$ENVIRONMENT" == "production" ]] && echo "2000m" || echo "500m")
        memory: $([[ "$ENVIRONMENT" == "production" ]] && echo "4Gi" || echo "1Gi")
      requests:
        cpu: $([[ "$ENVIRONMENT" == "production" ]] && echo "1000m" || echo "250m")
        memory: $([[ "$ENVIRONMENT" == "production" ]] && echo "2Gi" || echo "512Mi")

# Redis configuration
redis:
  enabled: true
  architecture: standalone
  auth:
    enabled: false
  master:
    persistence:
      enabled: true
      size: $([[ "$ENVIRONMENT" == "production" ]] && echo "10Gi" || echo "5Gi")
      storageClass: $STORAGE_CLASS
    resources:
      limits:
        cpu: 500m
        memory: 1Gi
      requests:
        cpu: 250m
        memory: 512Mi

# Application configuration
app:
  config:
    mixEnv: $([[ "$ENVIRONMENT" == "development" ]] && echo "dev" || echo "prod")
    nodeEnv: $([[ "$ENVIRONMENT" == "development" ]] && echo "development" || echo "production")
    phxHost: $INGRESS_HOST
    poolSize: 20
    logLevel: $([[ "$ENVIRONMENT" == "production" ]] && echo "info" || echo "debug")

  secrets:
    secretKeyBase: "changeme-generate-secret-key-base-64-chars-long-for-production"
    liveViewSigningSalt: "changeme-generate-signing-salt"

# Monitoring and observability
monitoring:
  enabled: $([[ "$ENVIRONMENT" == "production" ]] && echo "true" || echo "false")
  serviceMonitor:
    enabled: true
    interval: 30s

# Network policies
networkPolicy:
  enabled: $([[ "$ENVIRONMENT" == "production" ]] && echo "true" || echo "false")

# Pod disruption budget
podDisruptionBudget:
  enabled: $([[ "$ENVIRONMENT" == "production" ]] && echo "true" || echo "false")
  minAvailable: 1
EOF

    # Create basic templates if they don't exist
    mkdir -p templates

    # Create deployment template
    cat > templates/deployment.yaml << 'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "prismatic.fullname" . }}
  labels:
    {{- include "prismatic.labels" . | nindent 4 }}
spec:
  {{- if not .Values.autoscaling.enabled }}
  replicas: {{ .Values.replicaCount }}
  {{- end }}
  selector:
    matchLabels:
      {{- include "prismatic.selectorLabels" . | nindent 6 }}
  template:
    metadata:
      annotations:
        checksum/config: {{ include (print $.Template.BasePath "/configmap.yaml") . | sha256sum }}
        checksum/secret: {{ include (print $.Template.BasePath "/secret.yaml") . | sha256sum }}
      labels:
        {{- include "prismatic.selectorLabels" . | nindent 8 }}
    spec:
      containers:
        - name: {{ .Chart.Name }}
          image: "{{ .Values.image.repository }}:{{ .Values.image.tag | default .Chart.AppVersion }}"
          imagePullPolicy: {{ .Values.image.pullPolicy }}
          ports:
            - name: http
              containerPort: 4000
              protocol: TCP
          env:
            - name: MIX_ENV
              value: {{ .Values.app.config.mixEnv | quote }}
            - name: NODE_ENV
              value: {{ .Values.app.config.nodeEnv | quote }}
            - name: PHX_HOST
              value: {{ .Values.app.config.phxHost | quote }}
            - name: PORT
              value: "4000"
            - name: POOL_SIZE
              value: {{ .Values.app.config.poolSize | quote }}
            - name: DATABASE_URL
              valueFrom:
                secretKeyRef:
                  name: {{ include "prismatic.fullname" . }}-secret
                  key: database-url
            - name: REDIS_URL
              valueFrom:
                secretKeyRef:
                  name: {{ include "prismatic.fullname" . }}-secret
                  key: redis-url
            - name: SECRET_KEY_BASE
              valueFrom:
                secretKeyRef:
                  name: {{ include "prismatic.fullname" . }}-secret
                  key: secret-key-base
          livenessProbe:
            httpGet:
              path: /health
              port: http
            initialDelaySeconds: 30
            periodSeconds: 10
          readinessProbe:
            httpGet:
              path: /health
              port: http
            initialDelaySeconds: 5
            periodSeconds: 5
          resources:
            {{- toYaml .Values.resources | nindent 12 }}
EOF

    print_success "Helm chart structure created"
}

# Build Docker image
build_docker_image() {
    if [[ "$SKIP_BUILD" == "true" ]]; then
        print_info "Skipping Docker image build"
        return 0
    fi

    print_step "Building Docker image..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would build Docker image"
        return 0
    fi

    cd "$PROJECT_ROOT"

    local image_tag="$ENVIRONMENT-$TIMESTAMP"
    local image_name="prismatic-platform:$image_tag"

    # Build image
    docker build \
        --build-arg MIX_ENV="$([[ "$ENVIRONMENT" == "development" ]] && echo "dev" || echo "prod")" \
        --build-arg NODE_ENV="$([[ "$ENVIRONMENT" == "development" ]] && echo "development" || echo "production")" \
        -t "$image_name" \
        -t "prismatic-platform:latest" \
        .

    # Load image into kind cluster if using kind
    if kubectl config current-context | grep -q "kind"; then
        print_step "Loading image into kind cluster..."
        kind load docker-image "$image_name" || true
    fi

    print_success "Docker image built: $image_name"

    # Update image tag in values file
    if [[ -f "$HELM_CHART_PATH/values-$ENVIRONMENT.yaml" ]]; then
        sed -i.bak "s/tag: \"latest\"/tag: \"$image_tag\"/" "$HELM_CHART_PATH/values-$ENVIRONMENT.yaml"
        rm -f "$HELM_CHART_PATH/values-$ENVIRONMENT.yaml.bak"
    fi
}

# Create namespace
create_namespace() {
    print_step "Creating Kubernetes namespace..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would create namespace: $KUBE_NAMESPACE"
        return 0
    fi

    if ! kubectl get namespace "$KUBE_NAMESPACE" &> /dev/null; then
        kubectl create namespace "$KUBE_NAMESPACE"
        kubectl label namespace "$KUBE_NAMESPACE" environment="$ENVIRONMENT"
        print_success "Namespace created: $KUBE_NAMESPACE"
    else
        print_info "Namespace already exists: $KUBE_NAMESPACE"
    fi
}

# Deploy with Helm
deploy_with_helm() {
    print_step "Deploying with Helm..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would deploy Helm release: $HELM_RELEASE"
        return 0
    fi

    cd "$HELM_CHART_PATH"

    # Add required Helm repositories
    print_step "Adding Helm repositories..."
    helm repo add bitnami https://charts.bitnami.com/bitnami
    helm repo update

    # Deploy or upgrade
    local helm_options=()
    helm_options+=("--namespace" "$KUBE_NAMESPACE")
    helm_options+=("--create-namespace")
    helm_options+=("--values" "values-$ENVIRONMENT.yaml")
    helm_options+=("--wait")
    helm_options+=("--timeout" "10m")

    if [[ "$VERBOSE" == "true" ]]; then
        helm_options+=("--debug")
    fi

    # Check if release exists
    if helm list -n "$KUBE_NAMESPACE" | grep -q "^$HELM_RELEASE"; then
        print_step "Upgrading existing Helm release..."
        helm upgrade "$HELM_RELEASE" . "${helm_options[@]}"
    else
        print_step "Installing new Helm release..."
        helm install "$HELM_RELEASE" . "${helm_options[@]}"
    fi

    print_success "Helm deployment completed"
}

# Wait for deployment to be ready
wait_for_deployment() {
    print_step "Waiting for deployment to be ready..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would wait for deployment"
        return 0
    fi

    # Wait for deployment rollout
    kubectl rollout status deployment/"$HELM_RELEASE" \
        --namespace="$KUBE_NAMESPACE" \
        --timeout=600s

    # Wait for all pods to be ready
    kubectl wait --for=condition=ready pod \
        --selector=app.kubernetes.io/name=prismatic \
        --namespace="$KUBE_NAMESPACE" \
        --timeout=300s

    print_success "Deployment is ready"
}

# Run database migrations
run_database_migrations() {
    print_step "Running database migrations..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would run database migrations"
        return 0
    fi

    # Get a pod name
    local pod_name
    pod_name=$(kubectl get pods \
        --selector=app.kubernetes.io/name=prismatic \
        --namespace="$KUBE_NAMESPACE" \
        --output=jsonpath='{.items[0].metadata.name}')

    if [[ -z "$pod_name" ]]; then
        print_warning "No pods found for migration"
        return 0
    fi

    # Run migrations
    kubectl exec "$pod_name" \
        --namespace="$KUBE_NAMESPACE" \
        -- /app/bin/migrate || {
        print_warning "Migrations failed or not available"
        return 0
    }

    print_success "Database migrations completed"
}

# Perform health checks
perform_health_checks() {
    if [[ "$HEALTH_CHECK" == "false" ]]; then
        print_info "Health checks skipped"
        return 0
    fi

    print_step "Performing health checks..."

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would perform health checks"
        return 0
    fi

    # Port forward to access the service
    local local_port=8080
    print_step "Port forwarding to access service..."

    kubectl port-forward \
        --namespace="$KUBE_NAMESPACE" \
        svc/"$HELM_RELEASE" \
        $local_port:4000 &

    local port_forward_pid=$!

    # Wait for port forward to be ready
    sleep 5

    local health_url="http://localhost:$local_port/health"
    local max_attempts=30
    local attempt=1

    print_info "Health check URL: $health_url"

    while [[ $attempt -le $max_attempts ]]; do
        if curl -sf "$health_url" &> /dev/null; then
            print_success "Health check passed"
            kill $port_forward_pid 2>/dev/null || true
            return 0
        fi

        print_info "Health check attempt $attempt/$max_attempts failed, waiting..."
        sleep 10
        ((attempt++))
    done

    # Cleanup port forward
    kill $port_forward_pid 2>/dev/null || true

    print_error "Health checks failed after $max_attempts attempts"

    # Show pod logs for debugging
    print_step "Showing pod logs for debugging..."
    kubectl logs \
        --selector=app.kubernetes.io/name=prismatic \
        --namespace="$KUBE_NAMESPACE" \
        --tail=50 || true

    return 1
}

# Rollback deployment
rollback_deployment() {
    print_header "Rolling back Kubernetes deployment"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN: Would perform rollback"
        return 0
    fi

    print_step "Getting Helm release history..."
    helm history "$HELM_RELEASE" --namespace="$KUBE_NAMESPACE"

    echo ""
    read -p "Enter revision to rollback to (or press Enter for previous): " REVISION

    if [[ -z "$REVISION" ]]; then
        print_step "Rolling back to previous revision..."
        helm rollback "$HELM_RELEASE" --namespace="$KUBE_NAMESPACE" --wait
    else
        print_step "Rolling back to revision $REVISION..."
        helm rollback "$HELM_RELEASE" "$REVISION" --namespace="$KUBE_NAMESPACE" --wait
    fi

    print_success "Rollback completed successfully"
}

# Show deployment information
show_deployment_info() {
    print_header "Kubernetes Deployment Information"

    echo "Environment: $ENVIRONMENT"
    echo "Namespace: $KUBE_NAMESPACE"
    echo "Helm Release: $HELM_RELEASE"
    echo "Ingress Host: $INGRESS_HOST"

    if [[ "$DRY_RUN" == "true" ]]; then
        print_info "DRY RUN mode - no actual deployment performed"
        return 0
    fi

    echo ""
    echo "=== Pods ==="
    kubectl get pods --namespace="$KUBE_NAMESPACE" 2>/dev/null || true

    echo ""
    echo "=== Services ==="
    kubectl get services --namespace="$KUBE_NAMESPACE" 2>/dev/null || true

    echo ""
    echo "=== Ingress ==="
    kubectl get ingress --namespace="$KUBE_NAMESPACE" 2>/dev/null || true

    echo ""
    echo "Access URLs:"
    echo "  Application: https://$INGRESS_HOST"
    echo "  Health Check: https://$INGRESS_HOST/health"

    echo ""
    echo "Useful commands:"
    echo "  View pods: kubectl get pods -n $KUBE_NAMESPACE"
    echo "  View logs: kubectl logs -f deployment/$HELM_RELEASE -n $KUBE_NAMESPACE"
    echo "  Shell access: kubectl exec -it deployment/$HELM_RELEASE -n $KUBE_NAMESPACE -- sh"
    echo "  Port forward: kubectl port-forward svc/$HELM_RELEASE 4000:4000 -n $KUBE_NAMESPACE"
    echo "  Helm status: helm status $HELM_RELEASE -n $KUBE_NAMESPACE"
    echo "  Rollback: $0 $ENVIRONMENT --rollback"
    echo ""
}

# Main execution function
main() {
    print_header "Kubernetes Deployment for Prismatic Platform"

    # Parse options
    parse_options "$@"

    # Initialize configuration
    initialize_kubernetes_config

    # Check prerequisites
    check_kubernetes_prerequisites

    if [[ "$ROLLBACK" == "true" ]]; then
        rollback_deployment
        show_deployment_info
        exit 0
    fi

    # Create chart and build image
    create_helm_chart
    build_docker_image

    # Deploy to Kubernetes
    create_namespace
    deploy_with_helm
    wait_for_deployment
    run_database_migrations
    perform_health_checks

    # Show deployment info
    show_deployment_info

    print_success "Kubernetes deployment completed successfully!"
}

# Error handling
cleanup_on_error() {
    local exit_code=$?
    print_error "Kubernetes deployment failed with exit code: $exit_code"

    if [[ "$DRY_RUN" == "false" ]]; then
        print_info "Check pod logs with: kubectl logs -f deployment/$HELM_RELEASE -n $KUBE_NAMESPACE"
        print_info "Check pod status with: kubectl get pods -n $KUBE_NAMESPACE"
        print_info "Check Helm status with: helm status $HELM_RELEASE -n $KUBE_NAMESPACE"
        print_info "Rollback with: $0 $ENVIRONMENT --rollback"
    fi

    exit $exit_code
}

trap cleanup_on_error ERR

# Execute main function with all arguments
main "$@"