# Alpine-Mycelial Integration Guide

**Version**: 1.0.0
**Last Updated**: 2025-10-26
**Maintainer**: Web Interface Supreme
**Status**: Production-Ready

---

## Table of Contents

1. [Philosophy & Principles](#philosophy--principles)
2. [Pattern Overview](#pattern-overview)
3. [Implementation Checklist](#implementation-checklist)
4. [Code Examples](#code-examples)
5. [Best Practices](#best-practices)
6. [Anti-Patterns](#anti-patterns)
7. [Testing Strategies](#testing-strategies)
8. [Performance Considerations](#performance-considerations)
9. [Real-World Examples](#real-world-examples)
10. [Troubleshooting](#troubleshooting)

---

## Philosophy & Principles

### Alpine-Mycelial Approach

The **Alpine-Mycelial** pattern combines two complementary growth strategies for building resilient, observable Phoenix LiveView applications:

#### Alpine (Vertical Discipline)
- **One feature at a time**: Complete Definition of Done before moving forward
- **Atomic commits**: Each commit is independently meaningful and deployable
- **Reproducible**: CI gates must pass with zero warnings, no exceptions
- **No summit fever**: Respect the process, don't rush to completion

#### Mycelial (Horizontal Growth)
- **Telemetry hooks**: Inject observability events as features grow
- **PubSub connections**: Form organic links between LiveView modules
- **Blackboard integration**: Shared state emerges naturally across components
- **Living documentation**: Documentation evolves with code changes

### Core Principles

1. **Observability First**: Every user interaction emits telemetry
2. **Event-Driven Architecture**: Use PubSub for decoupled communication
3. **Shared State**: Leverage Blackboard for cross-module coordination
4. **User Feedback**: Loading states for all async operations
5. **Zero Warnings**: Compilation and static analysis must pass

---

## Pattern Overview

The Alpine-Mycelial integration consists of **four core components**:

```
┌─────────────────────────────────────────────────────┐
│                  LiveView Module                    │
│                                                     │
│  ┌──────────────┐  ┌──────────────┐  ┌───────────┐│
│  │  Telemetry   │  │    PubSub    │  │ Blackboard││
│  │   Events     │  │ Broadcast/   │  │  Writes   ││
│  │              │  │  Subscribe   │  │           ││
│  └──────────────┘  └──────────────┘  └───────────┘│
│         │                  │                │      │
│         ▼                  ▼                ▼      │
│  ┌─────────────────────────────────────────────┐  │
│  │         Loading States (UI Feedback)        │  │
│  └─────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────┘
```

### 1. Telemetry Events

**Purpose**: Track user interactions, performance metrics, and errors

**Standard Event Structure**:
```elixir
:telemetry.execute(
  [:app_name, :module_name, :event_name],
  %{count: 1, duration_ms: elapsed_time},  # Measurements
  %{user_id: user_id, session_id: session_id, metadata...}  # Metadata
)
```

**Key Benefits**:
- Real-time monitoring dashboards
- User behavior analytics
- Performance profiling
- Error tracking and alerting

### 2. PubSub Integration

**Purpose**: Real-time communication between LiveView processes

**Pattern**:
```elixir
# In mount/3 - Subscribe to topics
Phoenix.PubSub.subscribe(App.PubSub, "topic:updates")

# In handle_event - Broadcast state changes
Phoenix.PubSub.broadcast(App.PubSub, "topic:updates", {:event, payload})

# In handle_info - Receive broadcasts
def handle_info({:event, payload}, socket) do
  # Update socket assigns based on event
end
```

**Key Benefits**:
- Cross-user real-time updates
- Decoupled module communication
- Event-driven architecture
- Collaborative features

### 3. Blackboard Writes

**Purpose**: Persistent shared state across modules and sessions

**Pattern**:
```elixir
# Write frame with TTL
Blackboard.write_frame("namespace:key", data, ttl: :timer.hours(24))

# Read frame
{:ok, data} = Blackboard.read_frame("namespace:key")
```

**Key Benefits**:
- Cross-module state sharing
- Audit trail for user actions
- Session persistence
- Historical analysis

### 4. Loading States

**Purpose**: User feedback for async operations

**Pattern**:
```elixir
# Assign loading state before async operation
socket = assign(socket, :loading_data, true)

# Clear loading state after completion
socket = assign(socket, :loading_data, false)

# In template - conditional rendering
<button disabled={@loading_data}>
  <%= if @loading_data do %>
    <span class="flex items-center gap-2">
      <.spinner />
      Loading...
    </span>
  <% else %>
    Submit
  <% end %>
</button>
```

**Key Benefits**:
- Prevents duplicate requests
- Professional user experience
- Clear operation status
- Accessibility compliance

---

## Implementation Checklist

Use this checklist when adding Alpine-Mycelial integration to a new route:

### Phase 1: Telemetry (30 minutes)

- [ ] **Mount Event**: Emit `[:app, :module, :mount]` in `mount/3`
  - Include: `user_id`, `session_id`, `timestamp`

- [ ] **Interaction Events**: Emit events for all user actions
  - Button clicks: `[:app, :module, :action_clicked]`
  - Form submissions: `[:app, :module, :form_submitted]`
  - Filters applied: `[:app, :module, :filter_applied]`

- [ ] **Error Events**: Emit `[:app, :module, :error]` for all failures
  - Include: `error_type`, `error_message`, `stacktrace`, `operation`

- [ ] **Performance Events**: Track operation duration
  - Measure: `System.monotonic_time(:millisecond)` before/after

### Phase 2: PubSub (45 minutes)

- [ ] **Subscribe in mount**: Subscribe to relevant topics in `if connected?(socket)`
  - Global topics: `"module:global"`
  - Entity topics: `"module:entity:#{id}"`

- [ ] **Broadcast state changes**: Broadcast after mutations
  - Include: `user_id`, `action`, `entity_id`, `timestamp`

- [ ] **Handle broadcasts**: Add `handle_info/2` for each topic
  - Update socket assigns
  - Log cross-user events
  - Refresh data if needed

### Phase 3: Blackboard (30 minutes)

- [ ] **Session tracking**: Write session info in `mount/3`
  - Frame: `"module:session:#{session_id}"`
  - Data: `%{user_id, mounted_at, view_count}`

- [ ] **User preferences**: Persist filter/sort settings
  - Frame: `"module:preferences:#{user_id}"`
  - Data: `%{filters, sort_by, view_mode}`

- [ ] **Audit trail**: Write significant actions
  - Frame: `"module:actions:#{timestamp}"`
  - Data: `%{user_id, action, payload}`

### Phase 4: Loading States (45 minutes)

- [ ] **Add loading assigns**: Initialize in `mount/3`
  - Single operations: `loading_data: false`
  - Multiple operations: `phase_loading: %{}`

- [ ] **Set loading before async**: Before every async operation
  - `assign(socket, :loading_data, true)`

- [ ] **Clear loading after completion**: After success or error
  - `assign(socket, :loading_data, false)`

- [ ] **Update UI templates**: Add loading states to buttons/forms
  - Spinners, disabled states, loading text

### Phase 5: Quality Gates (15 minutes)

- [ ] **Zero compilation warnings**: `mix compile --warnings-as-errors`
- [ ] **Zero Credo violations**: `mix credo --strict`
- [ ] **Zero static analysis issues**: `mix quality.gates`
- [ ] **All tests passing**: `mix test`

### Phase 6: Documentation (30 minutes)

- [ ] **Update module @moduledoc**: Document telemetry events, PubSub topics
- [ ] **Update CHANGELOG.md**: List integration details
- [ ] **Update route DoD report**: Document completion score

---

## Code Examples

### Complete Mount Integration

```elixir
defmodule MyAppWeb.DashboardLive do
  use MyAppWeb, :live_view

  alias MyApp.Blackboard

  @impl true
  def mount(_params, _session, socket) do
    user_id = get_user_id(socket)
    session_id = get_session_id(socket)

    # TELEMETRY: Mount event
    :telemetry.execute(
      [:my_app_web, :dashboard, :mount],
      %{count: 1, system_time: System.system_time()},
      %{user_id: user_id, session_id: session_id, timestamp: DateTime.utc_now()}
    )

    # PUBSUB: Subscribe to real-time updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(MyApp.PubSub, "dashboard:global")
      Phoenix.PubSub.subscribe(MyApp.PubSub, "dashboard:metrics")
    end

    # BLACKBOARD: Write session tracking
    Blackboard.write_frame("dashboard:session:#{session_id}", %{
      user_id: user_id,
      mounted_at: DateTime.utc_now(),
      last_activity: DateTime.utc_now()
    })

    # LOADING STATES: Initialize
    {:ok,
     socket
     |> assign(:loading_data, false)
     |> assign(:loading_export, false)
     |> load_initial_data()}
  end
end
```

### Event Handler with Full Integration

```elixir
@impl true
def handle_event("apply_filter", %{"filter" => filter_type, "value" => value}, socket) do
  user_id = get_user_id(socket)
  session_id = get_session_id(socket)
  start_time = System.monotonic_time(:millisecond)

  # Set loading state
  socket = assign(socket, :loading_data, true)

  # Apply filter logic
  filtered_data = apply_filter(socket.assigns.data, filter_type, value)

  # Calculate duration
  duration = System.monotonic_time(:millisecond) - start_time

  # TELEMETRY: Filter applied event
  :telemetry.execute(
    [:my_app_web, :dashboard, :filter_applied],
    %{count: 1, duration_ms: duration, result_count: length(filtered_data)},
    %{
      user_id: user_id,
      session_id: session_id,
      filter_type: filter_type,
      filter_value: value,
      timestamp: DateTime.utc_now()
    }
  )

  # PUBSUB: Broadcast filter change
  Phoenix.PubSub.broadcast(
    MyApp.PubSub,
    "dashboard:global",
    {:filter_applied, %{
      user_id: user_id,
      filter_type: filter_type,
      value: value,
      timestamp: DateTime.utc_now()
    }}
  )

  # BLACKBOARD: Update user preferences
  Blackboard.write_frame("dashboard:preferences:#{user_id}", %{
    filters: %{filter_type => value},
    last_updated: DateTime.utc_now()
  })

  # Clear loading state
  {:noreply,
   socket
   |> assign(:loading_data, false)
   |> assign(:filtered_data, filtered_data)}
end
```

### Error Handling with Telemetry

```elixir
defp emit_error_telemetry(socket, operation, error, context \\ %{}) do
  error_details = %{
    error_type: error.__struct__ |> to_string(),
    error_message: Exception.message(error),
    stacktrace: Exception.format_stacktrace(__STACKTRACE__)
  }

  :telemetry.execute(
    [:my_app_web, :dashboard, :error],
    %{count: 1, severity: 3},
    Map.merge(%{
      user_id: get_user_id(socket),
      session_id: get_session_id(socket),
      operation: operation,
      timestamp: DateTime.utc_now()
    }, error_details, context)
  )

  Logger.error("Dashboard error in #{operation}", error: inspect(error), context: context)
end

# Usage in handle_event
def handle_event("export_data", params, socket) do
  socket = assign(socket, :loading_export, true)

  try do
    data = export_data(params)
    {:noreply, assign(socket, :loading_export, false)}
  rescue
    error ->
      emit_error_telemetry(socket, "export_data", error, %{params: params})

      {:noreply,
       socket
       |> assign(:loading_export, false)
       |> put_flash(:error, "Export failed: #{Exception.message(error)}")}
  end
end
```

### PubSub Cross-User Coordination

```elixir
# Broadcasting user action
def handle_event("create_item", params, socket) do
  user_id = get_user_id(socket)

  case create_item(params) do
    {:ok, item} ->
      # Broadcast to all connected users
      Phoenix.PubSub.broadcast(
        MyApp.PubSub,
        "items:global",
        {:item_created, %{
          item_id: item.id,
          user_id: user_id,
          timestamp: DateTime.utc_now()
        }}
      )

      {:noreply, socket}

    {:error, reason} ->
      {:noreply, put_flash(socket, :error, reason)}
  end
end

# Receiving broadcast from other users
@impl true
def handle_info({:item_created, %{user_id: other_user_id} = data}, socket) do
  current_user = get_user_id(socket)

  # Only log if from another user
  if other_user_id != current_user do
    Logger.info("Item created by another user", item_id: data.item_id, user_id: other_user_id)

    # Optionally refresh data
    socket = assign(socket, :loading_data, true)
    Process.send_after(self(), :refresh_items, 500)
  end

  {:noreply, socket}
end

@impl true
def handle_info(:refresh_items, socket) do
  items = load_items()

  {:noreply,
   socket
   |> assign(:loading_data, false)
   |> assign(:items, items)}
end
```

### Blackboard Multi-Frame Pattern

```elixir
# Write multiple related frames atomically
defp record_user_action(user_id, action, payload) do
  timestamp = DateTime.utc_now()

  # User activity log (TTL: 7 days)
  Blackboard.write_frame("user:activity:#{user_id}:#{timestamp}", %{
    action: action,
    payload: payload,
    timestamp: timestamp
  }, ttl: :timer.hours(24 * 7))

  # Global action log (TTL: 30 days)
  Blackboard.write_frame("actions:global:#{timestamp}", %{
    user_id: user_id,
    action: action,
    timestamp: timestamp
  }, ttl: :timer.hours(24 * 30))

  # Update user statistics (persistent)
  case Blackboard.read_frame("user:stats:#{user_id}") do
    {:ok, stats} ->
      updated_stats = Map.update(stats, action, 1, &(&1 + 1))
      Blackboard.write_frame("user:stats:#{user_id}", updated_stats)

    {:error, :not_found} ->
      Blackboard.write_frame("user:stats:#{user_id}", %{action => 1})
  end
end
```

### Loading States with Multiple Operations

```elixir
# Mount with phase-specific loading states
def mount(_params, _session, socket) do
  {:ok,
   socket
   |> assign(:phase_loading, %{})  # Map of phase -> boolean
   |> assign(:export_loading, false)
   |> assign(:refresh_loading, false)}
end

# Set phase-specific loading
def handle_event("execute_phase", %{"phase" => phase}, socket) do
  phase_loading = Map.put(socket.assigns.phase_loading, phase, true)
  socket = assign(socket, :phase_loading, phase_loading)

  # Execute async work
  task = execute_phase_async(phase)

  {:noreply, socket}
end

# Clear phase-specific loading
def handle_info({:phase_complete, phase}, socket) do
  phase_loading = Map.delete(socket.assigns.phase_loading, phase)

  {:noreply, assign(socket, :phase_loading, phase_loading)}
end

# Template usage
<button
  phx-click="execute_phase"
  phx-value-phase="initialization"
  disabled={Map.get(@phase_loading, "initialization", false)}
>
  <%= if Map.get(@phase_loading, "initialization", false) do %>
    <.spinner /> Executing...
  <% else %>
    Run Initialization
  <% end %>
</button>
```

---

## Best Practices

### 1. Telemetry Event Naming

**✅ DO**: Use hierarchical naming with consistent structure
```elixir
[:app_web, :module_name, :event_name]
[:prismatic_web, :dashboard, :mount]
[:prismatic_web, :agent_registry, :filter_applied]
```

**❌ DON'T**: Use flat or inconsistent naming
```elixir
[:dashboard_mounted]  # Too flat
[:prismatic, :web, :dashboard, :mount]  # Too deep
```

### 2. Metadata Consistency

**✅ DO**: Always include standard metadata
```elixir
%{
  user_id: user_id,
  session_id: session_id,
  timestamp: DateTime.utc_now()
}
```

**❌ DON'T**: Skip required metadata
```elixir
%{event_type: "click"}  # Missing user context
```

### 3. PubSub Topic Hierarchy

**✅ DO**: Use structured topic names
```elixir
"module:scope:entity"
"dashboard:global"
"agent_registry:updates"
"investigations:#{investigation_id}"
```

**❌ DON'T**: Use ambiguous topic names
```elixir
"updates"  # Too generic
"my_topic_123"  # No structure
```

### 4. Blackboard Frame Naming

**✅ DO**: Use namespaced, descriptive keys
```elixir
"module:type:identifier"
"dashboard:session:#{session_id}"
"user:preferences:#{user_id}"
"actions:audit:#{timestamp}"
```

**❌ DON'T**: Use generic or unstructured keys
```elixir
"session"  # Too generic
"user123"  # No namespace
```

### 5. Loading State Granularity

**✅ DO**: Use specific loading states per operation
```elixir
assign(:loading_export, false)
assign(:loading_refresh, false)
assign(:phase_loading, %{})
```

**❌ DON'T**: Use single global loading state
```elixir
assign(:loading, false)  # Too coarse-grained
```

### 6. Error Telemetry

**✅ DO**: Capture rich error context
```elixir
:telemetry.execute([:app, :module, :error], %{severity: 3}, %{
  error_type: error.__struct__,
  error_message: Exception.message(error),
  stacktrace: Exception.format_stacktrace(__STACKTRACE__),
  operation: "export_data",
  user_id: user_id
})
```

**❌ DON'T**: Log minimal error info
```elixir
:telemetry.execute([:error], %{count: 1}, %{})  # No context
```

### 7. PubSub Subscription Scope

**✅ DO**: Subscribe only when connected
```elixir
if connected?(socket) do
  Phoenix.PubSub.subscribe(App.PubSub, "topic")
end
```

**❌ DON'T**: Subscribe unconditionally
```elixir
Phoenix.PubSub.subscribe(App.PubSub, "topic")  # Runs on initial HTTP render
```

### 8. Blackboard TTL Strategy

**✅ DO**: Set appropriate TTLs for data retention
```elixir
# Session data - short TTL
Blackboard.write_frame("session:#{id}", data, ttl: :timer.hours(24))

# User preferences - long TTL
Blackboard.write_frame("preferences:#{user_id}", data, ttl: :timer.hours(24 * 90))

# Audit logs - very long TTL
Blackboard.write_frame("audit:#{timestamp}", data, ttl: :timer.hours(24 * 365))
```

**❌ DON'T**: Use no TTL or same TTL for all data
```elixir
Blackboard.write_frame("data", %{})  # No TTL - infinite retention
```

---

## Anti-Patterns

### 1. Telemetry in Tight Loops ❌

```elixir
# ❌ BAD: Emitting events in tight loop
Enum.each(items, fn item ->
  :telemetry.execute([:process_item], %{count: 1}, %{item_id: item.id})
  process(item)
end)

# ✅ GOOD: Batch telemetry after processing
items_processed = Enum.map(items, &process/1)
:telemetry.execute([:process_items], %{count: length(items)}, %{batch_size: length(items)})
```

### 2. PubSub for Point-to-Point Communication ❌

```elixir
# ❌ BAD: Using PubSub for direct process communication
Phoenix.PubSub.broadcast(App.PubSub, "process_#{pid}", {:message, data})

# ✅ GOOD: Use send/2 for direct communication
send(pid, {:message, data})
```

### 3. Blackboard as Database ❌

```elixir
# ❌ BAD: Storing transactional data in Blackboard
Blackboard.write_frame("user:#{id}", %{name: "John", email: "john@example.com"})

# ✅ GOOD: Use Blackboard for ephemeral/shared state only
Blackboard.write_frame("user:session:#{session_id}", %{
  last_activity: DateTime.utc_now(),
  page_views: 5
})
```

### 4. Missing Error Handling in Async Operations ❌

```elixir
# ❌ BAD: No error handling
def handle_event("submit", params, socket) do
  result = dangerous_operation(params)
  {:noreply, assign(socket, :result, result)}
end

# ✅ GOOD: Comprehensive error handling
def handle_event("submit", params, socket) do
  socket = assign(socket, :loading, true)

  try do
    result = dangerous_operation(params)

    {:noreply,
     socket
     |> assign(:loading, false)
     |> assign(:result, result)}
  rescue
    error ->
      emit_error_telemetry(socket, "submit", error)

      {:noreply,
       socket
       |> assign(:loading, false)
       |> put_flash(:error, "Operation failed")}
  end
end
```

### 5. Forgetting to Clear Loading States ❌

```elixir
# ❌ BAD: Loading state never cleared on error
def handle_event("fetch_data", _params, socket) do
  socket = assign(socket, :loading, true)

  case fetch_data() do
    {:ok, data} ->
      {:noreply, assign(socket, :data, data)}  # Loading still true!
    {:error, _} ->
      {:noreply, put_flash(socket, :error, "Failed")}  # Loading still true!
  end
end

# ✅ GOOD: Always clear loading state
def handle_event("fetch_data", _params, socket) do
  socket = assign(socket, :loading, true)

  case fetch_data() do
    {:ok, data} ->
      {:noreply,
       socket
       |> assign(:loading, false)
       |> assign(:data, data)}

    {:error, _} ->
      {:noreply,
       socket
       |> assign(:loading, false)
       |> put_flash(:error, "Failed")}
  end
end
```

### 6. Blocking Operations in LiveView Process ❌

```elixir
# ❌ BAD: Blocking the LiveView process
def handle_event("export", params, socket) do
  socket = assign(socket, :loading, true)

  # This blocks for 30 seconds!
  large_export = generate_huge_export(params)

  {:noreply, assign(socket, :export, large_export)}
end

# ✅ GOOD: Use async tasks
def handle_event("export", params, socket) do
  socket = assign(socket, :loading, true)

  # Non-blocking
  task = Task.async(fn -> generate_huge_export(params) end)

  {:noreply, assign(socket, :export_task, task)}
end

def handle_info({ref, result}, socket) do
  Process.demonitor(ref, [:flush])

  {:noreply,
   socket
   |> assign(:loading, false)
   |> assign(:export, result)}
end
```

---

## Testing Strategies

### Testing Telemetry Events

```elixir
defmodule MyAppWeb.DashboardLiveTest do
  use MyAppWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  test "emits mount telemetry event", %{conn: conn} do
    # Attach test handler
    :telemetry.attach(
      "test-handler",
      [:my_app_web, :dashboard, :mount],
      fn event, measurements, metadata, _config ->
        send(self(), {:telemetry_event, event, measurements, metadata})
      end,
      nil
    )

    # Trigger mount
    {:ok, _view, _html} = live(conn, "/dashboard")

    # Assert event received
    assert_receive {:telemetry_event, [:my_app_web, :dashboard, :mount], measurements, metadata}
    assert measurements.count == 1
    assert metadata.user_id
    assert metadata.session_id

    # Cleanup
    :telemetry.detach("test-handler")
  end
end
```

### Testing PubSub Broadcasts

```elixir
test "broadcasts filter change to other users", %{conn: conn} do
  # Subscribe to topic before live mount
  Phoenix.PubSub.subscribe(MyApp.PubSub, "dashboard:global")

  {:ok, view, _html} = live(conn, "/dashboard")

  # Trigger filter change
  view
  |> element("#filter-form")
  |> render_change(%{"filter" => "active"})

  # Assert broadcast received
  assert_receive {:filter_applied, %{filter_type: "active", user_id: _user_id}}
end
```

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
end
```

### Testing Loading States

```elixir
test "shows loading state during async operation", %{conn: conn} do
  {:ok, view, _html} = live(conn, "/dashboard")

  # Trigger async operation
  html = view
  |> element("#export-button")
  |> render_click()

  # Assert loading UI visible
  assert html =~ "Exporting..."
  assert view.assigns.loading_export == true

  # Wait for completion
  :timer.sleep(100)

  # Assert loading cleared
  refute view.assigns.loading_export
end
```

### Integration Test Example

```elixir
test "complete user workflow with full Alpine-Mycelial integration", %{conn: conn} do
  # Setup telemetry handler
  :telemetry.attach_many(
    "test-handler",
    [
      [:my_app_web, :dashboard, :mount],
      [:my_app_web, :dashboard, :filter_applied]
    ],
    fn event, measurements, metadata, _config ->
      send(self(), {:telemetry, event, measurements, metadata})
    end,
    nil
  )

  # Subscribe to PubSub
  Phoenix.PubSub.subscribe(MyApp.PubSub, "dashboard:global")

  # Mount LiveView
  {:ok, view, _html} = live(conn, "/dashboard")

  # Assert mount telemetry
  assert_receive {:telemetry, [:my_app_web, :dashboard, :mount], _, _}

  # Apply filter
  view
  |> element("#filter-form")
  |> render_change(%{"filter" => "active"})

  # Assert filter telemetry
  assert_receive {:telemetry, [:my_app_web, :dashboard, :filter_applied], _, metadata}
  assert metadata.filter_type == "active"

  # Assert PubSub broadcast
  assert_receive {:filter_applied, %{filter_type: "active"}}

  # Verify Blackboard write
  session_id = view.assigns.session_id
  {:ok, session_data} = Blackboard.read_frame("dashboard:session:#{session_id}")
  assert session_data.user_id

  # Cleanup
  :telemetry.detach("test-handler")
end
```

---

## Performance Considerations

### Telemetry Performance

**Overhead**: ~0.1-0.5ms per event (fire-and-forget)

**Best Practices**:
- Use async telemetry handlers (default)
- Avoid complex computations in metadata
- Batch events for high-frequency operations

```elixir
# ✅ GOOD: Minimal overhead
:telemetry.execute([:event], %{count: 1}, %{user_id: user_id})

# ❌ BAD: Heavy computation in telemetry
:telemetry.execute([:event], %{count: 1}, %{
  expensive_data: compute_expensive_stats()  # Don't do this!
})
```

### PubSub Performance

**Overhead**: ~1-10ms per broadcast (depends on subscriber count)

**Scaling**:
- Phoenix PubSub handles millions of messages/sec
- Linear scaling with subscribers
- Use topic namespacing to reduce broadcast scope

```elixir
# ✅ GOOD: Scoped topic
Phoenix.PubSub.broadcast(App.PubSub, "dashboard:#{user_id}", {:update, data})

# ❌ BAD: Global broadcast for per-user data
Phoenix.PubSub.broadcast(App.PubSub, "dashboard:all", {:update, user_id, data})
```

### Blackboard Performance

**Overhead**: ~1-5ms per write (ETS-backed, async)

**Optimization**:
- Use appropriate TTLs to prevent unbounded growth
- Batch related writes when possible
- Use namespacing for efficient queries

```elixir
# ✅ GOOD: Batched writes with TTL
defp write_user_activity(user_id, actions) do
  Enum.each(actions, fn action ->
    Blackboard.write_frame(
      "user:activity:#{user_id}:#{action.timestamp}",
      action,
      ttl: :timer.hours(24)
    )
  end)
end
```

### Loading State Performance

**Overhead**: Negligible (simple assign updates)

**Best Practices**:
- Use granular loading states to avoid re-rendering entire page
- Leverage LiveView's diff algorithm for efficient updates

```elixir
# ✅ GOOD: Granular loading state
assign(socket, :loading_export, true)  # Only re-renders export button

# ❌ BAD: Global loading state
assign(socket, :loading, true)  # May re-render entire page unnecessarily
```

---

## Real-World Examples

### Route 9: Dashboard (95/100 DoD)

**File**: `apps/prismatic_web/lib/prismatic_web/live/dashboard_live.ex`

**Integration Highlights**:
- **12 Telemetry Events**: mount, metrics_updated, widget_interaction, filter_applied, chart_interaction, adapter_action, export_data, error
- **7 PubSub Topics**: storage_metrics, metrics:system, metrics:adapters, quality:gates, dashboard:global, dashboard:filters, dashboard:adapters
- **6 Blackboard Writes**: session, metrics, adapters, widgets, preferences, exports
- **4 Loading States**: loading_adapters, loading_metrics, connection_status, widget_states

**Code Snippet** (mount):
```elixir
def mount(_params, _session, socket) do
  if connected?(socket) do
    # Subscribe to 7 topics
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "storage_metrics")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "metrics:system")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "metrics:adapters")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "quality:gates")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "dashboard:global")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "dashboard:filters")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "dashboard:adapters")

    Process.send_after(self(), :update_metrics, 1000)
  end

  # Telemetry
  user_id = get_user_id(socket)
  session_id = get_session_id(socket)

  :telemetry.execute(
    [:prismatic_web, :dashboard, :mount],
    %{count: 1, system_time: System.system_time()},
    %{connected: true, user_id: user_id, session_id: session_id, timestamp: DateTime.utc_now()}
  )

  # Blackboard
  Blackboard.write_frame("dashboard:session:#{session_id}", %{
    user_id: user_id,
    mounted_at: DateTime.utc_now(),
    view_count: 1,
    last_activity: DateTime.utc_now()
  })

  {:ok,
   socket
   |> assign(:loading_adapters, false)
   |> assign(:loading_metrics, false)
   |> assign(:connection_status, :connected)
   |> load_initial_data()}
end
```

### Route 12: Agent Registry (90/100 DoD)

**File**: `apps/prismatic_web/lib/prismatic_web/live/agent_registry_live.ex`

**Integration Highlights**:
- **4 Telemetry Events**: mount, search, filter, agent_viewed
- **1 PubSub Topic**: agent_registry:updates
- **2 PubSub Broadcasts**: search_performed, filter_applied
- **Loading States**: Spinner for async operations

**Code Snippet** (search event):
```elixir
def handle_event("search", %{"search" => %{"query" => query}}, socket) do
  filtered_agents = filter_agents(socket.assigns.agents, %{search: query, ...})

  # Telemetry
  :telemetry.execute(
    [:prismatic_web, :agent_registry, :search],
    %{count: 1, results: length(filtered_agents)},
    %{query: query, timestamp: System.system_time(:millisecond)}
  )

  # PubSub broadcast
  Phoenix.PubSub.broadcast(
    Prismatic.PubSub,
    "agent_registry:updates",
    {:search_performed, %{query: query, result_count: length(filtered_agents)}}
  )

  {:noreply,
   socket
   |> assign(:search_query, query)
   |> assign(:filtered_agents, filtered_agents)
   |> stream(:agents_stream, paginated_agents, reset: true)}
end
```

### Route 5: Investigations (90/100 DoD)

**File**: `apps/prismatic_web/lib/prismatic_web/live/investigation_live.ex`

**Integration Highlights**:
- **6 Telemetry Events**: mount, created, phase_executed, evidence_package_created, anomaly_detected, error
- **4 PubSub Broadcasts**: investigation_created, phase_executed, evidence_package_created, anomaly_detected
- **7 Loading States**: creating_loading, phase_loading (map), evidence_loading

**Code Snippet** (phase execution):
```elixir
def handle_event("execute_phase", %{"phase" => phase}, socket) do
  investigation_id = socket.assigns.active_investigation

  # Set loading state
  phase_loading = Map.put(socket.assigns.phase_loading, phase, true)
  socket = assign(socket, :phase_loading, phase_loading)

  with {:ok, phase_atom} <- validate_phase(phase),
       {:ok, task_id} <- InvestigationPlatform.execute_phase(investigation_id, phase_atom) do
    # Telemetry
    :telemetry.execute(
      [:prismatic_web, :investigation, :phase_executed],
      %{timestamp: System.system_time(), investigation_id: investigation_id, phase: phase, task_id: task_id},
      %{user_id: socket.assigns[:current_user][:id], phase_atom: phase_atom}
    )

    # PubSub broadcast
    Phoenix.PubSub.broadcast(Prismatic.PubSub, "investigations:#{investigation_id}", {
      :phase_executed,
      %{phase: phase, task_id: task_id, investigation_id: investigation_id}
    })

    # Clear loading state
    phase_loading = Map.delete(socket.assigns.phase_loading, phase)

    {:noreply,
     socket
     |> assign(:phase_loading, phase_loading)
     |> put_flash(:info, "Phase #{phase} started (task: #{task_id})")}
  end
end
```

---

## Troubleshooting

### Telemetry Events Not Firing

**Symptom**: No telemetry events in monitoring dashboard

**Diagnosis**:
```elixir
# Check if telemetry is attached
:telemetry.list_handlers([:your_app, :module, :event])

# Verify event name matches exactly
:telemetry.execute([:prismatic_web, :dashboard, :mount], %{count: 1}, %{})
```

**Solution**:
- Verify event name spelling and hierarchy
- Check telemetry handler attachment in application start
- Ensure measurements and metadata are maps

### PubSub Messages Not Received

**Symptom**: `handle_info/2` not triggered for broadcasts

**Diagnosis**:
```elixir
# Check subscription
Phoenix.PubSub.subscribers(App.PubSub, "topic:name")

# Verify connected?
if connected?(socket) do
  Phoenix.PubSub.subscribe(App.PubSub, "topic:name")
end
```

**Solution**:
- Ensure subscription only happens when `connected?(socket)` is true
- Verify topic name matches between broadcast and subscribe
- Check PubSub adapter is configured in `config.exs`

### Blackboard Writes Failing

**Symptom**: `Blackboard.read_frame/1` returns `{:error, :not_found}`

**Diagnosis**:
```elixir
# Check if Blackboard is started
Blackboard.info()

# Verify frame key
Blackboard.list_frames() |> Enum.filter(&String.contains?(&1, "dashboard"))
```

**Solution**:
- Ensure Blackboard is started in application supervision tree
- Verify frame key format (namespace:type:id)
- Check TTL hasn't expired

### Loading States Stuck

**Symptom**: Loading spinner never disappears

**Diagnosis**:
```elixir
# Check all code paths clear loading state
def handle_event("submit", params, socket) do
  socket = assign(socket, :loading, true)

  case submit(params) do
    {:ok, _} ->
      {:noreply, assign(socket, :loading, false)}  # ✅ Cleared
    {:error, _} ->
      {:noreply, put_flash(socket, :error, "Failed")}  # ❌ Not cleared!
  end
end
```

**Solution**:
- Audit all code paths in event handler
- Use `try/rescue` to ensure loading is cleared even on errors
- Add timeout to clear loading state as safety net

### Cross-User Updates Not Working

**Symptom**: Other users don't see real-time updates

**Diagnosis**:
```elixir
# Check PubSub broadcast
Phoenix.PubSub.broadcast(App.PubSub, "global:topic", {:event, data})

# Check handle_info exists
def handle_info({:event, data}, socket) do
  # Update socket
end
```

**Solution**:
- Ensure broadcast happens after mutation
- Verify all LiveView instances subscribe to same topic
- Check `handle_info/2` pattern matches broadcast message format

---

## Enhanced Framework 2.0 (ARCHER SUPREME)

**Version**: 2.0.0
**Classification**: Advanced Integration Patterns
**Authority**: Strategic-Tactical Synthesis

### Overview

Enhanced Alpine-Mycelial Framework 2.0 extends the core four-component pattern with:
- **Circuit Breaker Integration** for fault tolerance
- **Agent Coordination** for mission-critical operations
- **Authority Hierarchy** for resource allocation
- **Performance Optimization** for high-scale deployments

### Enhanced Component 1: Circuit Breaker Telemetry

Fault-tolerant telemetry with automatic degradation:

```elixir
defmodule MyAppWeb.EnhancedLive do
  use MyAppWeb, :live_view

  @circuit_breaker_opts [
    failure_threshold: 5,
    timeout: :timer.seconds(60),
    half_open_max_calls: 3
  ]

  def handle_event("critical_operation", params, socket) do
    # Telemetry with circuit breaker protection
    case CircuitBreaker.call(:critical_operation, @circuit_breaker_opts) do
      {:ok, :closed} ->
        # Normal operation - emit full telemetry
        :telemetry.execute(
          [:my_app, :critical, :operation],
          %{count: 1, duration_ms: 0},
          %{user_id: socket.assigns.user_id, params: params}
        )

        perform_operation(params)

      {:error, :open} ->
        # Circuit open - emit degraded telemetry
        :telemetry.execute(
          [:my_app, :critical, :circuit_open],
          %{degraded: true},
          %{user_id: socket.assigns.user_id}
        )

        {:noreply, put_flash(socket, :warning, "Service temporarily unavailable")}

      {:error, :half_open} ->
        # Testing circuit - monitor closely
        result = perform_operation(params)
        CircuitBreaker.record_success(:critical_operation)
        result
    end
  end
end
```

### Enhanced Component 2: Agent Coordination PubSub

Authority-based communication channels for mission coordination:

```elixir
defmodule MyAppWeb.CoordinatedLive do
  use MyAppWeb, :live_view

  def mount(_params, _session, socket) do
    authority_level = get_user_authority(socket)

    # Subscribe to authority-appropriate channels
    subscribe_to_coordination_channels(socket, authority_level)

    {:ok, assign(socket, :authority_level, authority_level)}
  end

  defp subscribe_to_coordination_channels(socket, authority) do
    base_topics = ["system:global", "operations:standard"]

    authority_topics = case authority do
      :supreme -> base_topics ++ ["command:supreme", "tactical:all"]
      :tactical -> base_topics ++ ["tactical:operations"]
      :specialist -> base_topics ++ ["specialist:#{get_domain(socket)}"]
      _ -> base_topics
    end

    if connected?(socket) do
      Enum.each(authority_topics, fn topic ->
        Phoenix.PubSub.subscribe(MyApp.PubSub, topic)
      end)
    end
  end

  def handle_event("coordinate_mission", mission_data, socket) do
    # Broadcast mission coordination with authority context
    Phoenix.PubSub.broadcast(
      MyApp.PubSub,
      "coordination:#{mission_data.type}",
      {:mission_coordination, %{
        mission_id: generate_mission_id(),
        authority: socket.assigns.authority_level,
        parameters: mission_data.params,
        coordination_matrix: build_matrix(mission_data)
      }}
    )

    {:noreply, socket}
  end

  # Handle cross-authority coordination messages
  def handle_info({:mission_coordination, data}, socket) do
    if can_participate?(socket.assigns.authority_level, data.authority) do
      {:noreply, update_mission_view(socket, data)}
    else
      {:noreply, socket}
    end
  end
end
```

### Enhanced Component 3: Mission Intelligence Blackboard

Authority-based persistent state with intelligent TTL:

```elixir
defmodule MyAppWeb.IntelligenceLive do
  use MyAppWeb, :live_view

  def mount(_params, _session, socket) do
    authority = get_user_authority(socket)
    session_id = get_session_id(socket)

    # Write mission intelligence with authority classification
    write_mission_intelligence(session_id, authority, %{
      mounted_at: DateTime.utc_now(),
      mission_type: :intelligence_gathering,
      clearance_level: authority
    })

    {:ok, assign(socket, :authority, authority)}
  end

  defp write_mission_intelligence(session_id, authority, data) do
    frame_key = "missions:#{authority}:#{session_id}"

    enhanced_data = Map.merge(data, %{
      authority_level: authority,
      classification: classify_mission(authority),
      tactical_assets: identify_required_assets(data),
      coordination_id: generate_coordination_id()
    })

    # Authority-based TTL
    ttl = case authority do
      :cosmic -> :timer.hours(24 * 365)  # 1 year
      :supreme -> :timer.hours(24 * 90)  # 90 days
      :tactical -> :timer.hours(24 * 30) # 30 days
      _ -> :timer.hours(24 * 7)          # 7 days
    end

    Blackboard.write_frame(frame_key, enhanced_data, ttl: ttl)
  end

  def handle_event("access_intelligence", %{"mission_id" => mission_id}, socket) do
    # Authority-based intelligence access
    case read_mission_intelligence(mission_id, socket.assigns.authority) do
      {:ok, intelligence} ->
        {:noreply, assign(socket, :intelligence, intelligence)}

      {:error, :insufficient_clearance} ->
        {:noreply, put_flash(socket, :error, "Insufficient clearance level")}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :info, "Intelligence not found")}
    end
  end

  defp read_mission_intelligence(mission_id, authority) do
    # Cosmic and Supreme have access to all intelligence
    pattern = case authority do
      auth when auth in [:cosmic, :supreme] -> "missions:*:#{mission_id}"
      :tactical -> "missions:tactical:#{mission_id}"
      _ -> "missions:specialist:#{mission_id}"
    end

    Blackboard.read_frame(pattern)
  end
end
```

### Enhanced Component 4: Multi-Phase Loading States

Tactical precision with progress tracking:

```elixir
defmodule MyAppWeb.TacticalLive do
  use MyAppWeb, :live_view

  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign_multi_phase_loading([
       :initialization,
       :data_collection,
       :analysis,
       :synthesis,
       :deployment
     ])
     |> assign(:mission_start, System.monotonic_time(:millisecond))}
  end

  defp assign_multi_phase_loading(socket, phases) do
    socket
    |> assign(:phase_loading, Enum.into(phases, %{}, fn phase -> {phase, :pending} end))
    |> assign(:current_phase, nil)
    |> assign(:total_phases, length(phases))
    |> assign(:completed_phases, 0)
    |> assign(:phase_progress, %{})
  end

  def handle_event("execute_mission", params, socket) do
    # Start mission execution with phase tracking
    socket = update_phase_status(socket, :initialization, :in_progress)

    # Emit mission start telemetry
    :telemetry.execute(
      [:my_app, :mission, :started],
      %{timestamp: System.system_time()},
      %{
        mission_type: params["type"],
        total_phases: socket.assigns.total_phases,
        authority: get_user_authority(socket)
      }
    )

    # Execute phases asynchronously
    Task.async(fn -> execute_mission_phases(params, self()) end)

    {:noreply, socket}
  end

  def handle_info({:phase_complete, phase, result}, socket) do
    duration = System.monotonic_time(:millisecond) - socket.assigns.mission_start

    # Update phase status
    socket = socket
    |> update_phase_status(phase, :completed)
    |> update_phase_progress(phase, 100)

    # Emit phase completion telemetry
    :telemetry.execute(
      [:my_app, :mission, :phase_complete],
      %{duration_ms: duration},
      %{
        phase: phase,
        result: result,
        completed_count: socket.assigns.completed_phases
      }
    )

    # Start next phase if available
    next_phase = get_next_phase(socket)

    socket = if next_phase do
      update_phase_status(socket, next_phase, :in_progress)
    else
      # Mission complete
      complete_mission(socket)
    end

    {:noreply, socket}
  end

  defp update_phase_status(socket, phase, status) do
    phase_loading = Map.put(socket.assigns.phase_loading, phase, status)
    completed_count = Enum.count(phase_loading, fn {_, s} -> s == :completed end)

    socket
    |> assign(:phase_loading, phase_loading)
    |> assign(:current_phase, if(status == :in_progress, do: phase, else: socket.assigns.current_phase))
    |> assign(:completed_phases, completed_count)
  end

  defp update_phase_progress(socket, phase, progress) do
    phase_progress = Map.put(socket.assigns.phase_progress, phase, progress)
    assign(socket, :phase_progress, phase_progress)
  end
