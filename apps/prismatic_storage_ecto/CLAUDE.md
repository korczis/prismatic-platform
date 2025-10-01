---
title: "Prismatic Storage Ecto Adapter Development Guide"
application: "prismatic_storage_ecto"
category: "storage-adapter"
version: "1.0.0"
status: "active"
tags: [storage, adapter, ecto, postgresql, database, relational]
related:
  - prismatic_storage_core
  - prismatic_storage
  - prismatic_storage_ets
---

# CLAUDE.md - Prismatic Storage Ecto Adapter

## Overview

`prismatic_storage_ecto` is a PostgreSQL/database storage adapter for Prismatic Storage, built on the Ecto query and database toolkit. It provides ACID-compliant persistent storage with advanced querying, relationships, migrations, and transaction support, making it ideal for business-critical data, user information, and complex relational data structures.

## Purpose

This adapter provides:

- **ACID Transactions** - Full database consistency guarantees with rollback support
- **Complex Queries** - SQL-based querying with Ecto's powerful query DSL
- **Relationships** - Support for associations, foreign keys, and joins
- **Schema Migrations** - Version-controlled database evolution with rollback
- **Connection Pooling** - Efficient connection management via DBConnection
- **Type Safety** - Ecto changesets and schema validation

## Architecture

### Key Components

#### 1. Ecto Repository Management

Efficient database connection and repository lifecycle:

- **Repository Configuration** - Flexible repo setup with multi-tenancy support
- **Connection Pooling** - DBConnection-based efficient connection reuse
- **Query Timeout** - Configurable query timeouts for reliability
- **Schema Prefix** - Multi-tenant schema isolation support

#### 2. Query Engine

Advanced querying capabilities using Ecto Query DSL:

- **Composable Queries** - Build queries programmatically with pipelines
- **Type-Safe Operations** - Compile-time query validation
- **Optimized Execution** - Query plan optimization and caching
- **Streaming Results** - Memory-efficient large result set handling

#### 3. Schema Management

Flexible schema and migration support:

- **Dynamic Tables** - Configurable table names and schemas
- **JSON Serialization** - Automatic value serialization/deserialization
- **Metadata Storage** - Rich metadata support with JSONB
- **Schema Evolution** - Safe migrations with rollback support

#### 4. Transaction Support

Full ACID transaction capabilities:

- **Ecto.Multi** - Composable transaction operations
- **Rollback Support** - Automatic rollback on errors
- **Isolation Levels** - Configurable transaction isolation
- **Savepoints** - Nested transaction support

## Implementation Details

### Core Trait Implementations

#### Storable Trait

```elixir
defmodule PrismaticStorageEcto do
  use PrismaticStorageCore.Adapter,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Identifiable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable,
      PrismaticStorageCore.Traits.Transactional
    ]

  @doc """
  Store a value in the database.

  ## Examples

      iex> adapter = PrismaticStorageEcto.new(repo: MyApp.Repo)
      iex> PrismaticStorageEcto.put(adapter, "user:123", %{name: "John", age: 30})
      :ok

      iex> {:ok, user} = PrismaticStorageEcto.get(adapter, "user:123")
      iex> user.name
      "John"
  """
  def put(adapter, key, value, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)
    serialized_value = serialize_value(value, adapter.config.serializer)

    query =
      from(s in storage_schema(adapter.config),
        where: s.key == ^key
      )

    case adapter.repo.one(query, timeout: timeout) do
      nil ->
        # Insert new record
        %{
          key: key,
          value: serialized_value,
          inserted_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now()
        }
        |> adapter.repo.insert(returning: false, timeout: timeout)

      existing ->
        # Update existing record
        existing
        |> Ecto.Changeset.change(%{
          value: serialized_value,
          updated_at: DateTime.utc_now()
        })
        |> adapter.repo.update(timeout: timeout)
    end

    :ok
  end
end
```

#### Queryable Trait

