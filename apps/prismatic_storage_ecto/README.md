# Prismatic Storage Ecto - Database Persistence Adapter
## 📑 Navigation

- **[← Back to Apps](../README.md)** - All applications
- **[← Project Root](../../README.md)** - Project documentation
- **[Architecture Guide](../../CLAUDE.md)** - System architecture
- **[Knowledge Base](../../.claude/knowledge/README.md)** - Knowledge repository



A robust database persistence adapter for Prismatic Storage, built on Ecto and PostgreSQL. This adapter provides ACID transactions, complex queries, data relationships, and reliable persistent storage for your applications.

[![Hex Version](https://img.shields.io/hexpm/v/prismatic_storage_ecto.svg)](https://hex.pm/packages/prismatic_storage_ecto)
[![Documentation](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/prismatic_storage_ecto/)

## Overview

Prismatic Storage Ecto leverages the power of Ecto and PostgreSQL to provide enterprise-grade persistent storage with full ACID compliance, advanced querying capabilities, and seamless integration with your existing database infrastructure.

## Key Features

- **💾 ACID Transactions** - Full transaction support with rollback capabilities
- **🔍 Advanced Queries** - SQL-powered complex queries and aggregations
- **🔗 Relationships** - Support for data relationships and foreign keys
- **📈 Scalability** - Battle-tested PostgreSQL performance and reliability
- **🌊 Streaming** - Efficient streaming for large datasets
- **🔒 Data Integrity** - Constraints, validations, and data consistency
- **📈 Monitoring** - Built-in query metrics and connection pool monitoring

## Installation

Add `prismatic_storage_ecto` to your list of dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_storage_ecto, "~> 0.1.0"},
    {:ecto_sql, "~> 3.10"},
    {:postgrex, "~> 0.17"}
  ]
end
```

## Quick Start

### Database Setup

First, create the storage table in your database:

```sql
CREATE TABLE prismatic_storage (
  key VARCHAR(255) PRIMARY KEY,
  value JSONB NOT NULL,
  inserted_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  expires_at TIMESTAMP WITH TIME ZONE,
  metadata JSONB DEFAULT '{}'
);

-- Create indexes for better performance
CREATE INDEX idx_prismatic_storage_expires_at ON prismatic_storage(expires_at);
CREATE INDEX idx_prismatic_storage_metadata ON prismatic_storage USING GIN(metadata);
CREATE INDEX idx_prismatic_storage_updated_at ON prismatic_storage(updated_at);
```

### Basic Configuration

```elixir
# config/config.exs
config :my_app, MyApp.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "my_app_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  pool_size: 10

# Configure Prismatic Storage Ecto adapter
config :prismatic_storage,
  adapters: [
    database: {PrismaticStorageEcto, [
      repo: MyApp.Repo,
      table: "prismatic_storage",
      primary_key: "key"
    ]}
  ]
```

### Basic Usage

```elixir
# Create adapter instance
adapter = PrismaticStorageEcto.new([
  repo: MyApp.Repo,
  table: "prismatic_storage"
])

# Store data
user_data = %{name: "John Doe", email: "john@example.com", active: true}
PrismaticStorageEcto.put(adapter, "user:123", user_data)

# Retrieve data
{:ok, user} = PrismaticStorageEcto.get(adapter, "user:123")

# Store with expiration
PrismaticStorageEcto.put(adapter, "session:abc", session_data, expires_at: DateTime.add(DateTime.utc_now(), 3600))

# Delete data
PrismaticStorageEcto.delete(adapter, "user:123")
```

## Configuration

### Adapter Configuration

```elixir
adapter = PrismaticStorageEcto.new([
  # Required: Ecto repository
  repo: MyApp.Repo,

  # Optional: Custom table name (default: "prismatic_storage")
  table: "my_storage_table",

  # Optional: Primary key column (default: "key")
  primary_key: "id",

  # Optional: Connection pool settings
  pool_size: 20,
  queue_target: 50,
  queue_interval: 1000,

  # Optional: Query timeout (default: 15_000ms)
  timeout: 30_000,

  # Optional: Enable query logging
  log_queries: true,

  # Optional: JSON encoding/decoding
  json_library: Jason
])
```

### Production Configuration

```elixir
config :my_app, MyApp.Repo,
  username: System.get_env("DATABASE_USERNAME"),
  password: System.get_env("DATABASE_PASSWORD"),
  hostname: System.get_env("DATABASE_HOST"),
  port: String.to_integer(System.get_env("DATABASE_PORT") || "5432"),
  database: System.get_env("DATABASE_NAME"),
  pool_size: String.to_integer(System.get_env("DATABASE_POOL_SIZE") || "20"),
  queue_target: 50,
  queue_interval: 1000,
  timeout: 30_000,
  ssl: true,
  ssl_opts: [
    verify: :verify_peer,
    cacerts: :public_key.cacerts_get(),
    server_name_indication: String.to_charlist(System.get_env("DATABASE_HOST")),
    customize_hostname_check: [
      match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
    ]
  ]
```

## Core Operations

### Basic CRUD Operations

```elixir
# Store data
:ok = PrismaticStorageEcto.put(adapter, "user:123", %{
  name: "John Doe",
  email: "john@example.com",
  created_at: DateTime.utc_now()
})

# Store with metadata
:ok = PrismaticStorageEcto.put(adapter, "user:123", user_data, [
  metadata: %{source: "api", version: "1.0"},
  expires_at: DateTime.add(DateTime.utc_now(), 86400)
])

# Retrieve data
{:ok, user} = PrismaticStorageEcto.get(adapter, "user:123")
{:error, :not_found} = PrismaticStorageEcto.get(adapter, "nonexistent")

# Update data
:ok = PrismaticStorageEcto.put(adapter, "user:123", updated_user_data)

# Delete data
:ok = PrismaticStorageEcto.delete(adapter, "user:123")
```

### Batch Operations

```elixir
# Batch insert/update
items = [
  {"user:123", %{name: "John", email: "john@example.com"}},
  {"user:124", %{name: "Jane", email: "jane@example.com"}},
  {"user:125", %{name: "Bob", email: "bob@example.com"}}
]

:ok = PrismaticStorageEcto.put_batch(adapter, items)

# Batch retrieve
keys = ["user:123", "user:124", "user:125"]
{:ok, results} = PrismaticStorageEcto.get_batch(adapter, keys)
# Returns: [{"user:123", user_data}, {"user:124", user_data}, ...]
```

### Query Operations

```elixir
# Find all active users
{:ok, active_users} = PrismaticStorageEcto.query(adapter, {
  :where,
  "value->>'active' = 'true'"
})

# Find users created in the last week
{:ok, recent_users} = PrismaticStorageEcto.query(adapter, {
  :where,
  "inserted_at > NOW() - INTERVAL '7 days'"
})

# Complex query with joins and aggregations
{:ok, user_stats} = PrismaticStorageEcto.query(adapter, {
  :custom,
  """
  SELECT
    value->>'department' as department,
    COUNT(*) as user_count,
    AVG((value->>'age')::int) as avg_age
  FROM prismatic_storage
  WHERE key LIKE 'user:%'
    AND value->>'active' = 'true'
  GROUP BY value->>'department'
  ORDER BY user_count DESC
  """
})

# Count operations
{:ok, total_users} = PrismaticStorageEcto.count(adapter)
{:ok, active_users} = PrismaticStorageEcto.count(adapter, "value->>'active' = 'true'")
```

### Streaming Operations

```elixir
# Stream all data
stream = PrismaticStorageEcto.stream(adapter, batch_size: 1000)

# Process large datasets efficiently
stream
|> Stream.filter(fn {key, _value} -> String.starts_with?(key, "user:") end)
|> Stream.map(fn {key, value} -> transform_user_data(key, value) end)
|> Stream.chunk_every(100)
|> Enum.each(&process_user_batch/1)

# Stream with query filter
user_stream = PrismaticStorageEcto.stream(adapter, [
  filter: "key LIKE 'user:%' AND value->>'active' = 'true'",
  batch_size: 500
])

user_stream
|> Enum.take(1000)
|> Enum.each(&send_notification/1)
```

## Advanced Features

### Transactions

```elixir
# Simple transaction
{:ok, result} = PrismaticStorageEcto.transaction(adapter, fn ->
  PrismaticStorageEcto.put(adapter, "user:123", user_data)
  PrismaticStorageEcto.put(adapter, "profile:123", profile_data)
  PrismaticStorageEcto.delete(adapter, "temp:123")
  :success
end)

# Transaction with error handling
result = PrismaticStorageEcto.transaction(adapter, fn ->
  case PrismaticStorageEcto.get(adapter, "account:123") do
    {:ok, account} ->
      updated_account = update_balance(account, -100)
      PrismaticStorageEcto.put(adapter, "account:123", updated_account)

      transaction_record = create_transaction_record(account, -100)
      PrismaticStorageEcto.put(adapter, "transaction:#{transaction_record.id}", transaction_record)

      {:ok, transaction_record}

    {:error, :not_found} ->
      {:error, :account_not_found}
  end
end)

case result do
  {:ok, {:ok, transaction}} -> IO.puts("Transaction successful: #{transaction.id}")
  {:ok, {:error, reason}} -> IO.puts("Transaction failed: #{reason}")
  {:error, reason} -> IO.puts("Database error: #{reason}")
end
```

### Data Expiration

```elixir
# Store with automatic expiration
expires_at = DateTime.add(DateTime.utc_now(), 3600)  # 1 hour
PrismaticStorageEcto.put(adapter, "session:abc", session_data, expires_at: expires_at)

# Clean up expired entries
expired_count = PrismaticStorageEcto.cleanup_expired(adapter)
IO.puts("Removed #{expired_count} expired entries")

# Schedule automatic cleanup
defmodule MyApp.StorageCleanup do
  use GenServer

  def start_link(adapter) do
    GenServer.start_link(__MODULE__, adapter, name: __MODULE__)
  end

  def init(adapter) do
    schedule_cleanup()
    {:ok, adapter}
  end

  def handle_info(:cleanup, adapter) do
    PrismaticStorageEcto.cleanup_expired(adapter)
    schedule_cleanup()
    {:noreply, adapter}
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, :timer.hours(1))
  end
