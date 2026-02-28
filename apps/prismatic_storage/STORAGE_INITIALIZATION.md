# Storage Initialization Order and Fallback System

This document describes the initialization order of storage adapters in the Prismatic Platform and the fallback coordination system that enables degraded mode operation.

## Initialization Order

The storage system initializes components in a specific order to ensure proper dependency management and fault tolerance:

### 1. Core Infrastructure (PrismaticStorage.Application)

```elixir
# apps/prismatic_storage/lib/prismatic_storage/application.ex

children = [
  # 1. AdapterRegistry - Built-in Registry for adapter storage
  {Registry, keys: :unique, name: PrismaticStorage.AdapterRegistry},
  
  # 2. PrismaticStorage.Registry - Custom registry GenServer
  PrismaticStorage.Registry,
  
  # 3. FallbackCoordinator - Manages adapter health and fallback routing
  PrismaticStorage.FallbackCoordinator
]
```

**Order Rationale:**
- **Registry first**: Foundation for all adapter registration
- **Custom Registry second**: Legacy compatibility and custom logic
- **FallbackCoordinator third**: Must start after Registry but before adapters use it

### 2. Adapter Initialization Priority

Adapters are initialized in order of dependency and criticality:

1. **Core** (`PrismaticStorageCore`) - Foundation traits, always available
2. **ETS** (`PrismaticStorageEts`) - In-memory, no external dependencies, last-resort fallback
3. **Ecto** (`PrismaticStorageEcto`) - PostgreSQL, persistent storage
4. **Redis** (`PrismaticStorageRedis`) - Cache layer, optional
5. **KuzuDB** (`PrismaticStorageKuzudb`) - Graph database, optional
6. **Meilisearch** (`PrismaticStorageMeilisearch`) - Search engine, optional

### 3. Circuit Breaker Installation

Circuit breakers are installed for external services during application startup:

```elixir
# In PrismaticStorage.Application.start/2
install_circuit_breakers()

# Installs breakers for:
# - :meilisearch (failure_threshold: 5, reset_timeout: 30s)
# - :kuzudb (failure_threshold: 5, reset_timeout: 30s)  
# - :external_api (failure_threshold: 3, reset_timeout: 60s)
```

## Fallback Coordination System

### Overview

The `PrismaticStorage.FallbackCoordinator` is a GenServer that:
- Tracks health status of all storage adapters
- Provides fallback routing when adapters become unavailable
- Emits telemetry events for monitoring and alerting
- Integrates with CircuitBreaker for failure detection

### Fallback Routes

```elixir
@fallback_routes %{
  meilisearch: :ets,  # Search falls back to ETS
  kuzudb: :ets,       # Graph queries fall back to ETS
  redis: :ets,        # Cache falls back to ETS
  ecto: :ets,         # Database falls back to ETS
  ets: nil            # ETS has no fallback (last resort)
}
```

### Adapter States

Each adapter can be in one of three states:

- **`:healthy`** - Operating normally, fully available
- **`:degraded`** - Operating but with reduced performance or reliability
- **`:unavailable`** - Not operational, fallback required

### Operation Routing

When an operation is routed through the FallbackCoordinator:

```elixir
# Primary adapter available
{:ok, :meilisearch} = 
  FallbackCoordinator.route_operation(:search, :meilisearch)

# Primary adapter unavailable, use fallback
{:fallback, :ets, :service_unavailable} = 
  FallbackCoordinator.route_operation(:search, :meilisearch)
```

### Health Reporting

Adapters report their health status to the coordinator:

```elixir
# Automatic health reporting
PrismaticStorage.AdapterHealth.report(:meilisearch, :healthy)
PrismaticStorage.AdapterHealth.report(:kuzudb, :unavailable)

# Check and report based on adapter health check
PrismaticStorage.AdapterHealth.check_and_report(
  :meilisearch, 
  &PrismaticStorageMeilisearch.health_check/1
)
```

### Periodic Health Checks

The FallbackCoordinator performs automated health checks every 30 seconds:

1. Queries CircuitBreaker status for each external adapter
2. Updates internal health status map
3. Emits telemetry events on status changes

## Telemetry Events

### Storage Adapter Fallback Event

Emitted when an operation falls back to an alternative adapter:

```elixir
[:storage, :adapter, :fallback]

# Measurements
%{
  count: 1,
  timestamp: System.system_time()
}

# Metadata
%{
  operation: :search,              # Type of operation
  original_adapter: :meilisearch,  # Adapter that failed
  fallback_adapter: :ets,          # Fallback being used
  reason: :service_unavailable     # Why fallback was triggered
}
```

### Adapter Status Change Event

Emitted when an adapter's health status changes:

