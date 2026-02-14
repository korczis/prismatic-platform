+++
title = "Prismatic Resilience"
weight = 20
[extra]
icon = "refresh-cw"
color = "rose"
description = "Chaos engineering and fault tolerance with circuit breakers and self-healing"
category = "Infrastructure"
files = "260"
status = "Production"
port = "N/A"
+++

## Overview

Prismatic Resilience provides the platform's [fault tolerance](@/glossary/fault-tolerance.md) and [chaos engineering](@/glossary/chaos-engineering.md) infrastructure. In a system integrating 121+ external [OSINT sources](/osint/), government registries, and third-party APIs, failures are not exceptional events -- they are guaranteed. Prismatic Resilience ensures the platform degrades gracefully, recovers automatically, and maintains service quality even when individual components fail.

The application implements [circuit breaker](@/glossary/circuit-breaker.md)s, bulkhead isolation, retry strategies, fallback chains, and chaos engineering tools that proactively test the platform's failure handling under controlled conditions.

## Key Features

### Circuit Breakers

```elixir
# Define a circuit breaker for an external service
defmodule PrismaticResilience.Breakers.ShodanBreaker do
  use PrismaticResilience.CircuitBreaker,
    name: :shodan,
    failure_threshold: 5,        # Open after 5 failures
    reset_timeout: 60_000,       # Try again after 60 seconds
    half_open_max_calls: 2,      # Allow 2 test calls when half-open
    monitor_window: 120_000      # Track failures over 2 minutes
end

# Use circuit breaker in application code
case PrismaticResilience.call(:shodan, fn -> Shodan.host("1.2.3.4") end) do
  {:ok, result} ->
    process_result(result)

  {:error, :circuit_open} ->
    # Shodan circuit is open, use cached data or fallback
    PrismaticCache.get("shodan:host:1.2.3.4")

  {:error, reason} ->
    handle_error(reason)
end

# Check circuit breaker state
{:ok, state} = PrismaticResilience.breaker_state(:shodan)
# => %{state: :closed, failure_count: 1, last_failure: ~U[...]}
```

### Fallback Chains

When a primary source fails, the system automatically falls through to alternatives.

```elixir
# Define a fallback chain for host intelligence
{:ok, result} = PrismaticResilience.with_fallback([
  fn -> Shodan.host(ip) end,          # Primary: Shodan
  fn -> Censys.get_host(ip) end,      # Fallback 1: Censys
  fn -> PrismaticCache.get(cache_key) end,  # Fallback 2: Cached data
  fn -> {:ok, %{status: :partial, source: :none}} end  # Last resort: partial result
])
```

### Bulkhead Isolation

```elixir
# Isolate external service calls to prevent cascade failures
defmodule PrismaticResilience.Bulkheads do
  # Each bulkhead has its own process pool
  bulkhead :osint_queries, max_concurrent: 20, max_queue: 50
  bulkhead :czech_registries, max_concurrent: 5, max_queue: 10
  bulkhead :sanctions_screening, max_concurrent: 10, max_queue: 30

  def query_osint(source, query) do
    PrismaticResilience.execute_in_bulkhead(:osint_queries, fn ->
      apply(source, :search, [query])
    end)
  end
end
```

### Retry Strategies

```elixir
# Exponential backoff with jitter
{:ok, result} = PrismaticResilience.retry(
  fn -> ExternalApi.call(params) end,
  strategy: :exponential_backoff,
  base_delay: 1_000,          # 1 second initial delay
  max_delay: 30_000,          # Cap at 30 seconds
  max_retries: 5,
  jitter: :full,              # Add randomization to prevent thundering herd
  retry_on: [TimeoutError, ConnectionError],
  on_retry: fn attempt, delay ->
    Logger.warning("Retry attempt #{attempt}, waiting #{delay}ms")
  end
)

# Linear backoff for rate-limited APIs
{:ok, result} = PrismaticResilience.retry(
  fn -> RateLimitedApi.call(params) end,
  strategy: :linear_backoff,
  base_delay: 60_000,         # Wait 60 seconds between retries
  max_retries: 3,
  retry_on: [{:error, :rate_limited}]
)
```

### Chaos Engineering

Proactively test failure handling by injecting controlled faults.

