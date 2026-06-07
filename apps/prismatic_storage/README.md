# Prismatic Storage — Sjednocené úložné API

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)

## 🇨🇿 Manažerské shrnutí

`prismatic_storage` je **centrální koordinační vrstva pro perzistenci dat** napříč Prismatic Platform. Funguje jako jednotná fasáda nad pěti specializovanými backendy — ETS (in-memory cache), Ecto/PostgreSQL (relační databáze, ACID transakce), Meilisearch (fulltextové vyhledávání), KuzuDB (grafová databáze pro analýzu vztahů) a Redis (distribuovaná cache). Každý backend má svou silnou stránku; aplikační kód zná pouze jednotné API a router automaticky volí správný adaptér podle operace, zdraví backendu a nakonfigurovaných preferencí.

**Co modul řeší:** Bez této vrstvy by každá aplikace platformy musela přímo integrovat 5+ různých klientů, řešit failover ručně, duplikovat zdravotní kontroly a riskovat nekonzistenci při migraci dat mezi systémy. Storage facade tuto složitost odstraňuje skrze **trait-based design** (`Storable`, `Queryable`, `Streamable`, `Transactional`, `Observable`, `Identifiable`) — každý adaptér deklaruje, jaké schopnosti podporuje, a router směruje pouze kompatibilní operace.

**Klíčové funkce:** automatický failover s circuit-breakerem (knihovna `fuse`), zdravotní monitoring s konfigurovatelnými prahy (healthy/degraded/unhealthy), telemetrie pro 15+ typů událostí, **migrace dat za běhu** mezi adaptéry s callbacky pokroku, `put_all`/`get_from_any` pro multi-backend operace a streaming s backpressure pro velké datasety.

**Použití:** OSINT investigations zapisují do KuzuDB (graf vztahů) i do Meilisearch (fulltext) najednou; čtení zkouší nejprve ETS cache, pak PostgreSQL fallback. M&A due diligence reporty využívají transakce přes Ecto, ale full-text vyhledávání nad findings běží přes Meilisearch — vše skrze jediné API.

## 📑 Navigation

- **[← Apps Overview](../README.md)** - All applications
- **[← Platform Root](../../README.md)** - Main documentation
- **[CLAUDE.md](./CLAUDE.md)** - Architecture & development guide
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

## Original English content

## Abstract

`prismatic_storage` provides a unified, polymorphic abstraction layer for data persistence and retrieval within the Prismatic Platform. It orchestrates operations across heterogeneous storage backends through a contract-driven API, acting as an intelligent facade that manages adapter coordination, configuration, data migration, and cross-backend consistency. This architecture enables platform components to interact with diverse data stores (in-memory, relational, graph, search, distributed cache) through a consistent interface, promoting flexibility, scalability, and resilience in data management.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Modern enterprise platforms often rely on a variety of storage technologies, each optimized for different data types, access patterns, and performance characteristics. Directly integrating with each backend introduces complexity, tight coupling, and challenges in maintaining data consistency and managing migrations. `prismatic_storage` addresses these issues by applying established software design patterns and distributed systems principles:

-   **Abstraction Layer Design:** The module acts as an abstraction layer, decoupling client applications from the underlying storage implementation details. This facilitates the "Adapter Pattern" or "Facade Pattern," presenting a simplified, unified interface to a complex subsystem.
-   **Polymorphism & Interface-Based Design:** Leveraging the trait system from `prismatic_storage_core`, `prismatic_storage` achieves polymorphism. Any backend conforming to the `Storage.Behaviour` can be seamlessly integrated, allowing for runtime interchangeability of storage solutions and adherence to a common interface.
-   **Distributed Data Management Challenges:** It addresses challenges inherent in distributed systems such as maintaining consistency across multiple data stores, ensuring high availability, and optimizing for partition tolerance, through its multi-adapter coordination and migration capabilities.
-   **Intelligent Routing & Load Balancing:** Requests are intelligently routed to appropriate backends based on data characteristics, operational requirements, and configured preferences, akin to strategies found in distributed query processors and API gateways.

---

## 2. Architecture & Design

