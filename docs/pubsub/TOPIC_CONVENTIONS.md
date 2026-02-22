# PubSub Topic Naming Conventions

**Version**: 1.0.0
**Last Updated**: 2025-10-26
**Maintainer**: Web Interface Supreme
**Status**: Production-Ready

---

## Table of Contents

1. [Overview](#overview)
2. [Topic Hierarchy](#topic-hierarchy)
3. [Naming Patterns](#naming-patterns)
4. [Broadcast vs Subscribe](#broadcast-vs-subscribe)
5. [Message Payload Standards](#message-payload-standards)
6. [Error Handling](#error-handling)
7. [Real-World Examples](#real-world-examples)
8. [Performance Considerations](#performance-considerations)

---

## Overview

Phoenix PubSub enables real-time communication between LiveView processes and other parts of the application. Consistent topic naming and message formats ensure:

- **Predictable Behavior**: Developers know where to find events
- **Scalability**: Topic hierarchy prevents broadcast storms
- **Debugging**: Clear topic names aid troubleshooting
- **Integration**: External systems can subscribe to public topics

---

## Topic Hierarchy

### Standard Format

```
module:scope:entity
```

**Components**:
- **module**: LiveView module name (snake_case)
- **scope**: Event scope (`global`, `user`, `entity`)
- **entity**: Specific entity ID (optional)

### Hierarchy Levels

#### Level 1: Global Topics

**Format**: `module:global`

**Purpose**: Platform-wide events visible to all subscribers

**Examples**:
```elixir
"dashboard:global"          # All dashboard events
"agent_registry:global"     # All agent registry events
"investigations:global"     # All investigation events
```

**Use Cases**:
- Cross-user notifications
- System-wide announcements
- Coordinated state changes

#### Level 2: Scoped Topics

**Format**: `module:scope`

**Purpose**: Events related to a specific scope (user, organization, etc.)

**Examples**:
```elixir
"dashboard:filters"         # Dashboard filter changes
"dashboard:adapters"        # Dashboard adapter actions
"agent_registry:updates"    # Agent registry data updates
"investigations:phases"     # Investigation phase events
```

**Use Cases**:
- Module-specific event categories
- Filtered event streams
- Organized subscriptions

#### Level 3: Entity Topics

**Format**: `module:entity:#{id}`

**Purpose**: Events for a specific entity instance

**Examples**:
```elixir
"dashboard:session:#{session_id}"           # Session-specific events
"investigations:#{investigation_id}"        # Single investigation events
"agents:#{agent_id}"                        # Single agent events
```

**Use Cases**:
- Per-entity real-time updates
- Scoped notifications
- Efficient message routing

---

## Naming Patterns

### Module Naming

**Pattern**: Use snake_case version of LiveView module name

```elixir
# LiveView Module → PubSub Topic Prefix
DashboardLive              → "dashboard:*"
AgentRegistryLive          → "agent_registry:*"
InvestigationLive          → "investigations:*"
ObservabilityLive          → "observability:*"
```

### Scope Naming

**Common Scopes**:

| Scope | Description | Example |
|-------|-------------|---------|
| `global` | Platform-wide events | `dashboard:global` |
| `updates` | Data update events | `agent_registry:updates` |
| `filters` | Filter change events | `dashboard:filters` |
| `actions` | User action events | `dashboard:actions` |
| `metrics` | Performance metrics | `metrics:system` |
| `errors` | Error notifications | `errors:critical` |

### Entity Naming

**Pattern**: Use entity type and ID

```elixir
"investigations:#{investigation_id}"
"agents:#{agent_id}"
"users:#{user_id}"
"sessions:#{session_id}"
```

### Special Topics

**System Topics**:
```elixir
"system:health"             # System health events
"system:alerts"             # System alerts
"metrics:system"            # System-level metrics
"metrics:adapters"          # Adapter-level metrics
"quality:gates"             # Quality gate events
```

---

## Broadcast vs Subscribe

### Subscription Pattern

**Where**: In `mount/3`, only when `connected?(socket)`

**Why**: Avoid subscribing during initial HTTP render

```elixir
@impl true
def mount(_params, _session, socket) do
  if connected?(socket) do
    # Subscribe to relevant topics
    Phoenix.PubSub.subscribe(MyApp.PubSub, "dashboard:global")
    Phoenix.PubSub.subscribe(MyApp.PubSub, "dashboard:filters")
    Phoenix.PubSub.subscribe(MyApp.PubSub, "metrics:system")
  end

  {:ok, socket}
end
```

### Broadcast Pattern

**Where**: In `handle_event/3`, after state mutations

**Why**: Notify other LiveView instances of changes

```elixir
@impl true
def handle_event("apply_filter", %{"filter" => filter}, socket) do
  # Apply filter locally
  socket = apply_filter(socket, filter)

  # Broadcast to other users
  Phoenix.PubSub.broadcast(
    MyApp.PubSub,
    "dashboard:filters",
    {:filter_applied, %{
      user_id: get_user_id(socket),
      filter_type: filter.type,
      filter_value: filter.value,
      timestamp: DateTime.utc_now()
    }}
  )

  {:noreply, socket}
end
```

### Handling Broadcasts

**Where**: In `handle_info/2`

**Pattern**: Match on broadcast message tuple

```elixir
@impl true
def handle_info({:filter_applied, %{user_id: other_user_id} = data}, socket) do
  current_user = get_user_id(socket)

  # Only react if from another user
  if other_user_id != current_user do
    Logger.info("Filter applied by another user",
      user_id: other_user_id,
      filter_type: data.filter_type
    )

    # Optionally update local state
    socket = maybe_refresh_data(socket, data)
  end

  {:noreply, socket}
end
```

---

## Message Payload Standards

### Standard Message Format

All broadcast messages should follow this tuple structure:

```elixir
{:event_name, %{payload_map}}
```

**Components**:
- **event_name**: Atom describing the event (past tense verb)
- **payload_map**: Map containing event data

### Required Payload Fields

```elixir
%{
  user_id: String.t(),              # User who triggered the event
  timestamp: DateTime.t()           # UTC timestamp of event
}
```

### Recommended Payload Fields

```elixir
%{
  session_id: String.t(),           # Session ID (for debugging)
  entity_id: String.t() | nil,      # Related entity ID
  action: String.t(),               # Specific action taken
  metadata: map()                   # Additional context
}
```

### Event-Specific Payloads

#### Filter Applied

```elixir
{:filter_applied, %{
  user_id: "user_123",
  session_id: "sess_abc",
  filter_type: "classification",
  filter_value: "supreme_coordinator",
  timestamp: DateTime.utc_now()
}}
```

#### Data Created

```elixir
{:data_created, %{
  user_id: "user_123",
  session_id: "sess_abc",
  entity_type: "investigation",
  entity_id: "inv_456",
  timestamp: DateTime.utc_now(),
  metadata: %{name: "New Investigation", status: "active"}
}}
```

#### Error Occurred

```elixir
{:error_occurred, %{
  user_id: "user_123",
  session_id: "sess_abc",
  operation: "export_data",
  error_type: "Elixir.File.Error",
  error_message: "Permission denied",
  timestamp: DateTime.utc_now()
}}
```

#### Widget State Changed

```elixir
{:widget_state_changed, %{
  user_id: "user_123",
  session_id: "sess_abc",
  widget_id: "metrics-chart",
  action: "collapsed",
  timestamp: DateTime.utc_now()
}}
```

---

## Error Handling

### Subscription Errors

**Problem**: PubSub not available during tests or initialization

**Solution**: Wrap subscriptions in try/rescue

```elixir
if connected?(socket) do
  try do
    Phoenix.PubSub.subscribe(MyApp.PubSub, "dashboard:global")
  rescue
    error ->
      Logger.warning("PubSub subscription failed",
        error: inspect(error),
        topic: "dashboard:global"
      )
      :ok
  end
end
```

### Broadcast Errors

**Problem**: Broadcasting to a topic with no subscribers

**Solution**: Use `broadcast/3` (returns `:ok` even if no subscribers)

```elixir
# ✅ GOOD: Always returns :ok
Phoenix.PubSub.broadcast(MyApp.PubSub, "topic", {:event, data})

# ❌ BAD: May fail if no subscribers
Phoenix.PubSub.broadcast!(MyApp.PubSub, "topic", {:event, data})
```

### Handle Unexpected Messages

**Problem**: Receiving unexpected message format

**Solution**: Add catchall `handle_info/2` clause

```elixir
@impl true
def handle_info({:expected_event, payload}, socket) do
  # Handle expected event
  {:noreply, socket}
end

@impl true
def handle_info(msg, socket) do
  # Log unexpected messages
  Logger.warning("Unexpected message received",
    message: inspect(msg),
    module: __MODULE__
  )

  {:noreply, socket}
end
```

---

## Real-World Examples

### Dashboard LiveView

**Topics Subscribed**:
```elixir
if connected?(socket) do
  Phoenix.PubSub.subscribe(Prismatic.PubSub, "storage_metrics")
  Phoenix.PubSub.subscribe(Prismatic.PubSub, "metrics:system")
  Phoenix.PubSub.subscribe(Prismatic.PubSub, "metrics:adapters")
  Phoenix.PubSub.subscribe(Prismatic.PubSub, "quality:gates")
  Phoenix.PubSub.subscribe(Prismatic.PubSub, "dashboard:global")
  Phoenix.PubSub.subscribe(Prismatic.PubSub, "dashboard:filters")
  Phoenix.PubSub.subscribe(Prismatic.PubSub, "dashboard:adapters")
end
```

**Broadcasts Sent**:
```elixir
# Widget interaction
Phoenix.PubSub.broadcast(
  Prismatic.PubSub,
  "dashboard:global",
  {:widget_state_changed, %{
    user_id: user_id,
    widget_id: widget_id,
    action: action,
    timestamp: DateTime.utc_now()
  }}
)

# Filter applied
Phoenix.PubSub.broadcast(
  Prismatic.PubSub,
  "dashboard:filters",
  {:filter_applied, %{
    user_id: user_id,
    filter_type: filter_type,
    value: value,
    timestamp: DateTime.utc_now()
  }}
)

# Adapter action
Phoenix.PubSub.broadcast(
  Prismatic.PubSub,
  "dashboard:adapters",
  {:adapter_action, %{
    user_id: user_id,
    adapter_id: adapter_id,
    action: action,
    timestamp: DateTime.utc_now()
  }}
)
```

**Message Handlers**:
```elixir
# System metrics update
@impl true
def handle_info(%{event: "system_metrics", payload: system_data}, socket) do
  socket = update(socket, :system_health, fn health ->
    Map.merge(health, system_data)
  end)

  {:noreply, socket}
end

# Widget state change from another user
@impl true
def handle_info({:widget_state_changed, %{user_id: other_user_id} = data}, socket) do
  current_user = get_user_id(socket)

  if other_user_id != current_user do
    Logger.debug("Dashboard received widget state change from another user",
      user_id: other_user_id,
      widget_id: data[:widget_id],
      action: data[:action]
    )
  end

  {:noreply, socket}
end

# Adapter action from another dashboard
@impl true
def handle_info({:adapter_action, %{user_id: other_user_id} = data}, socket) do
  current_user = get_user_id(socket)

  if other_user_id != current_user do
    Logger.info("Dashboard received adapter action from another user",
      user_id: other_user_id,
      adapter_id: data[:adapter_id],
      action: data[:action]
    )

    # Refresh adapters after 500ms delay
    socket = assign(socket, :loading_adapters, true)
    Process.send_after(self(), :refresh_adapters_after_remote_action, 500)
  end

  {:noreply, socket}
end
```

### Agent Registry LiveView

**Topics Subscribed**:
```elixir
if connected?(socket) do
  Phoenix.PubSub.subscribe(Prismatic.PubSub, "agent_registry:updates")
end
```

**Broadcasts Sent**:
```elixir
# Search performed
Phoenix.PubSub.broadcast(
  Prismatic.PubSub,
  "agent_registry:updates",
  {:search_performed, %{
    query: query,
    result_count: length(filtered_agents)
  }}
)

# Filter applied
Phoenix.PubSub.broadcast(
  Prismatic.PubSub,
  "agent_registry:updates",
  {:filter_applied, %{
    type: "classification",
    value: classification,
    result_count: length(filtered_agents)
  }}
)

# Agent viewed
Phoenix.PubSub.broadcast(
  Prismatic.PubSub,
  "agent_registry:updates",
  {:agent_viewed, %{agent_id: agent_id}}
)
```

### Investigation LiveView

**Topics Subscribed**:
```elixir
if connected?(socket) do
  Events.subscribe_global()
  Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:investigations")
  Phoenix.PubSub.subscribe(Prismatic.PubSub, "investigations:#{investigation_id}")
end
```

**Broadcasts Sent**:
```elixir
# Investigation created
Phoenix.PubSub.broadcast(Prismatic.PubSub, "investigations:global", {
  :investigation_created,
  %{
    id: society_id,
    name: name,
    subject: subject,
    user_id: user_id
  }
})

# Phase executed
Phoenix.PubSub.broadcast(Prismatic.PubSub, "investigations:#{investigation_id}", {
  :phase_executed,
  %{
    phase: phase,
    task_id: task_id,
    investigation_id: investigation_id
  }
})

# Evidence package created
Phoenix.PubSub.broadcast(Prismatic.PubSub, "investigations:#{investigation_id}", {
  :evidence_package_created,
  %{
    package_id: package.package_id,
    investigation_id: investigation_id
  }
})

# Anomaly detected
Phoenix.PubSub.broadcast(Prismatic.PubSub, "investigations:#{investigation_id}", {
  :anomaly_detected,
  %{
    anomaly_id: message.id,
    investigation_id: investigation_id,
    severity: severity,
    type: type
  }
})
```

---

## Performance Considerations

### Topic Granularity

**Trade-off**: Broad topics vs. specific topics

**✅ Broad Topics** (fewer subscriptions):
```elixir
# Pro: Single subscription for all events
Phoenix.PubSub.subscribe(App.PubSub, "dashboard:all_events")

# Con: Receives all events, even irrelevant ones
```

**✅ Specific Topics** (more subscriptions):
```elixir
# Pro: Only receives relevant events
Phoenix.PubSub.subscribe(App.PubSub, "dashboard:filters")
Phoenix.PubSub.subscribe(App.PubSub, "dashboard:widgets")

# Con: More subscription overhead
```

**Recommendation**: Use specific topics for high-frequency events, broad topics for low-frequency events

### Broadcast Scope

**Problem**: Broadcasting to global topics can cause performance issues at scale

**Solution**: Use scoped topics when possible

```elixir
# ❌ BAD: Global broadcast for per-user data
Phoenix.PubSub.broadcast(App.PubSub, "dashboard:all", {:event, user_id, data})

# ✅ GOOD: Scoped to specific user
Phoenix.PubSub.broadcast(App.PubSub, "dashboard:user:#{user_id}", {:event, data})
```

### Message Size

**Problem**: Large message payloads increase network overhead

**Solution**: Send minimal data, fetch details on demand

```elixir
# ❌ BAD: Large payload
Phoenix.PubSub.broadcast(App.PubSub, "topic", {:event, %{
  data: huge_dataset,  # 1MB of data
  metadata: ...
}})

# ✅ GOOD: Minimal payload with ID
Phoenix.PubSub.broadcast(App.PubSub, "topic", {:event, %{
  data_id: "dataset_123",  # Just the ID
  metadata: ...
}})

# Receiver fetches full data if needed
def handle_info({:event, %{data_id: id}}, socket) do
  data = fetch_data_by_id(id)  # Fetch on demand
  {:noreply, assign(socket, :data, data)}
end
```

### Subscription Cleanup

**Problem**: Subscriptions not cleaned up on unmount

**Solution**: Phoenix LiveView automatically unsubscribes on process termination (no manual cleanup needed)

```elixir
# ✅ GOOD: Automatic cleanup on LiveView unmount
if connected?(socket) do
  Phoenix.PubSub.subscribe(App.PubSub, "topic")
end

# No need for manual unsubscribe - Phoenix handles it!
```

### Scaling Considerations

**Phoenix PubSub Performance**:
- **Throughput**: Millions of messages/second on modern hardware
- **Latency**: < 10ms message delivery (same node)
- **Scalability**: Linear scaling with PubSub cluster

**Distributed PubSub**:
```elixir
# Configure PubSub adapter for distributed systems
config :my_app, MyApp.PubSub,
  adapter: Phoenix.PubSub.PG2,  # Default for single-node
  pool_size: System.schedulers_online() * 2

# For multi-node clusters
config :my_app, MyApp.PubSub,
  adapter: Phoenix.PubSub.Redis,  # Redis-backed PubSub
  host: "redis.example.com",
  port: 6379
```

---

## Testing PubSub

### Testing Subscriptions

```elixir
test "subscribes to dashboard:global on mount", %{conn: conn} do
  # Subscribe to same topic before mount
  Phoenix.PubSub.subscribe(MyApp.PubSub, "dashboard:global")

  {:ok, _view, _html} = live(conn, "/dashboard")

  # Broadcast test message
  Phoenix.PubSub.broadcast(MyApp.PubSub, "dashboard:global", {:test_event, %{}})

  # Verify LiveView receives it (would trigger handle_info)
  # Note: Testing exact handle_info behavior requires LiveViewTest assertions
end
```

### Testing Broadcasts

```elixir
test "broadcasts filter change", %{conn: conn} do
  # Subscribe before triggering event
  Phoenix.PubSub.subscribe(MyApp.PubSub, "dashboard:filters")

  {:ok, view, _html} = live(conn, "/dashboard")

  # Trigger event that should broadcast
  view
  |> element("#filter-form")
  |> render_change(%{"filter" => "active"})

  # Assert broadcast received
  assert_receive {:filter_applied, %{filter_type: "active", user_id: _user_id}}
end
```

### Testing Message Handlers

```elixir
test "handles filter_applied message from other user", %{conn: conn} do
  {:ok, view, _html} = live(conn, "/dashboard")

  # Simulate broadcast from another user
  send(view.pid, {:filter_applied, %{
    user_id: "other_user_123",
    filter_type: "classification",
    filter_value: "supreme",
    timestamp: DateTime.utc_now()
  }})

  # Assert LiveView updates (check assigns or rendered HTML)
  # Exact assertion depends on implementation
end
```

---

## Summary

The **PubSub Topic Naming Conventions** provide:

✅ **Consistent Hierarchy**: `module:scope:entity` structure for all topics
✅ **Clear Semantics**: Topic names clearly indicate purpose and scope
✅ **Efficient Routing**: Granular topics prevent broadcast storms
✅ **Production-Tested**: Based on real implementations (Routes 5, 9, 12)
✅ **Scalable**: Supports both single-node and distributed PubSub

**Related Documentation**:
- [Alpine-Mycelial Integration Guide](../MYCELIAL_INTEGRATION.md)
- [Telemetry Event Schema](../telemetry/EVENT_SCHEMA.md)
- [Blackboard Integration Patterns](../blackboard/INTEGRATION_PATTERNS.md)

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
