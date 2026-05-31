# =============================================================================
# Advanced Monitoring and Analytics Infrastructure
# =============================================================================
# Comprehensive monitoring with:
# - Real-time performance analytics
# - Predictive alerting with ML
# - Automated incident response
# - Advanced observability stack
# - Business metrics integration
#
# Authority: COSMIC CLEARANCE DevOps Excellence
# Doctrine: NO MERCY, NO DOUBTS
# =============================================================================

# =============================================================================
# Monitoring Stack Applications
# =============================================================================

# Prometheus for metrics collection
resource "fly_app" "prometheus" {
  name = "prismatic-prometheus"
  org  = "prismatic-platform"
}

resource "fly_machine" "prometheus" {
  app    = fly_app.prometheus.name
  region = var.primary_region
  name   = "prometheus"

  image = "prom/prometheus:v2.50.0"

  vm {
    memory   = "2048"
    cpus     = 2
    cpu_kind = "shared"
  }

  env = {
    PROMETHEUS_RETENTION_TIME    = "30d"
    PROMETHEUS_RETENTION_SIZE    = "10GB"
    PROMETHEUS_SCRAPE_INTERVAL   = "15s"
    PROMETHEUS_EVALUATION_INTERVAL = "15s"
  }

  volumes = [
    {
      mount = "/prometheus"
      source = fly_volume.prometheus_data.id
    }
  ]

  services = [
    {
      ports = [
        {
          port     = 9090
          handlers = ["http"]
        }
      ]
      protocol      = "tcp"
      internal_port = 9090
    }
  ]

  files = [
    {
      guest_path = "/etc/prometheus/prometheus.yml"
      raw_value  = templatefile("${path.module}/config/prometheus.yml", {
        environment = var.environment
        targets     = [
          "prismatic-prod.fly.dev:8080",
          "prismatic-api-prod.fly.dev:4004",
          "prismatic-staging.fly.dev:8080"
        ]
      })
    }
  ]

  checks = [
    {
      name         = "prometheus-health"
      type         = "http"
      interval     = "30s"
      timeout      = "10s"
      path         = "/-/healthy"
      protocol     = "http"
      port         = 9090
    }
  ]
}

resource "fly_volume" "prometheus_data" {
  name   = "prometheus-data"
  app    = fly_app.prometheus.name
  region = var.primary_region
  size   = 20
}

# Grafana for visualization
resource "fly_app" "grafana" {
  name = "prismatic-grafana"
  org  = "prismatic-platform"
}

resource "fly_machine" "grafana" {
  app    = fly_app.grafana.name
  region = var.primary_region
  name   = "grafana"

  image = "grafana/grafana:10.3.0"

  vm {
    memory   = "1024"
    cpus     = 1
    cpu_kind = "shared"
  }

  env = {
    GF_SECURITY_ADMIN_PASSWORD     = var.grafana_admin_password
    GF_USERS_ALLOW_SIGN_UP         = "false"
    GF_USERS_ALLOW_ORG_CREATE      = "false"
    GF_USERS_AUTO_ASSIGN_ORG       = "true"
    GF_USERS_AUTO_ASSIGN_ORG_ROLE  = "Viewer"
    GF_AUTH_ANONYMOUS_ENABLED      = "false"
    GF_INSTALL_PLUGINS            = "grafana-piechart-panel,grafana-worldmap-panel,grafana-clock-panel"
    GF_FEATURE_TOGGLES_ENABLE     = "publicDashboards"
    GF_DASHBOARDS_DEFAULT_HOME_DASHBOARD_PATH = "/etc/grafana/dashboards/overview.json"
  }

  volumes = [
    {
      mount = "/var/lib/grafana"
      source = fly_volume.grafana_data.id
    }
  ]

  services = [
    {
      ports = [
        {
          port     = 3000
          handlers = ["http"]
        },
        {
          port     = 443
          handlers = ["tls", "http"]
        }
      ]
      protocol      = "tcp"
      internal_port = 3000
    }
  ]

  files = [
    {
      guest_path = "/etc/grafana/provisioning/datasources/prometheus.yml"
      raw_value = templatefile("${path.module}/config/grafana-datasources.yml", {
        prometheus_url = "http://${fly_app.prometheus.name}.internal:9090"
      })
    },
    {
      guest_path = "/etc/grafana/dashboards/overview.json"
      raw_value = file("${path.module}/dashboards/overview.json")
    }
  ]

  checks = [
    {
      name         = "grafana-health"
      type         = "http"
      interval     = "30s"
      timeout      = "10s"
      path         = "/api/health"
      protocol     = "http"
      port         = 3000
    }
  ]
}

