# CLAUDE.md - Prismatic Telemetry

## Overview

`prismatic_telemetry` provides enterprise-grade unified telemetry, metrics, and observability for the Prismatic Platform with advanced monitoring, anomaly detection, and automated remediation capabilities.

## Purpose

- **Comprehensive Metrics Collection** - Counters, gauges, histograms, summaries across all 115 umbrella apps
- **Enterprise Monitoring** - Real-time health monitoring with SLA enforcement
- **Enhanced Alerting** - Intelligent alert correlation, escalation, and auto-remediation
- **Performance Analytics** - Anomaly detection and predictive failure analysis
- **Prometheus Integration** - Export metrics for Grafana dashboards and external monitoring
- **LiveDashboard Integration** - Native Phoenix LiveDashboard pages
- **Distributed Tracing** - Request tracing across services
- **Automated Recovery** - Self-healing capabilities for common issues

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticTelemetry` | Main API and structured logging |
| `PrismaticTelemetry.Metrics` | Comprehensive metrics definitions (455+ metrics) |
| `PrismaticTelemetry.EnterpriseMonitoring` | Enterprise-grade health monitoring and alerting |
| `PrismaticTelemetry.EnhancedAlerting` | Intelligent alerting with correlation and remediation |
| `PrismaticTelemetry.PrometheusReporter` | Prometheus metrics export |
| `PrismaticTelemetry.LiveDashboardPage` | LiveDashboard integration |
| `PrismaticTelemetry.AnomalyDetector` | Statistical anomaly detection |
| `PrismaticTelemetry.AlertManager` | Alert lifecycle management |
| `PrismaticTelemetry.PerformancePredictor` | Predictive performance analysis |

## Enhanced Features

### Enterprise Monitoring

- **Real-time Health Checks** - Parallel health checks across all components with 15-second timeout protection
- **SLA Violation Detection** - Automatic detection of page load times > 250ms, server render > 100ms
- **Component Status Tracking** - Critical vs non-critical component differentiation
- **Automated Escalation** - Progressive escalation based on alert age and severity

### Enhanced Alerting System

- **Alert Correlation** - Groups related alerts to prevent alert fatigue
- **Multi-Channel Delivery** - Console, structured logs, extensible to Slack/webhooks
- **Auto-Remediation** - Self-healing for common issues (connection restarts, GC triggers)
- **Maintenance Mode** - Smart alert suppression during planned maintenance

### Prometheus Integration

- **455+ Metrics** - Comprehensive platform metrics with performance-optimized buckets
- **Conditional Loading** - Graceful degradation when TelemetryMetricsPrometheus unavailable
- **Auto-Export** - Metrics endpoint at `http://localhost:9568/metrics`
- **Memory Efficiency** - Optimized for high-cardinality metrics

### Anomaly Detection

- **Statistical Analysis** - Z-score based outlier detection with configurable sensitivity
- **Trend Analysis** - Linear regression for trend change detection
- **Variance Tracking** - Instability detection through variance analysis
- **Baseline Learning** - Adaptive baselines with 1000-point learning windows

## Usage

### Basic Structured Logging

```elixir
# Structured logging with metadata
PrismaticTelemetry.info("Operation completed", %{
  operation: "storage.write",
  adapter: "ets",
  duration_ms: 45,
  record_count: 1_000
})

# Performance measurement
result = PrismaticTelemetry.measure([:api, :request], %{path: "/health"}, fn ->
  {:ok, "healthy"}
end)

# Error tracking with context
PrismaticTelemetry.track_error(:storage_error, exception, %{
  adapter: :ets,
  operation: :write,
  context: "batch_insert"
})
```

### Enterprise Monitoring

```elixir
# Get comprehensive health status
health_status = PrismaticTelemetry.EnterpriseMonitoring.get_health_status()
# => %{overall: :healthy, components: %{...}, alerts: [...], uptime_percentage: 99.5}

# Get performance dashboard data
performance = PrismaticTelemetry.EnterpriseMonitoring.get_performance_dashboard()

# Register custom health check component
PrismaticTelemetry.EnterpriseMonitoring.register_component(
  :custom_service,
  MyService.HealthCheck,
  critical: true,
  timeout: 5_000
)
```

