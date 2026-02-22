# Metrics Collection and Analysis

## Overview

The Prismatic Platform metrics system provides comprehensive performance monitoring and analysis
capabilities. This document covers metric collection, aggregation, and analysis features.

## Metric Types

### Latency Metrics

**Purpose**: Track response times across all system components

**Key Metrics**:

- `average_latency` - Mean response time in milliseconds
- `latency_p50` - 50th percentile (median) response time
- `latency_p95` - 95th percentile response time
- `latency_p99` - 99th percentile response time

**Collection Points**:

- HTTP request/response cycles
- Database query execution
- External API calls
- LLM provider interactions
- Agent task execution

**Example Usage**:

```elixir
alias PrismaticWeb.Telemetry.Observability

# Emit latency measurement
Observability.emit_latency_measurement("api_request", 150, %{
  endpoint: "/api/agents",
  method: "GET",
  user_id: user.id
})
```

### Throughput Metrics

**Purpose**: Monitor system capacity and load

**Key Metrics**:

- `requests_per_second` - Current request rate
- `total_requests` - Total requests in time window
- `peak_throughput` - Maximum observed throughput
- `throughput_trend` - Throughput change over time

**Collection Points**:

- HTTP endpoint access
- API calls
- Background job processing
- Agent task completion
- Database operations

**Example Usage**:

```elixir
# Emit throughput measurement
Observability.emit_throughput_measurement("http_requests", 1, %{
  endpoint: "/api/observability/metrics",
  status_code: 200
})
```

### Error Metrics

**Purpose**: Track system reliability and failure patterns

**Key Metrics**:

- `error_rate` - Error rate as percentage
- `total_errors` - Total errors in time window
- `error_breakdown` - Errors categorized by type
- `mean_time_to_recovery` - Average recovery time

**Error Categories**:

- `http_4xx` - Client errors (400-499)
- `http_5xx` - Server errors (500-599)
- `database_error` - Database connection/query errors
- `external_api_error` - Third-party service errors
- `validation_error` - Input validation failures

**Example Usage**:

```elixir
# Emit error measurement
Observability.emit_error_rate_measurement("api_calls", 5, 100, %{
  error_types: ["http_500", "database_timeout"],
  component: "user_service"
})
```

### Circuit Breaker Metrics

**Purpose**: Monitor fault isolation and system resilience

**Key Metrics**:

- `circuit_breakers_healthy` - Number of healthy breakers
- `circuit_breakers_total` - Total number of breakers
- `circuit_breaker_state` - Individual breaker states
- `circuit_breaker_trips` - Number of breaker activations

**States**:

- `closed` - Normal operation, requests pass through
- `open` - Breaker activated, requests fail fast
- `half_open` - Testing recovery, limited requests allowed

**Example Usage**:

```elixir
# Update circuit breaker state
PrismaticWeb.Metrics.Collector.update_circuit_breaker(
  "external_api_breaker", 
  "open", 
  %{reason: "high_error_rate", threshold_exceeded: "5%"}
)
```

## Metric Collection Architecture

### Telemetry Events

The system uses Erlang's `:telemetry` library for event emission:

```elixir
:telemetry.execute(
  [:observability, :latency, :measured],
  %{duration: 150},
  %{operation: "api_request", endpoint: "/api/test"}
)
```

### Event Handlers

Metrics are collected through telemetry event handlers:

```elixir
:telemetry.attach_many(
  "metrics-collector",
  [
    [:prismatic_web, :request, :duration],
    [:observability, :latency, :measured],
    [:observability, :throughput, :measured]
  ],
  &PrismaticWeb.Metrics.Collector.handle_telemetry_event/4,
  nil
)
```

### Data Storage

Metrics are stored in memory with configurable retention:

- **Retention Period**: 1 hour by default
- **Storage Format**: Time-series data points
- **Aggregation**: Real-time calculation of averages and percentiles
- **Cleanup**: Automatic pruning of old data points

## Time Series Analysis

### Data Points

Each metric data point contains:

```elixir
%{
  value: 150.0,           # Metric value
  timestamp: ~U[2025-10-07 17:00:00Z],  # When recorded
  metadata: %{            # Additional context
    operation: "api_request",
    endpoint: "/api/test",
    user_id: "user_123"
  }
}
```

### Aggregation Windows

Metrics are aggregated over different time windows:

- **Real-time**: Last 60 seconds for dashboard display
- **Short-term**: Last 5 minutes for immediate analysis
- **Medium-term**: Last 1 hour for trend analysis
- **Long-term**: Last 24 hours for capacity planning

### Percentile Calculation

Percentiles are calculated using sorted arrays:

```elixir
defp percentile(sorted_list, percentile) do
  index = max(0, round(length(sorted_list) * percentile / 100) - 1)
  Enum.at(sorted_list, index, 0)
end
```

## Performance Considerations

### Memory Usage