resource "fly_volume" "grafana_data" {
  name   = "grafana-data"
  app    = fly_app.grafana.name
  region = var.primary_region
  size   = 5
}

# AlertManager for alert routing
resource "fly_app" "alertmanager" {
  name = "prismatic-alertmanager"
  org  = "prismatic-platform"
}

resource "fly_machine" "alertmanager" {
  app    = fly_app.alertmanager.name
  region = var.primary_region
  name   = "alertmanager"

  image = "prom/alertmanager:v0.27.0"

  vm {
    memory   = "512"
    cpus     = 1
    cpu_kind = "shared"
  }

  env = {
    ALERTMANAGER_RETENTION = "120h"
  }

  services = [
    {
      ports = [
        {
          port     = 9093
          handlers = ["http"]
        }
      ]
      protocol      = "tcp"
      internal_port = 9093
    }
  ]

  files = [
    {
      guest_path = "/etc/alertmanager/alertmanager.yml"
      raw_value = templatefile("${path.module}/config/alertmanager.yml", {
        slack_webhook_url = var.alert_slack_webhook
        email_to         = var.alert_email
        environment      = var.environment
      })
    }
  ]

  checks = [
    {
      name         = "alertmanager-health"
      type         = "http"
      interval     = "30s"
      timeout      = "10s"
      path         = "/-/healthy"
      protocol     = "http"
      port         = 9093
    }
  ]
}

# =============================================================================
# Advanced Analytics Engine
# =============================================================================

resource "fly_app" "analytics_engine" {
  name = "prismatic-analytics-engine"
  org  = "prismatic-platform"
}

resource "fly_machine" "analytics_engine" {
  app    = fly_app.analytics_engine.name
  region = var.primary_region
  name   = "analytics-engine"

  image = "registry.fly.io/prismatic-analytics-engine:latest"

  vm {
    memory   = "2048"
    cpus     = 2
    cpu_kind = "shared"
  }

  env = {
    # Analytics configuration
    ANALYTICS_MODE                = "production"
    DATA_RETENTION_DAYS          = "90"
    AGGREGATION_INTERVALS        = "1m,5m,1h,1d"

    # Data sources
    PROMETHEUS_URL               = "http://${fly_app.prometheus.name}.internal:9090"
    GRAFANA_URL                  = "http://${fly_app.grafana.name}.internal:3000"
    DATABASE_URL                = var.analytics_database_url

    # ML/AI features
    ENABLE_PREDICTIVE_ANALYTICS  = "true"
    ENABLE_ANOMALY_DETECTION     = "true"
    ENABLE_TREND_ANALYSIS        = "true"
    MODEL_UPDATE_INTERVAL        = "3600"  # 1 hour

    # Business metrics
    ENABLE_BUSINESS_METRICS      = "true"
    BUSINESS_METRICS_ENDPOINTS   = jsonencode([
      "https://prismatic-prod.fly.dev/api/v1/metrics/business",
      "https://prismatic-api-prod.fly.dev/api/v1/metrics/usage"
    ])

    # Performance analysis
    ENABLE_PERFORMANCE_PROFILING = "true"
    PERFORMANCE_BASELINE_DAYS    = "7"
    PERFORMANCE_THRESHOLD_P95    = "250"  # ms
    PERFORMANCE_THRESHOLD_P99    = "500"  # ms

    # Real-time processing
    ENABLE_REAL_TIME_PROCESSING  = "true"
    STREAM_BUFFER_SIZE          = "10000"
    STREAM_FLUSH_INTERVAL       = "30"    # seconds

    # Alerting integration
    ENABLE_SMART_ALERTING       = "true"
    ALERT_NOISE_REDUCTION       = "true"
    ALERT_CORRELATION_WINDOW    = "300"   # 5 minutes
  }

  volumes = [
    {
      mount = "/data"
      source = fly_volume.analytics_data.id
    }
  ]

  services = [
    {
      ports = [
        {
          port     = 8080
          handlers = ["http"]
        },
        {
          port     = 9000  # Metrics endpoint
          handlers = ["http"]
        }
      ]
      protocol      = "tcp"
      internal_port = 8080
    }
  ]

  checks = [
    {
      name         = "analytics-health"
      type         = "http"
      interval     = "30s"
      timeout      = "15s"
      path         = "/health"
      protocol     = "http"
      port         = 8080
    },
    {
      name         = "analytics-ready"
      type         = "http"
      interval     = "60s"
      timeout      = "30s"
      path         = "/ready"
      protocol     = "http"
      port         = 8080
    }
  ]
}

