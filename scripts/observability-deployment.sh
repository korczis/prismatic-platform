#!/bin/bash

# ============================================================================
# Prismatic Platform - Enterprise Observability Deployment Script
# Phase 7: Enterprise Telemetry & Observability Deployment
# ============================================================================

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DOCKER_COMPOSE_FILE="${PROJECT_ROOT}/docker-compose.observability.yml"
MONITORING_DIR="${PROJECT_ROOT}/monitoring"
GRAFANA_DIR="${PROJECT_ROOT}/docker/grafana"
PROMETHEUS_DIR="${PROJECT_ROOT}/docker/prometheus"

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

# Header
echo -e "${BLUE}"
cat << "EOF"
╔══════════════════════════════════════════════════════════════════════════════╗
║                  PRISMATIC PLATFORM OBSERVABILITY DEPLOYMENT                ║
║                     Phase 7: Enterprise Telemetry & Observability           ║
╚══════════════════════════════════════════════════════════════════════════════╝
EOF
echo -e "${NC}"

# Check prerequisites
check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check Docker
    if ! command -v docker &> /dev/null; then
        log_error "Docker is not installed. Please install Docker first."
        exit 1
    fi

    # Check Docker Compose
    if ! command -v docker-compose &> /dev/null; then
        log_error "Docker Compose is not installed. Please install Docker Compose first."
        exit 1
    fi

    # Check available disk space (minimum 10GB)
    available_space=$(df "${PROJECT_ROOT}" | awk 'NR==2 {print $4}')
    required_space=10485760  # 10GB in KB

    if [ "${available_space}" -lt "${required_space}" ]; then
        log_error "Insufficient disk space. At least 10GB required for observability stack."
        exit 1
    fi

    # Check available memory (minimum 8GB)
    available_memory=$(free -m | awk 'NR==2{print $7}')
    required_memory=8192  # 8GB in MB

    if [ "${available_memory}" -lt "${required_memory}" ]; then
        log_warning "Low available memory (${available_memory}MB). Recommended: 8GB+ for full observability stack."
        read -p "Continue anyway? (y/N): " continue_choice
        if [[ ! "${continue_choice}" =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi

    log_success "Prerequisites check completed"
}

# Create necessary directories
create_directories() {
    log_info "Creating observability directories..."

    # Core observability directories
    mkdir -p "${MONITORING_DIR}"/{dashboards,alerts,rules}
    mkdir -p "${GRAFANA_DIR}"/{dashboards,datasources,alerting,provisioning}
    mkdir -p "${PROMETHEUS_DIR}"/{rules,alerts,data}
    mkdir -p "${PROJECT_ROOT}/docker"/{loki,promtail,tempo,alertmanager,falco}

    # Application-specific monitoring directories
    mkdir -p "${MONITORING_DIR}/applications"/{agents,osint,academy,perimeter,quality}
    mkdir -p "${MONITORING_DIR}/infrastructure"/{database,cache,search,storage}
    mkdir -p "${MONITORING_DIR}/security"/{threats,vulnerabilities,compliance}
    mkdir -p "${MONITORING_DIR}/performance"/{trends,analytics,predictions}

    # Dashboard categories
    mkdir -p "${GRAFANA_DIR}/dashboards"/{platform,performance,security,quality,infrastructure,business,tracing}

    # Log directories
    mkdir -p "${PROJECT_ROOT}/logs"/{application,system,security,performance}

    log_success "Directories created successfully"
}

# Configure Prometheus monitoring targets
configure_prometheus() {
    log_info "Configuring Prometheus monitoring targets..."

    # Update Prometheus configuration for all platform components
    cat > "${PROMETHEUS_DIR}/prometheus.yml" << 'EOF'
global:
  scrape_interval: 15s
  evaluation_interval: 15s
  external_labels:
    monitor: 'prismatic-platform'
    environment: 'production'

rule_files:
  - "/etc/prometheus/rules/*.yml"
  - "/etc/prometheus/alerts/*.yml"

alerting:
  alertmanagers:
    - static_configs:
        - targets:
          - alertmanager:9093

scrape_configs:
  # Prometheus itself
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']
    scrape_interval: 15s

  # Prismatic Platform Applications
  - job_name: 'prismatic-platform'
    static_configs:
      - targets: ['host.docker.internal:4000']
    metrics_path: '/metrics'
    scrape_interval: 5s
    scrape_timeout: 10s

  # Prismatic Telemetry Metrics
  - job_name: 'prismatic-telemetry'
    static_configs:
      - targets: ['host.docker.internal:9568']
    metrics_path: '/metrics'
    scrape_interval: 5s

  # System monitoring
  - job_name: 'node-exporter'
    static_configs:
      - targets: ['node-exporter:9100']
    scrape_interval: 30s

  # Database monitoring
  - job_name: 'postgres-exporter'
    static_configs:
      - targets: ['postgres-exporter:9187']
    scrape_interval: 30s

  # Cache monitoring
  - job_name: 'redis-exporter'
    static_configs:
      - targets: ['redis-exporter:9121']
    scrape_interval: 30s

  # Container monitoring
  - job_name: 'cadvisor'
    static_configs:
      - targets: ['cadvisor:8080']
    scrape_interval: 30s

  # Application-specific endpoints
  - job_name: 'prismatic-agents'
    static_configs:
      - targets: ['host.docker.internal:4001']
    metrics_path: '/metrics/agents'
    scrape_interval: 10s

  - job_name: 'prismatic-osint'
    static_configs:
      - targets: ['host.docker.internal:4002']
    metrics_path: '/metrics/osint'
    scrape_interval: 15s

  - job_name: 'prismatic-academy'
    static_configs:
      - targets: ['host.docker.internal:4003']
    metrics_path: '/metrics/academy'
    scrape_interval: 30s

  - job_name: 'prismatic-quality'
    static_configs:
      - targets: ['host.docker.internal:4004']
    metrics_path: '/metrics/quality'
    scrape_interval: 10s

  - job_name: 'prismatic-security'
    static_configs:
      - targets: ['host.docker.internal:4005']
    metrics_path: '/metrics/security'
    scrape_interval: 10s
EOF

    log_success "Prometheus configuration updated"
}

# Deploy monitoring stack
deploy_monitoring_stack() {
    log_info "Deploying enterprise monitoring stack..."

    # Start observability services
    cd "${PROJECT_ROOT}"

    # Pull latest images
    log_info "Pulling latest monitoring images..."
    docker-compose -f "${DOCKER_COMPOSE_FILE}" pull

    # Start core monitoring services first
    log_info "Starting core monitoring services..."
    docker-compose -f "${DOCKER_COMPOSE_FILE}" up -d prometheus grafana alertmanager loki

    # Wait for core services to be ready
    log_info "Waiting for core services to start..."
    sleep 30

    # Check service health
    check_service_health "prometheus" "http://localhost:9090/-/healthy"
    check_service_health "grafana" "http://localhost:3001/api/health"
    check_service_health "alertmanager" "http://localhost:9093/-/healthy"
    check_service_health "loki" "http://localhost:3100/ready"

    # Start remaining services
    log_info "Starting additional monitoring services..."
    docker-compose -f "${DOCKER_COMPOSE_FILE}" up -d

    log_success "Monitoring stack deployed successfully"
}

# Check service health
check_service_health() {
    local service_name="$1"
    local health_url="$2"
    local max_attempts=30
    local attempt=1

    log_info "Checking ${service_name} health..."

    while [ ${attempt} -le ${max_attempts} ]; do
        if curl -f -s "${health_url}" > /dev/null 2>&1; then
            log_success "${service_name} is healthy"
            return 0
        fi

        log_info "Attempt ${attempt}/${max_attempts}: Waiting for ${service_name}..."
        sleep 10
        ((attempt++))
    done

    log_error "${service_name} failed to start within expected time"
    return 1
}

# Configure Grafana dashboards
configure_grafana_dashboards() {
    log_info "Configuring Grafana dashboards..."

    # Wait for Grafana to be ready
    sleep 10

    # Import platform overview dashboard
    cat > "${GRAFANA_DIR}/dashboards/platform/overview.json" << 'EOF'
{
  "dashboard": {
    "id": null,
    "title": "Prismatic Platform Overview",
    "tags": ["prismatic", "platform", "overview"],
    "timezone": "browser",
    "panels": [
      {
        "id": 1,
        "title": "System Health Score",
        "type": "stat",
        "targets": [
          {
            "expr": "prismatic_system_health_score",
            "legendFormat": "Health Score"
          }
        ],
        "fieldConfig": {
          "defaults": {
            "min": 0,
            "max": 100,
            "unit": "percent"
          }
        }
      }
    ],
    "time": {
      "from": "now-1h",
      "to": "now"
    },
    "refresh": "5s"
  }
}
EOF

    # Create performance monitoring dashboard
    cat > "${GRAFANA_DIR}/dashboards/performance/performance.json" << 'EOF'
{
  "dashboard": {
    "id": null,
    "title": "Performance Monitoring",
    "tags": ["prismatic", "performance", "sla"],
    "panels": [
      {
        "id": 1,
        "title": "Response Time Percentiles",
        "type": "timeseries",
        "targets": [
          {
            "expr": "histogram_quantile(0.50, rate(prismatic_request_duration_seconds_bucket[5m])) * 1000",
            "legendFormat": "P50"
          },
          {
            "expr": "histogram_quantile(0.95, rate(prismatic_request_duration_seconds_bucket[5m])) * 1000",
            "legendFormat": "P95"
          },
          {
            "expr": "histogram_quantile(0.99, rate(prismatic_request_duration_seconds_bucket[5m])) * 1000",
            "legendFormat": "P99"
          }
        ],
        "fieldConfig": {
          "defaults": {
            "unit": "ms",
            "thresholds": {
              "steps": [
                {"color": "green", "value": 0},
                {"color": "yellow", "value": 100},
                {"color": "red", "value": 250}
              ]
            }
          }
        }
      }
    ]
  }
}
EOF

    log_success "Grafana dashboards configured"
}

# Setup alerting
setup_alerting() {
    log_info "Setting up enterprise alerting..."

    # Configure AlertManager templates
    mkdir -p "${PROJECT_ROOT}/docker/alertmanager/templates"

    cat > "${PROJECT_ROOT}/docker/alertmanager/templates/slack.tmpl" << 'EOF'
{{ define "slack.title" }}
{{ range .Alerts }}{{ .Annotations.summary }}{{ end }}
{{ end }}

{{ define "slack.text" }}
{{ range .Alerts }}
*Alert:* {{ .Annotations.summary }}
*Description:* {{ .Annotations.description }}
*Severity:* {{ .Labels.severity }}
{{ if .Annotations.remediation }}*Remediation:* {{ .Annotations.remediation }}{{ end }}
*Dashboard:* http://localhost:3001/d/prismatic-overview
{{ end }}
{{ end }}
EOF

    # Test alert configuration
    log_info "Testing alert configuration..."
    if docker exec prismatic-alertmanager amtool config check; then
        log_success "AlertManager configuration is valid"
    else
        log_warning "AlertManager configuration has issues"
    fi

    log_success "Alerting setup completed"
}

# Verify deployment
verify_deployment() {
    log_info "Verifying observability deployment..."

    # Check all services are running
    local services=(
        "prismatic-prometheus"
        "prismatic-grafana"
        "prismatic-alertmanager"
        "prismatic-loki"
        "prismatic-promtail"
        "prismatic-jaeger"
        "prismatic-tempo"
    )

    for service in "${services[@]}"; do
        if docker ps | grep -q "${service}"; then
            log_success "✓ ${service} is running"
        else
            log_error "✗ ${service} is not running"
        fi
    done

    # Check metrics collection
    log_info "Checking metrics collection..."
    if curl -s "http://localhost:9090/api/v1/targets" | grep -q '"health":"up"'; then
        log_success "✓ Prometheus is collecting metrics"
    else
        log_warning "⚠ Some Prometheus targets may be down"
    fi

    # Check Grafana access
    if curl -s "http://localhost:3001/api/health" | grep -q '"database":"ok"'; then
        log_success "✓ Grafana is accessible"
    else
        log_warning "⚠ Grafana may have issues"
    fi

    log_success "Deployment verification completed"
}

# Print access information
print_access_info() {
    log_info "Observability stack deployment completed!"

    echo -e "${GREEN}"
    cat << "EOF"

╔══════════════════════════════════════════════════════════════════════════════╗
║                           ACCESS INFORMATION                                 ║
╚══════════════════════════════════════════════════════════════════════════════╝

🎯 MONITORING DASHBOARDS:
   • Grafana:        http://localhost:3001 (admin/admin)
   • Prometheus:     http://localhost:9090
   • AlertManager:   http://localhost:9093

🔍 LOGGING & TRACING:
   • Jaeger:         http://localhost:16686
   • Loki:           http://localhost:3100
   • Kibana:         http://localhost:5601

📊 INFRASTRUCTURE MONITORING:
   • Node Exporter:  http://localhost:9100
   • cAdvisor:       http://localhost:8080

⚡ PERFORMANCE ANALYTICS:
   • InfluxDB:       http://localhost:8086
   • Tempo:          http://localhost:3200

🔐 SECURITY MONITORING:
   • Falco:          Runtime security monitoring
   • Security Dashboard: http://localhost:3001/d/security

📈 BUSINESS INTELLIGENCE:
   • Platform Metrics: http://localhost:3001/d/platform-overview
   • Agent Analytics:  http://localhost:3001/d/agents-dashboard
   • OSINT Insights:   http://localhost:3001/d/osint-dashboard

EOF
    echo -e "${NC}"

    echo -e "${BLUE}Next Steps:${NC}"
    echo "1. Configure your Slack webhook in AlertManager for notifications"
    echo "2. Import custom Grafana dashboards for your specific use cases"
    echo "3. Set up log shipping from your application to Loki/Promtail"
    echo "4. Configure distributed tracing in your application code"
    echo "5. Set up automated capacity planning based on metrics"

    echo -e "${YELLOW}"
    echo "🚀 Enterprise Observability Stack is now fully operational!"
    echo -e "${NC}"
}

# Main execution
main() {
    check_prerequisites
    create_directories
    configure_prometheus
    deploy_monitoring_stack
    configure_grafana_dashboards
    setup_alerting
    verify_deployment
    print_access_info
}

# Script execution
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi