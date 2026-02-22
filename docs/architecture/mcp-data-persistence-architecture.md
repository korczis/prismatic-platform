# MCP Data Persistence and State Management Architecture

**Version**: 1.0.0
**Date**: 2025-10-04
**Author**: Storage Core Architect
**Status**: Design Specification

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [Architecture Overview](#architecture-overview)
3. [Audit Data Persistence](#audit-data-persistence)
4. [State Management Strategy](#state-management-strategy)
5. [Blackboard Integration](#blackboard-integration)
6. [Caching Strategy](#caching-strategy)
7. [Database Schema](#database-schema)
8. [State Migration Framework](#state-migration-framework)
9. [Performance Characteristics](#performance-characteristics)
10. [Implementation Roadmap](#implementation-roadmap)

---

## 1. Executive Summary

The MCP (Multi-agent Coordination Protocol) infrastructure requires a robust data persistence and state management architecture to support:

- **Execution history tracking** for audit, replay, and debugging
- **Hot-swap state migration** for zero-downtime upgrades
- **Multi-tier caching** for performance optimization
- **Event-driven integration** with Blackboard pattern
- **Type-safe state evolution** using GenServer versioning

### Key Design Principles

1. **Separation of Concerns**: Hot state (ETS) vs Cold storage (Database) vs Events (Blackboard)
2. **Compile-time Safety**: @vsn annotations + code_change/3 for state evolution
3. **Performance First**: Multi-tier caching with strategic cache invalidation
4. **Audit Transparency**: Complete execution trail for compliance and debugging
5. **Graceful Degradation**: System continues operating even with storage failures

---

## 2. Architecture Overview

### 2.1 Three-Tier Data Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    Application Layer                             │
│  (MCP.Exec, MCP.State, MCP.Tools, MCP.Manifest)                 │
└─────────────────────────────────────────────────────────────────┘
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                  Persistence Abstraction Layer                   │
│                 (PrismaticStorage Trait System)                  │
└─────────────────────────────────────────────────────────────────┘
                              ▼
        ┌─────────────────────┬─────────────────────┬─────────────────────┐
        ▼                     ▼                     ▼                     ▼
┌──────────────┐      ┌──────────────┐      ┌──────────────┐      ┌──────────────┐
│   Hot Cache  │      │  Warm Cache  │      │ Cold Storage │      │    Events    │
│     (ETS)    │      │   (Redis)    │      │  (Postgres)  │      │ (Blackboard) │
│              │      │              │      │              │      │              │
│ • State      │      │ • Manifests  │      │ • Audit logs │      │ • Real-time  │
│ • Rate limit │      │ • Snapshots  │      │ • Executions │      │ • Pub/Sub    │
│ • Sessions   │      │ • Configs    │      │ • Timeline   │      │ • Analytics  │
└──────────────┘      └──────────────┘      └──────────────┘      └──────────────┘
  Microseconds          Milliseconds           Milliseconds          Async/Stream
```

### 2.2 Data Flow Patterns

#### Write Path (Execution Logging)

```elixir
MCP.Exec.execute(tool, args)
  ├─> [ETS] Store execution state (immediate)
  ├─> [Blackboard] Publish exec_start event (async)
  ├─> Execute tool
  ├─> [ETS] Update state with result (immediate)
  ├─> [Blackboard] Publish exec_complete event (async)
  └─> [Database] Persist audit record (background Task)
```

#### Read Path (State Snapshot)

```elixir
MCP.State.snapshot(scope: :all)
  ├─> [ETS] Read hot state (0.1ms)
  ├─> [Redis] Read cached metrics (1ms) - optional
  ├─> [Database] Query historical data (10ms) - if needed
  └─> Merge results into unified snapshot
```

---

## 3. Audit Data Persistence

### 3.1 Execution History Storage

**Objective**: Complete audit trail of all MCP executions for compliance, debugging, and replay.

#### Data Model: MCP Execution Record

```elixir
defmodule Prismatic.MCP.Schema.Execution do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "mcp_executions" do
    field :execution_id, :string  # Unique execution identifier
    field :tool_name, :string     # e.g., "blackboard.list"
    field :category, :string      # e.g., "blackboard", "agent", "storage"

    # Request data
    field :args, :map             # Tool arguments (JSONB)
    field :dry_run, :boolean      # Execution mode
    field :timeout_ms, :integer   # Configured timeout

    # Execution context
    field :caller_ip, :string     # Client IP address
    field :user_id, :binary_id    # Authenticated user (nullable)
    field :session_id, :string    # Session identifier

    # Results
    field :status, :string        # "pending", "success", "error", "timeout"
    field :result, :map           # Execution result (JSONB, nullable)
    field :error_type, :string    # Error classification (nullable)
    field :error_message, :text   # Error details (nullable)
    field :stacktrace, :text      # Exception stacktrace (nullable)

    # Performance metrics
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :duration_us, :integer  # Microseconds
    field :result_size_bytes, :integer

    # Metadata
    field :metadata, :map         # Extensible metadata (JSONB)

    timestamps()
  end

  @required_fields ~w(execution_id tool_name category args dry_run started_at)a
  @optional_fields ~w(caller_ip user_id session_id timeout_ms status result
                      error_type error_message stacktrace completed_at
                      duration_us result_size_bytes metadata)a

  def changeset(execution, attrs) do
    execution
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, ~w(pending success error timeout))
    |> validate_number(:timeout_ms, greater_than: 0)
    |> unique_constraint(:execution_id)
  end
end
```

#### Timeline Data Structure

**Purpose**: Chronological view of execution history for debugging and analytics.

```elixir
defmodule Prismatic.MCP.Schema.Timeline do
  use Ecto.Schema

  @primary_key {:id, :binary_id, autogenerate: true}

  schema "mcp_timeline" do
    field :timestamp, :utc_datetime_usec
    field :event_type, :string    # "exec_start", "exec_complete", "exec_error"
    field :execution_id, :string
    field :tool_name, :string
    field :category, :string
    field :payload, :map          # Event-specific data (JSONB)

    timestamps(updated_at: false)
  end
end
```

### 3.2 Retention Policies

**Hot Tier (ETS)**:
- **Retention**: Last 1,000 executions OR 1 hour (whichever is smaller)
- **Eviction**: LRU-based when limit reached
- **Purpose**: Immediate access for active monitoring

**Warm Tier (Redis)** - Optional:
- **Retention**: Last 24 hours
- **Eviction**: TTL-based (24h expiry)
- **Purpose**: Recent history queries, dashboard data

**Cold Tier (PostgreSQL)**:
- **Retention**: 90 days default (configurable)
- **Archival**: Move to S3/object storage after 90 days
- **Partitioning**: Monthly partitions for efficient querying

```elixir
# config/config.exs
config :prismatic, Prismatic.MCP.Audit,
  retention: [
    hot: [max_count: 1_000, max_age_seconds: 3_600],
    warm: [ttl_seconds: 86_400],  # 24 hours
    cold: [retention_days: 90, partition: :monthly]
  ],
  archival: [
    enabled: true,
    storage: :s3,
    bucket: "prismatic-mcp-audit-archive",
    compression: :gzip
  ]
```

### 3.3 Replay Data Requirements

**Replay Capability**: Re-execute historical commands for debugging and testing.

```elixir
defmodule Prismatic.MCP.Replay do
  @moduledoc """
  Replay historical MCP executions for debugging and testing.
  """

  @doc """
  Replay a specific execution by ID.

  Options:
  - `:dry_run` - Only show what would be executed (default: true)
  - `:original_context` - Use original execution context (timestamps, etc.)
  - `:override_args` - Override original arguments with new values
  """
  @spec replay(execution_id :: String.t(), opts :: keyword()) ::
    {:ok, result :: map()} | {:error, reason :: term()}
  def replay(execution_id, opts \\ [])

  @doc """
  Replay all executions within a time range.
  """
  @spec replay_range(from :: DateTime.t(), to :: DateTime.t(), opts :: keyword()) ::
    {:ok, results :: [map()]} | {:error, reason :: term()}
  def replay_range(from, to, opts \\ [])

  @doc """
  Replay all executions matching a filter.

  ## Examples

      # Replay all failed executions for a specific tool
      Replay.replay_filter(%{
        tool_name: "blackboard.publish",
        status: "error",
        started_after: ~U[2025-10-01 00:00:00Z]
      })
  """
  @spec replay_filter(filter :: map(), opts :: keyword()) ::
    {:ok, results :: [map()]} | {:error, reason :: term()}
  def replay_filter(filter, opts \\ [])
end
```

**Required Data for Replay**:
1. **Execution ID** - Unique identifier
2. **Tool name** - Which tool to execute
3. **Original arguments** - Input parameters (may be overridden)
4. **Execution context** - Timestamps, caller info (optional for replay)
5. **Expected result** - For comparison/validation

---

## 4. State Management Strategy

### 4.1 Hot-Swap State Migration Patterns

**Objective**: Enable zero-downtime code updates with automatic state transformation.

#### GenServer State Versioning

```elixir
defmodule Prismatic.MCP.Exec.Server do
  use GenServer

  # CRITICAL: Increment @vsn when state structure changes
  @vsn 3  # Current version

  # Current state structure (v3)
  defstruct [
    :queue,              # :queue.queue()
    :running,            # MapSet of execution_ids
    :rate_limiter,       # RateLimiter state
    :config,             # Configuration map
    :metrics,            # Metrics accumulator
    :last_cleanup,       # DateTime of last cleanup
    version: 3           # Explicit version field
  ]

  # State migration from v2 to v3
  # Called automatically during hot code reload
  @impl true
  def code_change(3, old_state, _extra) when is_map(old_state) do
    # v2 -> v3: Added metrics field
    new_state = Map.put(old_state, :metrics, %{
      total_executions: 0,
      total_errors: 0,
      total_duration_us: 0
    })
    {:ok, new_state}
  end

  # State migration from v1 to v2
  def code_change(2, old_state, _extra) when is_tuple(old_state) do
    # v1 was a tuple: {queue, running, config}
    {queue, running, config} = old_state

    new_state = %__MODULE__{
      queue: queue,
      running: running,
      config: config,
      rate_limiter: Prismatic.MCP.RateLimiter.new(config),
      last_cleanup: DateTime.utc_now(),
      version: 2
    }
    {:ok, new_state}
  end

  # Downgrade: v3 -> v2
  def code_change(2, state, :down) do
    # Remove metrics field when downgrading
    {:ok, Map.delete(state, :metrics)}
  end

  # Unknown version migration
  def code_change(_old_vsn, state, _extra) do
    # Fallback: attempt to continue with current state
    # Log warning for investigation
    require Logger
    Logger.warning("Unknown state version in code_change, using current state")
    {:ok, state}
  end
end
```

#### State Evolution Testing

```elixir
defmodule Prismatic.MCP.Exec.ServerMigrationTest do
  use ExUnit.Case

  describe "code_change/3 - state migrations" do
    test "v1 -> v2 migration converts tuple to map" do
      # v1 state structure
      old_state = {
        :queue.new(),
        MapSet.new(),
        %{max_concurrent: 10}
      }

      {:ok, new_state} =
        Prismatic.MCP.Exec.Server.code_change(2, old_state, nil)

      assert is_struct(new_state, Prismatic.MCP.Exec.Server)
      assert new_state.version == 2
      assert is_struct(new_state.rate_limiter, Prismatic.MCP.RateLimiter)
    end

    test "v2 -> v3 migration adds metrics field" do
      old_state = %{
        queue: :queue.new(),
        running: MapSet.new(),
        config: %{},
        rate_limiter: Prismatic.MCP.RateLimiter.new(%{}),
        last_cleanup: DateTime.utc_now(),
        version: 2
      }

      {:ok, new_state} =
        Prismatic.MCP.Exec.Server.code_change(3, old_state, nil)

      assert new_state.version == 3
      assert is_map(new_state.metrics)
      assert new_state.metrics.total_executions == 0
    end

    test "downgrade v3 -> v2 removes metrics" do
      state = %Prismatic.MCP.Exec.Server{
        metrics: %{total_executions: 100}
      }

      {:ok, downgraded} =
        Prismatic.MCP.Exec.Server.code_change(2, state, :down)

      refute Map.has_key?(downgraded, :metrics)
    end
  end
end
```

### 4.2 ETS vs Database Trade-offs

| Concern | ETS | PostgreSQL | Recommendation |
|---------|-----|------------|----------------|
| **Latency** | 0.1-1 µs | 1-10 ms | ETS for hot paths |
| **Persistence** | Volatile | Durable | Database for audit |
| **Concurrency** | Read-optimized | MVCC transactions | ETS for reads, DB for writes |
| **Capacity** | Memory-bound | Disk-bound | ETS for recent data (<1M records) |
| **Queryability** | Key-based only | SQL queries | Database for analytics |
| **Consistency** | Eventually consistent | ACID | Database for critical data |

**Decision Matrix**:

```elixir
# Use ETS for:
- Rate limiting state (ephemeral, high-frequency reads/writes)
- Active execution tracking (temporary, sub-second access)
- Session state (short-lived, per-process)
- Cached manifests (read-heavy, periodic refresh)

# Use PostgreSQL for:
- Audit logs (permanent, compliance-required)
- Execution history (queryable, long-term retention)
- Configuration (persistent, infrequent changes)
- User/permission data (critical, ACID-required)

# Use Both (Write-through cache):
- Tool manifests: Cache in ETS, persist in DB
- System state snapshots: Cache in ETS, periodic DB snapshots
```

### 4.3 State Versioning Approach

**Version Numbering**:
- **Major version** (X.0.0): Breaking state structure changes
- **Minor version** (0.X.0): Backward-compatible additions
- **Patch version** (0.0.X): No state changes

**Migration Strategy**:

```elixir
defmodule Prismatic.MCP.StateMigration do
  @moduledoc """
  Centralized state migration management.
  """

  @doc """
  Migrate state from old version to new version.

  Returns {:ok, new_state} or {:error, reason}.
  Supports multi-hop migrations (e.g., v1 -> v3 via v2).
  """
  @spec migrate(old_state :: term(), from_version :: integer(),
                to_version :: integer()) ::
    {:ok, new_state :: term()} | {:error, reason :: term()}
  def migrate(state, from_version, to_version) when from_version < to_version do
    # Multi-hop migration: v1 -> v2 -> v3
    Enum.reduce_while(
      from_version..(to_version - 1),
      {:ok, state},
      fn current_version, {:ok, current_state} ->
        case apply_migration(current_state, current_version, current_version + 1) do
          {:ok, new_state} -> {:cont, {:ok, new_state}}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end
    )
  end

  @doc """
  Validate state structure matches expected version.
  """
  @spec validate_state(state :: term(), version :: integer()) :: :ok | {:error, term()}
  def validate_state(state, version)

  @doc """
  Rollback state to previous version (for emergency downgrades).
  """
  @spec rollback(state :: term(), from_version :: integer(), to_version :: integer()) ::
    {:ok, old_state :: term()} | {:error, reason :: term()}
  def rollback(state, from_version, to_version) when from_version > to_version
end
```

---

## 5. Blackboard Integration

### 5.1 MCP Audit Topic Structure

**Topic Hierarchy**: Hierarchical topic structure for efficient subscription filtering.

```
mcp/
├── audit/
│   ├── exec/
│   │   ├── request      # Execution requests
│   │   ├── success      # Successful executions
│   │   ├── error        # Failed executions
│   │   └── timeout      # Timed-out executions
│   ├── state/
│   │   ├── snapshot     # State snapshot events
│   │   └── migration    # State migration events
│   └── system/
│       ├── health       # System health events
│       └── metrics      # Performance metrics
├── exec/
│   ├── start            # Execution started
│   ├── progress         # Execution progress (for long-running)
│   ├── complete         # Execution completed
│   └── cancel           # Execution cancelled
└── tools/
    ├── manifest/update  # Tool manifest updates
    └── availability     # Tool availability changes
```

**Example Topic Subscriptions**:

```elixir
# Subscribe to all execution events
Blackboard.subscribe("mcp/exec/#")

# Subscribe only to errors
Blackboard.subscribe("mcp/audit/exec/error")

# Subscribe to all audit events
Blackboard.subscribe("mcp/audit/#")

# Subscribe to specific tool category
Blackboard.subscribe("mcp/exec/blackboard/*")
```

### 5.2 Event Publishing Patterns

**Event Structure**: Consistent event payload across all MCP events.

```elixir
defmodule Prismatic.MCP.Events.ExecutionEvent do
  @enforce_keys [:event_id, :timestamp, :topic, :execution_id, :tool_name]
  defstruct [
    :event_id,        # Unique event ID
    :timestamp,       # UTC timestamp
    :topic,           # Blackboard topic
    :execution_id,    # MCP execution ID
    :tool_name,       # Tool being executed
    :category,        # Tool category
    :status,          # Event-specific status
    :payload,         # Event-specific data
    :metadata         # Optional metadata
  ]

  @type t :: %__MODULE__{
    event_id: String.t(),
    timestamp: DateTime.t(),
    topic: String.t(),
    execution_id: String.t(),
    tool_name: String.t(),
    category: String.t(),
    status: String.t() | nil,
    payload: map(),
    metadata: map() | nil
  }
end
```

**Publishing Pattern**: Async publishing with fire-and-forget semantics.

```elixir
defmodule Prismatic.MCP.Events do
  @moduledoc """
  MCP event publishing to Blackboard.
  """

  alias Prismatic.Blackboard

  @doc """
  Publish execution start event.
  """
  @spec publish_exec_start(execution_id :: String.t(), tool_name :: String.t(),
                           args :: map()) :: :ok
  def publish_exec_start(execution_id, tool_name, args) do
    event = %ExecutionEvent{
      event_id: UUID.uuid4(),
      timestamp: DateTime.utc_now(),
      topic: "mcp/exec/start",
      execution_id: execution_id,
      tool_name: tool_name,
      category: extract_category(tool_name),
      status: "started",
      payload: %{args: args}
    }

    # Async publish - don't block on Blackboard
    Task.start(fn ->
      Blackboard.publish(event.topic, event)
    end)

    :ok
  end

  @doc """
  Publish execution complete event.
  """
  @spec publish_exec_complete(execution_id :: String.t(), result :: map(),
                              duration_us :: integer()) :: :ok
  def publish_exec_complete(execution_id, result, duration_us) do
    event = %ExecutionEvent{
      event_id: UUID.uuid4(),
      timestamp: DateTime.utc_now(),
      topic: "mcp/exec/complete",
      execution_id: execution_id,
      tool_name: result.tool_name,
      category: result.category,
      status: "success",
      payload: %{
        result_summary: summarize_result(result),
        duration_us: duration_us
      }
    }

    Task.start(fn ->
      Blackboard.publish(event.topic, event)
    end)

    :ok
  end

  @doc """
  Publish execution error event.
  """
  @spec publish_exec_error(execution_id :: String.t(), tool_name :: String.t(),
                           error :: term()) :: :ok
  def publish_exec_error(execution_id, tool_name, error) do
    event = %ExecutionEvent{
      event_id: UUID.uuid4(),
      timestamp: DateTime.utc_now(),
      topic: "mcp/audit/exec/error",
      execution_id: execution_id,
      tool_name: tool_name,
      category: extract_category(tool_name),
      status: "error",
      payload: %{
        error_type: classify_error(error),
        error_message: format_error(error)
      }
    }

    Task.start(fn ->
      Blackboard.publish(event.topic, event)

      # Also publish to general exec topic for monitoring
      Blackboard.publish("mcp/exec/complete",
        Map.put(event, :status, "failed"))
    end)

    :ok
  end
end
```

### 5.3 Data Retention in Blackboard

**Blackboard Design**: In-memory event bus with limited retention.

```elixir
# config/config.exs
config :prismatic, Prismatic.Blackboard,
  # Event retention policies per topic pattern
  retention: %{
    "mcp/exec/*" => [max_events: 1_000, max_age_seconds: 3_600],
    "mcp/audit/*" => [max_events: 10_000, max_age_seconds: 86_400],
    "mcp/tools/*" => [max_events: 100, max_age_seconds: :infinity]
  },
  # Default retention for unmatched topics
  default_retention: [max_events: 500, max_age_seconds: 1_800],
  # Cleanup interval
  cleanup_interval_ms: 60_000  # 1 minute
```

**Retention Strategy**:
- **Short-lived events** (`mcp/exec/*`): 1 hour or 1,000 events
- **Audit events** (`mcp/audit/*`): 24 hours or 10,000 events
- **Configuration events** (`mcp/tools/*`): Keep latest 100, no expiry
- **Overflow handling**: Oldest events evicted when limits reached

### 5.4 Query Patterns for Timeline/Replay

**Blackboard Query API**:

```elixir
defmodule Prismatic.Blackboard.Query do
  @moduledoc """
  Query interface for Blackboard events (for timeline/replay).
  """

  @doc """
  Get all events for a specific execution ID (full timeline).
  """
  @spec get_execution_timeline(execution_id :: String.t()) ::
    {:ok, events :: [map()]} | {:error, term()}
  def get_execution_timeline(execution_id) do
    # Query Blackboard for all events matching execution_id
    # Falls back to database if events expired from Blackboard
    with {:ok, bb_events} <- query_blackboard(execution_id),
         {:ok, db_events} <- query_database_if_needed(execution_id, bb_events) do
      {:ok, merge_and_sort_events(bb_events, db_events)}
    end
  end

  @doc """
  Get recent events matching topic pattern.
  """
  @spec query(topic_pattern :: String.t(), opts :: keyword()) ::
    {:ok, events :: [map()]} | {:error, term()}
  def query(topic_pattern, opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since)

    Blackboard.get_events(topic_pattern)
    |> filter_by_timestamp(since)
    |> Enum.take(limit)
    |> then(&{:ok, &1})
  end

  @doc """
  Stream events matching filter for replay analysis.
  """
  @spec stream(filter :: map()) :: Enumerable.t()
  def stream(filter) do
    # Return a Stream that pulls from Blackboard + Database
    Stream.resource(
      fn -> init_stream(filter) end,
      fn state -> fetch_next_batch(state, filter) end,
      fn state -> cleanup_stream(state) end
    )
  end
end
```

---

## 6. Caching Strategy

### 6.1 Manifest Caching

**Objective**: Cache tool manifests for fast retrieval (avoid database queries).

```elixir
defmodule Prismatic.MCP.ManifestCache do
  use GenServer

  @table_name :mcp_manifest_cache
  @refresh_interval :timer.minutes(5)

  # State structure
  defstruct [
    :table,
    :last_refresh,
    :refresh_timer
  ]

  # Client API

  @doc """
  Get tool manifest from cache (ETS lookup).
  Falls back to database if not cached.
  """
  @spec get_tool(tool_name :: String.t()) ::
    {:ok, tool :: map()} | {:error, :not_found}
  def get_tool(tool_name) do
    case :ets.lookup(@table_name, {:tool, tool_name}) do
      [{_, tool}] ->
        {:ok, tool}
      [] ->
        # Cache miss - fetch from database and cache
        fetch_and_cache_tool(tool_name)
    end
  end

  @doc """
  Get complete manifest (all tools, agents, capabilities).
  """
  @spec get_manifest() :: {:ok, manifest :: map()}
  def get_manifest do
    case :ets.lookup(@table_name, :manifest) do
      [{:manifest, manifest}] when is_map(manifest) ->
        {:ok, manifest}
      _ ->
        # Cache miss - build and cache
        refresh_manifest()
    end
  end

  @doc """
  Invalidate cache entry (force refresh on next access).
  """
  @spec invalidate(key :: term()) :: :ok
  def invalidate(key) do
    GenServer.cast(__MODULE__, {:invalidate, key})
  end

  @doc """
  Refresh entire cache from database.
  """
  @spec refresh() :: :ok
  def refresh do
    GenServer.call(__MODULE__, :refresh)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS table with read concurrency
    table = :ets.new(@table_name, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: false
    ])

    # Schedule periodic refresh
    timer = Process.send_after(self(), :refresh, @refresh_interval)

    state = %__MODULE__{
      table: table,
      last_refresh: DateTime.utc_now(),
      refresh_timer: timer
    }

    # Initial cache population
    {:ok, state, {:continue, :initial_load}}
  end

  @impl true
  def handle_continue(:initial_load, state) do
    case load_manifest_from_db() do
      {:ok, manifest} ->
        populate_cache(manifest)
        {:noreply, state}
      {:error, reason} ->
        Logger.error("Failed to load initial manifest: #{inspect(reason)}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_call(:refresh, _from, state) do
    case refresh_manifest() do
      {:ok, _manifest} ->
        new_state = %{state | last_refresh: DateTime.utc_now()}
        {:reply, :ok, new_state}
      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_cast({:invalidate, key}, state) do
    :ets.delete(@table_name, key)
    {:noreply, state}
  end

  @impl true
  def handle_info(:refresh, state) do
    # Periodic refresh
    refresh_manifest()

    # Schedule next refresh
    timer = Process.send_after(self(), :refresh, @refresh_interval)
    new_state = %{state |
      last_refresh: DateTime.utc_now(),
      refresh_timer: timer
    }

    {:noreply, new_state}
  end

  # Private Functions

  defp refresh_manifest do
    with {:ok, manifest} <- load_manifest_from_db() do
      populate_cache(manifest)
      {:ok, manifest}
    end
  end

  defp populate_cache(manifest) do
    # Cache complete manifest
    :ets.insert(@table_name, {:manifest, manifest})

    # Cache individual tools for fast lookup
    Enum.each(manifest.tools, fn tool ->
      :ets.insert(@table_name, {{:tool, tool.name}, tool})
    end)

    # Cache agents and capabilities similarly
    Enum.each(manifest.agents, fn agent ->
      :ets.insert(@table_name, {{:agent, agent.id}, agent})
    end)

    :ok
  end

  defp load_manifest_from_db do
    Prismatic.MCP.Manifest.get_complete_manifest()
  end

  defp fetch_and_cache_tool(tool_name) do
    with {:ok, tool} <- Prismatic.MCP.Tools.get_tool_from_db(tool_name) do
      :ets.insert(@table_name, {{:tool, tool_name}, tool})
      {:ok, tool}
    end
  end
end
```

### 6.2 State Snapshot Caching

**Objective**: Cache expensive state snapshots to reduce load on data sources.

```elixir
defmodule Prismatic.MCP.StateCache do
  @moduledoc """
  Cache for expensive state snapshots.
  """

  @table_name :mcp_state_cache
  @ttl_seconds 30  # Cache state for 30 seconds

  @doc """
  Get cached state snapshot or generate new one.
  """
  @spec get_snapshot(scope :: atom(), detail :: atom()) ::
    {:ok, state :: map()} | {:error, term()}
  def get_snapshot(scope, detail) do
    key = {:snapshot, scope, detail}
    now = System.monotonic_time(:second)

    case :ets.lookup(@table_name, key) do
      [{^key, snapshot, expires_at}] when expires_at > now ->
        # Cache hit - return cached snapshot
        {:ok, snapshot}

      _ ->
        # Cache miss or expired - generate new snapshot
        case Prismatic.MCP.State.build_snapshot(scope, detail) do
          {:ok, snapshot} ->
            expires_at = now + @ttl_seconds
            :ets.insert(@table_name, {key, snapshot, expires_at})
            {:ok, snapshot}
          error ->
            error
        end
    end
  end

  @doc """
  Invalidate all cached snapshots (force refresh).
  """
  @spec invalidate_all() :: :ok
  def invalidate_all do
    :ets.delete_all_objects(@table_name)
    :ok
  end

  @doc """
  Invalidate specific scope snapshots.
  """
  @spec invalidate(scope :: atom()) :: :ok
  def invalidate(scope) do
    # Pattern match and delete
    :ets.match_delete(@table_name, {{:snapshot, scope, :_}, :_, :_})
    :ok
  end
end
```

### 6.3 Rate Limiting State (ETS)

**Objective**: Track rate limits per client/IP in high-performance in-memory storage.

```elixir
defmodule Prismatic.MCP.RateLimiterCache do
  @table_name :mcp_rate_limiter

  # Rate limit: 100 requests per minute per client
  @max_requests_per_window 100
  @window_seconds 60

  @doc """
  Check if client is within rate limit.

  Returns:
  - {:ok, remaining} if within limit
  - {:error, :rate_limited, retry_after} if exceeded
  """
  @spec check_limit(client_id :: String.t()) ::
    {:ok, remaining :: integer()} |
    {:error, :rate_limited, retry_after_seconds :: integer()}
  def check_limit(client_id) do
    now = System.system_time(:second)
    window_start = now - @window_seconds

    # Get or create counter for client
    case :ets.lookup(@table_name, client_id) do
      [{^client_id, count, last_reset}] when last_reset > window_start ->
        if count < @max_requests_per_window do
          # Increment counter
          :ets.update_counter(@table_name, client_id, {2, 1})
          remaining = @max_requests_per_window - count - 1
          {:ok, remaining}
        else
          # Rate limited
          retry_after = @window_seconds - (now - last_reset)
          {:error, :rate_limited, retry_after}
        end

      _ ->
        # First request in window or window expired - reset
        :ets.insert(@table_name, {client_id, 1, now})
        {:ok, @max_requests_per_window - 1}
    end
  end

  @doc """
  Cleanup expired rate limit entries.
  Called periodically by cleanup task.
  """
  @spec cleanup_expired() :: :ok
  def cleanup_expired do
    now = System.system_time(:second)
    cutoff = now - @window_seconds * 2  # Keep 2 windows of history

    :ets.select_delete(@table_name, [
      {{:_, :_, :'$1'}, [{:<, :'$1', cutoff}], [true]}
    ])

    :ok
  end
end
```

### 6.4 Performance Optimization

**Cache Warming**: Pre-populate caches on application startup.

```elixir
defmodule Prismatic.MCP.CacheWarmer do
  @moduledoc """
  Warm up caches on application startup for optimal performance.
  """

  def warm_caches do
    tasks = [
      Task.async(fn -> warm_manifest_cache() end),
      Task.async(fn -> warm_state_cache() end),
      Task.async(fn -> warm_tool_cache() end)
    ]

    results = Task.await_many(tasks, :timer.seconds(30))

    Logger.info("Cache warming completed", results: inspect(results))
    :ok
  end

  defp warm_manifest_cache do
    Prismatic.MCP.ManifestCache.refresh()
  end

  defp warm_state_cache do
    # Pre-generate common state snapshots
    Prismatic.MCP.StateCache.get_snapshot(:all, :summary)
    Prismatic.MCP.StateCache.get_snapshot(:system, :normal)
  end

  defp warm_tool_cache do
    # Cache all tools
    {:ok, manifest} = Prismatic.MCP.Manifest.get_complete_manifest()

    Enum.each(manifest.tools, fn tool ->
      Prismatic.MCP.ManifestCache.get_tool(tool.name)
    end)
  end
end
```

**Smart Invalidation**: Invalidate only affected cache entries.

```elixir
# When tool manifest changes
Prismatic.MCP.ManifestCache.invalidate({:tool, tool_name})

# When system state changes significantly
Prismatic.MCP.StateCache.invalidate(:system)

# When execution completes (update metrics)
Prismatic.MCP.StateCache.invalidate(:all)  # Force refresh
```

---

## 7. Database Schema

### 7.1 Migration Scripts

```elixir
defmodule Prismatic.Repo.Migrations.CreateMcpExecutions do
  use Ecto.Migration

  def up do
    create table(:mcp_executions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :execution_id, :string, null: false
      add :tool_name, :string, null: false
      add :category, :string, null: false

      # Request data
      add :args, :map, null: false
      add :dry_run, :boolean, null: false, default: false
      add :timeout_ms, :integer

      # Execution context
      add :caller_ip, :string
      add :user_id, :binary_id
      add :session_id, :string

      # Results
      add :status, :string, null: false
      add :result, :map
      add :error_type, :string
      add :error_message, :text
      add :stacktrace, :text

      # Performance metrics
      add :started_at, :utc_datetime_usec, null: false
      add :completed_at, :utc_datetime_usec
      add :duration_us, :bigint
      add :result_size_bytes, :integer

      # Metadata
      add :metadata, :map

      timestamps()
    end

    # Indexes for query performance
    create unique_index(:mcp_executions, [:execution_id])
    create index(:mcp_executions, [:tool_name])
    create index(:mcp_executions, [:category])
    create index(:mcp_executions, [:status])
    create index(:mcp_executions, [:started_at])
    create index(:mcp_executions, [:user_id])

    # Composite index for timeline queries
    create index(:mcp_executions, [:started_at, :tool_name, :status])
  end

  def down do
    drop table(:mcp_executions)
  end
end
```

```elixir
defmodule Prismatic.Repo.Migrations.CreateMcpTimeline do
  use Ecto.Migration

  def up do
    create table(:mcp_timeline, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :timestamp, :utc_datetime_usec, null: false
      add :event_type, :string, null: false
      add :execution_id, :string, null: false
      add :tool_name, :string, null: false
      add :category, :string
      add :payload, :map

      timestamps(updated_at: false)
    end

    # Indexes optimized for timeline queries
    create index(:mcp_timeline, [:timestamp])
    create index(:mcp_timeline, [:execution_id])
    create index(:mcp_timeline, [:event_type])
    create index(:mcp_timeline, [:timestamp, :event_type])
  end

  def down do
    drop table(:mcp_timeline)
  end
end
```

### 7.2 Partitioning Strategy

**Monthly Partitioning**: Partition tables by month for efficient querying and archival.

```sql
-- PostgreSQL declarative partitioning (PostgreSQL 10+)
CREATE TABLE mcp_executions_partitioned (
  -- Same columns as mcp_executions
) PARTITION BY RANGE (started_at);

-- Create monthly partitions
CREATE TABLE mcp_executions_2025_10 PARTITION OF mcp_executions_partitioned
  FOR VALUES FROM ('2025-10-01') TO ('2025-11-01');

CREATE TABLE mcp_executions_2025_11 PARTITION OF mcp_executions_partitioned
  FOR VALUES FROM ('2025-11-01') TO ('2025-12-01');

-- Automatic partition creation via cron/scheduled task
-- When new month starts, create next partition
```

```elixir
defmodule Prismatic.MCP.PartitionManager do
  @moduledoc """
  Manage PostgreSQL table partitions for MCP data.
  """

  @doc """
  Ensure partitions exist for current and next month.
  Should be called daily via scheduled task.
  """
  @spec ensure_partitions() :: :ok
  def ensure_partitions do
    ensure_partition_for_month(Date.utc_today())
    ensure_partition_for_month(Date.add(Date.utc_today(), 32))  # Next month
    :ok
  end

  @doc """
  Archive old partitions (move to S3, drop from database).
  """
  @spec archive_old_partitions(retention_days :: integer()) :: :ok
  def archive_old_partitions(retention_days \\ 90) do
    cutoff_date = Date.add(Date.utc_today(), -retention_days)

    # Find partitions older than cutoff
    old_partitions = list_partitions_before(cutoff_date)

    Enum.each(old_partitions, fn partition_name ->
      # Export to S3
      export_partition_to_s3(partition_name)

      # Drop partition
      drop_partition(partition_name)
    end)

    :ok
  end
end
```

### 7.3 Indexes and Performance

**Index Strategy**:

```sql
-- Primary key (UUID)
CREATE UNIQUE INDEX mcp_executions_pkey ON mcp_executions (id);

-- Unique execution ID for idempotency
CREATE UNIQUE INDEX mcp_executions_execution_id_idx ON mcp_executions (execution_id);

-- Query by tool
CREATE INDEX mcp_executions_tool_name_idx ON mcp_executions (tool_name);

-- Query by status
CREATE INDEX mcp_executions_status_idx ON mcp_executions (status);

-- Timeline queries (most common)
CREATE INDEX mcp_executions_timeline_idx ON mcp_executions (started_at DESC, tool_name, status);

-- User activity queries
CREATE INDEX mcp_executions_user_idx ON mcp_executions (user_id, started_at DESC)
  WHERE user_id IS NOT NULL;

-- Error analysis
CREATE INDEX mcp_executions_errors_idx ON mcp_executions (error_type, started_at DESC)
  WHERE status = 'error';

-- BRIN index for large partitions (space-efficient for time-series data)
CREATE INDEX mcp_executions_started_at_brin_idx ON mcp_executions USING BRIN (started_at);
```

**Query Optimization Examples**:

```elixir
# Efficient timeline query with composite index
from e in Execution,
  where: e.started_at >= ^from_time and e.started_at < ^to_time,
  where: e.tool_name == ^tool_name,
  order_by: [desc: e.started_at],
  limit: 100

# Efficient error analysis with partial index
from e in Execution,
  where: e.status == "error",
  where: e.error_type == ^error_type,
  order_by: [desc: e.started_at],
  limit: 50

# Efficient user activity with covering index
from e in Execution,
  where: e.user_id == ^user_id,
  select: [:id, :execution_id, :tool_name, :status, :started_at],
  order_by: [desc: e.started_at],
  limit: 20
```

---

## 8. State Migration Framework

### 8.1 Migration Helper Module

```elixir
defmodule Prismatic.MCP.StateMigration do
  @moduledoc """
  State migration framework for GenServer hot code reloading.

  Provides:
  - Multi-hop migrations (v1 -> v2 -> v3)
  - Validation of state structure
  - Rollback capabilities
  - Migration testing helpers
  """

  @doc """
  Perform multi-hop state migration.

  ## Examples

      # Migrate from v1 to v3 (via v2)
      {:ok, new_state} = StateMigration.migrate(old_state, 1, 3, migrations)
  """
  @spec migrate(state :: term(), from_version :: integer(),
                to_version :: integer(), migrations :: map()) ::
    {:ok, new_state :: term()} | {:error, reason :: term()}
  def migrate(state, from_version, to_version, migrations)
      when from_version < to_version do
    Enum.reduce_while(
      from_version..(to_version - 1),
      {:ok, state},
      fn current_version, {:ok, current_state} ->
        migration_fn = Map.get(migrations, {current_version, current_version + 1})

        case migration_fn do
          nil ->
            {:halt, {:error, {:missing_migration, current_version, current_version + 1}}}
          fn when is_function(fn, 1) ->
            case migration_fn.(current_state) do
              {:ok, new_state} -> {:cont, {:ok, new_state}}
              {:error, reason} -> {:halt, {:error, reason}}
            end
        end
      end
    )
  end

  @doc """
  Validate state structure matches expected schema.
  """
  @spec validate_state(state :: term(), schema :: map()) ::
    :ok | {:error, violations :: [term()]}
  def validate_state(state, schema) when is_map(state) and is_map(schema) do
    violations =
      Enum.reduce(schema, [], fn {key, validator}, acc ->
        case Map.fetch(state, key) do
          {:ok, value} ->
            case validator.(value) do
              :ok -> acc
              {:error, reason} -> [{key, reason} | acc]
            end
          :error ->
            [{key, :missing} | acc]
        end
      end)

    case violations do
      [] -> :ok
      violations -> {:error, Enum.reverse(violations)}
    end
  end

  @doc """
  Rollback state to previous version.
  """
  @spec rollback(state :: term(), from_version :: integer(),
                 to_version :: integer(), rollbacks :: map()) ::
    {:ok, old_state :: term()} | {:error, reason :: term()}
  def rollback(state, from_version, to_version, rollbacks)
      when from_version > to_version do
    # Reverse migration from higher to lower version
    Enum.reduce_while(
      from_version..to_version//-1,
      {:ok, state},
      fn current_version, {:ok, current_state} ->
        rollback_fn = Map.get(rollbacks, {current_version, current_version - 1})

        case rollback_fn do
          nil ->
            {:halt, {:error, {:missing_rollback, current_version, current_version - 1}}}
          fn when is_function(fn, 1) ->
            case rollback_fn.(current_state) do
              {:ok, old_state} -> {:cont, {:ok, old_state}}
              {:error, reason} -> {:halt, {:error, reason}}
            end
        end
      end
    )
  end
end
```

### 8.2 Example Migration Implementation

```elixir
defmodule Prismatic.MCP.Exec.ServerMigrations do
  @moduledoc """
  State migrations for MCP Exec Server.
  """

  # Define all migrations
  @migrations %{
    # v1 -> v2: Convert tuple to struct
    {1, 2} => fn old_state ->
      {queue, running, config} = old_state

      new_state = %Prismatic.MCP.Exec.Server{
        queue: queue,
        running: running,
        config: config,
        rate_limiter: Prismatic.MCP.RateLimiter.new(config),
        last_cleanup: DateTime.utc_now(),
        version: 2
      }

      {:ok, new_state}
    end,

    # v2 -> v3: Add metrics field
    {2, 3} => fn old_state when is_map(old_state) ->
      new_state = Map.put(old_state, :metrics, %{
        total_executions: 0,
        total_errors: 0,
        total_duration_us: 0
      })
      |> Map.put(:version, 3)

      {:ok, new_state}
    end,

    # v3 -> v4: Add priority queue (future)
    {3, 4} => fn old_state ->
      # Convert simple queue to priority queue
      new_queue = Prismatic.MCP.PriorityQueue.from_queue(old_state.queue)

      new_state = Map.put(old_state, :queue, new_queue)
      |> Map.put(:version, 4)

      {:ok, new_state}
    end
  }

  # Define rollbacks (optional, for emergency downgrades)
  @rollbacks %{
    # v2 -> v1: Convert struct back to tuple
    {2, 1} => fn state ->
      old_state = {
        state.queue,
        state.running,
        state.config
      }
      {:ok, old_state}
    end,

    # v3 -> v2: Remove metrics field
    {3, 2} => fn state ->
      old_state = Map.delete(state, :metrics)
      |> Map.put(:version, 2)

      {:ok, old_state}
    end,

    # v4 -> v3: Convert priority queue back to simple queue
    {4, 3} => fn state ->
      simple_queue = Prismatic.MCP.PriorityQueue.to_queue(state.queue)

      old_state = Map.put(state, :queue, simple_queue)
      |> Map.put(:version, 3)

      {:ok, old_state}
    end
  }

  def migrations, do: @migrations
  def rollbacks, do: @rollbacks

  @doc """
  Execute migration in GenServer code_change/3 callback.
  """
  def migrate(old_vsn, state, _extra) when is_integer(old_vsn) do
    current_version = 3  # Current latest version

    Prismatic.MCP.StateMigration.migrate(
      state,
      old_vsn,
      current_version,
      @migrations
    )
  end
end
```

### 8.3 State Validation Schemas

```elixir
defmodule Prismatic.MCP.Exec.ServerSchema do
  @moduledoc """
  State validation schemas for MCP Exec Server.
  """

  # Define validators for each field
  @v3_schema %{
    queue: &is_queue/1,
    running: &is_mapset/1,
    rate_limiter: &is_map/1,
    config: &is_map/1,
    metrics: &validate_metrics/1,
    last_cleanup: &is_datetime/1,
    version: &(&1 == 3)
  }

  defp is_queue(value) do
    # :queue is opaque, check via pattern match
    case value do
      {[], []} -> :ok
      {in_list, out_list} when is_list(in_list) and is_list(out_list) -> :ok
      _ -> {:error, :invalid_queue}
    end
  end

  defp is_mapset(%MapSet{}) do
    :ok
  end
  defp is_mapset(_) do
    {:error, :not_mapset}
  end

  defp validate_metrics(%{total_executions: _, total_errors: _, total_duration_us: _}) do
    :ok
  end
  defp validate_metrics(_) do
    {:error, :invalid_metrics_structure}
  end

  defp is_datetime(%DateTime{}) do
    :ok
  end
  defp is_datetime(_) do
    {:error, :not_datetime}
  end

  def v3_schema, do: @v3_schema

  @doc """
  Validate state structure for version 3.
  """
  @spec validate_v3(state :: map()) :: :ok | {:error, violations :: [term()]}
  def validate_v3(state) do
    Prismatic.MCP.StateMigration.validate_state(state, @v3_schema)
  end
end
```

---

## 9. Performance Characteristics

### 9.1 Latency Benchmarks

**Expected Performance**:

| Operation | Hot Path (ETS) | Warm Path (Redis) | Cold Path (DB) |
|-----------|----------------|-------------------|----------------|
| Get execution status | 0.5 µs | 1 ms | 5 ms |
| List recent executions | 2 µs (scan ETS) | 5 ms | 20 ms |
| State snapshot (summary) | 10 µs | 10 ms | 50 ms |
| State snapshot (verbose) | 50 µs | 20 ms | 100 ms |
| Audit log write (async) | N/A | 2 ms | 10 ms |
| Timeline query (24h) | N/A | 10 ms | 50 ms |

### 9.2 Throughput Targets

**System Capacity**:
- **Execution requests**: 1,000 req/sec sustained
- **State snapshots**: 500 req/sec (with caching)
- **Audit log writes**: 2,000 writes/sec (async batching)
- **Blackboard events**: 5,000 events/sec
- **Timeline queries**: 200 queries/sec

### 9.3 Memory Footprint

**Per-Component Memory Usage**:

```
ETS Tables:
- Execution state (~1 KB/execution): 1,000 executions = 1 MB
- Rate limiter (~100 bytes/client): 10,000 clients = 1 MB
- Manifest cache (~10 KB): 10 KB
- State snapshot cache (~50 KB): 50 KB
Total ETS: ~2-3 MB

GenServer State:
- Exec.Server: ~500 KB (queue + metrics)
- ManifestCache: ~100 KB
- StateCache: ~100 KB
Total GenServer: ~1 MB

Database Connection Pool:
- 20 connections × 1 MB = 20 MB

Total System Memory: ~25 MB baseline
```

### 9.4 Scalability Analysis

**Scaling Factors**:

1. **Horizontal Scaling** (Multiple Nodes):
   - Distribute execution load via consistent hashing
   - Each node maintains local ETS cache
   - Shared PostgreSQL database for persistence
   - Redis for cross-node cache coherence

2. **Vertical Scaling** (Single Node):
   - ETS read concurrency scales with CPU cores
   - Database connection pooling (configurable)
   - GenServer bottleneck: single process for Exec.Server
     - **Mitigation**: Shard by execution category (blackboard, agents, storage)

3. **Database Scaling**:
   - Partitioning by month (automated)
   - Read replicas for analytics queries
   - Connection pooling (20-100 connections)
   - Index optimization for common queries

**Bottleneck Analysis**:

```elixir
# Bottleneck: Single Exec.Server GenServer
# Solution: Shard by category

defmodule Prismatic.MCP.Exec.Supervisor do
  def init(_opts) do
    children = [
      {Prismatic.MCP.Exec.Server, name: :exec_server_blackboard, category: :blackboard},
      {Prismatic.MCP.Exec.Server, name: :exec_server_agents, category: :agents},
      {Prismatic.MCP.Exec.Server, name: :exec_server_storage, category: :storage},
      {Prismatic.MCP.Exec.Server, name: :exec_server_system, category: :system}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end

# Route executions to appropriate shard
def execute(tool_name, args, opts) do
  category = extract_category(tool_name)
  server = :"exec_server_#{category}"

  GenServer.call(server, {:execute, tool_name, args, opts})
end
```

---

## 10. Implementation Roadmap

### Phase 1: Core Persistence (Week 1-2)

**Deliverables**:
- [ ] Database schema migration scripts
- [ ] Ecto schemas for Execution and Timeline
- [ ] Async audit logging (Task-based)
- [ ] Basic ETS state storage
- [ ] Unit tests for schemas

**Tasks**:
1. Create migration files
2. Implement Ecto schemas with changesets
3. Add async logging in MCP.Audit
4. Create ETS tables for execution state
5. Write tests for all components

### Phase 2: State Management (Week 3-4)

**Deliverables**:
- [ ] GenServer @vsn annotations
- [ ] code_change/3 implementations
- [ ] State migration framework module
- [ ] State validation schemas
- [ ] Migration tests

**Tasks**:
1. Add @vsn to all GenServers
2. Implement code_change/3 callbacks
3. Create StateMigration module
4. Define validation schemas
5. Write migration property tests

### Phase 3: Caching Layer (Week 5-6)

**Deliverables**:
- [ ] ManifestCache GenServer
- [ ] StateCache module
- [ ] RateLimiterCache module
- [ ] Cache warming on startup
- [ ] Cache invalidation strategies

**Tasks**:
1. Implement ManifestCache with ETS
2. Implement StateCache with TTL
3. Implement RateLimiterCache
4. Add cache warming to application startup
5. Implement smart invalidation

### Phase 4: Blackboard Integration (Week 7-8)

**Deliverables**:
- [ ] Blackboard topic structure
- [ ] Event publishing in MCP.Events
- [ ] Event retention policies
- [ ] Query API for timeline/replay
- [ ] Blackboard analytics

**Tasks**:
1. Define topic hierarchy
2. Implement async event publishing
3. Configure retention policies
4. Create query interface
5. Add Blackboard analytics dashboard

### Phase 5: Query & Replay (Week 9-10)

**Deliverables**:
- [ ] Timeline query API
- [ ] Replay module implementation
- [ ] Replay UI in web interface
- [ ] Replay testing tools
- [ ] Performance optimization

**Tasks**:
1. Implement timeline queries
2. Create Replay module
3. Add replay UI to PrismaticWeb
4. Create replay testing helpers
5. Optimize query performance

### Phase 6: Production Hardening (Week 11-12)

**Deliverables**:
- [ ] Partitioning automation
- [ ] Archival to S3
- [ ] Monitoring dashboards
- [ ] Performance benchmarks
- [ ] Production deployment

**Tasks**:
1. Implement partition management
2. Create S3 archival jobs
3. Build monitoring dashboards
4. Run performance benchmarks
5. Deploy to production

---

## Appendix A: Configuration Reference

```elixir
# config/config.exs

config :prismatic, Prismatic.MCP,
  # Audit logging
  audit: [
    enabled: true,
    async: true,
    batch_size: 100,
    batch_timeout_ms: 1_000
  ],

  # Retention policies
  retention: [
    hot: [
      max_count: 1_000,
      max_age_seconds: 3_600
    ],
    warm: [
      enabled: true,
      ttl_seconds: 86_400
    ],
    cold: [
      retention_days: 90,
      partition: :monthly,
      archival_enabled: true
    ]
  ],

  # Caching
  cache: [
    manifest: [
      ttl_seconds: 300,
      refresh_interval_ms: 300_000
    ],
    state: [
      ttl_seconds: 30
    ],
    rate_limiter: [
      cleanup_interval_ms: 60_000
    ]
  ],

  # Blackboard
  blackboard: [
    enabled: true,
    retention: %{
      "mcp/exec/*" => [max_events: 1_000, max_age_seconds: 3_600],
      "mcp/audit/*" => [max_events: 10_000, max_age_seconds: 86_400]
    },
    default_retention: [max_events: 500, max_age_seconds: 1_800]
  ],

  # Performance
  performance: [
    max_concurrent_executions: 100,
    execution_timeout_ms: 30_000,
    rate_limit: [
      max_requests_per_window: 100,
      window_seconds: 60
    ]
  ],

  # Archival
  archival: [
    enabled: true,
    storage: :s3,
    bucket: System.get_env("MCP_ARCHIVE_BUCKET", "prismatic-mcp-archive"),
    compression: :gzip,
    encryption: :aes256
  ]
```

---

## Appendix B: Data Structure Reference

### Execution Record

```elixir
%Prismatic.MCP.Schema.Execution{
  id: "01HWXYZ...",
  execution_id: "exec_abc123",
  tool_name: "blackboard.publish",
  category: "blackboard",
  args: %{"topic" => "agents", "message" => %{...}},
  dry_run: false,
  timeout_ms: 30_000,
  caller_ip: "192.168.1.100",
  user_id: "user_xyz",
  session_id: "sess_abc",
  status: "success",
  result: %{"published" => true, "event_id" => "evt_123"},
  error_type: nil,
  error_message: nil,
  stacktrace: nil,
  started_at: ~U[2025-10-04 14:32:10.123456Z],
  completed_at: ~U[2025-10-04 14:32:10.234567Z],
  duration_us: 111_111,
  result_size_bytes: 256,
  metadata: %{"version" => "1.0"},
  inserted_at: ~U[2025-10-04 14:32:10.234567Z],
  updated_at: ~U[2025-10-04 14:32:10.234567Z]
}
```

### Timeline Event

```elixir
%Prismatic.MCP.Schema.Timeline{
  id: "01HWXYZ...",
  timestamp: ~U[2025-10-04 14:32:10.123456Z],
  event_type: "exec_start",
  execution_id: "exec_abc123",
  tool_name: "blackboard.publish",
  category: "blackboard",
  payload: %{
    "args" => %{"topic" => "agents"},
    "dry_run" => false
  },
  inserted_at: ~U[2025-10-04 14:32:10.234567Z]
}
```

### Blackboard Event

```elixir
%Prismatic.MCP.Events.ExecutionEvent{
  event_id: "evt_xyz789",
  timestamp: ~U[2025-10-04 14:32:10.123456Z],
  topic: "mcp/exec/complete",
  execution_id: "exec_abc123",
  tool_name: "blackboard.publish",
  category: "blackboard",
  status: "success",
  payload: %{
    result_summary: %{"published" => true},
    duration_us: 111_111
  },
  metadata: %{"version" => "1.0"}
}
```

---

**End of Specification**

This architecture provides a robust foundation for MCP data persistence and state management, balancing performance, reliability, and operational flexibility. Implementation should proceed incrementally, with comprehensive testing at each phase.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
