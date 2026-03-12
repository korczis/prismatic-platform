defmodule PrismaticWeb.BifurcationDashboardLive do
  @moduledoc """
  LiveView Dashboard for Real-Time Bifurcation Monitoring.

  This dashboard provides comprehensive visibility into the platform's
  bifurcation state, including detection history, active alerts, and
  system health indicators.

  ## Features

  - Real-time bifurcation detection updates
  - Platform health status visualization
  - Active alerts and warnings display
  - Detection history timeline
  - VETO/HALT decision tracking
  - Stack Mode integration status
  - NABLA axiom compliance monitoring
  - Trinity Gate validation status

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────┐
  │                   BIFURCATION DASHBOARD                             │
  ├─────────────────────────────────────────────────────────────────────┤
  │ ┌─────────────┐ ┌─────────────┐ ┌─────────────┐ ┌─────────────┐    │
  │ │   Health    │ │   Alerts    │ │  Detections │ │ Integrations│    │
  │ │   Status    │ │   Panel     │ │   Timeline  │ │   Status    │    │
  │ └─────────────┘ └─────────────┘ └─────────────┘ └─────────────┘    │
  │ ┌───────────────────────────────────────────────────────────────┐  │
  │ │                   Detection Details                            │  │
  │ └───────────────────────────────────────────────────────────────┘  │
  │ ┌───────────────────────────────────────────────────────────────┐  │
  │ │                   Control Panel                                │  │
  │ └───────────────────────────────────────────────────────────────┘  │
  └─────────────────────────────────────────────────────────────────────┘
  ```

  """

  use PrismaticWeb, :live_view

  alias PrismaticBifurcation.Supreme.UnifiedEngine

  require Logger

  @refresh_interval 5_000
  @max_history_display 20

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to bifurcation events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "bifurcation:events")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "bifurcation:hard_stops")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "aiad:bifurcation_alerts")

      # Start periodic refresh
      :timer.send_interval(@refresh_interval, self(), :refresh_status)
    end

    # Initialize state
    {:ok,
     socket
     |> assign(:page_title, "Bifurcation Dashboard")
     |> assign(:platform_status, initial_status())
     |> assign(:alerts, [])
     |> assign(:detection_history, [])
     |> assign(:selected_detection, nil)
     |> assign(:integration_status, initial_integration_status())
     |> assign(:veto_history, [])
     |> assign(:halt_history, [])
     |> assign(:loading, true)
     |> load_initial_data()}
  end

  @impl true
  def handle_info(:refresh_status, socket) do
    {:noreply, refresh_platform_status(socket)}
  end

  @impl true
  def handle_info({:bifurcation_event, event}, socket) do
    Logger.debug("[BifurcationDashboard] Received bifurcation event")

    # Add to detection history
    detection = format_detection_event(event)
    history = Enum.take([detection | socket.assigns.detection_history], @max_history_display)

    # Update alerts if significant
    alerts =
      if Map.get(event, :severity) in [:critical, :high] do
        alert = format_alert(event)
        Enum.take([alert | socket.assigns.alerts], 10)
      else
        socket.assigns.alerts
      end

    {:noreply,
     socket
     |> assign(:detection_history, history)
     |> assign(:alerts, alerts)
     |> refresh_platform_status()}
  end

  @impl true
  def handle_info({:bifurcation_hard_stop, event}, socket) do
    Logger.warning("[BifurcationDashboard] HARD STOP event received")

    # Add critical alert
    alert = %{
      type: :hard_stop,
      severity: :critical,
      message: "HARD STOP: #{event.reason}",
      timestamp: event.timestamp,
      frame_id: event.frame_id
    }

    {:noreply,
     socket
     |> assign(:alerts, Enum.take([alert | socket.assigns.alerts], 10))
     |> push_event("hard_stop_alert", %{message: alert.message})}
  end

  @impl true
  def handle_info({:bifurcation_alert, alert}, socket) do
    formatted_alert = format_alert(alert)

    {:noreply, assign(socket, :alerts, Enum.take([formatted_alert | socket.assigns.alerts], 10))}
  end

  @impl true
  def handle_event("select_detection", %{"id" => id}, socket) do
    detection =
      Enum.find(socket.assigns.detection_history, fn d ->
        d.id == id
      end)

    {:noreply, assign(socket, :selected_detection, detection)}
  end

  @impl true
  def handle_event("dismiss_alert", %{"index" => index_str}, socket) do
    index = String.to_integer(index_str)
    alerts = List.delete_at(socket.assigns.alerts, index)
    {:noreply, assign(socket, :alerts, alerts)}
  end

  @impl true
  def handle_event("trigger_analysis", _params, socket) do
    # Trigger manual analysis
    case ensure_engine() do
      nil ->
        {:noreply, put_flash(socket, :error, "Engine not available")}

      engine ->
        # Run analysis with test data
        test_data = generate_test_data()

        context = %{
          source: :dashboard,
          session_id: socket.id,
          frame_id: nil,
          agent_id: "dashboard_user",
          conversation_stack: nil,
          epistemic_level: 0,
          confidence_threshold: 0.80,
          require_formal_verification: true,
          require_prolog_reasoning: true
        }

        case UnifiedEngine.analyze(engine, test_data, context) do
          {:ok, result} ->
            detection = format_analysis_result(result)
            history = Enum.take([detection | socket.assigns.detection_history], @max_history_display)

            {:noreply,
             socket
             |> assign(:detection_history, history)
             |> put_flash(:info, "Analysis completed: #{result.detection.bifurcation_type}")}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Analysis failed: #{inspect(reason)}")}
        end
    end
  end

  @impl true
  def handle_event("clear_alerts", _params, socket) do
    {:noreply, assign(socket, :alerts, [])}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900 text-white p-6">
      <div class="max-w-7xl mx-auto">
        <!-- Header -->
        <div class="mb-8">
          <h1 class="text-3xl font-bold text-white">Bifurcation Dashboard</h1>
          <p class="text-gray-400 mt-2">Real-time platform bifurcation monitoring</p>
        </div>
        
    <!-- Status Cards Row -->
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-4 mb-8">
          <!-- Health Status Card -->
          <div class={"rounded-lg p-6 #{health_card_class(@platform_status.overall_health)}"}>
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm text-gray-300">Platform Health</p>
                <p class="text-2xl font-bold mt-1">{format_health(@platform_status.overall_health)}</p>
              </div>
              <div class={"w-12 h-12 rounded-full flex items-center justify-center #{health_icon_class(@platform_status.overall_health)}"}>
                {health_icon(@platform_status.overall_health)}
              </div>
            </div>
          </div>
          
    <!-- Active Bifurcations Card -->
          <div class="bg-gray-800 rounded-lg p-6">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm text-gray-400">Active Bifurcations</p>
                <p class="text-2xl font-bold mt-1">{@platform_status.active_bifurcations}</p>
              </div>
              <div class="w-12 h-12 rounded-full bg-purple-900 flex items-center justify-center">
                <svg class="w-6 h-6 text-purple-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
                </svg>
              </div>
            </div>
          </div>
          
    <!-- Critical Alerts Card -->
          <div class="bg-gray-800 rounded-lg p-6">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm text-gray-400">Critical Alerts</p>
                <p class={"text-2xl font-bold mt-1 #{if @platform_status.critical_alerts > 0, do: "text-red-400", else: "text-green-400"}"}>
                  {@platform_status.critical_alerts}
                </p>
              </div>
              <div class="w-12 h-12 rounded-full bg-red-900 flex items-center justify-center">
                <svg class="w-6 h-6 text-red-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
                  />
                </svg>
              </div>
            </div>
          </div>
          
    <!-- Detections Count Card -->
          <div class="bg-gray-800 rounded-lg p-6">
            <div class="flex items-center justify-between">
              <div>
                <p class="text-sm text-gray-400">Detection History</p>
                <p class="text-2xl font-bold mt-1">{length(@detection_history)}</p>
              </div>
              <div class="w-12 h-12 rounded-full bg-blue-900 flex items-center justify-center">
                <svg class="w-6 h-6 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                  />
                </svg>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Main Content Row -->
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6 mb-8">
          <!-- Alerts Panel -->
          <div class="bg-gray-800 rounded-lg p-6">
            <div class="flex justify-between items-center mb-4">
              <h2 class="text-lg font-semibold">Active Alerts</h2>
              <button
                phx-click="clear_alerts"
                class="text-sm text-gray-400 hover:text-white"
              >
                Clear All
              </button>
            </div>
            <div class="space-y-3 max-h-64 overflow-y-auto">
              <%= if @alerts == [] do %>
                <p class="text-gray-500 text-sm">No active alerts</p>
              <% else %>
                <%= for {alert, index} <- Enum.with_index(@alerts) do %>
                  <div class={"p-3 rounded-lg #{alert_class(alert.severity)}"}>
                    <div class="flex justify-between items-start">
                      <div>
                        <p class="font-medium text-sm">{alert.message}</p>
                        <p class="text-xs text-gray-400 mt-1">{format_timestamp(alert.timestamp)}</p>
                      </div>
                      <button
                        phx-click="dismiss_alert"
                        phx-value-index={index}
                        class="text-gray-400 hover:text-white"
                      >
                        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                        </svg>
                      </button>
                    </div>
                  </div>
                <% end %>
              <% end %>
            </div>
          </div>
          
    <!-- Detection History -->
          <div class="bg-gray-800 rounded-lg p-6">
            <div class="flex justify-between items-center mb-4">
              <h2 class="text-lg font-semibold">Detection History</h2>
              <button
                phx-click="trigger_analysis"
                class="bg-blue-600 hover:bg-blue-700 text-white text-sm px-3 py-1 rounded"
              >
                Trigger Analysis
              </button>
            </div>
            <div class="space-y-2 max-h-64 overflow-y-auto">
              <%= if @detection_history == [] do %>
                <p class="text-gray-500 text-sm">No detections recorded</p>
              <% else %>
                <%= for detection <- @detection_history do %>
                  <div
                    phx-click="select_detection"
                    phx-value-id={detection.id}
                    class={"p-3 rounded-lg cursor-pointer transition-colors #{if @selected_detection && @selected_detection.id == detection.id, do: "bg-blue-900", else: "bg-gray-700 hover:bg-gray-600"}"}
                  >
                    <div class="flex justify-between items-center">
                      <div>
                        <p class={"font-medium text-sm #{bifurcation_type_class(detection.type)}"}>{detection.type}</p>
                        <p class="text-xs text-gray-400">{format_timestamp(detection.timestamp)}</p>
                      </div>
                      <div class="text-right">
                        <p class="text-sm">{Float.round(detection.confidence * 100, 1)}%</p>
                        <p class={"text-xs #{severity_class(detection.severity)}"}>{detection.severity}</p>
                      </div>
                    </div>
                  </div>
                <% end %>
              <% end %>
            </div>
          </div>
          
    <!-- Integration Status -->
          <div class="bg-gray-800 rounded-lg p-6">
            <h2 class="text-lg font-semibold mb-4">Integration Status</h2>
            <div class="space-y-3">
              <div class="flex justify-between items-center">
                <span class="text-gray-400">Prolog Engine</span>
                <span class={"px-2 py-1 rounded text-xs #{status_badge_class(@integration_status.prolog)}"}>
                  {@integration_status.prolog}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-gray-400">Lean4 Verification</span>
                <span class={"px-2 py-1 rounded text-xs #{status_badge_class(@integration_status.lean4)}"}>
                  {@integration_status.lean4}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-gray-400">NABLA Pipeline</span>
                <span class={"px-2 py-1 rounded text-xs #{status_badge_class(@integration_status.nabla)}"}>
                  {@integration_status.nabla}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-gray-400">Stack Mode</span>
                <span class={"px-2 py-1 rounded text-xs #{status_badge_class(@integration_status.stack_mode)}"}>
                  {@integration_status.stack_mode}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-gray-400">Trinity Gate</span>
                <span class={"px-2 py-1 rounded text-xs #{status_badge_class(@integration_status.trinity_gate)}"}>
                  {@integration_status.trinity_gate}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-gray-400">MCP Services</span>
                <span class={"px-2 py-1 rounded text-xs #{status_badge_class(@integration_status.mcp)}"}>
                  {@integration_status.mcp}
                </span>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Detection Details Panel -->
        <%= if @selected_detection do %>
          <div class="bg-gray-800 rounded-lg p-6 mb-8">
            <h2 class="text-lg font-semibold mb-4">Detection Details</h2>
            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
              <div>
                <p class="text-sm text-gray-400">Bifurcation Type</p>
                <p class={"text-xl font-bold mt-1 #{bifurcation_type_class(@selected_detection.type)}"}>
                  {@selected_detection.type}
                </p>
              </div>
              <div>
                <p class="text-sm text-gray-400">Confidence</p>
                <p class="text-xl font-bold mt-1">{Float.round(@selected_detection.confidence * 100, 1)}%</p>
              </div>
              <div>
                <p class="text-sm text-gray-400">Severity</p>
                <p class={"text-xl font-bold mt-1 #{severity_class(@selected_detection.severity)}"}>
                  {@selected_detection.severity}
                </p>
              </div>
              <div>
                <p class="text-sm text-gray-400">Stack Action</p>
                <p class="text-xl font-bold mt-1">{@selected_detection.stack_action}</p>
              </div>
            </div>

            <%= if @selected_detection.veto_decision do %>
              <div class="mt-6 pt-6 border-t border-gray-700">
                <h3 class="text-md font-semibold mb-3">VETO Decision</h3>
                <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
                  <div>
                    <p class="text-sm text-gray-400">Should VETO</p>
                    <p class={"text-lg font-bold #{if @selected_detection.veto_decision.should_veto, do: "text-red-400", else: "text-green-400"}"}>
                      {@selected_detection.veto_decision.should_veto}
                    </p>
                  </div>
                  <div>
                    <p class="text-sm text-gray-400">VETO Type</p>
                    <p class="text-lg font-bold">{@selected_detection.veto_decision.veto_type || "N/A"}</p>
                  </div>
                  <div>
                    <p class="text-sm text-gray-400">Reasoning</p>
                    <p class="text-sm text-gray-300">{@selected_detection.veto_decision.reasoning}</p>
                  </div>
                </div>
              </div>
            <% end %>

            <%= if @selected_detection.recommended_actions && @selected_detection.recommended_actions != [] do %>
              <div class="mt-6 pt-6 border-t border-gray-700">
                <h3 class="text-md font-semibold mb-3">Recommended Actions</h3>
                <ul class="list-disc list-inside text-sm text-gray-300 space-y-1">
                  <%= for action <- @selected_detection.recommended_actions do %>
                    <li>{action}</li>
                  <% end %>
                </ul>
              </div>
            <% end %>
          </div>
        <% end %>
        
    <!-- Footer -->
        <div class="text-center text-gray-500 text-sm">
          <p>Last updated: {format_timestamp(@platform_status.last_check)}</p>
          <p class="mt-1">Prismatic Bifurcation Engine - Supreme Integration</p>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp load_initial_data(socket) do
    socket
    |> refresh_platform_status()
    |> assign(:loading, false)
  end

  defp refresh_platform_status(socket) do
    case ensure_engine() do
      nil ->
        socket

      engine ->
        status = UnifiedEngine.platform_status(engine)

        integration_status = %{
          prolog: if(status.prolog_enabled, do: :active, else: :disabled),
          lean4: if(status.lean4_enabled, do: :active, else: :disabled),
          nabla: if(status.nabla_enabled, do: :active, else: :disabled),
          stack_mode: if(status.stack_mode_enabled, do: :active, else: :disabled),
          trinity_gate: :active,
          mcp: :active
        }

        socket
        |> assign(:platform_status, status)
        |> assign(:integration_status, integration_status)
    end
  end

  defp ensure_engine do
    case Process.whereis(UnifiedEngine) do
      nil ->
        case UnifiedEngine.start_link(name: UnifiedEngine) do
          {:ok, pid} -> pid
          _ -> nil
        end

      pid ->
        pid
    end
  end

  defp initial_status do
    %{
      overall_health: :nominal,
      active_bifurcations: 0,
      critical_alerts: 0,
      last_check: DateTime.utc_now()
    }
  end

  defp initial_integration_status do
    %{
      prolog: :unknown,
      lean4: :unknown,
      nabla: :unknown,
      stack_mode: :unknown,
      trinity_gate: :unknown,
      mcp: :unknown
    }
  end

  defp generate_test_data do
    # Generate synthetic time series for testing
    Enum.map(1..20, fn i ->
      base = 0.5 + :rand.uniform() * 0.3
      noise = (:rand.uniform() - 0.5) * 0.1
      base + noise + :math.sin(i / 3) * 0.1
    end)
  end

  defp format_detection_event(event) do
    %{
      id: "det_#{:erlang.unique_integer([:positive])}",
      type: Map.get(event, :bifurcation_type, :unknown),
      confidence: Map.get(event, :confidence, 0.0),
      severity: Map.get(event, :severity, :low),
      stack_action: Map.get(event, :stack_action, :continue),
      veto_decision: Map.get(event, :veto_decision),
      recommended_actions: event[:recommended_actions] || [],
      timestamp: event[:timestamp] || DateTime.utc_now()
    }
  end

  defp format_analysis_result(result) do
    %{
      id: "det_#{:erlang.unique_integer([:positive])}",
      type: result.detection.bifurcation_type,
      confidence: result.epistemic_analysis.confidence_level,
      severity: result.platform_impact.severity,
      stack_action: result.stack_mode_action,
      veto_decision: result.veto_decision,
      recommended_actions: result.platform_impact.recommended_actions,
      timestamp: result.timestamp
    }
  end

  defp format_alert(event) do
    %{
      type: Map.get(event, :type, :detection),
      severity: Map.get(event, :severity, :low),
      message: event[:message] || "Bifurcation event detected",
      timestamp: event[:timestamp] || DateTime.utc_now()
    }
  end

  defp format_timestamp(nil), do: "N/A"

  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end

  defp format_health(:nominal), do: "NOMINAL"
  defp format_health(:caution), do: "CAUTION"
  defp format_health(:degraded), do: "DEGRADED"
  defp format_health(:critical), do: "CRITICAL"
  defp format_health(_), do: "UNKNOWN"

  defp health_card_class(:nominal), do: "bg-green-900"
  defp health_card_class(:caution), do: "bg-yellow-900"
  defp health_card_class(:degraded), do: "bg-orange-900"
  defp health_card_class(:critical), do: "bg-red-900"
  defp health_card_class(_), do: "bg-gray-800"

  defp health_icon_class(:nominal), do: "bg-green-800"
  defp health_icon_class(:caution), do: "bg-yellow-800"
  defp health_icon_class(:degraded), do: "bg-orange-800"
  defp health_icon_class(:critical), do: "bg-red-800"
  defp health_icon_class(_), do: "bg-gray-700"

  defp health_icon(:nominal) do
    assigns = %{}

    ~H"""
    <svg class="w-6 h-6 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7" />
    </svg>
    """
  end

  defp health_icon(:critical) do
    assigns = %{}

    ~H"""
    <svg class="w-6 h-6 text-red-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
      />
    </svg>
    """
  end

  defp health_icon(_) do
    assigns = %{}

    ~H"""
    <svg class="w-6 h-6 text-yellow-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
      />
    </svg>
    """
  end

  defp alert_class(:critical), do: "bg-red-900 border-l-4 border-red-500"
  defp alert_class(:high), do: "bg-orange-900 border-l-4 border-orange-500"
  defp alert_class(:medium), do: "bg-yellow-900 border-l-4 border-yellow-500"
  defp alert_class(_), do: "bg-gray-700"

  defp bifurcation_type_class(:none), do: "text-gray-400"
  defp bifurcation_type_class(:saddle_node), do: "text-blue-400"
  defp bifurcation_type_class(:pitchfork), do: "text-purple-400"
  defp bifurcation_type_class(:hopf), do: "text-cyan-400"
  defp bifurcation_type_class(:crisis), do: "text-red-400"
  defp bifurcation_type_class(:codimension2), do: "text-orange-400"
  defp bifurcation_type_class(_), do: "text-gray-300"

  defp severity_class(:critical), do: "text-red-400"
  defp severity_class(:high), do: "text-orange-400"
  defp severity_class(:medium), do: "text-yellow-400"
  defp severity_class(:low), do: "text-green-400"
  defp severity_class(_), do: "text-gray-400"

  defp status_badge_class(:active), do: "bg-green-900 text-green-400"
  defp status_badge_class(:disabled), do: "bg-gray-700 text-gray-400"
  defp status_badge_class(:unknown), do: "bg-gray-700 text-gray-500"
  defp status_badge_class(_), do: "bg-gray-700 text-gray-400"
end