end
```

### JSON Querying

```elixir
# PostgreSQL JSON operations
{:ok, users_by_city} = PrismaticStorageEcto.query(adapter, {
  :where,
  "value->>'city' = 'San Francisco'"
})

# Nested JSON queries
{:ok, premium_users} = PrismaticStorageEcto.query(adapter, {
  :where,
  "value->'subscription'->>'tier' = 'premium'"
})

# JSON array queries
{:ok, users_with_skills} = PrismaticStorageEcto.query(adapter, {
  :where,
  "value->'skills' ? 'elixir'"
})

# Complex JSON aggregations
{:ok, skill_stats} = PrismaticStorageEcto.query(adapter, {
  :custom,
  """
  SELECT
    skill,
    COUNT(*) as user_count
  FROM prismatic_storage,
       jsonb_array_elements_text(value->'skills') as skill
  WHERE key LIKE 'user:%'
  GROUP BY skill
  ORDER BY user_count DESC
  LIMIT 10
  """
})
```

## Use Cases

### User Data Storage

```elixir
defmodule MyApp.UserStore do
  @adapter PrismaticStorageEcto.new([
    repo: MyApp.Repo,
    table: "user_storage"
  ])

  def create_user(user_data) do
    user_id = generate_user_id()
    key = "user:#{user_id}"

    enriched_data = Map.merge(user_data, %{
      id: user_id,
      created_at: DateTime.utc_now(),
      active: true
    })

    case PrismaticStorageEcto.put(@adapter, key, enriched_data) do
      :ok -> {:ok, user_id}
      error -> error
    end
  end

  def get_user(user_id) do
    PrismaticStorageEcto.get(@adapter, "user:#{user_id}")
  end

  def update_user(user_id, updates) do
    key = "user:#{user_id}"

    case PrismaticStorageEcto.get(@adapter, key) do
      {:ok, current_user} ->
        updated_user = Map.merge(current_user, Map.put(updates, :updated_at, DateTime.utc_now()))
        PrismaticStorageEcto.put(@adapter, key, updated_user)

      error -> error
    end
  end

  def list_active_users do
    {:ok, users} = PrismaticStorageEcto.query(@adapter, {
      :where,
      "key LIKE 'user:%' AND value->>'active' = 'true'"
    })

    Enum.map(users, fn {_key, user_data} -> user_data end)
  end