### Enhanced Alerting

```elixir
# Register custom alert channel
PrismaticTelemetry.EnhancedAlerting.register_channel(
  :slack,
  MySlackChannel,
  webhook_url: "https://hooks.slack.com/..."
)

# Configure alert routing
PrismaticTelemetry.EnhancedAlerting.configure_routing(%{
  critical: [:console, :slack],
  quality_violation: [:console, :slack]
})

# Start maintenance mode
PrismaticTelemetry.EnhancedAlerting.start_maintenance(
  60 * 60 * 1000,  # 1 hour
  "Database maintenance window"
)
```

### Prometheus Metrics

```elixir
# Get Prometheus endpoint URL
url = PrismaticTelemetry.PrometheusReporter.metrics_url()
# => "http://localhost:9568/metrics"

# Force metrics export
PrismaticTelemetry.PrometheusReporter.force_export()

# Get registry statistics
stats = PrismaticTelemetry.PrometheusReporter.registry_stats()
```

## Standard Events

| Event | Measurements | Metadata |
|-------|-------------|----------|
| `[:prismatic, :request, :start]` | `system_time` | `path`, `method` |
| `[:prismatic, :request, :stop]` | `duration` | `path`, `status` |
| `[:prismatic, :query, :stop]` | `duration`, `rows` | `source` |
| `[:prismatic, :cache, :hit]` | - | `key` |

## Dependencies

- `telemetry` - Core telemetry library
- `telemetry_metrics` - Metrics definitions
- `telemetry_poller` - Periodic measurements

## Testing

```bash
cd apps/prismatic_telemetry
mix test
```

## Configuration

### Production Configuration

```elixir
config :prismatic_telemetry,
  # Prometheus reporter settings
  prometheus_port: 9568,
  prometheus_path: "/metrics",

  # Enterprise monitoring settings
  health_check_timeout: 5_000,
  monitoring_interval: 10_000,
  anomaly_detection_interval: 60_000,

  # Enhanced alerting settings
  escalation_intervals: %{
    low: 30 * 60_000,      # 30 minutes
    medium: 15 * 60_000,   # 15 minutes
    high: 5 * 60_000,      # 5 minutes
    critical: 2 * 60_000   # 2 minutes
  },

  # SLA thresholds (NO MERCY enforcement)
  sla_thresholds: %{
    page_load_time_ms: 250,
    server_render_time_ms: 100,
    liveview_mount_time_ms: 150,
    liveview_event_time_ms: 50,
    api_response_time_ms: 100,
    database_query_time_ms: 50,
    osint_tool_time_ms: 30_000
  },

  # Anomaly detection settings
  anomaly_sensitivity: 0.7,
  variance_threshold: 2.5,
  learning_window: 1000,

  # Telemetry poller settings
  poll_interval: 10_000
```

### Alert Channel Configuration

```elixir
# Custom alert channels can be registered at runtime
PrismaticTelemetry.EnhancedAlerting.register_channel(:email, EmailChannel, [
  smtp_server: "smtp.company.com",
  from: "alerts@company.com",
  to: ["ops@company.com", "devs@company.com"]
])

PrismaticTelemetry.EnhancedAlerting.register_channel(:webhook, WebhookChannel, [
  url: "https://company.com/webhooks/alerts",
  headers: [{"Authorization", "Bearer token"}]
])
```

### LiveDashboard Integration

```elixir
# In your router.ex
import Phoenix.LiveDashboard.Router

scope "/" do
  pipe_through [:fetch_session, :protect_from_forgery]

  live_dashboard "/dashboard",
    metrics: PrismaticTelemetry.Metrics,
    additional_pages: [
      prismatic: PrismaticTelemetry.LiveDashboardPage
    ]
end
```

### Prometheus + Grafana Setup

1. **Metrics Endpoint**: `http://localhost:9568/metrics`
2. **Grafana Dashboard**: Import platform-specific dashboard configurations
3. **Alert Rules**: Configure Prometheus AlertManager rules for SLA violations
4. **Retention**: Configure appropriate retention periods for high-cardinality metrics

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
