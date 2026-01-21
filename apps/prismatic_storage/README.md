# Prismatic Storage - Unified Storage API

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development



The main API and coordination layer for the Prismatic Storage system. This component provides a unified interface for interacting with multiple storage backends while handling adapter coordination, configuration management, and high-level operations.

[![Hex Version](https://img.shields.io/hexpm/v/prismatic_storage.svg)](https://hex.pm/packages/prismatic_storage)
[![Documentation](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/prismatic_storage/)

## Overview

Prismatic Storage serves as the primary interface for all storage operations in the Prismatic ecosystem. It coordinates multiple storage adapters, provides intelligent operation routing, and handles complex multi-adapter scenarios like data migration and cross-backend consistency.

## Key Features

- **🎯 Unified API** - Single interface for all storage operations
- **🔄 Multi-Adapter Support** - Coordinate operations across multiple backends
- **📊 Intelligent Routing** - Smart operation routing to appropriate backends
- **🚀 Data Migration** - Safe migration between storage systems
- **📈 Health Monitoring** - Built-in adapter health checks and metrics
- **🌊 Streaming Operations** - Handle large datasets with backpressure
- **🔒 Transaction Support** - Multi-adapter transaction coordination

## Installation

Add `prismatic_storage` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_storage, "~> 0.1.0"}
  ]
end
```

## Quick Start

### Basic Configuration

```elixir
# config/config.exs
config :prismatic_storage,
  adapters: [
    cache: {PrismaticStorageEts, []},
    database: {PrismaticStorageEcto, [repo: MyApp.Repo]},
    search: {PrismaticStorageMeilisearch, [host: "localhost:7700"]}
  ],
  default_adapter: :cache
```

### Basic Operations

```elixir
# Store data in specific adapter
PrismaticStorage.put(:cache, "user:123", user_data)

# Retrieve data from specific adapter
{:ok, user_data} = PrismaticStorage.get(:database, "user:123")

# Delete data from specific adapter
PrismaticStorage.delete(:cache, "user:123")
```

### Multi-Adapter Operations

```elixir
# Store in multiple adapters
PrismaticStorage.put_all([:cache, :database], "key", value)

# Retrieve from first available adapter
{:ok, value} = PrismaticStorage.get_from_any([:cache, :database], "key")
```

## Core API

### Single Adapter Operations

```elixir
# Basic CRUD operations
PrismaticStorage.put(adapter_name, key, value, opts \\ [])
PrismaticStorage.get(adapter_name, key, opts \\ [])
PrismaticStorage.delete(adapter_name, key, opts \\ [])

# Batch operations
PrismaticStorage.put_batch(adapter_name, items, opts \\ [])
PrismaticStorage.get_batch(adapter_name, keys, opts \\ [])

# Query operations (if adapter supports Queryable trait)
PrismaticStorage.query(adapter_name, query_spec, opts \\ [])

# Streaming operations (if adapter supports Streamable trait)
PrismaticStorage.stream(adapter_name, opts \\ [])
```

### Multi-Adapter Operations

```elixir
# Parallel operations across adapters
PrismaticStorage.put_all(adapter_names, key, value, opts \\ [])
PrismaticStorage.get_from_any(adapter_names, key, opts \\ [])

# Migration between adapters
PrismaticStorage.migrate(opts)
# opts: [from: :source, to: :target, filter: query, batch_size: 1000]
```

### Management Operations

```elixir
# List available adapters
PrismaticStorage.list_adapters()

# Health checks
PrismaticStorage.health_check(adapter_name)

# Performance metrics
PrismaticStorage.metrics(adapter_name)
```

## Advanced Features

### Data Migration

Safely migrate data between storage backends:

```elixir
# Migrate all data
PrismaticStorage.migrate(
  from: :old_cache,
  to: :new_database,
  batch_size: 1000
)

# Migrate with filtering
PrismaticStorage.migrate(
  from: :database,
  to: :search_index,
  filter: {:users, active: true},
  batch_size: 500
)

# Result: {:ok, %{migrated: 5000, errors: 0}}
```

### Streaming Operations

Handle large datasets efficiently:

```elixir
# Create stream from adapter
stream = PrismaticStorage.stream(:database, batch_size: 100)

# Process with Flow
stream
|> Flow.from_enumerable(stages: 4)
|> Flow.map(&transform_data/1)
|> Flow.into(PrismaticStorage.stream_sink(:search_index))
```

### Health Monitoring

```elixir
# Check specific adapter health
{:ok, %{status: :healthy, response_time: 1.2}} =
  PrismaticStorage.health_check(:cache)

# Get performance metrics
{:ok, metrics} = PrismaticStorage.metrics(:database)
# %{operations_per_second: 1500.0, average_latency: 0.8, error_rate: 0.001}
```

## Configuration

### Adapter Configuration

```elixir
config :prismatic_storage,
  adapters: [
    # ETS in-memory cache
    cache: {PrismaticStorageEts, [
      max_size: 100_000,
      ttl: :timer.hours(1)
    ]},

    # PostgreSQL database
    database: {PrismaticStorageEcto, [
      repo: MyApp.Repo,
      table: "storage_data"
    ]},

    # Meilisearch full-text search
    search: {PrismaticStorageMeilisearch, [
      host: "localhost:7700",
      api_key: System.get_env("MEILISEARCH_API_KEY"),
      index: "main"
    ]},

    # Redis distributed cache
    redis: {PrismaticStorageRedis, [
      host: "localhost",
      port: 6379,
      database: 0
    ]}
  ]
```

### Operation Routing

```elixir
config :prismatic_storage,
  routing: [
    default_adapter: :cache,
    read_preference: [:cache, :database],
    write_targets: [:database, :cache, :search]
  ]
```

## Supported Adapters

| Adapter | Package | Purpose |
|---------|---------|----------|
| **ETS** | `prismatic_storage_ets` | High-performance in-memory caching |
| **Ecto** | `prismatic_storage_ecto` | PostgreSQL/database persistence |
| **Meilisearch** | `prismatic_storage_meilisearch` | Full-text search and indexing |
| **KuzuDB** | `prismatic_storage_kuzudb` | Graph database for relationships |
| **Redis** | `prismatic_storage_redis` | Distributed caching and pub/sub |

## Error Handling

### Standard Error Types

```elixir
# Common errors across all operations
{:error, :not_found}          # Key not found
{:error, :adapter_not_found}  # Adapter not registered
{:error, :timeout}            # Operation timed out
{:error, :invalid_key}        # Key validation failed
{:error, :connection_lost}    # Network/connection error
```

### Error Recovery

```elixir
# Graceful fallback between adapters
case PrismaticStorage.get(:primary_cache, key) do
  {:ok, value} -> value
  {:error, :not_found} ->
    case PrismaticStorage.get(:backup_database, key) do
      {:ok, value} -> value
      {:error, _} -> :default_value
    end
end
```

## Performance

### Benchmarking

Built-in performance testing:

```elixir
# Benchmark specific adapter
PrismaticStorage.Benchmark.run_adapter_benchmark(:cache, [
  operations: 10_000,
  concurrency: 4,
  operation_mix: [get: 70, put: 20, delete: 10]
])

# Compare adapters
PrismaticStorage.Benchmark.compare_adapters([:cache, :database], [
  operations: 1_000,
  data_size: :small
])
```

### Performance Characteristics

- **Single adapter operations**: Sub-millisecond overhead
- **Multi-adapter operations**: Parallel execution
- **Streaming operations**: Constant memory usage
- **Migration operations**: Throughput-optimized

## Testing

### Basic Testing

```elixir
defmodule MyAppTest do
  use ExUnit.Case
  import PrismaticStorage.TestHelpers

  setup do
    # Use test adapters
    configure_test_adapters([
      cache: {PrismaticStorageEts, [name: :test_cache]},
      database: {PrismaticStorage.MockAdapter, []}
    ])
  end

  test "basic storage operations" do
    assert :ok = PrismaticStorage.put(:cache, "key", "value")
    assert {:ok, "value"} = PrismaticStorage.get(:cache, "key")
  end
end
```

### Integration Testing

```elixir
defmodule IntegrationTest do
  use ExUnit.Case
  use PrismaticStorage.IntegrationTest

  @tag :integration
  test "cross-adapter data consistency" do
    # Test data consistency across multiple real adapters
  end
end
```

## Telemetry and Monitoring

### Telemetry Events

Prismatic Storage emits comprehensive telemetry:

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

### Metrics Integration

```elixir
# Phoenix LiveDashboard integration
defmodule MyAppWeb.Telemetry do
  import Telemetry.Metrics

  def metrics do
    [
      # Operation metrics
      summary("prismatic_storage.operation.duration",
        tags: [:adapter, :operation],
        unit: {:native, :millisecond}
      ),

      # Error rate
      counter("prismatic_storage.operation.exception.count",
        tags: [:adapter, :error_type]
      )
    ]
  end
end
```

## Production Considerations

### High Availability

```elixir
# Configure multiple instances for failover
config :prismatic_storage,
  adapters: [
    primary_cache: {PrismaticStorageRedis, [host: "redis-1.example.com"]},
    backup_cache: {PrismaticStorageRedis, [host: "redis-2.example.com"]},
    database: {PrismaticStorageEcto, [repo: MyApp.Repo]}
  ],
  routing: [
    read_preference: [:primary_cache, :backup_cache, :database],
    write_targets: [:database, :primary_cache]
  ]
```

### Monitoring Setup

```elixir
# Health check endpoint
defmodule MyAppWeb.HealthController do
  use MyAppWeb, :controller

  def storage_health(conn, _params) do
    case PrismaticStorage.health_check() do
      {:ok, status} when status.overall == :healthy ->
        json(conn, %{status: "healthy", details: status})
      {:ok, status} ->
        conn
        |> put_status(503)
        |> json(%{status: "degraded", details: status})
      {:error, reason} ->
        conn
        |> put_status(503)
        |> json(%{status: "unhealthy", error: reason})
    end
  end
end
```

## Migration from Other Systems

### From Direct Ecto Usage

```elixir
# Before
MyApp.Repo.get(User, id)

# After
PrismaticStorage.get(:database, "users:#{id}")

# Benefit: Can now easily add caching
PrismaticStorage.get_from_any([:cache, :database], "users:#{id}")
```

### From Direct Redis Usage

```elixir
# Before
Redix.command!(conn, ["GET", key])

# After
PrismaticStorage.get(:redis, key)

# Benefit: Unified API across all storage backends
```

## Dependencies

### Core Dependencies

- `prismatic_storage_core` - Foundation traits and protocols
- `jason` - JSON encoding/decoding
- `telemetry` - Metrics and monitoring

### Optional Adapter Dependencies

- `prismatic_storage_ets` - In-memory caching
- `prismatic_storage_ecto` - Database persistence
- `prismatic_storage_meilisearch` - Full-text search
- `prismatic_storage_kuzudb` - Graph database
- `prismatic_storage_redis` - Distributed caching

## Contributing

### Development Setup

```bash
# Get dependencies
mix deps.get

# Run tests
mix test

# Run quality checks
mix credo --strict
mix dialyzer

# Generate documentation
mix docs
```

### Adding New Features

1. **API Design** - Follow existing patterns and conventions
2. **Documentation** - Comprehensive docs with examples
3. **Testing** - Unit, integration, and performance tests
4. **Backwards Compatibility** - Maintain existing API contracts
5. **Performance** - Benchmark new features

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall architecture
- **[Core Foundation Documentation](../prismatic_storage_core/CLAUDE.md)** - Trait system
- **[Application Layer Documentation](../prismatic/CLAUDE.md)** - Phoenix integration
- **[ETS Adapter Documentation](../prismatic_storage_ets/CLAUDE.md)** - In-memory caching
- **[Ecto Adapter Documentation](../prismatic_storage_ecto/CLAUDE.md)** - Database persistence

## AIAD Integration

This application is the **central storage coordination layer** for the AIAD ecosystem, providing unified access to all storage backends.

### Related Agents

| Agent | Purpose | Authority |
|-------|---------|-----------|
| **storage-architect** | Storage system design | Domain Expertise |
| **migration-specialist** | Data migration operations | Tactical |
| **performance-optimizer** | Storage performance tuning | Specialized |

### Related Commands

| Command | Purpose |
|---------|---------|
| `/migrate` | Legacy system migration operations |
| `/optimize` | Performance optimization |
| `/health` | System health monitoring |

### Doctrine Compliance

This application enforces **NO MERCY, NO DOUBTS** doctrine:
- All storage operations must be reliable and consistent
- Failover chains must be properly configured
- Health monitoring must be continuous and accurate

---

## License

This project is licensed under the MIT License - see the [LICENSE](../../LICENSE) file for details.

---

_Prismatic Storage provides the unified interface that makes working with multiple storage backends seamless and efficient._