resource "fly_volume" "analytics_data" {
  name   = "analytics-data"
  app    = fly_app.analytics_engine.name
  region = var.primary_region
  size   = 50  # GB for analytics data
}

# =============================================================================
# Log Aggregation and Analysis
# =============================================================================

resource "fly_app" "loki" {
  name = "prismatic-loki"
  org  = "prismatic-platform"
}

resource "fly_machine" "loki" {
  app    = fly_app.loki.name
  region = var.primary_region
  name   = "loki"

  image = "grafana/loki:2.9.0"

  vm {
    memory   = "2048"
    cpus     = 2
    cpu_kind = "shared"
  }

  env = {
    LOKI_RETENTION_PERIOD = "30d"
    LOKI_COMPACTOR_ENABLED = "true"
  }

  volumes = [
    {
      mount = "/loki"
      source = fly_volume.loki_data.id
    }
  ]

  services = [
    {
      ports = [
        {
          port     = 3100
          handlers = ["http"]
        }
      ]
      protocol      = "tcp"
      internal_port = 3100
    }
  ]

  files = [
    {
      guest_path = "/etc/loki/config.yml"
      raw_value = file("${path.module}/config/loki.yml")
    }
  ]

  checks = [
    {
      name         = "loki-health"
      type         = "http"
      interval     = "30s"
      timeout      = "10s"
      path         = "/ready"
      protocol     = "http"
      port         = 3100
    }
  ]
}

resource "fly_volume" "loki_data" {
  name   = "loki-data"
  app    = fly_app.loki.name
  region = var.primary_region
  size   = 30
}

# Promtail for log collection
resource "fly_app" "promtail" {
  name = "prismatic-promtail"
  org  = "prismatic-platform"
}

resource "fly_machine" "promtail" {
  app    = fly_app.promtail.name
  region = var.primary_region
  name   = "promtail"

  image = "grafana/promtail:2.9.0"

  vm {
    memory   = "512"
    cpus     = 1
    cpu_kind = "shared"
  }

  env = {
    LOKI_URL = "http://${fly_app.loki.name}.internal:3100/loki/api/v1/push"
  }

  files = [
    {
      guest_path = "/etc/promtail/config.yml"
      raw_value = templatefile("${path.module}/config/promtail.yml", {
        loki_url = "http://${fly_app.loki.name}.internal:3100/loki/api/v1/push"
        environment = var.environment
      })
    }
  ]

  services = [
    {
      ports = [
        {
          port     = 9080
          handlers = ["http"]
        }
      ]
      protocol      = "tcp"
      internal_port = 9080
    }
  ]
}

# =============================================================================
# Business Intelligence Dashboard
# =============================================================================

resource "fly_app" "bi_dashboard" {
  name = "prismatic-bi-dashboard"
  org  = "prismatic-platform"
}