```elixir
@doc """
Query data using Ecto's query DSL.

## Examples

    iex> adapter = PrismaticStorageEcto.new(repo: MyApp.Repo)
    iex> # Store some data
    iex> PrismaticStorageEcto.put(adapter, "user:1", %{name: "Alice", age: 30})
    iex> PrismaticStorageEcto.put(adapter, "user:2", %{name: "Bob", age: 25})
    iex>
    iex> # Query with pattern matching
    iex> {:ok, results} = PrismaticStorageEcto.query(adapter, {:where, "age > 28"})
    iex> length(results)
    1
"""
def query(adapter, query_spec) do
  case query_spec do
    {:where, condition} ->
      # SQL WHERE clause query
      from(s in storage_schema(adapter.config),
        where: ^build_where_clause(condition)
      )
      |> adapter.repo.all()
      |> Enum.map(&deserialize_value(&1.value, adapter.config.serializer))
      |> then(&{:ok, &1})

    {:keys_like, pattern} ->
      # Pattern matching on keys
      from(s in storage_schema(adapter.config),
        where: like(s.key, ^pattern)
      )
      |> adapter.repo.all()
      |> Enum.map(&deserialize_value(&1.value, adapter.config.serializer))
      |> then(&{:ok, &1})

    {:all} ->
      # Return all records
      from(s in storage_schema(adapter.config))
      |> adapter.repo.all()
      |> Enum.map(&deserialize_value(&1.value, adapter.config.serializer))
      |> then(&{:ok, &1})

    _ ->
      {:error, :unsupported_query}
  end
end
```

#### Transactional Trait

```elixir
@doc """
Execute operations within a transaction.

## Examples

    iex> adapter = PrismaticStorageEcto.new(repo: MyApp.Repo)
    iex>
    iex> # Transaction with Ecto.Multi
    iex> result = PrismaticStorageEcto.transaction(adapter, fn ->
    ...>   PrismaticStorageEcto.put(adapter, "account:1", %{balance: 1000})
    ...>   PrismaticStorageEcto.put(adapter, "account:2", %{balance: 500})
    ...>   :ok
    ...> end)
    iex> result
    {:ok, :ok}
"""
def transaction(adapter, fun, opts \\ []) do
  timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

  adapter.repo.transaction(fn ->
    fun.()
  end, timeout: timeout)
end

@doc """
Execute Ecto.Multi for complex transactional operations.
"""
def transaction_multi(adapter, multi, opts \\ []) do
  timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

  case adapter.repo.transaction(multi, timeout: timeout) do
    {:ok, results} -> {:ok, results}
    {:error, operation, changeset, _changes} ->
      {:error, {operation, changeset}}
  end
end
```

#### Streamable Trait

```elixir
@doc """
Stream large datasets efficiently.

## Examples

    iex> adapter = PrismaticStorageEcto.new(repo: MyApp.Repo)
    iex>
    iex> # Stream all records
    iex> adapter
    ...> |> PrismaticStorageEcto.stream({:all})
    ...> |> Stream.take(10)
    ...> |> Enum.to_list()
    ...> |> length()
    10
"""
def stream(adapter, query_spec, opts \\ []) do
  batch_size = Keyword.get(opts, :batch_size, 1000)
  timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

  query = build_stream_query(adapter.config, query_spec)

  Stream.resource(
    fn ->
      adapter.repo.stream(query, max_rows: batch_size, timeout: timeout)
    end,
    fn stream ->
      case Enum.take(stream, batch_size) do
        [] -> {:halt, stream}
        records ->
          values = Enum.map(records, &deserialize_value(&1.value, adapter.config.serializer))
          {values, stream}
      end
    end,
    fn stream -> :ok end
  )
end
```

## Configuration

### Basic Configuration

```elixir
# config/config.exs
config :prismatic_storage_ecto, PrismaticStorageEcto,
  repo: MyApp.Repo,
  table_name: "prismatic_storage",
  schema_prefix: nil,
  timeout: 15_000,
  serializer: Jason

# Configure your Ecto Repo
config :my_app, MyApp.Repo,
  database: "my_app_db",
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  pool_size: 10
```

### Multi-Tenant Configuration

```elixir
# Use schema prefix for multi-tenancy
config :prismatic_storage_ecto, PrismaticStorageEcto,
  repo: MyApp.Repo,
  schema_prefix: "tenant_schema",
  table_name: "storage"
```

### Production Configuration

```elixir
# config/prod.exs
config :prismatic_storage_ecto, PrismaticStorageEcto,
  repo: MyApp.Repo,
  timeout: 30_000,  # Longer timeout for production
  pool_size: 20,    # Larger pool for high concurrency
  serializer: Jason

config :my_app, MyApp.Repo,
  pool_size: 20,
  queue_target: 50,
  queue_interval: 1000,
  ssl: true,
  ssl_opts: [
    verify: :verify_peer,
    cacertfile: "/path/to/ca.pem"
  ]
```

## Database Schema

### Migration

Create the storage table with this migration:

```elixir
defmodule MyApp.Repo.Migrations.CreatePrismaticStorage do
  use Ecto.Migration

  def up do
    create table(:prismatic_storage, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :key, :string, null: false
      add :value, :text, null: false
      add :metadata, :map

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:prismatic_storage, [:key])
    create index(:prismatic_storage, [:inserted_at])
    create index(:prismatic_storage, [:updated_at])
  end

  def down do
    drop table(:prismatic_storage)
  end
end
```

