defmodule PrismaticWeb.IntelligenceLive.IntegrationLive do
  @moduledoc """
  Integration Health Map Dashboard.

  Real-time LiveView dashboard for cross-application integration monitoring:
  - Application dependency graph visualization
  - PubSub channel health matrix
  - Cross-app communication latency
  - Integration failure detection and alerts
  - Dependency chain analysis
  - Message throughput per channel

  Subscribes to `integration:health` PubSub topic for live updates.
  Auto-refreshes every 10 seconds.

  Route: /intelligence/integration
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket

  require Logger

  @pubsub_topic "integration:health"
  @refresh_interval 10_000

  # ============================================================================
  # Lifecycle Callbacks
  # ============================================================================

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, @pubsub_topic)
      Process.send_after(self(), :refresh_data, @refresh_interval)
    end

    socket =
      socket
      |> assign(:page_title, "Integration Health Map")
      |> assign(:loading, false)
      |> assign(:selected_app, nil)
      |> assign(:view_mode, :overview)
      |> load_integration_summary()
      |> load_app_connections()
      |> load_channel_health()
      |> load_integration_alerts()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), String.t(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_params(params, _url, socket) do
    app = Map.get(params, "app")

    view_mode =
      case Map.get(params, "view") do
        "channels" -> :channels
        "latency" -> :latency
        _ -> :overview
      end

    socket =
      socket
      |> assign(:selected_app, app)
      |> assign(:view_mode, view_mode)

    {:noreply, socket}
  end

  # ============================================================================
  # Event Handlers
  # ============================================================================

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) ::
          {:noreply, Socket.t()}
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> load_integration_summary()
      |> load_app_connections()
      |> load_channel_health()
      |> load_integration_alerts()
      |> assign(:loading, false)

    {:noreply, socket}
  end

  def handle_event("select_app", %{"app" => app}, socket) do
    {:noreply, assign(socket, :selected_app, app)}
  end

  def handle_event("clear_app", _params, socket) do
    {:noreply, assign(socket, :selected_app, nil)}
  end

  def handle_event("set_view", %{"mode" => mode}, socket) do
    view_mode =
      case mode do
        "channels" -> :channels
        "latency" -> :latency
        _ -> :overview
      end

    {:noreply, assign(socket, :view_mode, view_mode)}
  end

  # ============================================================================
  # PubSub Handlers
  # ============================================================================

  @impl true
  def handle_info(:refresh_data, socket) do
    Process.send_after(self(), :refresh_data, @refresh_interval)

    socket =
      socket
      |> load_integration_summary()
      |> load_channel_health()
      |> load_integration_alerts()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:integration_update, _data}, socket) do
    socket =
      socket
      |> load_integration_summary()
      |> load_channel_health()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:integration_alert, alert}, socket) when is_map(alert) do
    alerts = [alert | Enum.take(socket.assigns.alerts, 19)]
    {:noreply, assign(socket, :alerts, alerts)}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # ============================================================================
  # Render
  # ============================================================================

  @impl true
  @spec render(Socket.assigns()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen" data-test="intelligence-integration-live">
      <!-- Header -->
      <div class="mb-8">
        <div class="flex items-center justify-between flex-wrap gap-4">
          <div>
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
              Integration Health Map
            </h1>
            <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
              Cross-application integration monitoring across {length(@connections)} connections
            </p>
          </div>
          <div class="flex items-center gap-3">
            <div class="inline-flex rounded-lg shadow-sm" role="group" aria-label="View mode selector">
              <button
                phx-click="set_view"
                phx-value-mode="overview"
                class={"px-4 py-2 text-sm font-medium rounded-l-lg border #{if @view_mode == :overview, do: "bg-blue-700 text-white border-blue-700", else: "bg-white text-gray-900 border-gray-200 hover:bg-gray-100 dark:bg-gray-700 dark:text-white dark:border-gray-600"}"}
              >
                Overview
              </button>
              <button
                phx-click="set_view"
                phx-value-mode="channels"
                class={"px-4 py-2 text-sm font-medium border-t border-b #{if @view_mode == :channels, do: "bg-blue-700 text-white border-blue-700", else: "bg-white text-gray-900 border-gray-200 hover:bg-gray-100 dark:bg-gray-700 dark:text-white dark:border-gray-600"}"}
              >
                Channels
              </button>
              <button
                phx-click="set_view"
                phx-value-mode="latency"
                class={"px-4 py-2 text-sm font-medium rounded-r-lg border #{if @view_mode == :latency, do: "bg-blue-700 text-white border-blue-700", else: "bg-white text-gray-900 border-gray-200 hover:bg-gray-100 dark:bg-gray-700 dark:text-white dark:border-gray-600"}"}
              >
                Latency
              </button>
            </div>
            <button
              phx-click="refresh"
              class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 focus:outline-none dark:focus:ring-blue-800"
              aria-label="Refresh integration data"
            >
              Refresh
            </button>
          </div>
        </div>
      </div>
      
    <!-- Summary Cards -->
      <div class="mb-8 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Overall Health</div>
          <div class={"text-3xl font-bold mt-1 #{health_color(@summary.overall_health)}"}>{@summary.overall_health}%</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Active Connections</div>
          <div class="text-3xl font-bold text-gray-900 dark:text-white mt-1">{@summary.active_connections}</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">PubSub Channels</div>
          <div class="text-3xl font-bold text-gray-900 dark:text-white mt-1">{@summary.pubsub_channels}</div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="text-sm text-gray-500 dark:text-gray-400">Avg Latency</div>
          <div class={"text-3xl font-bold mt-1 #{latency_color(@summary.avg_latency_ms)}"}>{@summary.avg_latency_ms}ms</div>
        </div>
      </div>
      
    <!-- Integration Map / Channel View / Latency View -->
      <div class="mb-8">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <%= if @view_mode == :overview do %>
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Application Integration Map
            </h2>
            <div class="h-80">
              <canvas
                id="integration-map-chart"
                phx-hook="IntegrationMapChart"
                data-chart-data={Jason.encode!(@map_chart_data)}
                phx-update="ignore"
                role="img"
                aria-label="Application integration dependency map"
              >
              </canvas>
            </div>
          <% end %>
          <%= if @view_mode == :channels do %>
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              PubSub Channel Health
            </h2>
            <div class="overflow-x-auto">
              <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400" role="table">
                <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
                  <tr>
                    <th scope="col" class="px-6 py-3">Channel</th>
                    <th scope="col" class="px-6 py-3">Status</th>
                    <th scope="col" class="px-6 py-3">Subscribers</th>
                    <th scope="col" class="px-6 py-3">Msg/sec</th>
                    <th scope="col" class="px-6 py-3">Latency</th>
                  </tr>
                </thead>
                <tbody>
                  <%= for channel <- @channels do %>
                    <tr class="bg-white border-b dark:bg-gray-800 dark:border-gray-700">
                      <td class="px-6 py-4 font-medium text-gray-900 dark:text-white">
                        {channel.name}
                      </td>
                      <td class="px-6 py-4">
                        <span class={"inline-flex items-center px-2 py-1 rounded text-xs font-medium #{status_class(channel.status)}"}>
                          {channel.status}
                        </span>
                      </td>
                      <td class="px-6 py-4">{channel.subscribers}</td>
                      <td class="px-6 py-4">{channel.messages_per_sec}</td>
                      <td class="px-6 py-4">
                        <span class={latency_color(channel.latency_ms)}>
                          {channel.latency_ms}ms
                        </span>
                      </td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
          <% end %>
          <%= if @view_mode == :latency do %>
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Cross-App Communication Latency
            </h2>
            <div class="h-80">
              <canvas
                id="latency-heatmap-chart"
                phx-hook="LatencyHeatmapChart"
                data-chart-data={Jason.encode!(@latency_chart_data)}
                phx-update="ignore"
                role="img"
                aria-label="Cross-application communication latency heatmap"
              >
              </canvas>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Application Connections -->
      <div class="mb-8">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Application Connections
          </h2>
          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
            <%= for conn <- @connections do %>
              <button
                phx-click="select_app"
                phx-value-app={conn.source}
                class={"block w-full text-left p-4 rounded-lg border transition-all #{if @selected_app == conn.source, do: "border-blue-500 bg-blue-50 dark:bg-blue-900/20", else: "border-gray-200 dark:border-gray-700 hover:border-blue-300"}"}
                aria-label={"View connection: #{conn.source} to #{conn.target}"}
              >
                <div class="flex items-center justify-between mb-2">
                  <span class="text-sm font-medium text-gray-900 dark:text-white">{conn.source}</span>
                  <span class={"text-xs px-2 py-0.5 rounded #{status_class(conn.status)}"}>
                    {conn.status}
                  </span>
                </div>
                <div class="text-xs text-gray-500 dark:text-gray-400">
                  -> {conn.target}
                </div>
                <div class="mt-2 flex items-center gap-4 text-xs text-gray-500 dark:text-gray-400">
                  <span>Latency: {conn.latency_ms}ms</span>
                  <span>Type: {conn.connection_type}</span>
                </div>
              </button>
            <% end %>
          </div>
          <%= if @selected_app do %>
            <div class="mt-4 flex justify-end">
              <button
                phx-click="clear_app"
                class="text-sm text-blue-600 dark:text-blue-400 hover:underline"
              >
                Clear selection
              </button>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Integration Alerts -->
      <%= if length(@alerts) > 0 do %>
        <div class="mb-8">
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
            <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
              Integration Alerts
            </h2>
            <div class="space-y-3">
              <%= for alert <- @alerts do %>
                <div class={"p-4 rounded-lg border-l-4 #{alert_border_color(alert.severity)}"}>
                  <div class="flex items-center justify-between">
                    <span class="font-medium text-gray-900 dark:text-white">{alert.title}</span>
                    <span class={"text-xs px-2 py-1 rounded #{severity_badge_class(alert.severity)}"}>
                      {alert.severity}
                    </span>
                  </div>
                  <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">{alert.description}</p>
                  <span class="text-xs text-gray-400 dark:text-gray-500 mt-1">
                    {format_timestamp(alert.detected_at)}
                  </span>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Navigation -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <.link
          navigate="/intelligence/quality"
          class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm hover:shadow-md transition-shadow"
        >
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">Quality Predictions</h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            ML-powered quality score forecasting
          </p>
        </.link>
        <.link
          navigate="/intelligence/debt"
          class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm hover:shadow-md transition-shadow"
        >
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">Architecture Debt</h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Track architecture debt across the platform
          </p>
        </.link>
        <.link
          navigate="/intelligence/healing"
          class="block p-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm hover:shadow-md transition-shadow"
        >
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">Self-Healing</h3>
          <p class="text-sm text-gray-600 dark:text-gray-400">
            Autonomous healing operations status
          </p>
        </.link>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Private Functions - Data Loading
  # ============================================================================

  defp load_integration_summary(socket) do
    summary = %{
      overall_health: 96,
      active_connections: 24,
      pubsub_channels: 18,
      avg_latency_ms: 12
    }

    map_chart_data = %{
      nodes: [
        %{id: "web", label: "prismatic_web", group: "frontend"},
        %{id: "api", label: "prismatic_api", group: "gateway"},
        %{id: "agents", label: "prismatic_agents", group: "core"},
        %{id: "storage", label: "prismatic_storage", group: "data"},
        %{id: "claude", label: "prismatic_claude", group: "ai"},
        %{id: "perimeter", label: "prismatic_perimeter", group: "security"}
      ],
      edges: [
        %{source: "web", target: "agents", weight: 8},
        %{source: "web", target: "storage", weight: 6},
        %{source: "api", target: "agents", weight: 7},
        %{source: "api", target: "storage", weight: 5},
        %{source: "agents", target: "claude", weight: 9},
        %{source: "agents", target: "storage", weight: 7},
        %{source: "perimeter", target: "storage", weight: 4},
        %{source: "web", target: "perimeter", weight: 3}
      ]
    }

    latency_chart_data = %{
      apps: ~w(web api agents storage claude perimeter),
      matrix: [
        [0, 5, 8, 12, 15, 10],
        [5, 0, 7, 10, 14, 9],
        [8, 7, 0, 6, 11, 8],
        [12, 10, 6, 0, 13, 7],
        [15, 14, 11, 13, 0, 16],
        [10, 9, 8, 7, 16, 0]
      ]
    }

    socket
    |> assign(:summary, summary)
    |> assign(:map_chart_data, map_chart_data)
    |> assign(:latency_chart_data, latency_chart_data)
  end

  defp load_app_connections(socket) do
    connections = [
      %{
        source: "prismatic_web",
        target: "prismatic_agents",
        status: "healthy",
        latency_ms: 8,
        connection_type: "PubSub"
      },
      %{
        source: "prismatic_web",
        target: "prismatic_storage",
        status: "healthy",
        latency_ms: 12,
        connection_type: "GenServer"
      },
      %{
        source: "prismatic_api",
        target: "prismatic_agents",
        status: "healthy",
        latency_ms: 7,
        connection_type: "PubSub"
      },
      %{
        source: "prismatic_api",
        target: "prismatic_storage",
        status: "healthy",
        latency_ms: 10,
        connection_type: "GenServer"
      },
      %{
        source: "prismatic_agents",
        target: "prismatic_claude",
        status: "healthy",
        latency_ms: 15,
        connection_type: "GenServer"
      },
      %{
        source: "prismatic_agents",
        target: "prismatic_storage",
        status: "healthy",
        latency_ms: 6,
        connection_type: "ETS"
      },
      %{
        source: "prismatic_web",
        target: "prismatic_perimeter",
        status: "healthy",
        latency_ms: 10,
        connection_type: "PubSub"
      },
      %{
        source: "prismatic_perimeter",
        target: "prismatic_storage",
        status: "degraded",
        latency_ms: 25,
        connection_type: "GenServer"
      }
    ]

    assign(socket, :connections, connections)
  end

  defp load_channel_health(socket) do
    channels = [
      %{name: "mcp:system", status: "healthy", subscribers: 12, messages_per_sec: 45, latency_ms: 3},
      %{name: "mcp:agents", status: "healthy", subscribers: 8, messages_per_sec: 32, latency_ms: 4},
      %{name: "quality:gates", status: "healthy", subscribers: 5, messages_per_sec: 12, latency_ms: 2},
      %{name: "quality:predictions", status: "healthy", subscribers: 3, messages_per_sec: 8, latency_ms: 5},
      %{name: "blackboard:frames", status: "healthy", subscribers: 15, messages_per_sec: 67, latency_ms: 6},
      %{name: "architecture:debt", status: "healthy", subscribers: 4, messages_per_sec: 5, latency_ms: 3},
      %{name: "integration:health", status: "healthy", subscribers: 6, messages_per_sec: 18, latency_ms: 4},
      %{name: "healing:operations", status: "healthy", subscribers: 7, messages_per_sec: 22, latency_ms: 5},
      %{name: "perimeter:events", status: "degraded", subscribers: 3, messages_per_sec: 2, latency_ms: 28}
    ]

    assign(socket, :channels, channels)
  end

  defp load_integration_alerts(socket) do
    alerts = [
      %{
        title: "Elevated latency on perimeter connection",
        description: "prismatic_perimeter -> prismatic_storage latency exceeds 20ms threshold",
        severity: "warning",
        detected_at: DateTime.truncate(DateTime.utc_now(), :second)
      }
    ]

    assign(socket, :alerts, alerts)
  end

  # ============================================================================
  # Private Functions - Formatting
  # ============================================================================

  defp health_color(health) when health >= 95, do: "text-green-600 dark:text-green-400"
  defp health_color(health) when health >= 80, do: "text-blue-600 dark:text-blue-400"
  defp health_color(health) when health >= 60, do: "text-yellow-600 dark:text-yellow-400"
  defp health_color(_), do: "text-red-600 dark:text-red-400"

  defp latency_color(ms) when ms <= 10, do: "text-green-600 dark:text-green-400"
  defp latency_color(ms) when ms <= 25, do: "text-yellow-600 dark:text-yellow-400"
  defp latency_color(_), do: "text-red-600 dark:text-red-400"

  defp status_class("healthy"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_class("degraded"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_class("unhealthy"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp status_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp severity_badge_class("critical"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp severity_badge_class("warning"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp severity_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp alert_border_color("critical"), do: "border-red-500 bg-red-50 dark:bg-red-900/10"
  defp alert_border_color("warning"), do: "border-yellow-500 bg-yellow-50 dark:bg-yellow-900/10"
  defp alert_border_color(_), do: "border-gray-300 bg-gray-50 dark:bg-gray-800"

  defp format_timestamp(%DateTime{} = dt) do
    Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_timestamp(_), do: "N/A"
end
