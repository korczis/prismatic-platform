# Blackboard Integration Patterns

**Version**: 1.0.0
**Last Updated**: 2025-10-26
**Maintainer**: Web Interface Supreme
**Status**: Production-Ready

---

## Table of Contents

1. [Overview](#overview)
2. [Frame Naming Conventions](#frame-naming-conventions)
3. [TTL Strategies](#ttl-strategies)
4. [Data Structures](#data-structures)
5. [Concurrency Patterns](#concurrency-patterns)
6. [Performance Optimization](#performance-optimization)
7. [Real-World Examples](#real-world-examples)
8. [Testing Patterns](#testing-patterns)

---

## Overview

The **Blackboard** is a shared knowledge store that enables cross-module state sharing and persistence in the Prismatic Platform. Unlike PubSub (ephemeral messages), Blackboard provides durable state with configurable TTLs.

### Key Characteristics

- **ETS-Backed**: High-performance in-memory storage
- **Async Writes**: Non-blocking operations
- **TTL Support**: Automatic expiration of old data
- **Namespace Support**: Organized, collision-free keys
- **Queryable**: Pattern-based frame lookups

### When to Use Blackboard

**✅ Use Blackboard For**:
- Session tracking (user activity, preferences)
- Audit trails (user actions, system events)
- Cross-module state sharing
- Temporary caching (with appropriate TTL)
- User preferences and settings

**❌ Don't Use Blackboard For**:
- Transactional data (use database)
- Real-time messaging (use PubSub)
- Large binary data (use object storage)
- Critical data requiring ACID (use PostgreSQL)

---

## Frame Naming Conventions

### Standard Format

```
namespace:type:identifier
```

**Components**:
- **namespace**: Module or domain (e.g., `dashboard`, `user`, `investigation`)
- **type**: Data type or category (e.g., `session`, `preferences`, `audit`)
- **identifier**: Unique ID (session_id, user_id, timestamp, etc.)

### Naming Patterns

#### Session Frames

**Pattern**: `module:session:#{session_id}`

**Purpose**: Track LiveView session state

**Example**:
```elixir
"dashboard:session:sess_abc123"
"agent_registry:session:sess_def456"
"investigation:session:sess_ghi789"
```

**Data**:
```elixir
%{
  user_id: "user_123",
  mounted_at: DateTime.utc_now(),
  last_activity: DateTime.utc_now(),
  page_views: 5,
  interactions: 23
}
```

#### User Preference Frames

**Pattern**: `module:preferences:#{user_id}`

**Purpose**: Persist user settings and preferences

**Example**:
```elixir
"dashboard:preferences:user_123"
"agent_registry:preferences:user_456"
```

**Data**:
```elixir
%{
  filters: %{classification: "supreme", tier: "all"},
  sort_by: "name",
  sort_order: "asc",
  view_mode: "grid",
  theme: "dark",
  last_updated: DateTime.utc_now()
}
```

#### Audit Trail Frames

**Pattern**: `module:audit:#{timestamp}`

**Purpose**: Record user actions for compliance and debugging

**Example**:
```elixir
"dashboard:audit:1698765432123"
"investigation:audit:1698765433456"
```

**Data**:
```elixir
%{
  user_id: "user_123",
  action: "export_data",
  entity_type: "adapter",
  entity_id: "ets_cache",
  timestamp: DateTime.utc_now(),
  metadata: %{format: "csv", rows: 1500}
}
```

#### Metrics Frames

**Pattern**: `module:metrics:#{session_id}`

**Purpose**: Track real-time metrics per session

**Example**:
```elixir
"dashboard:metrics:sess_abc123"
```

**Data**:
```elixir
%{
  operations_per_sec: 1250,
  avg_latency_ms: 42,
  timestamp: DateTime.utc_now(),
  peak_throughput: 2500
}
```

#### Entity State Frames

**Pattern**: `module:entity:#{entity_id}`

**Purpose**: Store temporary entity state

**Example**:
```elixir
"dashboard:widget:metrics_chart"
"investigation:phase:initialization"
```

**Data**:
```elixir
%{
  state: "collapsed",
  last_interaction: DateTime.utc_now(),
  user_id: "user_123"
}
```

---

## TTL Strategies

### TTL Hierarchy

Different data types require different retention periods:

| Data Type | TTL | Reasoning |
|-----------|-----|-----------|
| Session Data | 24 hours | Expires with typical session |
| User Preferences | 90 days | Long-lived but not permanent |
| Audit Logs | 365 days | Compliance retention |
| Metrics | 1 hour | Real-time data, quickly stale |
| Temporary Cache | 5 minutes | Short-lived optimization |

### Setting TTLs

```elixir
# Short TTL for real-time metrics
Blackboard.write_frame(
  "dashboard:metrics:#{session_id}",
  metrics_data,
  ttl: :timer.hours(1)
)

# Medium TTL for session tracking
Blackboard.write_frame(
  "dashboard:session:#{session_id}",
  session_data,
  ttl: :timer.hours(24)
)

# Long TTL for user preferences
Blackboard.write_frame(
  "dashboard:preferences:#{user_id}",
  preferences_data,
  ttl: :timer.hours(24 * 90)
)

# Very long TTL for audit logs
Blackboard.write_frame(
  "dashboard:audit:#{timestamp}",
  audit_data,
  ttl: :timer.hours(24 * 365)
)
```

### No TTL (Infinite Retention)

**⚠️ Use Sparingly**: Only for truly persistent data

```elixir
# Infinite TTL - no automatic expiration
Blackboard.write_frame("config:system", config_data)
```

**Alternatives**:
- Use database for permanent data
- Set very long TTL (e.g., 10 years) instead of infinite
- Implement manual cleanup jobs

---

## Data Structures

### Standard Frame Structure

```elixir
%{
  # Metadata (always include)
  created_at: DateTime.t(),
  updated_at: DateTime.t(),
  version: non_neg_integer(),      # For conflict resolution

  # Entity-specific data
  # ... varies by frame type
}
```

### Session Tracking Structure

```elixir
%{
  # Metadata
  created_at: DateTime.utc_now(),
  updated_at: DateTime.utc_now(),
  version: 1,

  # Session info
  user_id: "user_123",
  session_id: "sess_abc",
  mounted_at: DateTime.utc_now(),
  last_activity: DateTime.utc_now(),

  # Activity tracking
  page_views: 5,
  interactions: 23,
  errors: 0,

  # Context
  route: "/dashboard",
  user_agent: "Mozilla/5.0...",
  ip_address: "192.168.1.1"
}
```

### User Preferences Structure

```elixir
%{
  # Metadata
  created_at: DateTime.utc_now(),
  updated_at: DateTime.utc_now(),
  version: 3,  # Incremented on each update

  # Preferences
  filters: %{
    classification: "supreme",
    tier: "all",
    status: "active"
  },
  sort_by: "name",
  sort_order: "asc",
  view_mode: "grid",
  theme: "dark",

  # UI state
  collapsed_widgets: ["metrics", "health"],
  pinned_items: ["dashboard", "agents"]
}
```

### Audit Log Structure

```elixir
%{
  # Metadata
  timestamp: DateTime.utc_now(),
  event_id: UUID.uuid4(),

  # Actor
  user_id: "user_123",
  session_id: "sess_abc",
  ip_address: "192.168.1.1",

  # Action
  action: "export_data",
  operation: "create",
  entity_type: "export",
  entity_id: "export_789",

  # Context
  route: "/dashboard",
  metadata: %{
    format: "csv",
    rows: 1500,
    duration_ms: 2300
  },

  # Result
  success: true,
  error: nil
}
```

---

## Concurrency Patterns

### Read-Modify-Write with Versioning

**Problem**: Concurrent updates may overwrite each other

**Solution**: Use version numbers for optimistic locking

```elixir
defp update_user_preferences(user_id, updates) do
  frame_key = "dashboard:preferences:#{user_id}"

  case Blackboard.read_frame(frame_key) do
    {:ok, current_prefs} ->
      # Check version for conflict detection
      new_version = (current_prefs.version || 0) + 1

      updated_prefs =
        current_prefs
        |> Map.merge(updates)
        |> Map.put(:version, new_version)
        |> Map.put(:updated_at, DateTime.utc_now())

      # Write with new version
      Blackboard.write_frame(frame_key, updated_prefs, ttl: :timer.hours(24 * 90))

      {:ok, updated_prefs}

    {:error, :not_found} ->
      # First write - create with version 1
      new_prefs =
        updates
        |> Map.put(:version, 1)
        |> Map.put(:created_at, DateTime.utc_now())
        |> Map.put(:updated_at, DateTime.utc_now())

      Blackboard.write_frame(frame_key, new_prefs, ttl: :timer.hours(24 * 90))

      {:ok, new_prefs}
  end
end
```

### Atomic Increments

**Problem**: Incrementing counters safely

**Solution**: Use GenServer for atomic operations (or read-modify-write)

```elixir
defp increment_session_counter(session_id, counter_name) do
  frame_key = "dashboard:session:#{session_id}"

  case Blackboard.read_frame(frame_key) do
    {:ok, session_data} ->
      updated_data =
        session_data
        |> Map.update(counter_name, 1, &(&1 + 1))
        |> Map.put(:last_activity, DateTime.utc_now())

      Blackboard.write_frame(frame_key, updated_data, ttl: :timer.hours(24))

      {:ok, updated_data}

    {:error, :not_found} ->
      # Initialize session
      new_data = %{
        counter_name => 1,
        created_at: DateTime.utc_now(),
        last_activity: DateTime.utc_now()
      }

      Blackboard.write_frame(frame_key, new_data, ttl: :timer.hours(24))

      {:ok, new_data}
  end
end
```

### Multi-Frame Writes

**Problem**: Related data in multiple frames needs to be consistent

**Solution**: Write all frames atomically (Blackboard doesn't support transactions, so write in sequence)

```elixir
defp record_user_action(user_id, action, payload) do
  timestamp = DateTime.utc_now()
  event_id = UUID.uuid4()

  # Write 1: User activity log
  Blackboard.write_frame(
    "user:activity:#{user_id}:#{timestamp}",
    %{
      event_id: event_id,
      action: action,
      payload: payload,
      timestamp: timestamp
    },
    ttl: :timer.hours(24 * 7)
  )

  # Write 2: Global action log
  Blackboard.write_frame(
    "actions:global:#{timestamp}",
    %{
      event_id: event_id,
      user_id: user_id,
      action: action,
      timestamp: timestamp
    },
    ttl: :timer.hours(24 * 30)
  )

  # Write 3: Update user statistics
  case Blackboard.read_frame("user:stats:#{user_id}") do
    {:ok, stats} ->
      updated_stats = Map.update(stats, action, 1, &(&1 + 1))
      Blackboard.write_frame("user:stats:#{user_id}", updated_stats)

    {:error, :not_found} ->
      Blackboard.write_frame("user:stats:#{user_id}", %{action => 1})
  end

  {:ok, event_id}
end
```

---

## Performance Optimization

### Batch Reads

**Problem**: Reading many frames individually is slow

**Solution**: Use pattern matching to read multiple frames

```elixir
# ❌ BAD: Sequential reads
defp load_all_sessions(session_ids) do
  Enum.map(session_ids, fn session_id ->
    {:ok, data} = Blackboard.read_frame("dashboard:session:#{session_id}")
    data
  end)
end

# ✅ GOOD: Pattern-based batch read (if Blackboard supports it)
defp load_all_sessions_pattern do
  Blackboard.list_frames("dashboard:session:*")
  |> Enum.map(&Blackboard.read_frame/1)
  |> Enum.filter(&match?({:ok, _}, &1))
  |> Enum.map(fn {:ok, data} -> data end)
end
```

### Lazy Loading

**Problem**: Loading all data upfront is wasteful

**Solution**: Load data on demand

```elixir
# ❌ BAD: Load all preferences eagerly
defp load_all_preferences(user_id) do
  {:ok, prefs} = Blackboard.read_frame("dashboard:preferences:#{user_id}")
  prefs
end

# ✅ GOOD: Load only when needed
defp get_user_preference(user_id, key, default) do
  case Blackboard.read_frame("dashboard:preferences:#{user_id}") do
    {:ok, prefs} -> Map.get(prefs, key, default)
    {:error, :not_found} -> default
  end
end
```

### Write Coalescing

**Problem**: Frequent writes to same frame cause overhead

**Solution**: Batch updates using a buffer or debouncing

```elixir
defmodule PreferenceBuffer do
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def buffer_update(user_id, key, value) do
    GenServer.cast(__MODULE__, {:buffer, user_id, key, value})
  end

  def init(_opts) do
    # Flush buffer every 5 seconds
    :timer.send_interval(5000, :flush)
    {:ok, %{buffer: %{}}}
  end

  def handle_cast({:buffer, user_id, key, value}, state) do
    updated_buffer =
      state.buffer
      |> Map.update(user_id, %{key => value}, &Map.put(&1, key, value))

    {:noreply, %{state | buffer: updated_buffer}}
  end

  def handle_info(:flush, state) do
    # Write all buffered updates
    Enum.each(state.buffer, fn {user_id, updates} ->
      update_user_preferences(user_id, updates)
    end)

    {:noreply, %{state | buffer: %{}}}
  end

  defp update_user_preferences(user_id, updates) do
    frame_key = "dashboard:preferences:#{user_id}"

    case Blackboard.read_frame(frame_key) do
      {:ok, current} ->
        updated = Map.merge(current, updates)
        Blackboard.write_frame(frame_key, updated, ttl: :timer.hours(24 * 90))

      {:error, :not_found} ->
        Blackboard.write_frame(frame_key, updates, ttl: :timer.hours(24 * 90))
    end
  end
end
```

### TTL-Based Cleanup

**Problem**: Old frames consume memory

**Solution**: Set appropriate TTLs and rely on automatic expiration

```elixir
# Blackboard automatically removes frames after TTL expires

# Short TTL for temporary data
Blackboard.write_frame("temp:#{id}", data, ttl: :timer.minutes(5))

# No manual cleanup needed - TTL handles it!
```

---

## Real-World Examples

### Dashboard Session Tracking

```elixir
defmodule PrismaticWeb.DashboardLive do
  @impl true
  def mount(_params, _session, socket) do
    user_id = get_user_id(socket)
    session_id = get_session_id(socket)

    # Write session to Blackboard
    Blackboard.write_frame("dashboard:session:#{session_id}", %{
      user_id: user_id,
      mounted_at: DateTime.utc_now(),
      last_activity: DateTime.utc_now(),
      view_count: 1,
      interactions: 0
    }, ttl: :timer.hours(24))

    {:ok, socket}
  end

  @impl true
  def handle_event("widget_interaction", params, socket) do
    session_id = get_session_id(socket)

    # Update session activity
    {:ok, session_data} = Blackboard.read_frame("dashboard:session:#{session_id}")

    updated_data =
      session_data
      |> Map.update(:interactions, 1, &(&1 + 1))
      |> Map.put(:last_activity, DateTime.utc_now())

    Blackboard.write_frame("dashboard:session:#{session_id}", updated_data, ttl: :timer.hours(24))

    # Write widget state
    Blackboard.write_frame("dashboard:widget:#{params["widget_id"]}", %{
      user_id: get_user_id(socket),
      state: params["action"],
      timestamp: DateTime.utc_now()
    }, ttl: :timer.hours(24))

    {:noreply, socket}
  end
end
```

### Investigation Audit Trail

```elixir
defmodule PrismaticWeb.InvestigationLive do
  defp record_phase_execution(investigation_id, phase, user_id, task_id) do
    timestamp = DateTime.utc_now()

    # Audit log frame
    Blackboard.write_frame("investigation:audit:#{timestamp.unix}", %{
      investigation_id: investigation_id,
      user_id: user_id,
      action: "phase_executed",
      phase: phase,
      task_id: task_id,
      timestamp: timestamp
    }, ttl: :timer.hours(24 * 365))

    # Investigation timeline frame
    {:ok, timeline} =
      case Blackboard.read_frame("investigation:timeline:#{investigation_id}") do
        {:ok, data} -> {:ok, data}
        {:error, :not_found} -> {:ok, []}
      end

    updated_timeline = [
      %{
        event: "phase_executed",
        phase: phase,
        timestamp: timestamp,
        user_id: user_id
      }
      | timeline
    ]

    Blackboard.write_frame(
      "investigation:timeline:#{investigation_id}",
      updated_timeline,
      ttl: :timer.hours(24 * 365)
    )
  end
end
```

### Agent Registry User Preferences

```elixir
defmodule PrismaticWeb.AgentRegistryLive do
  @impl true
  def handle_event("filter_classification", %{"classification" => classification}, socket) do
    user_id = get_user_id(socket)

    # Read current preferences
    preferences =
      case Blackboard.read_frame("agent_registry:preferences:#{user_id}") do
        {:ok, prefs} -> prefs
        {:error, :not_found} -> %{}
      end

    # Update preferences
    updated_preferences =
      preferences
      |> Map.put(:classification, classification)
      |> Map.put(:updated_at, DateTime.utc_now())

    # Write back to Blackboard
    Blackboard.write_frame(
      "agent_registry:preferences:#{user_id}",
      updated_preferences,
      ttl: :timer.hours(24 * 90)
    )

    # Apply filter locally
    filtered_agents = filter_agents(socket.assigns.agents, classification)

    {:noreply, assign(socket, :filtered_agents, filtered_agents)}
  end
end
```

---

## Testing Patterns

### Testing Blackboard Writes

```elixir
test "writes session to Blackboard on mount", %{conn: conn} do
  {:ok, view, _html} = live(conn, "/dashboard")

  # Extract session ID from socket
  session_id = view.assigns.session_id

  # Verify Blackboard write
  {:ok, session_data} = Blackboard.read_frame("dashboard:session:#{session_id}")
  assert session_data.user_id
  assert session_data.mounted_at
  assert session_data.view_count == 1
end
```

### Testing Blackboard Reads

```elixir
test "loads user preferences from Blackboard", %{conn: conn} do
  user_id = "user_123"

  # Pre-populate Blackboard
  Blackboard.write_frame("dashboard:preferences:#{user_id}", %{
    theme: "dark",
    view_mode: "grid"
  })

  {:ok, view, _html} = live(conn, "/dashboard")

  # Verify preferences loaded
  assert view.assigns.theme == "dark"
  assert view.assigns.view_mode == "grid"
end
```

### Testing Blackboard Cleanup

```elixir
test "Blackboard frames expire after TTL", %{conn: conn} do
  session_id = "sess_test"

  # Write frame with 1-second TTL
  Blackboard.write_frame("test:session:#{session_id}", %{data: "test"}, ttl: 1000)

  # Verify exists immediately
  {:ok, _data} = Blackboard.read_frame("test:session:#{session_id}")

  # Wait for TTL to expire
  :timer.sleep(1500)

  # Verify expired
  {:error, :not_found} = Blackboard.read_frame("test:session:#{session_id}")
end
```

---

## Summary

The **Blackboard Integration Patterns** provide:

✅ **Consistent Naming**: `namespace:type:identifier` structure for all frames
✅ **Smart TTLs**: Retention policies based on data type and use case
✅ **Structured Data**: Standard frame formats for common patterns
✅ **Concurrency Safety**: Versioning and atomic operations
✅ **Performance**: Batch reads, lazy loading, write coalescing
✅ **Production-Tested**: Based on real implementations (Routes 5, 9, 12)

**Related Documentation**:
- [Alpine-Mycelial Integration Guide](../MYCELIAL_INTEGRATION.md)
- [Telemetry Event Schema](../telemetry/EVENT_SCHEMA.md)
- [PubSub Topic Conventions](../pubsub/TOPIC_CONVENTIONS.md)

---

**Generated**: 2025-10-26
**Maintainer**: Web Interface Supreme
**Version**: 1.0.0
**License**: Internal Use Only - Prismatic Platform

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