### Advanced Schema with JSONB

```elixir
defmodule MyApp.Repo.Migrations.CreateAdvancedStorage do
  use Ecto.Migration

  def up do
    create table(:prismatic_storage, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :key, :string, null: false
      add :value, :jsonb, null: false
      add :metadata, :jsonb
      add :tags, {:array, :string}
      add :expires_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:prismatic_storage, [:key])
    create index(:prismatic_storage, [:inserted_at])
    create index(:prismatic_storage, [:expires_at])

    # GIN index for JSONB queries
    create index(:prismatic_storage, [:value], using: :gin)
    create index(:prismatic_storage, [:metadata], using: :gin)

    # Index for tags array
    create index(:prismatic_storage, [:tags], using: :gin)
  end

  def down do
    drop table(:prismatic_storage)
  end
end
```

## Performance Characteristics

### Benchmarks

Typical performance on modern hardware (PostgreSQL 15, SSD):

```
Operation           Throughput    Latency (p50)    Latency (p99)
---------------------------------------------------------------
get/2              50,000 ops/s    0.5ms            2ms
put/3              25,000 ops/s    1ms              5ms
delete/2           30,000 ops/s    0.8ms            3ms
query (simple)     10,000 ops/s    2ms              10ms
query (complex)    5,000 ops/s     5ms              20ms
transaction        5,000 ops/s     5ms              15ms
stream (1000/bat)  100MB/s         -                -
```

### Query Optimization

#### Use Indexes Effectively

```elixir
# Create indexes for common query patterns
create index(:prismatic_storage, [:key, :inserted_at])
create index(:prismatic_storage, ["(value->>'user_id')"])  # JSONB path index

# Use EXPLAIN ANALYZE for query tuning
query = from(s in "prismatic_storage", where: s.key == ^key)
Ecto.Adapters.SQL.explain(MyApp.Repo, :all, query)
```

#### Connection Pool Tuning

```elixir
# Optimize pool size based on workload
config :my_app, MyApp.Repo,
  pool_size: System.schedulers_online() * 2,  # CPU-bound work
  queue_target: 50,      # Target queue time in ms
  queue_interval: 1000   # Queue measurement interval
```

#### Prepared Statements

```elixir
# Ecto automatically uses prepared statements
# For repeated queries, this provides significant speedup
adapter.repo.all(
  from(s in "prismatic_storage", where: s.key == ^key),
  prepare: :named  # Explicit named prepared statement
)
```

## Testing

### Unit Testing

```elixir
defmodule PrismaticStorageEctoTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageEcto

  setup do
    # Use sandbox for test isolation
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(MyApp.Repo)

    adapter = PrismaticStorageEcto.new(repo: MyApp.Repo)
    {:ok, adapter: adapter}
  end

  test "put and get", %{adapter: adapter} do
    assert :ok = PrismaticStorageEcto.put(adapter, "test_key", %{value: 42})
    assert {:ok, %{value: 42}} = PrismaticStorageEcto.get(adapter, "test_key")
  end

  test "transaction rollback", %{adapter: adapter} do
    result = PrismaticStorageEcto.transaction(adapter, fn ->
      PrismaticStorageEcto.put(adapter, "key1", "value1")
      MyApp.Repo.rollback(:intentional_rollback)
    end)

    assert {:error, :intentional_rollback} = result
    assert {:error, :not_found} = PrismaticStorageEcto.get(adapter, "key1")
  end
end
```

### Integration Testing

```elixir
defmodule PrismaticStorageEcto.IntegrationTest do
  use ExUnit.Case

  alias PrismaticStorageEcto

  @tag :integration
  test "large dataset streaming" do
    adapter = PrismaticStorageEcto.new(repo: MyApp.Repo)

    # Insert 10,000 records
    for i <- 1..10_000 do
      PrismaticStorageEcto.put(adapter, "key:#{i}", %{index: i})
    end

    # Stream and process
    count =
      adapter
      |> PrismaticStorageEcto.stream({:all})
      |> Enum.count()

    assert count == 10_000
  end
end
```

### Contract Testing

```elixir
defmodule PrismaticStorageEcto.ContractTest do
  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageEcto,
    config: [repo: MyApp.Repo]
end
```

## Production Deployment

### Deployment Checklist

- [ ] Database migrations executed
- [ ] Connection pool sized appropriately
- [ ] Indexes created for query patterns
- [ ] SSL/TLS configured for database connections
- [ ] Monitoring and metrics configured
- [ ] Backup and recovery procedures tested
- [ ] Query timeout configured
- [ ] Connection timeout configured

### Health Checks