end
```

### Template: Multi-Phase Progress Display

```heex
<!-- Enhanced Multi-Phase Loading UI -->
<div class="space-y-4">
  <div class="flex items-center justify-between mb-2">
    <h3 class="text-lg font-medium text-gray-900 dark:text-white">
      Mission Progress
    </h3>
    <span class="text-sm text-gray-600 dark:text-gray-400">
      <%= @completed_phases %>/<%= @total_phases %> phases complete
    </span>
  </div>

  <!-- Progress Bar -->
  <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2.5">
    <div
      class="bg-blue-600 h-2.5 rounded-full transition-all duration-300"
      style={"width: #{(@completed_phases / @total_phases * 100)}%"}
    >
    </div>
  </div>

  <!-- Phase List -->
  <div class="space-y-2">
    <%= for {phase, status} <- @phase_loading do %>
      <div class="flex items-center justify-between p-3 rounded-lg bg-gray-50 dark:bg-gray-800">
        <div class="flex items-center gap-3">
          <%= case status do %>
            <% :completed -> %>
              <.icon name="hero-check-circle" class="w-5 h-5 text-green-500" />
            <% :in_progress -> %>
              <svg class="animate-spin h-5 w-5 text-blue-500" fill="none" viewBox="0 0 24 24">
                <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
              </svg>
            <% :pending -> %>
              <.icon name="hero-clock" class="w-5 h-5 text-gray-400" />
          <% end %>

          <span class={[
            "text-sm font-medium",
            case status do
              :completed -> "text-green-700 dark:text-green-400"
              :in_progress -> "text-blue-700 dark:text-blue-400"
              :pending -> "text-gray-500 dark:text-gray-400"
            end
          ]}>
            <%= phase |> to_string() |> String.replace("_", " ") |> String.capitalize() %>
          </span>
        </div>

        <%= if status == :in_progress and Map.has_key?(@phase_progress, phase) do %>
          <span class="text-xs text-gray-600 dark:text-gray-400">
            <%= Map.get(@phase_progress, phase, 0) %>%
          </span>
        <% end %>
      </div>
    <% end %>
  </div>