end
```

### Configuration Storage

```elixir
defmodule MyApp.ConfigStore do
  @adapter PrismaticStorageEcto.new([
    repo: MyApp.Repo,
    table: "app_config"
  ])

  def get_config(key, default \\ nil) do
    case PrismaticStorageEcto.get(@adapter, "config:#{key}") do
      {:ok, value} -> value
      {:error, :not_found} -> default
    end
  end

  def set_config(key, value) do
    PrismaticStorageEcto.put(@adapter, "config:#{key}", value, [
      metadata: %{
        updated_by: "system",
        updated_at: DateTime.utc_now()
      }
    ])
  end

  def get_all_config do
    {:ok, configs} = PrismaticStorageEcto.query(@adapter, {
      :where,
      "key LIKE 'config:%'"
    })

    Enum.into(configs, %{}, fn {"config:" <> key, value} -> {key, value} end)
  end
end
```

### Audit Log Storage

```elixir
defmodule MyApp.AuditLog do
  @adapter PrismaticStorageEcto.new([
    repo: MyApp.Repo,
    table: "audit_logs"
  ])

  def log_action(user_id, action, resource, metadata \\ %{}) do
    log_id = generate_log_id()
    timestamp = DateTime.utc_now()

    log_entry = %{
      id: log_id,
      user_id: user_id,
      action: action,
      resource: resource,
      metadata: metadata,
      timestamp: timestamp,
      ip_address: get_client_ip(),
      user_agent: get_user_agent()
    }

    PrismaticStorageEcto.put(@adapter, "audit:#{log_id}", log_entry, [
      metadata: %{indexed_at: timestamp}
    ])
  end

  def get_user_activity(user_id, limit \\ 100) do
    {:ok, logs} = PrismaticStorageEcto.query(@adapter, {
      :custom,
      """
      SELECT key, value
      FROM prismatic_storage
      WHERE key LIKE 'audit:%'
        AND value->>'user_id' = $1
      ORDER BY value->>'timestamp' DESC
      LIMIT $2
      """,
      [user_id, limit]
    })

    Enum.map(logs, fn {_key, log_data} -> log_data end)
  end

  def get_activity_summary(start_date, end_date) do
    {:ok, summary} = PrismaticStorageEcto.query(@adapter, {
      :custom,
      """
      SELECT
        value->>'action' as action,
        COUNT(*) as count,
        COUNT(DISTINCT value->>'user_id') as unique_users
      FROM prismatic_storage
      WHERE key LIKE 'audit:%'
        AND (value->>'timestamp')::timestamp >= $1
        AND (value->>'timestamp')::timestamp <= $2
      GROUP BY value->>'action'
      ORDER BY count DESC
      """,
      [start_date, end_date]
    })

    summary
  end
