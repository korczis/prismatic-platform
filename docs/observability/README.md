# Observability System - Prismatic Platform v0.3.0-rc.1

## Overview

The Prismatic Platform observability system provides comprehensive monitoring, alerting, and
performance analytics for production environments. This system implements Block B requirements from
the v0.3.0-rc.1 alignment summary.

## Features

### 🔍 Real-time Monitoring

- **Latency Tracking**: Response time monitoring with percentile analysis (P50, P95, P99)
- **Throughput Monitoring**: Request rate tracking and capacity analysis
- **Error Rate Monitoring**: Error detection and categorization
- **Circuit Breaker Monitoring**: Fault isolation and recovery tracking

### 🚨 Intelligent Alerting

- **Configurable Thresholds**: Custom alert rules with flexible conditions
- **Multiple Severity Levels**: Info, Warning, Critical alert classifications
- **Rate Limiting**: Prevents alert spam with configurable windows
- **Alert Lifecycle**: Active → Acknowledged → Resolved workflow

### 📊 Interactive Dashboards

- **Real-time Charts**: Chart.js integration with live data updates
- **Time Range Selection**: 5m, 1h, 24h time windows
- **Responsive Design**: Mobile-friendly Flowbite UI components
- **Dark Mode Support**: Automatic theme adaptation

### 🔗 API Integration

- **Prometheus Export**: Standard metrics format for external monitoring
- **REST API**: Full CRUD operations for alerts and metrics
- **OpenAPI Documentation**: Complete API specifications
- **Health Endpoints**: Load balancer and deployment readiness checks

## Quick Start

### Accessing the Dashboard

Navigate to `/observability` in your browser to access the main observability dashboard.

### API Endpoints

```bash
# Get all metrics
curl -H "Authorization: Bearer $API_TOKEN" \
  http://localhost:4000/api/observability/metrics

# Get system health
curl http://localhost:4000/api/observability/health

# Export Prometheus metrics
curl http://localhost:4000/api/observability/metrics/export
```

### Creating Alert Rules

```bash
curl -X POST \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $API_TOKEN" \
  -d '{
    "alert_rule": {
      "name": "High Latency Alert",
      "description": "Alert when average latency exceeds 2 seconds",
      "metric_name": "average_latency",
      "threshold": 2000,
      "operator": "gt",
      "severity": "warning",
      "enabled": true
    }
  }' \
  http://localhost:4000/api/observability/alerts
```

## Architecture

### Components

1. **Telemetry Events** (`PrismaticWeb.Telemetry.Observability`)
  - Event emission for all observability metrics
  - Structured metadata for correlation
1. **Metrics Collector** (`PrismaticWeb.Metrics.Collector`)
  - Real-time metric aggregation
  - Time-series data storage
  - Performance calculations
1. **Alert Engine** (`PrismaticWeb.Alerts.Engine`)
  - Threshold monitoring
  - Alert lifecycle management
  - Notification delivery
1. **Dashboard UI** (`PrismaticWeb.ObservabilityLive`)
  - Real-time visualization
  - Interactive controls
  - Alert management interface

### Data Flow

```mermaid
graph TD
    A[Application Events] --> B[Telemetry Events]
    B --> C[Metrics Collector]
    C --> D[Alert Engine]
    C --> E[Dashboard UI]
    D --> F[Notifications]
    D --> E
    E --> G[User Actions]
    G --> D
```

## Metrics Reference

### Latency Metrics

- `average_latency` - Average response time in milliseconds
- `latency_p50` - 50th percentile latency
- `latency_p95` - 95th percentile latency
- `latency_p99` - 99th percentile latency

### Throughput Metrics

- `requests_per_second` - Current request rate
- `total_requests` - Total requests in time window

### Error Metrics

- `error_rate` - Error rate as percentage
- `total_errors` - Total errors in time window
- `error_breakdown` - Errors grouped by type

### Circuit Breaker Metrics

- `circuit_breakers_healthy` - Number of healthy circuit breakers
- `circuit_breakers_total` - Total number of circuit breakers
- `circuit_breaker_state` - Individual breaker states

## Alert Rules

