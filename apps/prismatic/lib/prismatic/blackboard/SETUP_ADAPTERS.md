# Blackboard Persistence - Storage Adapter Setup

## Overview

This guide explains how to register storage adapters for blackboard persistence.

## Required Adapters

The blackboard persistence system expects three storage adapters to be registered:

1. **`:blackboard_database`** - PostgreSQL via Ecto (source of truth)
2. **`:blackboard_search`** - MeiliSearch (semantic search)
3. **`:blackboard_graph`** - KuzuDB (graph relationships)

## Setup Instructions

### Step 1: Database Schema

Create a migration for the `blackboard_frames` table:

```bash
cd apps/prismatic
mix ecto.gen.migration create_blackboard_frames
```

Edit the migration file:

```elixir
defmodule Prismatic.Repo.Migrations.CreateBlackboardFrames do
  use Ecto.Migration

  def change do
    create table(:blackboard_frames, primary_key: false) do
      add :id, :string, primary_key: true
      add :frame_type, :string, null: false
      add :content, :map, null: false
      add :metadata, :map, default: %{}
      add :annotations, {:array, :map}, default: []
      add :source, :string

      timestamps(type: :utc_datetime_usec)
    end

    create index(:blackboard_frames, [:frame_type])
    create index(:blackboard_frames, [:inserted_at])
    create index(:blackboard_frames, [:updated_at])

    # GIN index for JSONB content search
    execute """
    CREATE INDEX blackboard_frames_content_gin ON blackboard_frames USING GIN (content)
    """, "DROP INDEX blackboard_frames_content_gin"
  end
end
```

Run the migration:

```bash
mix ecto.migrate
```

### Step 2: Create Ecto Schema

Create `apps/prismatic/lib/prismatic/blackboard/frame_schema.ex`:

```elixir
defmodule Prismatic.Blackboard.FrameSchema do
  @moduledoc """
  Ecto schema for blackboard frames persisted to PostgreSQL.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :string, autogenerate: false}
  @timestamps_opts [type: :utc_datetime_usec]

  schema "blackboard_frames" do
    field :frame_type, :string
    field :content, :map
    field :metadata, :map, default: %{}
    field :annotations, {:array, :map}, default: []
    field :source, :string

    timestamps()
  end

  def changeset(frame, attrs) do
    frame
    |> cast(attrs, [:id, :frame_type, :content, :metadata, :annotations, :source])
    |> validate_required([:id, :frame_type, :content])
    |> validate_inclusion(:frame_type, [
      "hypothesis", "data", "goal", "plan", "result", "event", "task", "trigger_event"
    ])
  end
end
```

### Step 3: Create Storage Adapter Wrapper

Create `apps/prismatic/lib/prismatic/blackboard/storage_adapter.ex`:

```elixir
defmodule Prismatic.Blackboard.StorageAdapter do
  @moduledoc """
  Wrapper adapter that bridges PrismaticStorage API to Ecto repository.

  This allows the persistence module to use PrismaticStorage.put/get/delete
  while actually writing to Ecto/PostgreSQL.
  """

  alias Prismatic.Blackboard.FrameSchema
  alias Prismatic.Repo

  @behaviour PrismaticStorageCore.Adapter

  defstruct [:repo]

  @impl true
  def new(opts) do
    repo = Keyword.get(opts, :repo, Prismatic.Repo)
    %__MODULE__{repo: repo}
  end

  @impl true
  def put(%__MODULE__{repo: repo}, key, value, _opts) do
    # Extract frame_id from key: "blackboard:frame:frame-001"
    frame_id = String.replace_prefix(key, "blackboard:frame:", "")

    # Deserialize if needed
    frame_data = if is_binary(value) do
      Jason.decode!(value, keys: :atoms)
    else
      value
    end

    changeset = FrameSchema.changeset(%FrameSchema{id: frame_id}, frame_data)

    case repo.insert(changeset,
                     on_conflict: :replace_all,
                     conflict_target: :id,
                     returning: true) do
      {:ok, _frame} -> :ok
      {:error, changeset} -> {:error, changeset}
    end
  end

  @impl true
  def get(%__MODULE__{repo: repo}, key, _opts) do
    frame_id = String.replace_prefix(key, "blackboard:frame:", "")

    case repo.get(FrameSchema, frame_id) do
      nil -> {:error, :not_found}
      frame ->
        # Convert to map format expected by blackboard
        frame_map = %{
          id: frame.id,
          type: String.to_atom(frame.frame_type),
          content: frame.content,
          metadata: frame.metadata,
          annotations: frame.annotations,
          source: frame.source,
          created_at: frame.inserted_at,
          updated_at: frame.updated_at
        }
        {:ok, Jason.encode!(frame_map)}
    end
  end

  @impl true
  def delete(%__MODULE__{repo: repo}, key, _opts) do
    frame_id = String.replace_prefix(key, "blackboard:frame:", "")

    case repo.get(FrameSchema, frame_id) do
      nil -> :ok  # Already deleted, idempotent
      frame ->
        case repo.delete(frame) do
          {:ok, _} -> :ok
          {:error, changeset} -> {:error, changeset}
        end
    end
  end
end
```