resource "fly_machine" "bi_dashboard" {
  app    = fly_app.bi_dashboard.name
  region = var.primary_region
  name   = "bi-dashboard"

  image = "registry.fly.io/prismatic-bi-dashboard:latest"

  vm {
    memory   = "1024"
    cpus     = 1
    cpu_kind = "shared"
  }

  env = {
    # BI Configuration
    BI_MODE                     = "production"
    REFRESH_INTERVAL            = "300"   # 5 minutes

    # Data sources
    ANALYTICS_API_URL           = "http://${fly_app.analytics_engine.name}.internal:8080"
    PROMETHEUS_URL              = "http://${fly_app.prometheus.name}.internal:9090"
    GRAFANA_API_URL            = "http://${fly_app.grafana.name}.internal:3000/api"

    # Business metrics
    ENABLE_REVENUE_TRACKING     = "true"
    ENABLE_USER_ANALYTICS       = "true"
    ENABLE_PERFORMANCE_KPIS     = "true"
    ENABLE_COST_ANALYSIS        = "true"

    # Real-time features
    ENABLE_REAL_TIME_UPDATES    = "true"
    WEBSOCKET_ENABLED          = "true"
    UPDATE_FREQUENCY           = "30"     # seconds

    # Security
    ENABLE_RBAC                = "true"
    SESSION_TIMEOUT            = "3600"   # 1 hour
    REQUIRE_MFA                = "false"

    # Export capabilities
    ENABLE_PDF_EXPORT          = "true"
    ENABLE_EXCEL_EXPORT        = "true"
    ENABLE_API_ACCESS          = "true"
  }

  services = [
    {
      ports = [
        {
          port     = 8080
          handlers = ["http"]
        },
        {
          port     = 443
          handlers = ["tls", "http"]
        }
      ]
      protocol      = "tcp"
      internal_port = 8080
    }
  ]

  checks = [
    {
      name         = "bi-dashboard-health"
      type         = "http"
      interval     = "30s"
      timeout      = "10s"
      path         = "/health"
      protocol     = "http"
      port         = 8080
    }
  ]
}

# =============================================================================
# Synthetic Monitoring
# =============================================================================

resource "fly_app" "synthetic_monitoring" {
  name = "prismatic-synthetic-monitoring"
  org  = "prismatic-platform"
}

resource "fly_machine" "synthetic_monitoring" {
  app    = fly_app.synthetic_monitoring.name
  region = var.primary_region
  name   = "synthetic-monitoring"

  image = "registry.fly.io/prismatic-synthetic-monitoring:latest"

  vm {
    memory   = "1024"
    cpus     = 1
    cpu_kind = "shared"
  }

  env = {
    # Synthetic testing configuration
    CHECK_INTERVAL             = "60"     # seconds
    CHECK_TIMEOUT              = "30"     # seconds
    PARALLEL_CHECKS            = "10"

    # Test scenarios
    ENABLE_UPTIME_CHECKS       = "true"
    ENABLE_PERFORMANCE_TESTS   = "true"
    ENABLE_API_TESTS           = "true"
    ENABLE_USER_JOURNEY_TESTS  = "true"

    # Test endpoints
    TEST_ENDPOINTS             = jsonencode([
      {
        name = "main-app"
        url = "https://prismatic-prod.fly.dev"
        checks = ["uptime", "performance", "ssl"]
      },
      {
        name = "api-gateway"
        url = "https://prismatic-api-prod.fly.dev"
        checks = ["uptime", "performance", "api"]
      },
      {
        name = "health-endpoint"
        url = "https://prismatic-prod.fly.dev/health/deep"
        checks = ["uptime", "response-time"]
      }
    ])

    # Performance thresholds
    RESPONSE_TIME_THRESHOLD    = "250"    # ms
    UPTIME_THRESHOLD          = "99.9"   # %
    ERROR_RATE_THRESHOLD      = "1.0"    # %

    # Alerting
    ENABLE_ALERTING           = "true"
    ALERT_ON_FAILURE          = "true"
    ALERT_ON_DEGRADATION      = "true"
    ALERT_ESCALATION_TIME     = "300"    # 5 minutes

    # Reporting
    PROMETHEUS_METRICS_PORT   = "9090"
    ENABLE_DETAILED_LOGS      = "true"
    LOG_LEVEL                 = "info"
  }

  services = [
    {
      ports = [
        {
          port     = 8080
          handlers = ["http"]
        },
        {
          port     = 9090  # Metrics
          handlers = ["http"]
        }
      ]
      protocol      = "tcp"
      internal_port = 8080
    }
  ]

  checks = [
    {
      name         = "synthetic-health"
      type         = "http"
      interval     = "60s"
      timeout      = "15s"
      path         = "/health"
      protocol     = "http"
      port         = 8080
    }
  ]
}