### Operators

- `gt` - Greater than
- `gte` - Greater than or equal to
- `lt` - Less than
- `lte` - Less than or equal to
- `eq` - Equal to
- `neq` - Not equal to

### Severity Levels

- `info` - Informational alerts
- `warning` - Warning alerts requiring attention
- `critical` - Critical alerts requiring immediate action

### Default Alert Rules

The system comes with pre-configured alert rules:

1. **High Latency** - Triggers when average latency > 2000ms
1. **High Error Rate** - Triggers when error rate > 5%
1. **Low Throughput** - Triggers when throughput < 1 req/s
1. **Circuit Breaker Open** - Triggers when any circuit breaker opens

## Integration

### With Security System (Block A)

- All alert actions are audit logged
- RBAC controls access to observability features
- Security events can trigger observability alerts

### With CI/CD System (Block C)

- Health endpoints used for deployment readiness
- Performance metrics influence deployment decisions
- Rollback triggers can be based on observability alerts

### With Documentation Health (Block D)

- Documentation validation metrics included
- Link health contributes to overall system health

### With Agent Modality (Block E)

- Agent performance metrics tracked
- Modality switching events monitored
- Trait store operations measured

## Configuration

### Environment Variables

```bash
# Alert configuration
OBSERVABILITY_ALERT_CHECK_INTERVAL=5000  # milliseconds
OBSERVABILITY_RATE_LIMIT_WINDOW=300000   # 5 minutes
OBSERVABILITY_MAX_ALERTS_PER_WINDOW=10

# Metrics retention
OBSERVABILITY_RETENTION_PERIOD=3600      # 1 hour

# Dashboard updates
OBSERVABILITY_UPDATE_INTERVAL=1000       # 1 second
```

### Telemetry Configuration

The observability system automatically attaches to Phoenix telemetry events. Custom events can be
emitted using:

```elixir
alias PrismaticWeb.Telemetry.Observability

# Emit custom latency measurement
Observability.emit_latency_measurement("custom_operation", 150, %{
  user_id: user.id,
  endpoint: "/api/custom"
})

# Emit custom alert
Observability.emit_alert_triggered("alert_123", :critical, %{
  component: "database",
  threshold_violated: "connection_pool_exhausted"
})
```

## Troubleshooting

### Common Issues

1. **Dashboard Not Updating**
  - Check WebSocket connection
  - Verify PubSub is running
  - Check browser console for JavaScript errors
1. **Metrics Not Collecting**
  - Verify Metrics.Collector is running
  - Check telemetry event attachments
  - Review application logs for errors
1. **Alerts Not Triggering**
  - Verify Alert.Engine is running
  - Check alert rule configuration
  - Confirm threshold values are correct
1. **Charts Not Rendering**
  - Verify Chart.js is loaded
  - Check ObservabilityChart hook registration
  - Review browser console for errors

### Health Checks

```bash
# Check component health
curl http://localhost:4000/api/observability/health

# Check metrics collection
curl http://localhost:4000/api/observability/metrics

# Verify Prometheus export
curl http://localhost:4000/api/observability/metrics/export
```

## Performance Considerations

### Metrics Collection

- Metrics are stored in memory with configurable retention
- Time-series data is automatically pruned
- Aggregations are calculated on-demand

### Real-time Updates

- Dashboard updates every 1 second
- PubSub used for efficient broadcasting
- Chart updates use minimal animation for performance

### Alert Processing

- Alert checks run every 5 seconds
- Rate limiting prevents notification spam
- Threshold violations are processed asynchronously

## Security

### Authentication

- All API endpoints require authentication
- Dashboard requires user login
- RBAC controls feature access

### Data Protection

- Metrics contain no sensitive user data
- Alert metadata is sanitized
- Audit logging for all alert actions

### Rate Limiting

- API endpoints have rate limiting
- Alert notifications are rate limited
- Dashboard updates are throttled

## Monitoring the Monitor

The observability system monitors itself:

- Collector performance metrics
- Alert engine health checks
- Dashboard access analytics
- API endpoint usage tracking

This ensures the monitoring system remains reliable and performant.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
