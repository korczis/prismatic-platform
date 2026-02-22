# CLAUDE.md - prismatic_storage

**Version**: 1.0.0
**Last Updated**: 2025-12-16
**App Statistics**: 28 core modules | ~9,731 LOC | 20+ test files | Multi-adapter coordination

---

## Application Overview

`prismatic_storage` is the **central storage coordination layer** for the Prismatic Platform. It provides a unified interface for multiple storage backends (ETS, Ecto, Meilisearch, KuzuDB, Redis) with automatic failover, health monitoring, and intelligent routing.

### Key Features

- **Multi-Adapter Coordination** - Seamless operations across 5+ storage types
- **Automatic Failover** - Circuit breaker + configurable fallback chains
- **Health-Aware Routing** - Intelligent adapter selection based on health/load/latency
- **Zero-Downtime Migration** - Live data movement between adapters
- **Rich Telemetry** - 15+ event types with detailed metrics
- **Trait-Based Extensibility** - Pluggable adapter capabilities

---

## Architecture

### Supported Adapters

| Adapter | Purpose | Use Case |
|---------|---------|----------|
| `prismatic_storage_ets` | In-memory cache | High-speed reads |
| `prismatic_storage_ecto` | PostgreSQL | ACID transactions |
| `prismatic_storage_meilisearch` | Full-text search | Search queries |
| `prismatic_storage_kuzudb` | Graph database | Relationship queries |
| `prismatic_storage_redis` | Distributed cache | Cross-node caching |

### Module Structure

```
lib/prismatic_storage/
├── Core
│   ├── prismatic_storage.ex      # Main API (1,339 LOC)
│   ├── registry.ex               # Adapter registration
│   ├── config.ex                 # Configuration management
│   └── application.ex            # OTP application
├── Routing
│   ├── router.ex                 # Multi-adapter coordination
│   ├── fallback_coordinator.ex   # Automatic failover
│   └── failover.ex               # Search/graph failover
├── Reliability
│   ├── health.ex                 # Health checking
│   ├── circuit_breaker.ex        # Fuse-based protection
│   └── retry_helper.ex           # Exponential backoff
├── Monitoring
│   ├── telemetry.ex              # Event instrumentation
│   ├── telemetry_coordinator.ex  # Aggregation
│   └── metrics.ex                # Performance metrics
├── Telemetry/
│   ├── adapter_monitor.ex
│   ├── operation_collector.ex
│   ├── system_collector.ex
│   └── prometheus_exporter.ex
└── Utilities
    ├── migration.ex              # Data migration
    ├── analytics.ex              # Time-series analysis
    └── chart_data.ex             # Visualization data
```

### Trait System

Adapters declare capabilities through traits:

| Trait | Description | Methods |
|-------|-------------|---------|
| `Storable` | Basic CRUD | `get/put/delete` |
| `Queryable` | Query operations | `query/filter` |
| `Streamable` | Data streaming | `stream` |
| `Transactional` | Transaction support | `transaction` |
| `Observable` | Change notifications | `subscribe` |
| `Identifiable` | Key validation | `valid_key?` |

---

## Public API

### Single Adapter Operations

```elixir
# Basic CRUD
PrismaticStorage.put(adapter, key, value, opts)
PrismaticStorage.get(adapter, key, opts)
PrismaticStorage.delete(adapter, key, opts)

# Bulk operations
PrismaticStorage.put_batch(adapter, items, opts)
PrismaticStorage.get_batch(adapter, keys, opts)

# Query & streaming
PrismaticStorage.query(adapter, query, opts)
PrismaticStorage.stream(adapter, opts)

# Health
PrismaticStorage.health_check(adapter)
PrismaticStorage.test_connection(adapter)
```

### Multi-Adapter Operations

```elixir
# Write to multiple adapters
PrismaticStorage.put_all(adapters, key, value, opts)

# Read from first available
PrismaticStorage.get_from_any(adapters, key, opts)

# Specialized operations with failover
PrismaticStorage.search(query, opts)
PrismaticStorage.graph_query(query, opts)

# Custom failover chains
PrismaticStorage.query_with_failover(adapters, query, opts)
```

### Adapter Management

```elixir
PrismaticStorage.list_adapter_names()
PrismaticStorage.list_adapters(filter)
PrismaticStorage.get_adapter(name)
PrismaticStorage.create_adapter(config)
PrismaticStorage.toggle_adapter(name, enabled?)
```

---

## Configuration

### Application Config

```elixir
# config/config.exs
config :prismatic_storage,
  adapters: [:ets, :ecto, :meilisearch],
  default_adapter: :ecto,
  read_preferences: [:ets, :ecto],
  write_targets: [:ets, :ecto],
  consistency_model: :eventual

# Health monitoring
config :prismatic_storage, :health,
  check_interval_ms: 30_000,
  unhealthy_threshold: 3,
  degraded_latency_ms: 500

# Circuit breaker
config :prismatic_storage, :circuit_breaker,
  failure_threshold: 5,
  reset_timeout_ms: 60_000
```

### Runtime Configuration

```elixir
# Hot-reload adapter config
PrismaticStorage.Config.update_adapter_config(:ets, %{max_size: 100_000})

# Get current config
PrismaticStorage.Config.get_config()
PrismaticStorage.Config.get_adapter_config(:ecto)
```

---

## Failover Strategies

### Default Fallback Chains