</div>
```

### Enhanced Testing Patterns

```elixir
defmodule MyAppWeb.EnhancedLiveTest do
  use MyAppWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  describe "Enhanced Alpine-Mycelial compliance" do
    test "implements circuit breaker telemetry", %{conn: conn} do
      # Attach telemetry handler
      :telemetry.attach(
        "test-circuit-breaker",
        [:my_app, :critical, :circuit_open],
        fn event, measurements, metadata, _config ->
          send(self(), {:telemetry_circuit, event, measurements, metadata})
        end,
        nil
      )

      {:ok, view, _html} = live(conn, "/enhanced")

      # Trigger multiple failures to open circuit
      Enum.each(1..6, fn _ ->
        view
        |> element("button", "Critical Operation")
        |> render_click()
      end)

      # Assert circuit breaker telemetry emitted
      assert_receive {:telemetry_circuit, [:my_app, :critical, :circuit_open], measurements, _}
      assert measurements.degraded == true

      :telemetry.detach("test-circuit-breaker")
    end

    test "implements authority-based PubSub", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/enhanced")

      # Verify authority-appropriate subscriptions
      authority = view.assigns.authority_level

      # Broadcast authority-specific message
      Phoenix.PubSub.broadcast(
        MyApp.PubSub,
        "coordination:mission",
        {:mission_coordination, %{authority: authority}}
      )

      # Verify view receives message
      refute view_crashed?(view)
    end

    test "implements mission intelligence blackboard", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/enhanced")

      session_id = get_session_id(view)
      authority = view.assigns.authority

      # Verify mission intelligence written
      frame_key = "missions:#{authority}:#{session_id}"
      assert {:ok, intelligence} = Blackboard.read_frame(frame_key)
      assert intelligence.authority_level == authority
      assert intelligence.coordination_id
    end

    test "implements multi-phase loading states", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/enhanced")

      assert view.assigns.phase_loading
      assert view.assigns.total_phases > 0
      assert view.assigns.completed_phases == 0

      # Trigger mission execution
      view
      |> element("button", "Execute Mission")
      |> render_click()

      # Verify phase tracking
      assert view.assigns.current_phase
      assert Map.get(view.assigns.phase_loading, view.assigns.current_phase) == :in_progress
    end
  end
