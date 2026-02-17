# CLAUDE.md - Prismatic Storage API

## Overview

`prismatic` is the main API and coordination layer of the Prismatic Storage system. It provides a unified interface for interacting with multiple storage backends while handling adapter coordination, configuration management, and high-level operations.

## Purpose

This application serves as:

- **Unified API** - Single interface for all storage operations
- **Adapter coordination** - Managing multiple storage backends simultaneously
- **Configuration management** - Centralized configuration for all adapters
- **Operation routing** - Intelligent routing of operations to appropriate backends
- **Migration orchestration** - Safe data movement between storage systems

## Architecture

### Key Components

#### 1. Main API (`PrismaticStorage`)

The primary interface for all storage operations:

```elixir
# Basic operations work across all configured adapters
PrismaticStorage.put(:cache, "user:123", user_data)
PrismaticStorage.get(:database, "user:123")
PrismaticStorage.delete(:search_index, "user:123")
```

#### 2. Adapter Registry

Manages all registered storage adapters:

- **Dynamic registration** - Add/remove adapters at runtime
- **Health monitoring** - Track adapter availability and performance
- **Load balancing** - Distribute operations across multiple instances
- **Failover handling** - Automatic fallback to secondary adapters

#### 3. Operation Coordinator

Orchestrates complex multi-adapter operations:

- **Parallel execution** - Execute operations across adapters simultaneously
- **Transaction coordination** - Manage distributed transactions
- **Consistency maintenance** - Ensure data consistency across backends
- **Error handling** - Graceful degradation and recovery

#### 4. Migration Engine

Handles data movement between storage systems:

- **Streaming migrations** - Handle large datasets efficiently
- **Incremental sync** - Move data without downtime
- **Rollback support** - Safe recovery from failed migrations
- **Progress monitoring** - Real-time migration status

## Configuration

### Adapter Configuration

```elixir
# config/config.exs
config :prismatic, :adapters,
  cache: {PrismaticStorageEts, []},
  database: {PrismaticStorageEcto, [
    repo: MyApp.Repo,
    table: "storage_data"
  ]},
  search: {PrismaticStorageMeilisearch, [
    host: "localhost:7700",
    index: "main"
  ]}
```

### Operation Routing

```elixir
config :prismatic, :routing,
  default_adapter: :database,
  read_preference: [:cache, :database],
  write_targets: [:cache, :database, :search]
```

## API Reference

### Basic Operations

```elixir
# Single adapter operations
{:ok, value} = PrismaticStorage.get(:cache, "key")
:ok = PrismaticStorage.put(:database, "key", value)
:ok = PrismaticStorage.delete(:search, "key")

# Multi-adapter operations
:ok = PrismaticStorage.put_all(["cache", "database"], "key", value)
{:ok, values} = PrismaticStorage.get_from_any(["cache", "database"], "key")
```

### Batch Operations

```elixir
# Efficient batch processing
items = [{"key1", value1}, {"key2", value2}]
:ok = PrismaticStorage.put_batch(:database, items)

keys = ["key1", "key2", "key3"]
{:ok, values} = PrismaticStorage.get_batch(:cache, keys)
```

### Streaming Operations

```elixir
# Handle large datasets with backpressure
PrismaticStorage.stream(:database, {:users, active: true})
|> Stream.map(&transform_user/1)
|> PrismaticStorage.stream_into(:search_index)
```

### Query Interface

```elixir
# Unified query interface across adapters
query = PrismaticStorage.Query.new()
|> PrismaticStorage.Query.where(status: "active")
|> PrismaticStorage.Query.limit(100)

{:ok, results} = PrismaticStorage.query(:database, query)
```

### Migration Operations

```elixir
# Safe data migration between adapters
PrismaticStorage.migrate(
  from: :old_database,
  to: :new_database,
  filter: {:users, created_after: ~D[2024-01-01]},
  options: [
    batch_size: 1000,
    parallel: 4,
    verify: true
  ]
)
```

## Advanced Features

### Transaction Support

```elixir
# Multi-adapter transactions
PrismaticStorage.transaction([:database, :cache], fn ->
  PrismaticStorage.put(:database, "key", value)
  PrismaticStorage.put(:cache, "key", value)
  # Both operations committed together or rolled back
end)
```

### Event System

```elixir
# Subscribe to storage events
PrismaticStorage.subscribe(:all, fn event ->
  Logger.info("Storage event: #{inspect(event)}")
end)

# Events include: :put, :get, :delete, :migration_progress, :adapter_health
```

### Health Monitoring

```elixir
# Check overall system health
{:ok, health} = PrismaticStorage.health_check()

# Check specific adapter
{:ok, status} = PrismaticStorage.adapter_health(:database)

# Get performance metrics
{:ok, metrics} = PrismaticStorage.metrics()
```

## Dependencies

### Core Dependencies

- `prismatic_storage_core` - Core trait system (in umbrella)
- `ecto_sql` - Database operations and migrations
- `postgrex` - PostgreSQL adapter
- `phoenix_pubsub` - Event broadcasting
- `jason` - JSON encoding/decoding

### Optional Dependencies

