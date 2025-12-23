# HAWKEYE Circuit Breaker Implementation Guide

## Overview

This document describes the production-grade circuit breaker implementation for HAWKEYE Visitor Intelligence enrichment services. The circuit breaker pattern prevents cascading failures by temporarily disabling calls to failing external services.

## Architecture

### Components

1. **CircuitBreakerServer** - GenServer-based stateful circuit breaker
2. **CircuitBreakerSupervisor** - Manages circuit breaker processes
3. **CircuitBreakerAdapter** - Backward compatibility layer
4. **CircuitBreakerTelemetry** - Monitoring and metrics

### State Machine

```
        CLOSED (healthy)
            |
            | failures >= threshold
            v
         OPEN (failing)
            |
            | timeout expires
            v
      HALF-OPEN (testing)
            |
            ├── successes >= success_threshold → CLOSED
            └── any failure → OPEN
```

## Configuration

Circuit breakers are configured in `config/hawkeye_circuit_breakers.exs`:

```elixir
config :prismatic, :visitor_intelligence_circuit_breakers,
  ip_api: %{
    threshold: 10,          # Failures before opening
    timeout: 30_000,        # Reset timeout (ms)
    half_open_requests: 5,  # Test requests in half-open
    success_threshold: 3    # Successes to close
  }
```

### Service-Specific Settings

- **ip-api.com**: Higher threshold (10) due to production reliability
- **Clearbit**: Lower threshold (5) due to API costs
- **Apollo**: Conservative settings for B2B enrichment
- **RB2B**: Higher threshold (15) for high-volume service

## Usage

### In Enrichment Pipeline

```elixir
# Circuit breaker protects against IP-API failures
case CircuitBreaker.call(:ip_api, fn ->
  IpApiClient.enrich(ip_address)
end) do
  {:ok, data} ->
    # Process enriched data
  {:error, :circuit_open} ->
    # Circuit open, use fallback
  {:error, reason} ->
    # Handle other errors
end
```

### Manual Control

```elixir
# Check circuit breaker status
{:ok, status} = CircuitBreakerServer.get_status(:ip_api)

# Manually reset circuit breaker
CircuitBreakerServer.reset(:ip_api)

# Health check
{:ok, health} = CircuitBreakerServer.health_check(:ip_api)
```

## Failure Handling

### Graceful Degradation

When a circuit breaker opens:

1. **Location Enrichment**: Skips IP geolocation, adds metadata flag
2. **Company Enrichment**: Falls back to domain-based inference
3. **Person Identification**: Returns nil, continues without person data
4. **Metadata Flags**: Sets `enrichment_skipped` or `circuit_breaker_open`

### Fallback Strategies

```elixir
# Domain-based company fallback
%{
  company_name: extract_company_from_domain(domain),
  company_domain: domain,
  confidence_score: 0.1,
  source: "circuit_breaker_fallback"
}
```

## Monitoring

### Telemetry Events

Circuit breakers emit telemetry events for monitoring:

```elixir
[:prismatic, :visitor_intelligence, :circuit_breaker, :success]
[:prismatic, :visitor_intelligence, :circuit_breaker, :failure]
[:prismatic, :visitor_intelligence, :circuit_breaker, :rejected]
[:prismatic, :visitor_intelligence, :circuit_breaker, :open]
[:prismatic, :visitor_intelligence, :circuit_breaker, :half_open]
[:prismatic, :visitor_intelligence, :circuit_breaker, :reset]
```

### Metrics

Access metrics via telemetry handler:

```elixir
metrics = CircuitBreakerTelemetry.get_metrics()
# => %{
#   ip_api: %{
#     status: :closed,
#     success_count: 1523,
#     failure_count: 12,
#     rejected_count: 0,
#     success_rate: 99.2,
#     avg_response_time: 145
#   }
# }
```

### Health Dashboard

```elixir
health = CircuitBreakerSupervisor.health_check()
# => %{
#   overall_healthy: true,
#   services: %{
#     ip_api: %{healthy: true, uptime_percentage: 99.8},
#     clearbit: %{healthy: true, uptime_percentage: 100.0}
#   }
# }
```

## Error Recovery

### Automatic Recovery

1. Circuit opens after threshold failures
2. Waits for timeout period (30-60 seconds)
3. Enters half-open state for testing
4. Closes after success_threshold consecutive successes

### Manual Intervention

For emergency recovery:

```elixir
# Reset single circuit breaker
CircuitBreakerServer.reset(:ip_api)

# Reset all circuit breakers
CircuitBreakerSupervisor.reset_all()
```