```elixir
[:storage, :adapter, :status_change]

# Metadata
%{
  adapter: :meilisearch,
  old_status: :healthy,
  new_status: :unavailable
}
```

## Degraded Mode Operation

When external services are unavailable, the system operates in degraded mode:

### Meilisearch Unavailable

- **Impact**: Search operations fall back to ETS
- **Limitation**: No full-text search, typo tolerance, or faceted search
- **Fallback**: Basic key-value lookups in ETS

### KuzuDB Unavailable

- **Impact**: Graph queries fall back to ETS or Ecto
- **Limitation**: No graph traversals, pattern matching, or Cypher queries
- **Fallback**: Relational queries in Ecto or simple lookups in ETS

### Redis Unavailable

- **Impact**: Cache operations fall back to ETS
- **Limitation**: No distributed caching, pub/sub unavailable
- **Fallback**: Local ETS cache (not shared across nodes)

### Ecto Unavailable

- **Impact**: Database operations fall back to ETS
- **Limitation**: No persistent storage, data lost on restart
- **Fallback**: In-memory ETS storage (emergency mode)

## Best Practices

### For Application Code

1. **Always route through FallbackCoordinator** for critical operations
2. **Handle fallback responses** gracefully in business logic
3. **Monitor telemetry events** for fallback frequency and patterns
4. **Test degraded mode scenarios** in integration tests

### For Adapter Implementations

1. **Implement health_check/1** function for periodic monitoring
2. **Report health status** on startup and after errors
3. **Use CircuitBreaker** for external service calls
4. **Handle failures gracefully** and return appropriate error tuples

### For Monitoring

1. **Alert on high fallback rates** - indicates service issues
2. **Track adapter availability** - uptime SLOs
3. **Monitor fallback duration** - how long in degraded mode
4. **Measure fallback impact** - performance degradation

## Circuit Breaker Integration

The FallbackCoordinator integrates with the CircuitBreaker system:

```elixir
# CircuitBreaker states map to health statuses:
:closed     -> :healthy      # Normal operation
:half_open  -> :degraded     # Recovery testing
:open       -> :unavailable  # Circuit tripped, fallback active
```

Health checks query circuit breaker status:

```elixir
case PrismaticStorage.CircuitBreaker.status(:meilisearch) do
  :closed -> :healthy
  :half_open -> :degraded
  :open -> :unavailable
end
```

## Testing Fallback Scenarios

### Unit Tests

```elixir
test "routes search to ETS when Meilisearch unavailable" do
  FallbackCoordinator.report_health(:meilisearch, :unavailable)
  
  assert {:fallback, :ets, _} = 
    FallbackCoordinator.route_operation(:search, :meilisearch)
end
```

### Integration Tests

```elixir
test "system stays operational when Meilisearch fails" do
  # Stop Meilisearch service
  stop_meilisearch()
  
  # Operations should still work via fallback
  assert {:ok, results} = MyApp.search("query")
  
  # Results from ETS fallback
  assert results.adapter == :ets
end
```

## Configuration

### Circuit Breaker Tuning

```elixir
# config/config.exs
config :prismatic_storage, PrismaticStorage.CircuitBreaker,
  meilisearch: [
    failure_threshold: 5,      # Failures before opening
    failure_window: 60_000,    # Time window for counting failures
    reset_timeout: 30_000      # Time before attempting recovery
  ]
```

### Health Check Interval

The FallbackCoordinator checks health every 30 seconds by default. This is configured in the module but can be customized:

```elixir
# In fallback_coordinator.ex
defp schedule_health_check do
  Process.send_after(self(), :health_check, 30_000)  # 30 seconds
end
```

## Troubleshooting

### Adapter Stuck in Unavailable State

1. Check circuit breaker status: `PrismaticStorage.CircuitBreaker.status(:adapter)`
2. Manually reset if needed: `PrismaticStorage.CircuitBreaker.reset(:adapter)`
3. Verify service connectivity and logs

### Fallback Not Triggering

1. Verify FallbackCoordinator is running: `Process.whereis(PrismaticStorage.FallbackCoordinator)`
2. Check adapter health status: `FallbackCoordinator.get_health_status()`
3. Review telemetry events for status changes

### High Fallback Rate

1. Investigate underlying service health
2. Review circuit breaker thresholds (may be too sensitive)
3. Check for network issues or resource constraints
4. Consider scaling external services

## Future Enhancements

Potential improvements to the fallback system:

1. **Intelligent Fallback Selection** - Choose fallback based on data characteristics
2. **Partial Degradation** - Support read-only mode for some adapters
3. **Automatic Recovery Testing** - Periodically test recovery of failed services
4. **Fallback Performance Metrics** - Track performance impact of fallback adapters
5. **Custom Fallback Routes** - Allow application-specific fallback configuration

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