end
```

## Testing

### Unit Tests

```elixir
defmodule PrismaticStorageEctoTest do
  use ExUnit.Case
  use PrismaticStorageCore.ContractTest,
    adapter_module: PrismaticStorageEcto,
    traits: [
      PrismaticStorageCore.Traits.Storable,
      PrismaticStorageCore.Traits.Queryable,
      PrismaticStorageCore.Traits.Streamable,
      PrismaticStorageCore.Traits.Transactional
    ]

  setup do
    # Use test database
    adapter = PrismaticStorageEcto.new([
      repo: MyApp.TestRepo,
      table: "test_storage"
    ])

    # Clean up before each test
    Ecto.Adapters.SQL.query!(MyApp.TestRepo, "TRUNCATE TABLE test_storage", [])

    {:ok, adapter: adapter}
  end

  test "stores and retrieves JSON data", %{adapter: adapter} do
    data = %{name: "John", age: 30, skills: ["elixir", "postgresql"]}

    assert :ok = PrismaticStorageEcto.put(adapter, "user:123", data)
    assert {:ok, ^data} = PrismaticStorageEcto.get(adapter, "user:123")
  end

  test "supports complex queries", %{adapter: adapter} do
    # Setup test data
    users = [
      {"user:1", %{name: "John", city: "SF", active: true}},
      {"user:2", %{name: "Jane", city: "NYC", active: true}},
      {"user:3", %{name: "Bob", city: "SF", active: false}}
    ]

    PrismaticStorageEcto.put_batch(adapter, users)

    # Query active users in SF
    {:ok, sf_users} = PrismaticStorageEcto.query(adapter, {
      :where,
      "value->>'city' = 'SF' AND value->>'active' = 'true'"
    })

    assert length(sf_users) == 1
    assert {"user:1", %{name: "John"}} = hd(sf_users)
  end
end
```

### Integration Tests

```elixir
defmodule PrismaticStorageEctoIntegrationTest do
  use ExUnit.Case

  @moduletag :integration

  setup_all do
    # Start test database
    {:ok, _} = MyApp.TestRepo.start_link()

    # Create test schema
    Ecto.Adapters.SQL.query!(MyApp.TestRepo, """
      CREATE TABLE IF NOT EXISTS integration_storage (
        key VARCHAR(255) PRIMARY KEY,
        value JSONB NOT NULL,
        inserted_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
        updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
        expires_at TIMESTAMP WITH TIME ZONE,
        metadata JSONB DEFAULT '{}'
      )
    """, [])

    adapter = PrismaticStorageEcto.new([
      repo: MyApp.TestRepo,
      table: "integration_storage"
    ])

    {:ok, adapter: adapter}
  end

  test "handles large datasets efficiently", %{adapter: adapter} do
    # Insert large dataset
    large_dataset = for i <- 1..10_000 do
      {"item:#{i}", %{id: i, data: "large_data_#{i}", timestamp: DateTime.utc_now()}}
    end

    {time, :ok} = :timer.tc(fn ->
      PrismaticStorageEcto.put_batch(adapter, large_dataset)
    end)

    IO.puts("Inserted 10,000 items in #{time / 1_000} ms")
    assert time < 5_000_000  # Should complete in under 5 seconds

    # Stream and process efficiently
    {time, count} = :timer.tc(fn ->
      adapter
      |> PrismaticStorageEcto.stream(batch_size: 1000)
      |> Enum.count()
    end)

    IO.puts("Streamed #{count} items in #{time / 1_000} ms")
    assert count == 10_000
  end
