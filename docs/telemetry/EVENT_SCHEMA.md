# Telemetry Event Schema Registry

**Version**: 1.0.0
**Last Updated**: 2025-10-26
**Maintainer**: Web Interface Supreme
**Status**: Production-Ready

---

## Table of Contents

1. [Overview](#overview)
2. [Event Naming Convention](#event-naming-convention)
3. [Standard Metadata Fields](#standard-metadata-fields)
4. [Event Categories](#event-categories)
5. [Registered Events](#registered-events)
6. [Integration Examples](#integration-examples)
7. [Monitoring & Observability](#monitoring--observability)

---

## Overview

This document defines the **standard telemetry event schema** for all Prismatic Platform LiveView modules. Consistent event structure enables:

- **Unified Monitoring**: Single dashboard for all application events
- **Cross-Module Analytics**: Compare behavior across different routes
- **Alerting**: Automated alerts based on standardized event patterns
- **Performance Profiling**: Measure latency and throughput consistently

---

## Event Naming Convention

### Hierarchy Structure

All telemetry events follow a **three-level hierarchy**:

```elixir
[:app_name, :module_name, :event_name]
```

**Examples**:
```elixir
[:prismatic_web, :dashboard, :mount]
[:prismatic_web, :agent_registry, :search]
[:prismatic_web, :investigation, :phase_executed]
```

### Naming Rules

1. **App Name**: Always `prismatic_web` for LiveView modules
2. **Module Name**: Snake_case version of LiveView module name
   - `DashboardLive` → `dashboard`
   - `AgentRegistryLive` → `agent_registry`
   - `InvestigationLive` → `investigation`

3. **Event Name**: Past tense verb describing the action
   - ✅ `mount`, `clicked`, `submitted`, `filter_applied`
   - ❌ `mounting`, `click`, `submit`, `apply_filter`

### Special Event Names

**Standard Events** (all modules should emit):
- `:mount` - LiveView mounted
- `:error` - Error occurred
- `:unmount` - LiveView unmounted (if applicable)

**Interaction Events**:
- `:button_clicked` - Generic button click
- `:form_submitted` - Form submission
- `:filter_applied` - Filter changed
- `:search_performed` - Search executed
- `:sort_changed` - Sort order changed
- `:page_changed` - Pagination event

**Data Events**:
- `:data_loaded` - Data fetched successfully
- `:data_created` - New record created
- `:data_updated` - Record updated
- `:data_deleted` - Record deleted

---

## Standard Metadata Fields

### Required Fields (ALL events MUST include)

```elixir
%{
  user_id: String.t() | nil,          # Current user ID (nil if unauthenticated)
  session_id: String.t(),             # Phoenix LiveView session ID
  timestamp: DateTime.t()             # UTC timestamp of event
}
```

### Recommended Fields (include when applicable)

```elixir
%{
  route: String.t(),                  # Current route path (e.g., "/dashboard")
  action: String.t(),                 # Specific action taken (e.g., "export_pdf")
  entity_id: String.t() | nil,        # ID of entity being acted upon
  entity_type: String.t() | nil,      # Type of entity (e.g., "agent", "investigation")
  ip_address: String.t() | nil,       # User IP address (for audit logs)
  user_agent: String.t() | nil        # Browser user agent string
}
```

### Performance Fields (for timed operations)

```elixir
%{
  duration_ms: non_neg_integer(),     # Operation duration in milliseconds
  queue_time_ms: non_neg_integer(),   # Time spent in queue (if applicable)
  db_time_ms: non_neg_integer(),      # Database query time (if applicable)
  external_api_time_ms: non_neg_integer()  # External API call time (if applicable)
}
```

### Error Fields (for error events)

```elixir
%{
  error_type: String.t(),             # Error type (e.g., "Elixir.ArgumentError")
  error_message: String.t(),          # Human-readable error message
  stacktrace: String.t(),             # Formatted stacktrace
  operation: String.t(),              # Operation that failed (e.g., "export_data")
  severity: 1..5                      # Error severity (1=info, 5=critical)
}
```

---

## Event Categories

### 1. Mount Events

**Purpose**: Track LiveView lifecycle initialization

**Naming**: `[:app, :module, :mount]`

**Measurements**:
```elixir
%{
  count: 1,                           # Always 1 for mount events
  system_time: System.system_time()   # System monotonic time
}
```

**Metadata**:
```elixir
%{
  user_id: user_id,
  session_id: session_id,
  timestamp: DateTime.utc_now(),
  connected: boolean(),               # true if WebSocket connected
  route: String.t()                   # Current route path
}
```

**Example**:
```elixir
:telemetry.execute(
  [:prismatic_web, :dashboard, :mount],
  %{count: 1, system_time: System.system_time()},
  %{
    user_id: "user_123",
    session_id: "sess_abc",
    timestamp: DateTime.utc_now(),
    connected: true,
    route: "/dashboard"
  }
)
```

---

### 2. Interaction Events

**Purpose**: Track user actions (clicks, form submissions, filters)

**Naming**: `[:app, :module, :action_name]`

**Measurements**:
```elixir
%{
  count: 1,                           # Always 1 for single interactions
  duration_ms: non_neg_integer()      # Time to process interaction (optional)
}
```

**Metadata**:
```elixir
%{
  user_id: user_id,
  session_id: session_id,
  timestamp: DateTime.utc_now(),
  action: String.t(),                 # Specific action (e.g., "export_pdf")
  target: String.t()                  # UI element ID or description
}
```

**Example** (Button Click):
```elixir
:telemetry.execute(
  [:prismatic_web, :dashboard, :export_clicked],
  %{count: 1, duration_ms: 1250},
  %{
    user_id: "user_123",
    session_id: "sess_abc",
    timestamp: DateTime.utc_now(),
    action: "export_csv",
    target: "export-button"
  }
)
```

**Example** (Filter Applied):
```elixir
:telemetry.execute(
  [:prismatic_web, :agent_registry, :filter_applied],
  %{count: 1, result_count: 42},
  %{
    user_id: "user_123",
    session_id: "sess_abc",
    timestamp: DateTime.utc_now(),
    filter_type: "classification",
    filter_value: "supreme_coordinator"
  }
)
```

---

### 3. Error Events

**Purpose**: Track failures, exceptions, and errors

**Naming**: `[:app, :module, :error]`

**Measurements**:
```elixir
%{
  count: 1,                           # Always 1 for single errors
  severity: 1..5                      # 1=info, 2=warning, 3=error, 4=critical, 5=fatal
}
```

**Metadata**:
```elixir
%{
  user_id: user_id,
  session_id: session_id,
  timestamp: DateTime.utc_now(),
  operation: String.t(),              # Operation that failed
  error_type: String.t(),             # Error module name
  error_message: String.t(),          # Exception message
  stacktrace: String.t()              # Formatted stacktrace
}
```

**Example**:
```elixir
:telemetry.execute(
  [:prismatic_web, :dashboard, :error],
  %{count: 1, severity: 3},
  %{
    user_id: "user_123",
    session_id: "sess_abc",
    timestamp: DateTime.utc_now(),
    operation: "export_data",
    error_type: "Elixir.File.Error",
    error_message: "Could not write to /tmp/export.csv: enospc",
    stacktrace: "..." # Full stacktrace
  }
)
```

---

### 4. Performance Events

**Purpose**: Track operation latency and throughput

**Naming**: `[:app, :module, :operation_completed]`

**Measurements**:
```elixir
%{
  count: 1,
  duration_ms: non_neg_integer(),     # Total operation time
  db_time_ms: non_neg_integer(),      # Database query time
  render_time_ms: non_neg_integer()   # Template render time
}
```

**Metadata**:
```elixir
%{
  user_id: user_id,
  session_id: session_id,
  timestamp: DateTime.utc_now(),
  operation: String.t(),              # Operation name
  result_size: non_neg_integer()      # Size of result (rows, bytes, etc.)
}
```

**Example**:
```elixir
:telemetry.execute(
  [:prismatic_web, :dashboard, :data_loaded],
  %{count: 1, duration_ms: 450, db_time_ms: 380, render_time_ms: 70},
  %{
    user_id: "user_123",
    session_id: "sess_abc",
    timestamp: DateTime.utc_now(),
    operation: "load_adapters",
    result_size: 15  # 15 adapters loaded
  }
)
```

---

## Registered Events

### Dashboard (`prismatic_web.dashboard`)

| Event | Category | Description |
|-------|----------|-------------|
| `:mount` | Mount | Dashboard LiveView mounted |
| `:metrics_updated` | Performance | Real-time metrics refreshed |
| `:widget_interaction` | Interaction | Widget collapsed/expanded/reordered |
| `:filter_applied` | Interaction | Metrics filter applied |
| `:chart_interaction` | Interaction | Chart zoomed/panned/hovered |
| `:adapter_action` | Interaction | Adapter added/removed/configured |
| `:export_data` | Interaction | Data export initiated |
| `:error` | Error | Error occurred in dashboard |

### Agent Registry (`prismatic_web.agent_registry`)

| Event | Category | Description |
|-------|----------|-------------|
| `:mount` | Mount | Agent Registry LiveView mounted |
| `:search` | Interaction | Agent search performed |
| `:filter` | Interaction | Agent filter applied |
| `:agent_viewed` | Interaction | Agent detail modal opened |
| `:error` | Error | Error occurred in agent registry |

### Investigation (`prismatic_web.investigation`)

| Event | Category | Description |
|-------|----------|-------------|
| `:mount` | Mount | Investigation LiveView mounted |
| `:created` | Interaction | New investigation created |
| `:phase_executed` | Interaction | Investigation phase executed |
| `:evidence_package_created` | Interaction | Evidence package generated |
| `:anomaly_detected` | Data | Anomaly detected in investigation |
| `:error` | Error | Error occurred in investigation |

### Observability (`prismatic_web.observability`)

| Event | Category | Description |
|-------|----------|-------------|
| `:mount` | Mount | Observability dashboard mounted |
| `:metric_selected` | Interaction | Metric selected for detailed view |
| `:time_range_changed` | Interaction | Time range filter changed |
| `:error` | Error | Error occurred in observability |

---

## Integration Examples

### Mount Event (Standard Template)

```elixir
defmodule MyAppWeb.MyModuleLive do
  use MyAppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    user_id = get_user_id(socket)
    session_id = get_session_id(socket)

    # Emit mount telemetry
    :telemetry.execute(
      [:prismatic_web, :my_module, :mount],
      %{count: 1, system_time: System.system_time()},
      %{
        user_id: user_id,
        session_id: session_id,
        timestamp: DateTime.utc_now(),
        connected: connected?(socket),
        route: socket.assigns.current_path || "/"
      }
    )

    {:ok, socket}
  end
end
```

### Interaction Event with Duration Tracking

```elixir
def handle_event("export_data", %{"format" => format}, socket) do
  user_id = get_user_id(socket)
  session_id = get_session_id(socket)
  start_time = System.monotonic_time(:millisecond)

  socket = assign(socket, :loading_export, true)

  try do
    # Perform export
    result = export_data(format)
    duration = System.monotonic_time(:millisecond) - start_time

    # Emit success telemetry
    :telemetry.execute(
      [:prismatic_web, :my_module, :export_completed],
      %{count: 1, duration_ms: duration, export_size_bytes: byte_size(result)},
      %{
        user_id: user_id,
        session_id: session_id,
        timestamp: DateTime.utc_now(),
        format: format,
        action: "export_data"
      }
    )

    {:noreply,
     socket
     |> assign(:loading_export, false)
     |> put_flash(:info, "Export completed in #{duration}ms")}
  rescue
    error ->
      duration = System.monotonic_time(:millisecond) - start_time

      # Emit error telemetry
      emit_error_telemetry(socket, "export_data", error, %{
        format: format,
        duration_ms: duration
      })

      {:noreply,
       socket
       |> assign(:loading_export, false)
       |> put_flash(:error, "Export failed: #{Exception.message(error)}")}
  end
end
```

### Error Telemetry Helper

```elixir
defp emit_error_telemetry(socket, operation, error, context \\ %{}) do
  error_details = %{
    error_type: error.__struct__ |> to_string(),
    error_message: Exception.message(error),
    stacktrace: Exception.format_stacktrace(__STACKTRACE__)
  }

  :telemetry.execute(
    [:prismatic_web, :my_module, :error],
    %{count: 1, severity: 3},
    Map.merge(
      %{
        user_id: get_user_id(socket),
        session_id: get_session_id(socket),
        operation: operation,
        timestamp: DateTime.utc_now()
      },
      error_details,
      context
    )
  )

  Logger.error("Error in #{operation}",
    error: inspect(error),
    context: inspect(context)
  )
end
```

---

## Monitoring & Observability

### Setting Up Telemetry Handlers

```elixir
# In application.ex
defmodule PrismaticWeb.Application do
  use Application

  def start(_type, _args) do
    # Attach telemetry handlers
    attach_telemetry_handlers()

    children = [
      # ... other children
    ]

    opts = [strategy: :one_for_one, name: PrismaticWeb.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp attach_telemetry_handlers do
    # Mount events
    :telemetry.attach_many(
      "prismatic-web-mount-events",
      [
        [:prismatic_web, :dashboard, :mount],
        [:prismatic_web, :agent_registry, :mount],
        [:prismatic_web, :investigation, :mount]
      ],
      &handle_mount_event/4,
      nil
    )

    # Error events
    :telemetry.attach_many(
      "prismatic-web-error-events",
      [
        [:prismatic_web, :dashboard, :error],
        [:prismatic_web, :agent_registry, :error],
        [:prismatic_web, :investigation, :error]
      ],
      &handle_error_event/4,
      nil
    )

    # Performance events
    :telemetry.attach_many(
      "prismatic-web-performance-events",
      [
        [:prismatic_web, :dashboard, :data_loaded],
        [:prismatic_web, :agent_registry, :search],
        [:prismatic_web, :investigation, :phase_executed]
      ],
      &handle_performance_event/4,
      nil
    )
  end

  defp handle_mount_event(_event, measurements, metadata, _config) do
    # Log mount events
    Logger.info("LiveView mounted",
      module: metadata[:route],
      user_id: metadata[:user_id],
      connected: metadata[:connected]
    )

    # Increment counter in metrics system
    :telemetry.execute([:prismatic_web, :mounts, :total], %{count: 1}, metadata)
  end

  defp handle_error_event(_event, measurements, metadata, _config) do
    # Log errors with severity
    Logger.error("LiveView error",
      severity: measurements[:severity],
      operation: metadata[:operation],
      error_type: metadata[:error_type],
      error_message: metadata[:error_message]
    )

    # Send alert if critical
    if measurements[:severity] >= 4 do
      send_critical_alert(metadata)
    end
  end

  defp handle_performance_event(_event, measurements, metadata, _config) do
    # Track performance metrics
    if measurements[:duration_ms] > 1000 do
      Logger.warning("Slow operation detected",
        operation: metadata[:operation],
        duration_ms: measurements[:duration_ms]
      )
    end

    # Update metrics dashboard
    :telemetry.execute(
      [:prismatic_web, :performance, :operation_duration],
      measurements,
      metadata
    )
  end
end
```

### Prometheus Metrics Export

```elixir
defmodule PrismaticWeb.Telemetry.PrometheusExporter do
  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    # Define Prometheus metrics
    :telemetry_metrics_prometheus.init([
      # Mount counter
      counter("prismatic_web.mounts.total",
        event_name: [:prismatic_web, :*, :mount],
        tags: [:route, :user_id]
      ),

      # Error counter
      counter("prismatic_web.errors.total",
        event_name: [:prismatic_web, :*, :error],
        tags: [:operation, :error_type, :severity]
      ),

      # Operation duration histogram
      distribution("prismatic_web.operation.duration.milliseconds",
        event_name: [:prismatic_web, :*, :*],
        measurement: :duration_ms,
        unit: {:native, :millisecond},
        tags: [:operation],
        buckets: [10, 50, 100, 250, 500, 1000, 2500, 5000]
      )
    ])

    {:ok, %{}}
  end
end
```

### Real-Time Dashboard Integration

```elixir
defmodule PrismaticWeb.ObservabilityLive do
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to telemetry events
    if connected?(socket) do
      :telemetry.attach_many(
        "observability-dashboard-#{self()}",
        [
          [:prismatic_web, :dashboard, :mount],
          [:prismatic_web, :agent_registry, :search],
          [:prismatic_web, :investigation, :phase_executed]
        ],
        &handle_telemetry_event/4,
        self()
      )
    end

    {:ok,
     socket
     |> assign(:recent_events, [])
     |> assign(:error_count, 0)
     |> assign(:mount_count, 0)}
  end

  def handle_telemetry_event(event, measurements, metadata, pid) do
    send(pid, {:telemetry_event, event, measurements, metadata})
  end

  @impl true
  def handle_info({:telemetry_event, event, measurements, metadata}, socket) do
    # Update real-time event stream
    event_data = %{
      event: event,
      measurements: measurements,
      metadata: metadata,
      timestamp: DateTime.utc_now()
    }

    recent_events = [event_data | socket.assigns.recent_events] |> Enum.take(50)

    # Update counters
    socket =
      socket
      |> assign(:recent_events, recent_events)
      |> update_counters(event)

    {:noreply, socket}
  end

  defp update_counters(socket, [:prismatic_web, _module, :mount]) do
    update(socket, :mount_count, &(&1 + 1))
  end

  defp update_counters(socket, [:prismatic_web, _module, :error]) do
    update(socket, :error_count, &(&1 + 1))
  end

  defp update_counters(socket, _event), do: socket
end
```

---

## Summary

The **Telemetry Event Schema** provides:

✅ **Consistent Structure**: All events follow the same naming and metadata conventions
✅ **Comprehensive Coverage**: Mount, interaction, error, and performance events
✅ **Integration-Ready**: Pre-defined handlers for monitoring systems
✅ **Production-Tested**: Based on real implementations (Routes 5, 9, 12)

**Related Documentation**:
- [Alpine-Mycelial Integration Guide](../MYCELIAL_INTEGRATION.md)
- [PubSub Topic Conventions](../pubsub/TOPIC_CONVENTIONS.md)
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