## Production Considerations

### Timeout Settings

- **Development**: 10 seconds (fast recovery for testing)
- **Staging**: 30 seconds (balanced recovery)
- **Production**: 30-60 seconds (stability over speed)

### Threshold Tuning

Monitor false positives and adjust thresholds:

```elixir
# Too many false opens? Increase threshold
config :prismatic, :visitor_intelligence_circuit_breakers,
  ip_api: %{threshold: 15}  # was 10

# Too slow to detect failures? Decrease threshold
config :prismatic, :visitor_intelligence_circuit_breakers,
  ip_api: %{threshold: 5}   # was 10
```

### Alerting

Circuit open events trigger alerts:

```
🚨 CIRCUIT BREAKER ALERT 🚨
Service: ip_api
Status: OPEN
Failure Count: 10
Action: Service temporarily disabled
```

## Testing

### Unit Tests

```elixir
# Test circuit breaker state transitions
test "opens circuit after threshold failures" do
  breaker = CircuitBreakerServer.new(:test, threshold: 3)

  # Simulate failures
  {:error, _, breaker} = CircuitBreaker.call(breaker, fn -> raise "Error" end)
  {:error, _, breaker} = CircuitBreaker.call(breaker, fn -> raise "Error" end)
  {:error, _, breaker} = CircuitBreaker.call(breaker, fn -> raise "Error" end)

  assert breaker.status == :open
end
```

### Integration Tests

```elixir
# Test with real IP-API service
test "handles IP-API failures gracefully" do
  # Force circuit open
  CircuitBreakerServer.open(:ip_api)

  # Process event
  result = Stages.Enrichment.process(event, context)

  # Verify fallback behavior
  assert result.circuit_breaker_open == true
  assert result.source == "circuit_breaker_fallback"
end
```

## Troubleshooting

### Circuit Won't Close

```elixir
# Check current status
{:ok, status} = CircuitBreakerServer.get_status(:ip_api)
IO.inspect(status)

# Check if still in timeout
if DateTime.compare(DateTime.utc_now(), status.reset_at) == :lt do
  IO.puts("Still in timeout, wait #{status.reset_at}")
end

# Force reset if needed
CircuitBreakerServer.reset(:ip_api)
```

### High Rejection Rate

```elixir
# Check metrics
metrics = CircuitBreakerTelemetry.get_service_metrics(:ip_api)

if metrics.rejection_rate > 10 do
  # Circuit opening too frequently
  # Consider increasing threshold or timeout
end
```

### Memory Leaks

Circuit breakers maintain minimal state:
- No request history stored
- Only counters and timestamps
- ETS metrics table bounded by service count

## Best Practices

1. **Set appropriate thresholds** - Balance between stability and availability
2. **Monitor metrics** - Track success/failure rates and response times
3. **Test fallback paths** - Ensure graceful degradation works
4. **Document dependencies** - Know which features depend on each service
5. **Alert on opens** - Be notified when circuits open
6. **Regular health checks** - Monitor overall system health

## Implementation Details

### GenServer State

```elixir
%CircuitBreakerServer{
  service: :ip_api,
  status: :closed,
  failure_count: 0,
  success_count: 0,
  half_open_attempts: 0,
  consecutive_successes: 0,
  last_failure: nil,
  reset_at: nil,
  config: %{
    threshold: 10,
    timeout: 30_000,
    half_open_requests: 5,
    success_threshold: 3
  }
}
```

### Registry Pattern

Circuit breakers use Registry for process discovery:

```elixir
{:via, Registry, {CircuitBreakerRegistry, :ip_api}}
```

### Supervision Tree

```
CircuitBreakerSupervisor
├── Registry (CircuitBreakerRegistry)
├── CircuitBreakerServer (:ip_api)
├── CircuitBreakerServer (:clearbit)
├── CircuitBreakerServer (:apollo)
└── CircuitBreakerServer (:rb2b)
```

## Future Enhancements

1. **Adaptive Thresholds** - Automatically adjust based on error patterns
2. **Bulkhead Pattern** - Isolate resources per service
3. **Request Queuing** - Queue requests during half-open state
4. **Distributed State** - Share circuit state across nodes
5. **SLA Monitoring** - Track service-level agreements

## References

- [Circuit Breaker Pattern](https://martinfowler.com/bliki/CircuitBreaker.html)
- [Release It!](https://pragprog.com/titles/mnee2/release-it-second-edition/)
- [Elixir GenServer](https://hexdocs.pm/elixir/GenServer.html)
- [OTP Supervision](https://erlang.org/doc/design_principles/sup_princ.html)