```elixir
# Inject latency into Shodan calls (testing only)
PrismaticResilience.Chaos.inject(:shodan, :latency,
  delay: 5_000,               # Add 5 second delay
  probability: 0.3,           # 30% of calls
  duration: :timer.minutes(10)
)

# Inject failures into a specific service
PrismaticResilience.Chaos.inject(:censys, :failure,
  error: {:error, :connection_refused},
  probability: 0.5,
  duration: :timer.minutes(5)
)

# Run a chaos experiment
{:ok, report} = PrismaticResilience.Chaos.run_experiment(%{
  name: "osint_source_failure",
  description: "Test behavior when primary OSINT source is unavailable",
  faults: [
    %{target: :shodan, type: :failure, probability: 1.0},
    %{target: :censys, type: :latency, delay: 10_000}
  ],
  duration: :timer.minutes(15),
  assertions: [
    {:response_time, :p99, :<, 5_000},
    {:error_rate, :<, 0.01},
    {:fallback_activation, :>=, 1}
  ]
})
```

### Health Monitoring

```elixir
# System health check
{:ok, health} = PrismaticResilience.health_check()
# => %{
#   overall: :healthy,
#   services: %{
#     shodan: %{status: :healthy, circuit: :closed, latency_p99: 1_200},
#     censys: %{status: :healthy, circuit: :closed, latency_p99: 800},
#     abuseipdb: %{status: :degraded, circuit: :half_open, latency_p99: 5_100},
#     ares: %{status: :healthy, circuit: :closed, latency_p99: 400}
#   },
#   bulkheads: %{
#     osint_queries: %{active: 8, queued: 0, max: 20},
#     czech_registries: %{active: 2, queued: 0, max: 5}
#   }
# }
```

## Architecture

```
PrismaticResilience
├── CircuitBreaker       # Per-service circuit breakers
├── Bulkhead            # Process pool isolation
├── Retry               # Configurable retry strategies
├── Fallback            # Ordered fallback chains
├── Chaos               # Fault injection engine
│   ├── LatencyInjector
│   ├── FailureInjector
│   └── ExperimentRunner
├── HealthCheck         # Service health monitoring
├── SelfHealing         # Automatic recovery triggers
└── Dashboard           # Resilience monitoring UI
```

### Self-Healing Flow

```
Service Failure Detected
        ↓
Circuit Breaker Opens → Fallback Chain Activated
        ↓                       ↓
Retry Strategy Engaged    Cached Data Served
        ↓
Service Recovers → Circuit Half-Open → Test Calls → Circuit Closes
        ↓
Self-Healing Report → Telemetry Event → Dashboard Update
```

## Dependencies

| Application | Relationship |
|-------------|-------------|
| [Prismatic Safety](/apps/prismatic-safety/) | Quality floor recovery triggers |
| [Prismatic Cache](/apps/prismatic-cache/) | Fallback data source |
| [Prismatic Telemetry](/apps/prismatic-telemetry/) | Resilience [metrics](@/glossary/metrics.md) |
| [Prismatic OSINT Core](/apps/prismatic-osint-core/) | External service fault tolerance |
| [Prismatic Claude](/apps/prismatic-claude/) | Session lifecycle circuit breakers |

## Integration Points

### OSINT Source Resilience

Every [OSINT source](/osint/) query passes through a circuit breaker. When [Shodan](/osint/shodan/) is down, the system falls back to [Censys](/osint/censys/). When [AbuseIPDB](/osint/abuseipdb/) is rate-limited, cached data is served. The [HAWKEYE](/apps/prismatic-visitor-intelligence/) system continues operating even when individual intelligence feeds fail.

### Platform Self-Healing

Integrates with the [Prismatic Safety](/apps/prismatic-safety/) [Quality Floor Guardian](@/glossary/quality-floor-guardian.md) to trigger automatic recovery when quality drops below threshold.

## Related Agents

- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews circuit breaker, bulkhead, and retry strategy configurations
- [Deployment Commander](@/agents/deployment-commander-agent.md) -- Coordinates chaos engineering experiments during deployment windows
- [Elixir Architect](@/agents/elixir-architect.md) -- Ensures resilience patterns follow OTP supervision and fault tolerance principles

## Related Capabilities

- [Autonomous Self-Healing](@/capabilities/autonomous-self-healing.md) -- Circuit breaker and fallback chains enabling automatic failure recovery
- [Real-Time Monitoring](@/capabilities/real-time-monitoring.md) -- Service health monitoring with continuous circuit breaker state tracking
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Resilience metrics emitted for latency, failure rate, and recovery monitoring

## Production Status

**Status**: Production Core
**Circuit Breakers**: 15+ per-service breakers
**Bulkheads**: 3 isolation pools
**Retry Strategies**: Exponential and linear backoff
**Chaos Experiments**: Monthly automated test campaigns
**Self-Healing**: 99.8% automatic recovery rate