end
```

## Performance

### Benchmarks

| Operation | Latency | Throughput |
|-----------|---------|------------|
| Single Insert | ~1-5ms | ~200-1000 ops/sec |
| Single Read | ~0.5-2ms | ~500-2000 ops/sec |
| Batch Insert (1000) | ~50-200ms | ~5000-20000 ops/sec |
| Batch Read (1000) | ~10-50ms | ~20000-100000 ops/sec |
| Complex Query | ~5-50ms | Variable |
| Streaming (10K) | ~100-500ms | ~20000-100000 ops/sec |

### Performance Tuning

```elixir
# Optimize connection pool
config :my_app, MyApp.Repo,
  pool_size: 20,              # Increase for high concurrency
  queue_target: 50,           # Queue management
  queue_interval: 1000,       # Queue cleanup interval
  timeout: 30_000,            # Query timeout
  ownership_timeout: 60_000   # Connection ownership timeout

# Optimize PostgreSQL settings
# postgresql.conf:
# shared_buffers = 256MB
# effective_cache_size = 1GB
# random_page_cost = 1.1
# effective_io_concurrency = 200
# max_connections = 100
```

## Monitoring

### Telemetry Events

```elixir
# Ecto query events
[:my_app, :repo, :query]

# Prismatic Storage Ecto events
[:prismatic_storage_ecto, :operation, :start]
[:prismatic_storage_ecto, :operation, :stop]
[:prismatic_storage_ecto, :batch_operation, :start]
[:prismatic_storage_ecto, :batch_operation, :stop]
[:prismatic_storage_ecto, :transaction, :start]
[:prismatic_storage_ecto, :transaction, :stop]
```

### Metrics Collection

```elixir
defmodule MyApp.Telemetry do
  import Telemetry.Metrics

  def metrics do
    [
      # Database query metrics
      summary("my_app.repo.query.total_time",
        unit: {:native, :millisecond},
        tags: [:source, :command]
      ),

      # Storage operation metrics
      summary("prismatic_storage_ecto.operation.duration",
        unit: {:native, :millisecond},
        tags: [:operation, :table]
      ),

      # Connection pool metrics
      last_value("my_app.repo.pool.size"),
      last_value("my_app.repo.pool.checked_out"),

      # Error rates
      counter("my_app.repo.query.error.count",
        tags: [:source, :error_type]
      )
    ]
  end
end
```

## Production Considerations

### Database Optimization

- **Indexes**: Create appropriate indexes for your query patterns
- **Connection pooling**: Configure pool size based on load
- **Query optimization**: Use EXPLAIN ANALYZE for slow queries
- **Vacuuming**: Regular VACUUM and ANALYZE operations

### High Availability

- **Read replicas**: Use read replicas for scaling read operations
- **Connection failover**: Configure multiple database hosts
- **Backup strategies**: Regular automated backups
- **Monitoring**: Database health and performance monitoring

### Security

- **SSL connections**: Always use SSL in production
- **Credential management**: Use environment variables for secrets
- **Network security**: Restrict database access to application servers
- **Regular updates**: Keep PostgreSQL and dependencies updated

## Dependencies

- `prismatic_storage_core` - Core trait system and protocols
- `ecto_sql` - Ecto SQL adapter
- `postgrex` - PostgreSQL driver
- `jason` - JSON encoding/decoding

## Links

- **[Main Documentation](../../CLAUDE.md)** - Overall project architecture
- **[Storage API Documentation](../prismatic_storage/CLAUDE.md)** - Unified storage interface
- **[Core Foundation Documentation](../prismatic_storage_core/CLAUDE.md)** - Trait system
- **[ETS Adapter Documentation](../prismatic_storage_ets/CLAUDE.md)** - In-memory storage

## License

This project is licensed under the MIT License - see the [LICENSE](../../LICENSE) file for details.

---

_Prismatic Storage Ecto provides enterprise-grade persistent storage with the reliability and performance of PostgreSQL._

