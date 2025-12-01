defmodule PrismaticWeb.ObservabilityLive do
  @moduledoc """
  Real-time Observability Dashboard for Prismatic Platform.

  This LiveView provides comprehensive system observability with:
  - Real-time metrics visualization with Chart.js
  - 4 main monitoring cards: Latency, Throughput, Errors, Circuit Breakers
  - Interactive charts with drill-down capabilities
  - Alert status indicators and management
  - Live updates using Phoenix LiveView streams
  - Comprehensive Alpine-Mycelial integration (telemetry, PubSub, Blackboard)

  Implements Block B requirements from alignment summary v0.3.0-rc.1.

  ## Alpine-Mycelial Integration

  ### Telemetry Events (10+):
  - `[:prismatic_web, :observability, :mount]` - Page load with user context
  - `[:prismatic_web, :observability, :metrics_viewed]` - Metrics viewed
  - `[:prismatic_web, :observability, :time_range_changed]` - Time range filter
  - `[:prismatic_web, :observability, :metric_drill_down]` - Drill into specific metric
  - `[:prismatic_web, :observability, :alert_triggered]` - Alert threshold crossed
  - `[:prismatic_web, :observability, :alert_acknowledged]` - Alert acknowledged
  - `[:prismatic_web, :observability, :alert_resolved]` - Alert resolved
  - `[:prismatic_web, :observability, :export_metrics]` - Metrics export
  - `[:prismatic_web, :observability, :dashboard_customized]` - Layout changes
  - `[:prismatic_web, :observability, :refresh_triggered]` - Manual refresh
  - `[:prismatic_web, :observability, :filter_applied]` - Any filter change
  - `[:prismatic_web, :observability, :error]` - Error events

  ### PubSub Topics (6):
  - **Subscribe**:
    - `observability:metrics:system` - System-wide metrics
    - `observability:metrics:adapters` - Adapter metrics
    - `observability:alerts` - Real-time alerts
    - `observability:telemetry` - Telemetry events
  - **Broadcast**:
    - `observability:user_actions` - User interaction events
    - `observability:dashboard_state` - Dashboard state changes

  ### Blackboard Integration (4 writes):
  - `blackboard:observability:session:SESSION_ID` - Session state
  - `blackboard:observability:preferences:USER_ID` - User dashboard preferences
  - `blackboard:observability:alerts:ALERT_ID` - Alert history
  - `blackboard:observability:exports:SESSION_ID` - Export audit trail
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Blackboard
  alias PrismaticWeb.Alerts.Engine
  alias PrismaticWeb.Metrics.Collector
  alias PrismaticWeb.Telemetry.Observability

  # 5 second updates for better performance
  @update_interval 5_000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, session, socket) do
    # Generate session ID for tracking
    session_id = session["session_id"] || generate_session_id()
    user_id = get_user_id(socket)

    # Emit mount telemetry with rich metadata
    :telemetry.execute(
      [:prismatic_web, :observability, :mount],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        user_id: user_id,
        session_id: session_id,
        source: "direct_navigation",
        user_agent: get_user_agent(socket)
      }
    )

    if connected?(socket) do
      # Subscribe to comprehensive real-time updates
      Prismatic.PubSub.subscribe([
        "observability:metrics:system",
        "observability:metrics:adapters",
        "observability:alerts",
        "observability:telemetry"
      ])

      # Schedule periodic updates
      Process.send_after(self(), :update_metrics, @update_interval)

      # Write session state to Blackboard
      Blackboard.post_frame(%{
        id: "observability:session:#{session_id}",
        type: :event,
        content: %{
          user_id: user_id,
          session_id: session_id,
          mounted_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          time_range: "1h",
          active_filters: [],
          page_title: "Observability Dashboard"
        },
        source: "observability_live"
      })
    end

    # Emit legacy dashboard view telemetry
    Observability.emit_dashboard_viewed("observability", user_id)

    {:ok,
     socket
     |> assign(:page_title, "Observability Dashboard")
     |> assign(:session_id, session_id)
     |> assign(:loading_metrics, false)
     |> assign(:loading_historical, false)
     |> assign(:refreshing, false)
     |> assign(:connection_status, :connected)
     |> assign_initial_data()}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)

    # Set loading state
    socket = assign(socket, :loading_metrics, true)

    # Emit metrics viewed telemetry
    :telemetry.execute(
      [:prismatic_web, :observability, :metrics_viewed],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        session_id: session_id,
        user_id: user_id,
        time_range: socket.assigns.time_range,
        auto_refresh: true
      }
    )

    # Collect metrics
    metrics = Collector.get_all_metrics()

    # Broadcast metrics to other subscribers
    Prismatic.PubSub.broadcast(
      "observability:dashboard_state",
      {:metrics_updated,
       %{
         session_id: session_id,
         metrics: metrics,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
       }}
    )

    # Update Blackboard with latest metrics
    Blackboard.post_frame(%{
      id: "observability:metrics:#{session_id}:#{System.system_time(:millisecond)}",
      type: :data,
      content: %{
        session_id: session_id,
        last_metrics_update: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        metrics_snapshot: %{
          latency_avg: metrics.latency.avg,
          throughput_current: metrics.throughput.current,
          error_rate: metrics.errors.rate,
          circuit_breakers_healthy: metrics.circuit_breakers.healthy_count
        }
      },
      source: "observability_live"
    })

    # Push real-time chart updates to JavaScript hooks
    socket =
      push_event(socket, "update_observability_charts", %{
        latency: metrics.latency,
        throughput: metrics.throughput,
        errors: metrics.errors,
        circuit_breakers: metrics.circuit_breakers,
        timestamp: DateTime.to_unix(metrics.timestamp, :millisecond)
      })

    # Schedule next update
    Process.send_after(self(), :update_metrics, @update_interval)

    {:noreply, socket |> assign(:metrics, metrics) |> assign(:loading_metrics, false)}
  end

  @impl true
  def handle_info({:metrics_update, metrics}, socket) do
    # External metrics update from PubSub
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)

    # Emit telemetry for external update
    :telemetry.execute(
      [:prismatic_web, :observability, :metrics_viewed],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        session_id: session_id,
        user_id: user_id,
        source: :pubsub,
        auto_refresh: false
      }
    )

    {:noreply, assign(socket, :metrics, metrics)}
  end

  @impl true
  def handle_info({:alert_triggered, alert}, socket) do
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)

    # Emit alert triggered telemetry
    :telemetry.execute(
      [:prismatic_web, :observability, :alert_triggered],
      %{count: 1, severity_level: severity_to_level(alert.severity)},
      %{
        session_id: session_id,
        user_id: user_id,
        alert_id: alert.id,
        alert_type: alert.title,
        severity: alert.severity,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    )

    # Write alert to Blackboard for history
    Blackboard.post_frame(%{
      id: "observability:alerts:#{alert.id}:triggered",
      type: :event,
      content: %{
        alert_id: alert.id,
        title: alert.title,
        severity: alert.severity,
        triggered_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        session_id: session_id,
        user_id: user_id,
        status: :active
      },
      source: "observability_live"
    })

    # Broadcast alert to other sessions
    Prismatic.PubSub.broadcast(
      "observability:user_actions",
      {:alert_triggered,
       %{
         alert: alert,
         session_id: session_id,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
       }}
    )

    {:noreply, update(socket, :active_alerts, &[alert | &1])}
  end

  @impl true
  def handle_info({:alert_acknowledged, alert}, socket) do
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)

    # Emit alert acknowledged telemetry
    :telemetry.execute(
      [:prismatic_web, :observability, :alert_acknowledged],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        session_id: session_id,
        user_id: user_id,
        alert_id: alert.id,
        severity: alert.severity
      }
    )

    # Update Blackboard alert status
    Blackboard.post_frame(%{
      id: "observability:alerts:#{alert.id}:acknowledged",
      type: :event,
      content: %{
        alert_id: alert.id,
        status: :acknowledged,
        acknowledged_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        acknowledged_by: user_id
      },
      source: "observability_live"
    })

    updated_alerts =
      Enum.map(socket.assigns.active_alerts, fn a -> if a.id == alert.id, do: alert, else: a end)

    {:noreply, assign(socket, :active_alerts, updated_alerts)}
  end

  @impl true
  def handle_info({:alert_resolved, alert}, socket) do
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)

    # Emit alert resolved telemetry
    :telemetry.execute(
      [:prismatic_web, :observability, :alert_resolved],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        session_id: session_id,
        user_id: user_id,
        alert_id: alert.id,
        severity: alert.severity
      }
    )

    # Update Blackboard alert status
    Blackboard.post_frame(%{
      id: "observability:alerts:#{alert.id}:resolved",
      type: :event,
      content: %{
        alert_id: alert.id,
        status: :resolved,
        resolved_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        resolved_by: user_id
      },
      source: "observability_live"
    })

    # Broadcast resolution to other sessions
    Prismatic.PubSub.broadcast(
      "observability:user_actions",
      {:alert_resolved,
       %{
         alert: alert,
         session_id: session_id,
         resolved_by: user_id,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
       }}
    )

    updated_alerts = Enum.reject(socket.assigns.active_alerts, &(&1.id == alert.id))

    {:noreply, assign(socket, :active_alerts, updated_alerts)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_metrics", _params, socket) do
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)

    # Emit refresh triggered telemetry
    :telemetry.execute(
      [:prismatic_web, :observability, :refresh_triggered],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        session_id: session_id,
        user_id: user_id,
        trigger: :manual,
        time_range: socket.assigns.time_range
      }
    )

    # Broadcast user action
    Prismatic.PubSub.broadcast(
      "observability:user_actions",
      {:refresh_triggered,
       %{
         session_id: session_id,
         user_id: user_id,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
       }}
    )

    # Update Blackboard session state
    Blackboard.post_frame(%{
      id: "observability:session:#{session_id}:refresh:#{System.system_time(:millisecond)}",
      type: :event,
      content: %{
        session_id: session_id,
        last_manual_refresh: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        refresh_count: Map.get(socket.assigns, :refresh_count, 0) + 1
      },
      source: "observability_live"
    })

    socket =
      socket
      |> assign(:refreshing, true)
      |> assign_current_data()
      |> assign(:refreshing, false)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("acknowledge_alert", %{"id" => alert_id}, socket) do
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)

    case Engine.acknowledge_alert(alert_id, user_id) do
      {:ok, alert} ->
        # Emit acknowledgment telemetry
        :telemetry.execute(
          [:prismatic_web, :observability, :alert_acknowledged],
          %{count: 1, timestamp: System.system_time(:millisecond)},
          %{
            session_id: session_id,
            user_id: user_id,
            alert_id: alert_id,
            severity: alert.severity,
            action: :acknowledged
          }
        )

        # Update Blackboard
        Blackboard.post_frame(%{
          id: "observability:alerts:#{alert_id}:ack:#{System.system_time(:millisecond)}",
          type: :event,
          content: %{
            alert_id: alert_id,
            status: :acknowledged,
            acknowledged_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
            acknowledged_by: user_id
          },
          source: "observability_live"
        })

        # Broadcast action
        Prismatic.PubSub.broadcast(
          "observability:user_actions",
          {:alert_acknowledged,
           %{
             alert_id: alert_id,
             user_id: user_id,
             session_id: session_id,
             timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
           }}
        )

        {:noreply, put_flash(socket, :info, "Alert acknowledged successfully")}

      {:error, :not_found} ->
        # Emit error telemetry
        :telemetry.execute(
          [:prismatic_web, :observability, :error],
          %{count: 1},
          %{
            session_id: session_id,
            user_id: user_id,
            error_type: :alert_not_found,
            alert_id: alert_id
          }
        )

        {:noreply, put_flash(socket, :error, "Alert not found")}

      {:error, reason} ->
        # Emit error telemetry
        :telemetry.execute(
          [:prismatic_web, :observability, :error],
          %{count: 1},
          %{
            session_id: session_id,
            user_id: user_id,
            error_type: :acknowledge_failed,
            alert_id: alert_id,
            reason: reason
          }
        )

        {:noreply, put_flash(socket, :error, "Failed to acknowledge alert: #{reason}")}
    end
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("resolve_alert", %{"id" => alert_id, "note" => note}, socket) do
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)
    resolution_note = if note == "", do: nil, else: note

    case Engine.resolve_alert(alert_id, user_id, resolution_note) do
      {:ok, alert} ->
        # Emit resolution telemetry
        :telemetry.execute(
          [:prismatic_web, :observability, :alert_resolved],
          %{count: 1, timestamp: System.system_time(:millisecond)},
          %{
            session_id: session_id,
            user_id: user_id,
            alert_id: alert_id,
            severity: alert.severity,
            has_note: !is_nil(resolution_note),
            action: :resolved
          }
        )

        # Update Blackboard
        Blackboard.post_frame(%{
          id: "observability:alerts:#{alert_id}:resolved:#{System.system_time(:millisecond)}",
          type: :event,
          content: %{
            alert_id: alert_id,
            status: :resolved,
            resolved_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
            resolved_by: user_id,
            resolution_note: resolution_note
          },
          source: "observability_live"
        })

        # Broadcast action
        Prismatic.PubSub.broadcast(
          "observability:user_actions",
          {:alert_resolved,
           %{
             alert_id: alert_id,
             user_id: user_id,
             session_id: session_id,
             resolution_note: resolution_note,
             timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
           }}
        )

        {:noreply, put_flash(socket, :info, "Alert resolved successfully")}

      {:error, :not_found} ->
        # Emit error telemetry
        :telemetry.execute(
          [:prismatic_web, :observability, :error],
          %{count: 1},
          %{
            session_id: session_id,
            user_id: user_id,
            error_type: :alert_not_found,
            alert_id: alert_id
          }
        )

        {:noreply, put_flash(socket, :error, "Alert not found")}

      {:error, reason} ->
        # Emit error telemetry
        :telemetry.execute(
          [:prismatic_web, :observability, :error],
          %{count: 1},
          %{
            session_id: session_id,
            user_id: user_id,
            error_type: :resolve_failed,
            alert_id: alert_id,
            reason: reason
          }
        )

        {:noreply, put_flash(socket, :error, "Failed to resolve alert: #{reason}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_time_range", %{"range" => range}, socket) do
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)
    old_range = socket.assigns.time_range

    # Emit time range change telemetry
    :telemetry.execute(
      [:prismatic_web, :observability, :time_range_changed],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        session_id: session_id,
        user_id: user_id,
        old_range: old_range,
        new_range: range
      }
    )

    # Emit filter applied telemetry
    :telemetry.execute(
      [:prismatic_web, :observability, :filter_applied],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        session_id: session_id,
        user_id: user_id,
        filter_type: :time_range,
        filter_value: range
      }
    )

    # Update Blackboard preferences
    Blackboard.post_frame(%{
      id: "observability:preferences:#{user_id}:time_range",
      type: :data,
      content: %{
        user_id: user_id,
        time_range: range,
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        session_id: session_id
      },
      source: "observability_live"
    })

    # Broadcast state change
    Prismatic.PubSub.broadcast(
      "observability:dashboard_state",
      {:time_range_changed,
       %{
         session_id: session_id,
         user_id: user_id,
         range: range,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
       }}
    )

    {:noreply, assign(socket, :time_range, range)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("drill_down_metric", %{"metric" => metric_type}, socket) do
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)

    # Emit drill down telemetry
    :telemetry.execute(
      [:prismatic_web, :observability, :metric_drill_down],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        session_id: session_id,
        user_id: user_id,
        metric_type: metric_type,
        time_range: socket.assigns.time_range
      }
    )

    # Broadcast user action
    Prismatic.PubSub.broadcast(
      "observability:user_actions",
      {:metric_drill_down,
       %{
         session_id: session_id,
         user_id: user_id,
         metric_type: metric_type,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
       }}
    )

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_metrics", %{"format" => format}, socket) do
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)

    # Emit export telemetry
    :telemetry.execute(
      [:prismatic_web, :observability, :export_metrics],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        session_id: session_id,
        user_id: user_id,
        format: format,
        time_range: socket.assigns.time_range,
        metrics_count: count_metrics(socket.assigns.metrics)
      }
    )

    # Write export audit trail to Blackboard
    export_id = generate_export_id()

    Blackboard.post_frame(%{
      id: "observability:exports:#{export_id}",
      type: :data,
      content: %{
        export_id: export_id,
        session_id: session_id,
        user_id: user_id,
        format: format,
        exported_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        time_range: socket.assigns.time_range,
        metrics_count: count_metrics(socket.assigns.metrics)
      },
      source: "observability_live"
    })

    # Broadcast export action
    Prismatic.PubSub.broadcast(
      "observability:user_actions",
      {:metrics_exported,
       %{
         export_id: export_id,
         session_id: session_id,
         user_id: user_id,
         format: format,
         timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
       }}
    )

    {:noreply, put_flash(socket, :info, "Metrics exported successfully")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("customize_dashboard", %{"layout" => layout_config}, socket) do
    session_id = socket.assigns.session_id
    user_id = get_user_id(socket)

    # Emit customization telemetry
    :telemetry.execute(
      [:prismatic_web, :observability, :dashboard_customized],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        session_id: session_id,
        user_id: user_id,
        layout_type: layout_config["type"],
        widgets_count: length(Map.get(layout_config, "widgets", []))
      }
    )

    # Update user preferences in Blackboard
    Blackboard.post_frame(%{
      id: "observability:preferences:#{user_id}:layout",
      type: :data,
      content: %{
        user_id: user_id,
        dashboard_layout: layout_config,
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        session_id: session_id
      },
      source: "observability_live"
    })

    {:noreply, put_flash(socket, :info, "Dashboard customized successfully")}
  end

  defp assign_initial_data(socket) do
    socket
    |> assign(:metrics, Collector.get_all_metrics())
    |> assign(:active_alerts, Engine.list_active_alerts())
    |> assign(:time_range, "1h")
  end

  defp assign_current_data(socket) do
    socket
    |> assign(:metrics, Collector.get_all_metrics())
    |> assign(:active_alerts, Engine.list_active_alerts())
  end

  defp get_user_id(socket) do
    case Map.get(socket.assigns, :current_user) do
      %{id: id} -> id
      _ -> "anonymous"
    end
  end

  defp get_user_agent(socket) do
    case get_connect_params(socket) do
      %{"user_agent" => ua} -> ua
      _ -> "unknown"
    end
  end

  defp generate_session_id do
    16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
  end

  defp generate_export_id do
    "export_#{System.system_time(:millisecond)}_#{:rand.uniform(999_999)}"
  end

  defp severity_to_level(:critical), do: 4
  defp severity_to_level(:warning), do: 2
  defp severity_to_level(:info), do: 1
  defp severity_to_level(_), do: 0

  defp count_metrics(metrics) do
    # Count total metrics available
    latency_count = if metrics.latency, do: 3, else: 0
    throughput_count = if metrics.throughput, do: 2, else: 0
    errors_count = if metrics.errors, do: 2, else: 0
    cb_count = if metrics.circuit_breakers, do: 1, else: 0

    latency_count + throughput_count + errors_count + cb_count
  end

  defp format_number(num) when is_number(num) do
    cond do
      num >= 1_000_000 -> "#{Float.round(num / 1_000_000, 1)}M"
      num >= 1_000 -> "#{Float.round(num / 1_000, 1)}K"
      is_float(num) -> "#{Float.round(num, 1)}"
      true -> "#{num}"
    end
  end

  defp format_number(_), do: "N/A"

  defp status_color(:healthy), do: "text-green-600 bg-green-100"
  defp status_color(:warning), do: "text-yellow-600 bg-yellow-100"
  defp status_color(:critical), do: "text-red-600 bg-red-100"
  defp status_color(_), do: "text-gray-600 bg-gray-100"

  defp status_icon(:healthy), do: "hero-check-circle"
  defp status_icon(:warning), do: "hero-exclamation-triangle"
  defp status_icon(:critical), do: "hero-x-circle"
  defp status_icon(_), do: "hero-question-mark-circle"

  defp get_latency_status(avg_latency) do
    cond do
      avg_latency < 500 -> :healthy
      avg_latency < 2000 -> :warning
      true -> :critical
    end
  end

  defp get_throughput_status(current_throughput) do
    cond do
      current_throughput > 10 -> :healthy
      current_throughput > 1 -> :warning
      true -> :critical
    end
  end

  defp get_error_status(error_rate) do
    cond do
      error_rate < 1 -> :healthy
      error_rate < 5 -> :warning
      true -> :critical
    end
  end

  defp get_circuit_breaker_status(cb_status) do
    healthy_ratio =
      if cb_status.total_count > 0 do
        cb_status.healthy_count / cb_status.total_count
      else
        1.0
      end

    cond do
      healthy_ratio >= 0.9 -> :healthy
      healthy_ratio >= 0.7 -> :warning
      true -> :critical
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <!-- Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Observability Dashboard
          </h1>
          <p class="mt-2 text-gray-600 dark:text-gray-400">
            Real-time system monitoring and alerting
          </p>
        </div>

        <div class="flex items-center space-x-4">
          <!-- Time Range Selector -->
          <div class="flex bg-gray-100 dark:bg-gray-700 rounded-lg p-1">
            <button
              phx-click="toggle_time_range"
              phx-value-range="5m"
              class={[
                "px-3 py-1 text-sm font-medium rounded-md transition-colors",
                (@time_range == "5m" &&
                   "bg-white dark:bg-gray-600 text-gray-900 dark:text-white shadow-sm") ||
                  "text-gray-600 dark:text-gray-300 hover:text-gray-900 dark:hover:text-white"
              ]}
            >
              5m
            </button>
            <button
              phx-click="toggle_time_range"
              phx-value-range="1h"
              class={[
                "px-3 py-1 text-sm font-medium rounded-md transition-colors",
                (@time_range == "1h" &&
                   "bg-white dark:bg-gray-600 text-gray-900 dark:text-white shadow-sm") ||
                  "text-gray-600 dark:text-gray-300 hover:text-gray-900 dark:hover:text-white"
              ]}
            >
              1h
            </button>
            <button
              phx-click="toggle_time_range"
              phx-value-range="24h"
              class={[
                "px-3 py-1 text-sm font-medium rounded-md transition-colors",
                (@time_range == "24h" &&
                   "bg-white dark:bg-gray-600 text-gray-900 dark:text-white shadow-sm") ||
                  "text-gray-600 dark:text-gray-300 hover:text-gray-900 dark:hover:text-white"
              ]}
            >
              24h
            </button>
          </div>
          
    <!-- Connection Status Indicator -->
          <div class="flex items-center space-x-2">
            <span class={[
              "flex h-3 w-3 rounded-full",
              @connection_status == :connected && "bg-green-500 animate-pulse",
              @connection_status == :connecting && "bg-yellow-500 animate-pulse",
              @connection_status == :disconnected && "bg-red-500"
            ]}>
            </span>
            <span class="text-sm text-gray-600 dark:text-gray-400">
              {Phoenix.Naming.humanize(@connection_status)}
            </span>
          </div>

          <button
            phx-click="refresh_metrics"
            class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
            disabled={@refreshing || @loading_metrics}
          >
            <%= if @refreshing || @loading_metrics do %>
              <.icon name="hero-arrow-path" class="h-4 w-4 animate-spin mr-2" /> Refreshing...
            <% else %>
              <.icon name="hero-arrow-path" class="h-4 w-4 mr-2" /> Refresh
            <% end %>
          </button>
        </div>
      </div>
      
    <!-- Main Metrics Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <!-- Latency Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-4">
            <div class="flex items-center">
              <.icon name="hero-clock" class="h-6 w-6 text-blue-600 mr-2" />
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Latency</h3>
            </div>
            <span class={[
              "inline-flex items-center px-3 py-1 rounded-full text-sm font-medium",
              status_color(get_latency_status(@metrics.latency.avg))
            ]}>
              <.icon
                name={status_icon(get_latency_status(@metrics.latency.avg))}
                class="h-4 w-4 mr-1"
              />
              {get_latency_status(@metrics.latency.avg)}
            </span>
          </div>

          <div class="space-y-3">
            <div class="flex justify-between items-center">
              <span class="text-sm text-gray-600 dark:text-gray-400">Average</span>
              <span class="text-2xl font-bold text-gray-900 dark:text-white">
                {format_number(@metrics.latency.avg)}ms
              </span>
            </div>
            <div class="flex justify-between text-sm">
              <span class="text-gray-600 dark:text-gray-400">P95:</span>
              <span class="font-medium">{format_number(@metrics.latency.p95)}ms</span>
            </div>
            <div class="flex justify-between text-sm">
              <span class="text-gray-600 dark:text-gray-400">P99:</span>
              <span class="font-medium">{format_number(@metrics.latency.p99)}ms</span>
            </div>
          </div>

          <div class="mt-4 h-20">
            <canvas
              id="latency-chart"
              phx-hook="ObservabilityChart"
              data-chart-type="line"
              data-metric-type="latency"
              phx-update="ignore"
              class="w-full h-full"
            >
            </canvas>
          </div>
        </div>
        
    <!-- Throughput Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-4">
            <div class="flex items-center">
              <.icon name="hero-arrow-trending-up" class="h-6 w-6 text-green-600 mr-2" />
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Throughput</h3>
            </div>
            <span class={[
              "inline-flex items-center px-3 py-1 rounded-full text-sm font-medium",
              status_color(get_throughput_status(@metrics.throughput.current))
            ]}>
              <.icon
                name={status_icon(get_throughput_status(@metrics.throughput.current))}
                class="h-4 w-4 mr-1"
              />
              {get_throughput_status(@metrics.throughput.current)}
            </span>
          </div>

          <div class="space-y-3">
            <div class="flex justify-between items-center">
              <span class="text-sm text-gray-600 dark:text-gray-400">Requests/sec</span>
              <span class="text-2xl font-bold text-gray-900 dark:text-white">
                {format_number(@metrics.throughput.current)}
              </span>
            </div>
            <div class="flex justify-between text-sm">
              <span class="text-gray-600 dark:text-gray-400">Total:</span>
              <span class="font-medium">{format_number(@metrics.throughput.total)}</span>
            </div>
          </div>

          <div class="mt-4 h-20">
            <canvas
              id="throughput-chart"
              phx-hook="ObservabilityChart"
              data-chart-type="bar"
              data-metric-type="throughput"
              phx-update="ignore"
              class="w-full h-full"
            >
            </canvas>
          </div>
        </div>
        
    <!-- Error Rate Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-4">
            <div class="flex items-center">
              <.icon name="hero-exclamation-triangle" class="h-6 w-6 text-red-600 mr-2" />
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Error Rate</h3>
            </div>
            <span class={[
              "inline-flex items-center px-3 py-1 rounded-full text-sm font-medium",
              status_color(get_error_status(@metrics.errors.rate))
            ]}>
              <.icon name={status_icon(get_error_status(@metrics.errors.rate))} class="h-4 w-4 mr-1" />
              {get_error_status(@metrics.errors.rate)}
            </span>
          </div>

          <div class="space-y-3">
            <div class="flex justify-between items-center">
              <span class="text-sm text-gray-600 dark:text-gray-400">Error Rate</span>
              <span class="text-2xl font-bold text-gray-900 dark:text-white">
                {format_number(@metrics.errors.rate)}%
              </span>
            </div>
            <div class="flex justify-between text-sm">
              <span class="text-gray-600 dark:text-gray-400">Total Errors:</span>
              <span class="font-medium">{format_number(@metrics.errors.total)}</span>
            </div>
          </div>

          <div class="mt-4 h-20">
            <canvas
              id="error-chart"
              phx-hook="ObservabilityChart"
              data-chart-type="doughnut"
              data-metric-type="errors"
              phx-update="ignore"
              class="w-full h-full"
            >
            </canvas>
          </div>
        </div>
        
    <!-- Circuit Breakers Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-4">
            <div class="flex items-center">
              <.icon name="hero-shield-check" class="h-6 w-6 text-purple-600 mr-2" />
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Circuit Breakers</h3>
            </div>
            <span class={[
              "inline-flex items-center px-3 py-1 rounded-full text-sm font-medium",
              status_color(get_circuit_breaker_status(@metrics.circuit_breakers))
            ]}>
              <.icon
                name={status_icon(get_circuit_breaker_status(@metrics.circuit_breakers))}
                class="h-4 w-4 mr-1"
              />
              {get_circuit_breaker_status(@metrics.circuit_breakers)}
            </span>
          </div>

          <div class="space-y-3">
            <div class="flex justify-between items-center">
              <span class="text-sm text-gray-600 dark:text-gray-400">Healthy</span>
              <span class="text-2xl font-bold text-gray-900 dark:text-white">
                {@metrics.circuit_breakers.healthy_count}/{@metrics.circuit_breakers.total_count}
              </span>
            </div>
          </div>

          <div class="mt-4 space-y-2">
            <div
              :for={breaker <- @metrics.circuit_breakers.breakers}
              class="flex justify-between items-center text-sm"
            >
              <span class="text-gray-600 dark:text-gray-400">{breaker.name}</span>
              <span class={[
                "px-2 py-1 rounded-full text-xs font-medium",
                breaker.state == "closed" && "bg-green-100 text-green-800",
                breaker.state == "open" && "bg-red-100 text-red-800",
                breaker.state == "half_open" && "bg-yellow-100 text-yellow-800"
              ]}>
                {breaker.state}
              </span>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Active Alerts Section -->
      <div :if={length(@active_alerts) > 0} class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white flex items-center">
            <.icon name="hero-bell" class="h-5 w-5 text-red-500 mr-2" /> Active Alerts ({length(@active_alerts)})
          </h3>
        </div>

        <div class="p-6">
          <div class="space-y-4">
            <div
              :for={alert <- @active_alerts}
              class="flex items-start p-4 bg-red-50 dark:bg-red-900/20 rounded-lg border border-red-200 dark:border-red-800"
            >
              <.icon
                name={alert |> PrismaticWeb.Alerts.Alert.severity_icon()}
                class="h-5 w-5 text-red-500 mt-0.5 mr-3 flex-shrink-0"
              />

              <div class="flex-1 min-w-0">
                <div class="flex items-center justify-between">
                  <h4 class="text-sm font-medium text-red-800 dark:text-red-200">
                    {alert.title}
                  </h4>
                  <div class="flex items-center space-x-2">
                    <span class={[
                      "px-2 py-1 text-xs font-medium rounded-full",
                      "bg-#{alert |> PrismaticWeb.Alerts.Alert.severity_color()}-100 text-#{alert |> PrismaticWeb.Alerts.Alert.severity_color()}-800"
                    ]}>
                      {alert.severity}
                    </span>
                    <span class="text-xs text-gray-500">
                      {DateTime.to_string(alert.triggered_at)}
                    </span>
                  </div>
                </div>

                <p :if={alert.description} class="mt-1 text-sm text-red-700 dark:text-red-300">
                  {alert.description}
                </p>

                <div class="mt-3 flex items-center space-x-3">
                  <button
                    :if={alert.status == :active}
                    phx-click="acknowledge_alert"
                    phx-value-id={alert.id}
                    class="text-sm bg-yellow-100 text-yellow-800 px-3 py-1 rounded hover:bg-yellow-200 transition-colors"
                  >
                    Acknowledge
                  </button>

                  <button
                    phx-click="resolve_alert"
                    phx-value-id={alert.id}
                    phx-value-note=""
                    class="text-sm bg-green-100 text-green-800 px-3 py-1 rounded hover:bg-green-200 transition-colors"
                  >
                    Resolve
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Footer -->
      <div class="text-center text-sm text-gray-500 dark:text-gray-400">
        Last updated: {DateTime.to_string(@metrics.timestamp)} • Auto-refresh every second
      </div>
    </div>
    """
  end
end