| Operation | Primary | Fallback |
|-----------|---------|----------|
| Search | Meilisearch | ETS |
| Graph | KuzuDB | Ecto |
| Cache | ETS | Redis |

### Custom Failover

```elixir
# Try adapters in sequence until success
PrismaticStorage.Router.execute_until_success(adapters, operation, args)

# Execute on all adapters
PrismaticStorage.Router.execute_on_all(adapters, operation, args)

# With explicit failover chain
PrismaticStorage.query_with_failover([:meilisearch, :ets, :ecto], query, opts)
```

---

## Telemetry Events

### Event Patterns

```elixir
# Operation events
[:prismatic, :storage, :operation, :start | :stop | :exception]

# Adapter events
[:prismatic, :storage, :adapter, :registered | :unregistered | :health_check]

# Failover events
[:prismatic, :storage, :failover, :triggered | :success | :exhausted]
```

### Metrics Collected

- **Latency**: Histograms per adapter per operation
- **Throughput**: Operations per second
- **Error rates**: Per adapter error percentages
- **Cache hit rates**: For cached adapters
- **Health status**: Healthy/degraded/unhealthy counts

---

## Health Monitoring

### Health States

| State | Description | Routing Behavior |
|-------|-------------|------------------|
| `healthy` | Normal operation | Preferred for routing |
| `degraded` | High latency | Used if no healthy |
| `unhealthy` | Failing | Not used for routing |

### Health Check Process

```elixir
# Manual health check
PrismaticStorage.health_check(:ecto)
# => {:ok, %{status: :healthy, latency_ms: 12, error_rate: 0.0}}

# List adapter health
PrismaticStorage.get_metrics(:all)
```

---

## Data Migration

### Safe Migration Between Adapters

```elixir
# Migrate data from ETS to Ecto
PrismaticStorage.migrate(%{
  source: :ets,
  target: :ecto,
  batch_size: 1000,
  progress_callback: fn progress -> IO.inspect(progress) end
})
```

### Migration Features

- Progress tracking with callbacks
- Batch processing for large datasets
- Automatic rollback on failure
- Verification step after completion

---

## Testing

### Test Support

```elixir
# In test setup
setup do
  PrismaticStorage.Registry.clear_all()
  :ok
end

# Use test adapter
config :prismatic_storage, adapter: :test
```

### Test Files

```
test/prismatic_storage/
├── prismatic_storage_test.exs      # Main API
├── registry_test.exs               # Registration
├── router_test.exs                 # Routing logic
├── health_test.exs                 # Health checks
├── failover_test.exs               # Failover scenarios
├── migration_test.exs              # Data migration
├── telemetry_test.exs              # Event emission
└── integration/
    └── indexing_e2e_test.exs       # End-to-end
```

---

## Dependencies

### Umbrella Dependencies

- `prismatic_storage_core` - Traits and protocols
- `prismatic_core` - Shared utilities

### External Dependencies

- `telemetry` (~> 1.2) - Metrics framework
- `phoenix_pubsub` (~> 2.1) - Event broadcasting
- `fuse` (~> 2.5) - Circuit breaker
- `retry` (~> 0.19) - Retry logic
- `gen_stage` (~> 1.2) - Streaming

---

## Common Patterns

### Adding a New Adapter

```elixir
defmodule MyAdapter do
  @behaviour PrismaticStorage.Traits.Storable
  @behaviour PrismaticStorage.Traits.Queryable

  def get(key, opts), do: # implementation
  def put(key, value, opts), do: # implementation
  def query(query, opts), do: # implementation
end

# Register at runtime
PrismaticStorage.Registry.register(:my_adapter, MyAdapter)
```

### Monitoring Health

```elixir
# Subscribe to health events
:telemetry.attach(
  "my-handler",
  [:prismatic, :storage, :adapter, :health_check],
  &MyHandler.handle_event/4,
  nil
)
```

---

## Performance Considerations

### Optimization Tips

1. **Use ETS for hot data** - Sub-millisecond reads
2. **Configure appropriate fallback chains** - Match your access patterns
3. **Monitor health metrics** - Set appropriate thresholds
4. **Use batch operations** - Reduce round trips
5. **Enable circuit breakers** - Fail fast during outages

### Benchmarks

| Operation | ETS | Ecto | Meilisearch |
|-----------|-----|------|-------------|
| Get | <1ms | 2-5ms | 10-50ms |
| Put | <1ms | 5-10ms | 20-100ms |
| Query | 1-5ms | 5-50ms | 20-200ms |

---

## Troubleshooting

### Common Issues

**Adapter not found**
```elixir
# Check registered adapters
PrismaticStorage.list_adapter_names()
```

**High latency**
```elixir
# Check adapter health
PrismaticStorage.health_check(:ecto)
```

**Failover not working**
```elixir
# Verify fallback chain
PrismaticStorage.Config.get_config().failover_chains
```

---

## Related Documentation

- [Storage Core Traits](../prismatic_storage_core/CLAUDE.md)
- [ETS Adapter](../prismatic_storage_ets/CLAUDE.md)
- [Ecto Adapter](../prismatic_storage_ecto/CLAUDE.md)
- [Meilisearch Adapter](../prismatic_storage_meilisearch/CLAUDE.md)
- [KuzuDB Adapter](../prismatic_storage_kuzudb/CLAUDE.md)

---

*Documentation generated for Prismatic Platform storage coordination layer.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