### Step 4: Register Adapters on Application Startup

Modify `apps/prismatic/lib/prismatic/application.ex`:

Add to the `start/2` function, before the supervision tree starts:

```elixir
def start(_type, _args) do
  # Register storage adapters for blackboard persistence
  register_blackboard_storage_adapters()

  # ... existing supervision tree code
end

defp register_blackboard_storage_adapters do
  require Logger

  # Register PostgreSQL adapter (critical - source of truth)
  database_adapter = Prismatic.Blackboard.StorageAdapter.new(repo: Prismatic.Repo)
  case PrismaticStorage.Registry.register(:blackboard_database, database_adapter) do
    :ok ->
      Logger.info("Registered blackboard database adapter")
    {:error, reason} ->
      Logger.error("Failed to register blackboard database adapter", reason: reason)
  end

  # Register MeiliSearch adapter (optional - high priority)
  # TODO(PLAT-1401): Implement MeiliSearch adapter integration when ready [priority:high, search]
  # search_adapter = PrismaticStorageMeilisearch.new(...)
  # PrismaticStorage.Registry.register(:blackboard_search, search_adapter)

  # Register KuzuDB adapter (optional - normal priority)
  # TODO(PLAT-1402): Implement KuzuDB graph adapter integration when ready [priority:medium, graph]
  # graph_adapter = PrismaticStorageKuzudb.new(...)
  # PrismaticStorage.Registry.register(:blackboard_graph, graph_adapter)

  :ok
end
```

### Step 5: Configure Blackboard Persistence

In `config/config.exs`:

```elixir
config :prismatic, Prismatic.Blackboard,
  persistence: [
    enabled: true,  # Enable persistence
    adapters: [
      # PostgreSQL - Critical priority (blocking writes)
      database: %{type: :ecto, priority: :critical, async: false},

      # MeiliSearch - High priority (async writes)
      # Uncomment when adapter is registered
      # search: %{type: :meilisearch, priority: :high, async: true},

      # KuzuDB - Normal priority (async writes)
      # Uncomment when adapter is registered
      # graph: %{type: :kuzudb, priority: :normal, async: true}
    ],
    async_timeout: :timer.seconds(30),
    retry_strategy: %{max_attempts: 3, backoff: :exponential}
  ]
```

### Step 6: Test the Setup

```elixir
# Start the application
iex -S mix phx.server

# Post a frame
Prismatic.Blackboard.post_frame(%{
  id: "test-001",
  type: :hypothesis,
  content: %{description: "Test persistence", confidence: 0.9},
  source: "manual_test"
})

# Wait for async persistence
Process.sleep(100)

# Check database
Prismatic.Repo.get(Prismatic.Blackboard.FrameSchema, "test-001")
# Should return the persisted frame

# Check adapter health
Prismatic.Blackboard.Persistence.health_check()
# Should show: %{database: :healthy}
```

## Deployment Checklist

- [ ] Database migration created and run
- [ ] FrameSchema module created
- [ ] StorageAdapter wrapper created
- [ ] Adapter registration added to application.ex
- [ ] Configuration updated
- [ ] Tested frame persistence to database
- [ ] Verified adapter health checks
- [ ] Monitored telemetry events

## Gradual Rollout Strategy