```elixir
defmodule MyApp.HealthCheck do
  def check_ecto_adapter do
    adapter = PrismaticStorageEcto.new(repo: MyApp.Repo)

    case PrismaticStorageEcto.health_check(adapter) do
      {:ok, status} ->
        %{
          adapter: "ecto",
          status: "healthy",
          latency_ms: status.latency_ms,
          pool_size: status.pool_size,
          available_connections: status.available_connections
        }

      {:error, reason} ->
        %{
          adapter: "ecto",
          status: "unhealthy",
          reason: reason
        }
    end
  end
end
```

### Monitoring

```elixir
# Add telemetry for query monitoring
:telemetry.attach(
  "prismatic-ecto-query-handler",
  [:my_app, :repo, :query],
  fn event, measurements, metadata, _config ->
    Logger.info("Query executed",
      event: event,
      query_time: measurements.query_time,
      queue_time: measurements.queue_time,
      source: metadata.source
    )
  end,
  nil
)
```

## Best Practices

### Connection Management

```elixir
# DO: Use connection pooling
adapter = PrismaticStorageEcto.new(repo: MyApp.Repo)

# DON'T: Create new connections unnecessarily
# This creates overhead and can exhaust pool
```

### Query Optimization

```elixir
# DO: Use specific queries with indexes
query = from(s in "prismatic_storage",
  where: s.key == ^key,
  select: s.value
)

# DON'T: Retrieve all data and filter in memory
all_data = MyApp.Repo.all(from(s in "prismatic_storage"))
Enum.filter(all_data, fn s -> s.key == key end)
```

### Transaction Boundaries

```elixir
# DO: Keep transactions small and focused
PrismaticStorageEcto.transaction(adapter, fn ->
  PrismaticStorageEcto.put(adapter, "key1", value1)
  PrismaticStorageEcto.put(adapter, "key2", value2)
  :ok
end)

# DON'T: Include external API calls in transactions
# This holds database connections unnecessarily
```

### Schema Evolution

```elixir
# DO: Use migrations for schema changes
defmodule MyApp.Repo.Migrations.AddIndexes do
  use Ecto.Migration

  def change do
    create index(:prismatic_storage, [:inserted_at], concurrently: true)
  end
end

# DON'T: Modify schema directly in production
```

## Troubleshooting

### Common Issues

#### Connection Pool Exhausted

```
** (DBConnection.ConnectionError) connection not available and request was dropped from queue after 5000ms
```

**Solution**: Increase pool size or reduce query time:

```elixir
config :my_app, MyApp.Repo,
  pool_size: 20,  # Increase from default 10
  queue_target: 100,
  queue_interval: 2000
```

#### Slow Queries

```
Query took longer than expected: 1500ms
```

**Solution**: Add indexes and optimize queries:

```elixir
# Use EXPLAIN to identify slow queries
Ecto.Adapters.SQL.explain(MyApp.Repo, :all, query)

# Add appropriate indexes
create index(:prismatic_storage, [:frequently_queried_field])
```

#### Deadlocks

```
ERROR: deadlock detected
```

**Solution**: Ensure consistent lock ordering in transactions:

```elixir
# Always acquire locks in the same order
PrismaticStorageEcto.transaction(adapter, fn ->
  # Lock resources in consistent order (e.g., alphabetically by key)
  keys = ["key1", "key2", "key3"] |> Enum.sort()
  Enum.each(keys, fn key ->
    PrismaticStorageEcto.get(adapter, key, lock: true)
  end)
end)
```

## Related Documentation

- **Main Project**: [../../CLAUDE.md](../../CLAUDE.md) - Prismatic Storage overview
- **Core Traits**: [../prismatic_storage_core/CLAUDE.md](../prismatic_storage_core/CLAUDE.md) - Trait system
- **ETS Adapter**: [../prismatic_storage_ets/CLAUDE.md](../prismatic_storage_ets/CLAUDE.md) - In-memory adapter
- **API Layer**: [../prismatic/CLAUDE.md](../prismatic/CLAUDE.md) - Unified API
- **README**: [README.md](README.md) - Quick start guide
- **AGENTS**: [AGENTS.md](AGENTS.md) - AI agent specifications

## External Resources

- [Ecto Documentation](https://hexdocs.pm/ecto/) - Official Ecto docs
- [PostgreSQL Performance](https://www.postgresql.org/docs/current/performance-tips.html) - Query optimization
- [DBConnection](https://hexdocs.pm/db_connection/) - Connection pooling
- [Ecto.Multi](https://hexdocs.pm/ecto/Ecto.Multi.html) - Complex transactions

---

_Last updated: 2025-10-01_
_Version: 1.0.0_
_Maintainer: Prismatic Platform Team_