# =============================================================================
# Advanced Alerting Rules
# =============================================================================

# High-level service health alerts
resource "datadog_monitor" "service_health_critical" {
  name    = "Critical Service Health - Prismatic Platform"
  type    = "service check"
  message = <<-EOF
    CRITICAL: Service health check failing

    @channel-alerts @pagerduty-critical

    Runbook: https://docs.prismatic-platform.com/runbooks/service-health
    Dashboard: https://${fly_app.grafana.name}.fly.dev/d/overview
  EOF

  query = "\"http.can_connect\".over(\"url:https://prismatic-prod.fly.dev/health/live\").by(\"*\").last(3).count_by_status()"

  monitor_thresholds {
    critical = 3
  }

  notify_audit = true
  timeout_h    = 0
  include_tags = true
  require_full_window = false

  tags = ["service:prismatic", "env:${var.environment}", "severity:critical"]
}

# Performance regression alerts
resource "datadog_monitor" "performance_regression" {
  name    = "Performance Regression - Response Time"
  type    = "metric alert"
  message = <<-EOF
    PERFORMANCE REGRESSION: Response time significantly increased

    Current: {{value}}ms
    Baseline: {{threshold}}ms

    @channel-performance @slack-alerts

    Dashboard: https://${fly_app.grafana.name}.fly.dev/d/performance
  EOF

  query = "avg(last_10m):avg:prismatic.response_time{env:${var.environment}} > ${var.performance_thresholds.response_time_critical_ms}"

  monitor_thresholds {
    warning  = var.performance_thresholds.response_time_warning_ms
    critical = var.performance_thresholds.response_time_critical_ms
  }

  tags = ["service:prismatic", "env:${var.environment}", "type:performance"]
}

# Business metrics alerts
resource "datadog_monitor" "business_metrics_anomaly" {
  name    = "Business Metrics Anomaly"
  type    = "metric alert"
  message = <<-EOF
    BUSINESS ANOMALY: Unusual pattern detected in business metrics

    @channel-business @slack-business-alerts

    Analytics Dashboard: https://${fly_app.bi_dashboard.name}.fly.dev
  EOF

  query = "avg(last_30m):anomalies(avg:prismatic.business.revenue_per_hour{*}, 'agile', 3, direction='both', alert_window='last_30m', interval=300, count_default_zero='true') >= 1"

  monitor_thresholds {
    critical          = 1
    critical_recovery = 0
  }

  tags = ["service:prismatic", "env:${var.environment}", "type:business"]
}

# =============================================================================
# Outputs
# =============================================================================

output "monitoring_urls" {
  description = "Monitoring service URLs"
  value = {
    prometheus    = "https://${fly_app.prometheus.name}.fly.dev"
    grafana      = "https://${fly_app.grafana.name}.fly.dev"
    alertmanager = "https://${fly_app.alertmanager.name}.fly.dev"
    analytics    = "https://${fly_app.analytics_engine.name}.fly.dev"
    bi_dashboard = "https://${fly_app.bi_dashboard.name}.fly.dev"
    loki        = "https://${fly_app.loki.name}.fly.dev"
  }
}

output "monitoring_credentials" {
  description = "Monitoring service credentials"
  value = {
    grafana_admin_password = var.grafana_admin_password
    prometheus_url        = "http://${fly_app.prometheus.name}.internal:9090"
    loki_url             = "http://${fly_app.loki.name}.internal:3100"
  }
  sensitive = true
}

output "monitoring_health_status" {
  description = "Monitoring infrastructure health endpoints"
  value = {
    prometheus = "https://${fly_app.prometheus.name}.fly.dev/-/healthy"
    grafana    = "https://${fly_app.grafana.name}.fly.dev/api/health"
    alertmanager = "https://${fly_app.alertmanager.name}.fly.dev/-/healthy"
    loki       = "https://${fly_app.loki.name}.fly.dev/ready"
  }
}