- Metrics are stored in GenServer state
- Automatic cleanup prevents memory leaks
- Configurable retention periods
- Efficient data structures for time-series data

### CPU Impact

- Asynchronous metric collection
- Batch processing for aggregations
- Minimal overhead on request processing
- Configurable collection intervals

### Network Impact

- Local metric storage reduces external calls
- Prometheus export on-demand only
- Compressed WebSocket updates for dashboard
- Efficient JSON serialization

## Integration Points

### Phoenix Telemetry

Automatic collection from Phoenix events:

- Request duration
- Database query time
- LiveView mount/update cycles
- WebSocket connection events

### Custom Application Events

Manual instrumentation for business logic:

- Agent task execution
- Investigation completion
- Document processing
- External API interactions

### External Monitoring

Export to external systems:

- Prometheus/Grafana integration
- DataDog custom metrics
- New Relic insights
- Custom webhook notifications

## Best Practices

### Metric Naming

Use consistent naming conventions:

- `component_operation_metric` format
- Lowercase with underscores
- Descriptive but concise names

Examples:

- `database_query_duration`
- `llm_request_latency`
- `agent_task_success_rate`

### Metadata Usage

Include relevant context in metadata:

- User identifiers (when appropriate)
- Component/service names
- Operation types
- Error categories

### Performance Impact

Minimize collection overhead:

- Use async emission
- Avoid complex calculations in hot paths
- Sample high-frequency events if needed
- Monitor collector performance

### Data Retention

Balance storage vs. analysis needs:

- Short retention for real-time dashboards
- Longer retention for trend analysis
- Export historical data for long-term storage
- Consider data aggregation for old metrics

## Troubleshooting

### Missing Metrics

1. **Check Telemetry Attachments**
1.
```elixir
:telemetry.list_handlers([])
```
1. **Verify Event Emission**
1.
```elixir
:telemetry.execute([:test, :event], %{value: 1}, %{})
```
1. **Check Collector Status**
1.
```elixir
Process.whereis(PrismaticWeb.Metrics.Collector)
```

### Performance Issues

1. **High Memory Usage**
  - Reduce retention period
  - Check for metric leaks
  - Monitor collector state size
1. **Slow Aggregations**
  - Reduce data point count
  - Optimize calculation algorithms
  - Consider sampling strategies
1. **Dashboard Lag**
  - Check WebSocket connection
  - Verify PubSub performance
  - Monitor JavaScript console

### Data Quality Issues

1. **Incorrect Values**
  - Verify measurement units
  - Check calculation logic
  - Validate input data
1. **Missing Data Points**
  - Check event emission
  - Verify handler registration
  - Review error logs
1. **Inconsistent Timestamps**
  - Use UTC consistently
  - Check clock synchronization
  - Validate time zone handling

## API Reference

### Collector API

```elixir
# Get current metrics
PrismaticWeb.Metrics.Collector.get_all_metrics()

# Record custom metrics
PrismaticWeb.Metrics.Collector.record_latency("operation", 150)
PrismaticWeb.Metrics.Collector.record_throughput("operation", 5)
PrismaticWeb.Metrics.Collector.record_error("operation", "error_type")
```

### Telemetry API

```elixir
# Emit observability events
PrismaticWeb.Telemetry.Observability.emit_latency_measurement("op", 150)
PrismaticWeb.Telemetry.Observability.emit_throughput_measurement("op", 5)
PrismaticWeb.Telemetry.Observability.emit_threshold_violation("metric", 100, 150)
```

### HTTP API

```bash
# Get all metrics
GET /api/observability/metrics

# Get performance metrics with time range
GET /api/observability/performance?time_range=1h

# Export Prometheus format
GET /api/observability/metrics/export?include_help=true
```

## Examples

### Custom Metric Collection

```elixir
defmodule MyApp.CustomMetrics do
  alias PrismaticWeb.Telemetry.Observability
  
  def track_user_action(action, duration, user_id) do
    Observability.emit_latency_measurement(
      "user_action_#{action}",
      duration,
      %{user_id: user_id, action: action}
    )
  end
  
  def track_feature_usage(feature, user_id) do
    Observability.emit_throughput_measurement(
      "feature_usage",
      1,
      %{feature: feature, user_id: user_id}
    )
  end
end
```

### Dashboard Integration

```elixir
defmodule MyApp.CustomDashboard do
  use PrismaticWeb, :live_view
  
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Prismatic.PubSub.subscribe("observability_metrics")
    end
    
    {:ok, assign(socket, :metrics, get_custom_metrics())}
  end
  
  def handle_info({:metrics_update, metrics}, socket) do
    custom_metrics = extract_custom_metrics(metrics)
    {:noreply, assign(socket, :custom_metrics, custom_metrics)}
  end
end
```

This comprehensive metrics system provides the foundation for reliable system monitoring and
performance optimization.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