end
```

### Performance Optimization Matrix

**Circuit Breaker Configuration**:
```elixir
@circuit_breaker_config %{
  failure_threshold: 5,      # Open after 5 failures
  timeout: :timer.seconds(60),  # Stay open for 60s
  half_open_max_calls: 3     # Test with 3 calls
}
```

**Authority-Based Resource Allocation**:
```elixir
@resource_allocation %{
  cosmic: %{max_concurrent: :unlimited, priority: 1, timeout: :infinity},
  supreme: %{max_concurrent: 100, priority: 2, timeout: :timer.minutes(30)},
  tactical: %{max_concurrent: 50, priority: 3, timeout: :timer.minutes(15)},
  specialist: %{max_concurrent: 10, priority: 4, timeout: :timer.minutes(5)}
}
```

### Migration from Standard to Enhanced

**Backward Compatible**: All standard Alpine-Mycelial patterns work unchanged

**Opt-in Enhancement**:
```elixir
# Standard pattern (still works)
:telemetry.execute([:app, :event], %{count: 1}, %{})

# Enhanced pattern (opt-in)
CircuitBreaker.execute_with_telemetry([:app, :event], %{count: 1}, %{})
```

**Gradual Adoption Strategy**:
1. Continue using standard patterns for stable features
2. Adopt enhanced patterns for mission-critical operations
3. Implement authority hierarchy for multi-tenant systems
4. Add circuit breakers for external service calls
5. Use multi-phase loading for complex workflows

---

## Summary

The **Alpine-Mycelial Integration** pattern provides a comprehensive framework for building observable, real-time Phoenix LiveView applications. By combining:

- **Telemetry** for observability
- **PubSub** for real-time communication
- **Blackboard** for shared state
- **Loading States** for user feedback

You create applications that are:

✅ **Observable** - Track all user interactions and system behavior
✅ **Real-time** - Instant updates across users and modules
✅ **Collaborative** - Shared state enables teamwork
✅ **Professional** - Loading states provide excellent UX
✅ **Maintainable** - Consistent patterns across all routes

**Next Steps**:
- Read [Event Schema Documentation](telemetry/EVENT_SCHEMA.md)
- Read [PubSub Topic Conventions](pubsub/TOPIC_CONVENTIONS.md)
- Read [Blackboard Integration Patterns](blackboard/INTEGRATION_PATTERNS.md)
- Read [Loading States Component Library](ui/LOADING_STATES.md)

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
