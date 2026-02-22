# Alert Configuration and Management

## Overview

The Prismatic Platform alerting system provides intelligent, configurable monitoring with automated threshold detection and notification delivery. This system is designed to provide proactive alerting with minimal false positives.

## Alert Rules

### Rule Configuration

Alert rules define the conditions that trigger alerts. Each rule consists of:

- **Metric Name**: The metric to monitor (e.g., `average_latency`, `error_rate`)
- **Threshold**: The value that triggers the alert
- **Operator**: How to compare the metric value to the threshold
- **Severity**: The importance level of the alert
- **Enabled State**: Whether the rule is active

### Supported Operators

| Operator | Description | Example |
|----------|-------------|---------|
| `gt` | Greater than | `latency > 2000ms` |
| `gte` | Greater than or equal | `error_rate >= 5%` |
| `lt` | Less than | `throughput < 10 req/s` |
| `lte` | Less than or equal | `memory_usage <= 90%` |
| `eq` | Equal to | `circuit_breaker_state == open` |
| `neq` | Not equal to | `health_status != healthy` |

### Severity Levels

| Level | Description | Response Time | Notification |
|-------|-------------|---------------|--------------|
| `info` | Informational | No urgency | Dashboard only |
| `warning` | Attention needed | < 15 minutes | Dashboard + Email |
| `critical` | Immediate action | < 5 minutes | All channels |

## Default Alert Rules

The system includes pre-configured alert rules:

### High Latency Alert
```json
{
  "name": "High Latency",
  "description": "Average response time is too high",
  "metric_name": "average_latency",
  "threshold": 2000,
  "operator": "gt",
  "severity": "warning",
  "enabled": true
}
```

### High Error Rate Alert
```json
{
  "name": "High Error Rate",
  "description": "Error rate is above acceptable threshold",
  "metric_name": "error_rate",
  "threshold": 5.0,
  "operator": "gt",
  "severity": "critical",
  "enabled": true
}
```

### Low Throughput Alert
```json
{
  "name": "Low Throughput",
  "description": "Request throughput is below expected levels",
  "metric_name": "throughput",
  "threshold": 1.0,
  "operator": "lt",
  "severity": "warning",
  "enabled": true
}
```

### Circuit Breaker Open Alert
```json
{
  "name": "Circuit Breaker Open",
  "description": "A circuit breaker has opened due to failures",
  "metric_name": "circuit_breaker_open",
  "threshold": 0,
  "operator": "gt",
  "severity": "critical",
  "enabled": true
}
```

## Alert Lifecycle

### States

1. **Active** - Alert has been triggered and requires attention
2. **Acknowledged** - Alert has been seen by an operator
3. **Resolved** - Alert condition has been addressed

### Workflow

```mermaid
graph TD
    A[Threshold Violated] --> B[Alert Triggered]
    B --> C[Active State]
    C --> D[Operator Acknowledges]
    D --> E[Acknowledged State]
    E --> F[Issue Resolved]
    F --> G[Resolved State]
    C --> F
```

### Automatic Resolution

Some alerts can be automatically resolved when:
- Metric returns to normal range for sustained period
- Circuit breaker closes
- System health improves

## Rate Limiting

### Purpose

Rate limiting prevents alert spam and notification fatigue:

- **Window**: 5 minutes (configurable)
- **Max Alerts**: 10 per rule per window (configurable)
- **Behavior**: Additional violations are logged but don't trigger notifications

### Configuration

```elixir
# In application configuration
config :prismatic_web, :alerts,
  rate_limit_window: 300_000,  # 5 minutes in milliseconds
  max_alerts_per_window: 10
```

## Notification Channels

### Supported Channels

1. **PubSub** - Real-time dashboard updates
2. **Webhook** - HTTP POST to external systems
3. **Email** - SMTP notifications (planned)
4. **Slack** - Slack integration (planned)

### Webhook Configuration

```elixir
# Webhook notification example
%{
  type: :webhook,
  url: "https://hooks.slack.com/services/...",
  headers: %{"Content-Type" => "application/json"},
  template: :slack
}
```

### Webhook Payload

```json
{
  "alert_id": "abc123def456",
  "title": "High Latency Alert",
  "description": "Average latency exceeded 2000ms threshold",
  "severity": "warning",
  "metric_name": "average_latency",
  "threshold": 2000,
  "actual_value": 2500,
  "triggered_at": "2025-10-07T17:00:00Z",
  "metadata": {
    "component": "api_gateway",
    "endpoint": "/api/agents"
  }
}
```

## API Reference

### Create Alert Rule

```bash
curl -X POST \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $API_TOKEN" \
  -d '{
    "alert_rule": {
      "name": "Custom Alert",
      "description": "Custom threshold monitoring",
      "metric_name": "custom_metric",
      "threshold": 100,
      "operator": "gt",
      "severity": "warning",
      "enabled": true
    }
  }' \
  http://localhost:4000/api/observability/alerts
```