- `telemetry` - Metrics and monitoring
- `broadway` - Stream processing
- `flow` - Parallel data processing

## Performance Characteristics

### Operation Latency

- **Single adapter operations**: Sub-millisecond overhead
- **Multi-adapter operations**: Parallel execution, bounded by slowest adapter
- **Streaming operations**: Constant memory usage with backpressure
- **Migration operations**: Throughput-optimized with progress tracking

### Memory Usage

- **Minimal overhead**: ~100KB base memory usage
- **Streaming**: Constant memory regardless of dataset size
- **Batch operations**: Memory usage scales with batch size
- **Caching**: Optional in-memory caching layer

### Scalability

- **Concurrent operations**: Supports thousands of concurrent operations
- **Multiple adapters**: Linear scaling with adapter count
- **Large datasets**: Efficient streaming for datasets > 1GB
- **High availability**: Automatic failover and recovery

## Testing

### Integration Testing

```elixir
defmodule PrismaticStorageTest do
  use ExUnit.Case
  use PrismaticStorage.IntegrationTest

  test "cross-adapter consistency" do
    # Test data consistency across multiple adapters
  end

  test "migration integrity" do
    # Test safe data migration between adapters
  end
end
```

### Performance Testing

```elixir
# Built-in benchmarking
PrismaticStorage.Benchmark.run([
  {:get_operations, 10_000},
  {:put_operations, 10_000},
  {:batch_operations, 1_000}
])
```

## Development Guidelines

### Adding New Features

1. **API design** - Follow existing patterns and conventions
2. **Documentation** - Comprehensive docs with examples
3. **Testing** - Unit, integration, and performance tests
4. **Backwards compatibility** - Maintain existing API contracts
5. **Performance** - Benchmark new features

### Error Handling

- **Graceful degradation** - Continue operating with reduced functionality
- **Clear error messages** - Actionable error information
- **Recovery mechanisms** - Automatic retry and failover
- **Monitoring integration** - Emit telemetry for all errors

## Monitoring and Observability

### Telemetry Events

```elixir
# Operation-level events
[:prismatic_storage, :operation, :start]
[:prismatic_storage, :operation, :stop]
[:prismatic_storage, :operation, :exception]

# Migration events
[:prismatic_storage, :migration, :start]
[:prismatic_storage, :migration, :progress]
[:prismatic_storage, :migration, :complete]

# Health events
[:prismatic_storage, :adapter, :health_check]
[:prismatic_storage, :system, :health_check]
```

### Metrics Collection

```elixir
# Performance metrics
- operation_duration_microseconds
- operation_count_total
- error_count_total
- adapter_availability_ratio

# Business metrics
- data_volume_bytes
- migration_progress_percentage
- cache_hit_ratio
- query_result_count
```

## Configuration Examples

### Production Configuration

```elixir
config :prismatic,
  adapters: [
    primary_db: {PrismaticStorageEcto, [
      repo: MyApp.Repo,
      pool_size: 20
    ]},
    cache: {PrismaticStorageEts, [
      max_size: 1_000_000,
      ttl: :timer.hours(1)
    ]},
    search: {PrismaticStorageMeilisearch, [
      host: System.get_env("MEILISEARCH_HOST"),
      api_key: System.get_env("MEILISEARCH_API_KEY")
    ]}
  ],
  routing: [
    read_preference: [:cache, :primary_db],
    write_targets: [:primary_db, :cache, :search],
    consistency: :eventual
  ],
  monitoring: [
    telemetry: true,
    health_check_interval: :timer.seconds(30),
    metrics_reporter: MyApp.MetricsReporter
  ]
```

### Development Configuration

```elixir
config :prismatic,
  adapters: [
    dev_db: {PrismaticStorageEcto, [repo: MyApp.Repo]},
    memory: {PrismaticStorageEts, []}
  ],
  routing: [
    default_adapter: :memory,
    write_targets: [:memory]
  ],
  monitoring: [
    telemetry: true,
    health_check_interval: :timer.minutes(5)
  ]
```

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Core Traits Documentation](../prismatic_storage_core/CLAUDE.md)** - Foundation layer
- **[Web Interface Documentation](../prismatic_web/CLAUDE.md)** - User interface
- **[ETS Adapter Documentation](../prismatic_storage_ets/CLAUDE.md)** - In-memory storage

## Troubleshooting

### Common Issues

#### Adapter Not Found

```elixir
# Error: Adapter :my_adapter not found
# Solution: Check adapter configuration and registration
PrismaticStorage.list_adapters()  # See available adapters
```

#### Migration Failures

```elixir
# Error: Migration failed with data consistency issues
# Solution: Use verification and rollback options
PrismaticStorage.migrate(
  from: :source,
  to: :target,
  verify: true,  # Verify data after migration
  rollback_on_error: true
)
```

#### Performance Issues

```elixir
# Check system metrics
{:ok, metrics} = PrismaticStorage.metrics()

# Enable detailed telemetry
PrismaticStorage.enable_telemetry(:detailed)
```

---

_This documentation covers the main API and coordination layer of Prismatic Storage, providing unified access to multiple storage backends._

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../docs/ghl/README.md)