`prismatic_storage` serves as the central orchestration layer for all data persistence and retrieval operations across the Prismatic Platform. It mediates between client applications and specialized storage adapters.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Client Applications
        A[Prismatic API] --> B{prismatic_storage};
        C[Prismatic Agents] --> B;
        D[Prismatic Web] --> B;
    end
    subgraph "Prismatic Storage"
        B -- Dispatches Ops --> E[PrismaticStorage.Router];
        E -- Uses Traits From --> F[prismatic_storage_core];
        E -- Routes To --> G[Adapter 1 (e.g., PrismaticStorageEts)];
        E -- Routes To --> H[Adapter 2 (e.g., PrismaticStorageEcto)];
        E -- Routes To --> I[Adapter N (e.g., PrismaticStorageMeilisearch)];
    end
    subgraph Physical Storage Backends
        G -- Interacts With --> J[(ETS Table)];
        H -- Interacts With --> K[(PostgreSQL)];
        I -- Interacts With --> L[(Meilisearch Index)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke-width:2px
```elixir

---

### 2.2 Key Features

-   **🎯 Unified API** - Single interface for all storage operations.
-   **🔄 Multi-Adapter Support** - Coordinate operations across multiple backends.
-   **📊 Intelligent Routing** - Smart operation routing to appropriate backends.
-   **🚀 Data Migration** - Safe migration between storage systems.
-   **📈 Health Monitoring** - Built-in adapter health checks and metrics.
-   **🌊 Streaming Operations** - Handle large datasets with backpressure.
-   **🔒 Transaction Support** - Multi-adapter transaction coordination.

---

## 3. Platform Integration & Usage

`prismatic_storage` is fundamental to the data layer of the Prismatic Platform, providing a consistent and robust way for all other components to interact with stored information.

-   **[Prismatic API (`/api`)]**: The Prismatic API (`prismatic_api`) exposes many of the functionalities of `prismatic_storage` through its GraphQL interface, allowing external and internal clients to perform CRUD operations, queries, and migrations programmatically.
-   **[Prismatic Academy (`/academy`)]**: The Academy provides educational modules on data modeling, efficient storage strategies, and how to effectively leverage `prismatic_storage` for various use cases, including hands-on labs for data migration.
-   **[Prismatic IDE (`/ide`)]**: Developers working within the IDE can create, configure, and test new storage adapters, as well as interact directly with the storage system for data manipulation and inspection.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for stress-testing storage adapters, validating data migration strategies under load, and benchmarking the performance of new storage configurations.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_storage` relies heavily on the shared schemas and utilities defined in `prismatic_core` for consistent data types, logging, and telemetry integration.
-   **[Prismatic Storage Core (`prismatic_storage_core`)]**: This module provides the essential traits and protocols that all `prismatic_storage` adapters must implement, ensuring plug-and-play compatibility and a unified interface.

### 3.1 Installation

Add `prismatic_storage` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_storage, "~> 0.1.0"}
  ]
end
```elixir

### 3.2 Quick Start

#### Basic Configuration

```elixir
# config/config.exs
config :prismatic_storage,
  adapters: [
    cache: {PrismaticStorageEts, []},
    database: {PrismaticStorageEcto, [repo: MyApp.Repo]},
    search: {PrismaticStorageMeilisearch, [host: "localhost:7700"]}
  ],
  default_adapter: :cache
```text

#### Basic Operations

```elixir
# Store data in specific adapter
PrismaticStorage.put(:cache, "user:123", user_data)

# Retrieve data from specific adapter
{:ok, user_data} = PrismaticStorage.get(:database, "user:123")

# Delete data from specific adapter
PrismaticStorage.delete(:cache, "user:123")
```elixir

#### Multi-Adapter Operations

```elixir
# Store in multiple adapters
PrismaticStorage.put_all([:cache, :database], "key", value)

# Retrieve from first available adapter
{:ok, value} = PrismaticStorage.get_from_any([:cache, :database], "key")
```text

---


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
```text

### Multi-Adapter Operations

```elixir
# Parallel operations across adapters
PrismaticStorage.put_all(adapter_names, key, value, opts \\ [])
PrismaticStorage.get_from_any(adapter_names, key, opts \\ [])

# Migration between adapters
PrismaticStorage.migrate(opts)
# opts: [from: :source, to: :target, filter: query, batch_size: 1000]
```text

### Management Operations

```elixir
# List available adapters
PrismaticStorage.list_adapters()

# Health checks
PrismaticStorage.health_check(adapter_name)

# Performance metrics
PrismaticStorage.metrics(adapter_name)
```text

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
```text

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
```text

### Health Monitoring

```elixir
# Check specific adapter health
{:ok, %{status: :healthy, response_time: 1.2}} =
  PrismaticStorage.health_check(:cache)

# Get performance metrics
{:ok, metrics} = PrismaticStorage.metrics(:database)
# %{operations_per_second: 1500.0, average_latency: 0.8, error_rate: 0.001}
```text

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
```text

### Operation Routing

```elixir
config :prismatic_storage,
  routing: [
    default_adapter: :cache,
    read_preference: [:cache, :database],
    write_targets: [:database, :cache, :search]
  ]