### List Active Alerts

```bash
curl -H "Authorization: Bearer $API_TOKEN" \
  http://localhost:4000/api/observability/alerts
```

### Acknowledge Alert

```bash
curl -X POST \
  -H "Authorization: Bearer $API_TOKEN" \
  http://localhost:4000/api/observability/alerts/{alert_id}/acknowledge
```

## Dashboard Integration

### Real-time Updates

The observability dashboard shows active alerts with:

- **Alert Count**: Number of active alerts
- **Severity Indicators**: Color-coded severity levels
- **Quick Actions**: Acknowledge and resolve buttons
- **Alert Details**: Expandable alert information

### Alert Cards

Each alert displays:
- Alert title and description
- Severity level with color coding
- Triggered timestamp
- Metric information (threshold vs actual)
- Action buttons (acknowledge, resolve)

## Custom Metrics and Alerts

### Creating Custom Metrics

```elixir
# Emit custom metric
PrismaticWeb.Telemetry.Observability.emit_latency_measurement(
  "custom_operation",
  duration_ms,
  %{component: "my_service", user_id: user.id}
)

# Record in collector
PrismaticWeb.Metrics.Collector.record_latency(
  "custom_operation",
  duration_ms,
  %{component: "my_service"}
)
```

### Creating Custom Alert Rules

```elixir
# Via API
rule_params = %{
  name: "Custom Service Latency",
  description: "Monitor custom service response time",
  metric_name: "custom_operation",
  threshold: 1000,
  operator: :gt,
  severity: :warning,
  enabled: true
}

{:ok, rule} = PrismaticWeb.Alerts.Engine.create_alert_rule(rule_params)
```

## Best Practices

### Rule Design

1. **Meaningful Names**: Use descriptive names that indicate the problem
2. **Appropriate Thresholds**: Set thresholds based on SLA requirements
3. **Correct Severity**: Match severity to business impact
4. **Clear Descriptions**: Include actionable information

### Threshold Selection

- **Latency**: Based on user experience requirements
- **Error Rate**: Based on reliability targets
- **Throughput**: Based on capacity planning
- **Resource Usage**: Based on system limits

### Alert Fatigue Prevention

1. **Rate Limiting**: Use built-in rate limiting
2. **Threshold Tuning**: Adjust thresholds to reduce noise
3. **Severity Levels**: Use appropriate severity levels
4. **Acknowledgment**: Acknowledge alerts promptly

## Troubleshooting

### Alerts Not Triggering

1. **Check Rule Status**
   ```bash
   curl http://localhost:4000/api/observability/alerts
   ```

2. **Verify Metric Collection**
   ```bash
   curl http://localhost:4000/api/observability/metrics
   ```

3. **Check Alert Engine Status**
   ```bash
   curl http://localhost:4000/api/observability/health
   ```

### False Positives

1. **Adjust Thresholds**: Increase threshold values
2. **Change Operators**: Use different comparison operators
3. **Add Conditions**: Include additional metadata filters
4. **Disable Temporarily**: Disable rule while investigating

### Missing Notifications

1. **Check Notification Channels**: Verify webhook URLs
2. **Review Rate Limits**: Check if rate limiting is active
3. **Verify Network**: Ensure external services are reachable
4. **Check Logs**: Review application logs for errors

### Performance Impact

1. **Monitor Collector**: Check metrics collector performance
2. **Adjust Intervals**: Reduce check frequency if needed
3. **Optimize Rules**: Remove unnecessary alert rules
4. **Scale Resources**: Increase system resources if needed

## Integration Examples

### Slack Integration

```elixir
# Slack webhook configuration
webhook_config = %{
  type: :webhook,
  url: "${SLACK_WEBHOOK_URL}",
  template: :slack,
  channel: "#alerts"
}
```

### PagerDuty Integration

```elixir
# PagerDuty webhook configuration
pagerduty_config = %{
  type: :webhook,
  url: "https://events.pagerduty.com/v2/enqueue",
  template: :pagerduty,
  routing_key: "your-routing-key"
}
```

### Custom Webhook Handler

```elixir
defmodule MyApp.AlertHandler do
  def handle_webhook(alert_data) do
    case alert_data.severity do
      :critical -> send_to_pagerduty(alert_data)
      :warning -> send_to_slack(alert_data)
      :info -> log_alert(alert_data)
    end
  end
end
```

## Monitoring the Alerting System

The alerting system monitors itself:

- **Alert Engine Health**: Monitored via health checks
- **Notification Delivery**: Success/failure tracking
- **Rule Performance**: Execution time monitoring
- **Rate Limit Status**: Rate limiting effectiveness

This ensures the alerting system remains reliable and responsive.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