### Phase 1: PostgreSQL Only (Recommended Start)

Enable only the database adapter:

```elixir
config :prismatic, Prismatic.Blackboard,
  persistence: [
    enabled: true,
    adapters: [
      database: %{type: :ecto, priority: :critical, async: false}
    ]
  ]
```

Benefits:
- Minimal complexity
- Guaranteed persistence
- Easy to verify correctness
- No async failures to debug

### Phase 2: Add MeiliSearch

Once database persistence is stable:

1. Implement MeiliSearch adapter wrapper
2. Register `:blackboard_search` adapter
3. Enable in configuration
4. Monitor search indexing success rate

### Phase 3: Add KuzuDB

Once search is stable:

1. Implement KuzuDB adapter wrapper
2. Register `:blackboard_graph` adapter
3. Enable in configuration
4. Monitor graph relationship creation

## Troubleshooting

### Adapter Registration Fails

```elixir
# Check if PrismaticStorage.Registry is running
Process.whereis(PrismaticStorage.Registry)

# List registered adapters
PrismaticStorage.Registry.list_adapters()

# Try manual registration
adapter = Prismatic.Blackboard.StorageAdapter.new(repo: Prismatic.Repo)
PrismaticStorage.Registry.register(:blackboard_database, adapter)
```

### Database Writes Failing

```elixir
# Check Ecto connection
Prismatic.Repo.__adapter__().checked_out?(Prismatic.Repo)

# Test direct write
changeset = Prismatic.Blackboard.FrameSchema.changeset(
  %Prismatic.Blackboard.FrameSchema{id: "test"},
  %{
    id: "test",
    frame_type: "hypothesis",
    content: %{test: true}
  }
)
Prismatic.Repo.insert(changeset)
```

### Persistence Not Happening

```elixir
# Check if persistence is enabled
config = Application.get_env(:prismatic, Prismatic.Blackboard)
config[:persistence][:enabled]
# => Should be true

# Check TaskSupervisor is running
Process.whereis(Prismatic.Blackboard.TaskSupervisor)
# => Should return PID

# Enable debug logging
Logger.configure(level: :debug)

# Post a frame and watch logs
Prismatic.Blackboard.post_frame(%{
  id: "debug-test",
  type: :hypothesis,
  content: %{debug: true}
})
```

## Performance Tuning

### Database Connection Pool

In `config/config.exs`:

```elixir
config :prismatic, Prismatic.Repo,
  pool_size: 20,  # Increase for high write throughput
  queue_target: 50,
  queue_interval: 1000
```

### Async Write Timeout

```elixir
config :prismatic, Prismatic.Blackboard,
  persistence: [
    async_timeout: :timer.seconds(60)  # Increase for slow adapters
  ]
```

### Batch Writes (Future Enhancement)

Consider batching frames for high-throughput scenarios:

```elixir
# Accumulate frames for 100ms or 50 frames, whichever comes first
config :prismatic, Prismatic.Blackboard,
  persistence: [
    batch_writes: true,
    batch_size: 50,
    batch_timeout: 100
  ]
```

## Monitoring

### Key Metrics to Track

```elixir
# Telemetry dashboard
:telemetry.list_handlers([:blackboard, :persistence])

# Success rate
:telemetry.attach(
  "blackboard-persistence-success",
  [:blackboard, :persistence, :write, :stop],
  fn _event, _measurements, metadata, _config ->
    case metadata.result do
      {:ok, _} -> Metrics.increment("blackboard.persistence.success")
      {:error, _} -> Metrics.increment("blackboard.persistence.failure")
    end
  end,
  nil
)
```

### Health Check Endpoint

Add to router:

```elixir
get "/health/blackboard-persistence", HealthController, :blackboard_persistence

# Controller
def blackboard_persistence(conn, _params) do
  health = Prismatic.Blackboard.Persistence.health_check()

  status = if Enum.all?(health, fn {_adapter, status} -> status == :healthy end) do
    200
  else
    503
  end

  json(conn, %{status: status, adapters: health})
end
```

---

**Status**: Ready for Implementation
**Priority**: High (required for ADR-0010 compliance)
**Estimated Time**: 2-4 hours for Phase 1 (PostgreSQL only)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