```elixir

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
```text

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
```text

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
```text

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
```text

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
```elixir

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
```elixir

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
```text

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
```elixir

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
```elixir

## Migration from Other Systems

### From Direct Ecto Usage

```elixir
# Before
MyApp.Repo.get(User, id)

# After
PrismaticStorage.get(:database, "users:#{id}")

# Benefit: Can now easily add caching
PrismaticStorage.get_from_any([:cache, :database], "users:#{id}")
```text

### From Direct Redis Usage

```elixir
# Before
Redix.command!(conn, ["GET", key])

# After
PrismaticStorage.get(:redis, key)

# Benefit: Unified API across all storage backends
```text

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

---

## 8. References

-   [Adapter Pattern - Wikipedia](https://en.wikipedia.org/wiki/Adapter_pattern)
-   [Polymorphism in Computer Science - Wikipedia](https://en.wikipedia.org/wiki/Polymorphism_(computer_science))
-   [CAP Theorem - Wikipedia](https://en.wikipedia.org/wiki/CAP_theorem)
-   **[Back to Apps Overview](../README.md)**

---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_storage_core`](../prismatic_storage_core/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_cer`](../prismatic_cer/README.md)
- [`prismatic_crawler`](../prismatic_crawler/README.md)
- [`prismatic_ir_pvm`](../prismatic_ir_pvm/README.md)
- [`prismatic_perimeter_core`](../prismatic_perimeter_core/README.md)
- [`prismatic_presales`](../prismatic_presales/README.md)
- [`prismatic_property_intelligence`](../prismatic_property_intelligence/README.md)
- [`prismatic_visitor_intelligence`](../prismatic_visitor_intelligence/README.md)

### Sibling Apps — Storage Adapters

- [`prismatic_storage_core`](../prismatic_storage_core/README.md)
- `prismatic_storage` _(this app)_
- [`prismatic_storage_duckdb`](../prismatic_storage_duckdb/README.md)
- [`prismatic_storage_ecto`](../prismatic_storage_ecto/README.md)
- [`prismatic_storage_ets`](../prismatic_storage_ets/README.md)
- [`prismatic_storage_kuzudb`](../prismatic_storage_kuzudb/README.md)
- [`prismatic_storage_meilisearch`](../prismatic_storage_meilisearch/README.md)
- [`prismatic_storage_redis`](../prismatic_storage_redis/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `LinguisticLayer`
- `LogicLayer`
- `Mix.Tasks.Benchmark.ThreeNlDistributed`
- `Mix.Tasks.Storage.Validate`
- `NeuralLayer`
- `PrismaticStorage`
- `PrismaticStorage.AdapterHealth`
- `PrismaticStorage.Adapters.Duckdb`
- `PrismaticStorage.Adapters.Ecto`
- `PrismaticStorage.Adapters.Ets`
- `PrismaticStorage.Adapters.Kuzudb`
- `PrismaticStorage.Adapters.Meilisearch`
- `PrismaticStorage.Adapters.Redis`
- `PrismaticStorage.Analytics`
- `PrismaticStorage.Application`
- `PrismaticStorage.ChartData`
- `PrismaticStorage.CircuitBreaker`
- `PrismaticStorage.Config`
- `PrismaticStorage.Distributed.LinguisticLayer`
- `PrismaticStorage.Distributed.LogicLayer`
- `PrismaticStorage.Distributed.NeuralLayer`
- `PrismaticStorage.Distributed.ThreeNLCoordinator`
- `PrismaticStorage.Distributed.TrinityGate`
- `PrismaticStorage.DistributedRegistry`
- `PrismaticStorage.DistributedSupervisor`
- `PrismaticStorage.Failover`
- `PrismaticStorage.FallbackCoordinator`
- `PrismaticStorage.Health`
- `PrismaticStorage.Metrics`
- `PrismaticStorage.MetricsCollector`
- `PrismaticStorage.Migration`
- `PrismaticStorage.Registry`
- `PrismaticStorage.RetryHelper`
- `PrismaticStorage.Router`
- `PrismaticStorage.SafeMath`
- `PrismaticStorage.Telemetry`
- `PrismaticStorage.Telemetry.AdapterMonitor`
- `PrismaticStorage.Telemetry.HealthCollector`
- `PrismaticStorage.Telemetry.OperationCollector`
- `PrismaticStorage.Telemetry.PrometheusExporter`
- `PrismaticStorage.Telemetry.RealDataCollector`
- `PrismaticStorage.Telemetry.StreamAggregator`
- `PrismaticStorage.Telemetry.SystemCollector`
- `PrismaticStorage.TelemetryCoordinator`
- `ThreeNLCoordinator`
- `TrinityGate`
<!-- /RDME:MODULE-INDEX -->
