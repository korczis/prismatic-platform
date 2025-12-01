defmodule PrismaticWeb.Apps.TelemetryLive do
  @moduledoc """
  Apps Telemetry LiveView.

  Provides comprehensive telemetry and monitoring interface for applications including:
  - Real-time performance metrics
  - Error tracking and analysis
  - User behavior analytics
  - System resource monitoring
  - Custom metric dashboards
  - Alert configuration and management
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => app_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to telemetry events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "apps:telemetry:#{app_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "apps:metrics:#{app_id}")

      # Start periodic updates
      :timer.send_interval(1000, self(), :update_telemetry_data)
    end

    socket =
      socket
      |> assign(:page_title, "App Telemetry")
      |> assign(:current_page, :apps)
      |> assign(:app_id, app_id)
      |> assign(:active_tab, "overview")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    tab = params["tab"] || "overview"
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_initial_data(socket)}
  end

  @impl true
  def handle_info(:update_telemetry_data, socket) do
    socket =
      socket
      |> update_real_time_metrics()
      |> update_performance_data()

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:apps}
          current_path={"/apps/#{@app_id}/telemetry"}
          page_title="App Telemetry"
        /> --%>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title={"📊 Telemetry: #{@app_data.name}"}
          subtitle="Real-time application monitoring and performance analytics"
        />
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <.telemetry_content {assigns} />
        <% end %>
      </div>
    </div>
    """
  end

  # Content Components

  defp telemetry_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Real-time Metrics -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.telemetry_metric_card
          title="Requests/sec"
          value={@real_time_metrics.requests_per_second}
          icon="📈"
          color="blue"
          trend={@real_time_metrics.requests_trend}
        />
        <.telemetry_metric_card
          title="Response Time"
          value={"#{@real_time_metrics.avg_response_time}ms"}
          icon="⚡"
          color="green"
          trend={@real_time_metrics.response_time_trend}
        />
        <.telemetry_metric_card
          title="Error Rate"
          value={"#{@real_time_metrics.error_rate}%"}
          icon="❌"
          color="red"
          trend={@real_time_metrics.error_rate_trend}
        />
        <.telemetry_metric_card
          title="Active Users"
          value={@real_time_metrics.active_users}
          icon="👥"
          color="purple"
          trend={@real_time_metrics.users_trend}
        />
      </div>
      
    <!-- Performance Charts -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Performance Trends
        </h3>
        <div class="h-64 flex items-center justify-center border-2 border-dashed border-gray-300 dark:border-gray-600 rounded-lg">
          <div class="text-center">
            <svg
              class="mx-auto h-12 w-12 text-gray-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
              />
            </svg>
            <h3 class="mt-2 text-sm font-medium text-gray-900 dark:text-white">
              Performance Charts
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Real-time performance visualization coming soon
            </p>
          </div>
        </div>
      </div>
      
    <!-- System Health -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          System Health
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div class="text-center">
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {@system_health.cpu_usage}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">CPU Usage</div>
            <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2 mt-2">
              <div
                class="bg-blue-500 h-2 rounded-full transition-all duration-300"
                style={"width: #{@system_health.cpu_usage}%"}
              >
              </div>
            </div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {@system_health.memory_usage}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Memory Usage</div>
            <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2 mt-2">
              <div
                class="bg-green-500 h-2 rounded-full transition-all duration-300"
                style={"width: #{@system_health.memory_usage}%"}
              >
              </div>
            </div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
              {@system_health.disk_usage}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Disk Usage</div>
            <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2 mt-2">
              <div
                class="bg-purple-500 h-2 rounded-full transition-all duration-300"
                style={"width: #{@system_health.disk_usage}%"}
              >
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Recent Events -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Recent Telemetry Events
        </h3>
        <div class="space-y-3 max-h-64 overflow-y-auto">
          <%= for event <- @recent_events do %>
            <div class="flex items-center space-x-3 p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <div class="flex-shrink-0">
                <span class={[
                  "inline-flex items-center justify-center h-8 w-8 rounded-full",
                  case event.level do
                    :info -> "bg-blue-100 dark:bg-blue-900"
                    :warning -> "bg-yellow-100 dark:bg-yellow-900"
                    :error -> "bg-red-100 dark:bg-red-900"
                    _ -> "bg-gray-100 dark:bg-gray-900"
                  end
                ]}>
                  <span class={[
                    "text-sm font-medium",
                    case event.level do
                      :info -> "text-blue-600 dark:text-blue-400"
                      :warning -> "text-yellow-600 dark:text-yellow-400"
                      :error -> "text-red-600 dark:text-red-400"
                      _ -> "text-gray-600 dark:text-gray-400"
                    end
                  ]}>
                    T
                  </span>
                </span>
              </div>
              <div class="flex-1 min-w-0">
                <p class="text-sm font-medium text-gray-900 dark:text-white">
                  {event.message}
                </p>
                <p class="text-xs text-gray-500 dark:text-gray-400">
                  {event.metric} • {format_timestamp(event.timestamp)}
                </p>
              </div>
              <div class={[
                "text-xs px-2 py-1 rounded",
                case event.level do
                  :info -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
                  :warning -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
                  :error -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
                  _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                end
              ]}>
                {event.level |> to_string() |> String.upcase()}
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp load_initial_data(socket) do
    socket
    |> assign(:loading, false)
    |> assign(:error, nil)
    |> load_app_data()
    |> load_real_time_metrics()
    |> load_system_health()
    |> load_recent_events()
  end

  defp load_app_data(socket) do
    # Mock app data
    app_data = %{
      id: socket.assigns.app_id,
      name: "OSINT Intelligence Platform",
      version: "v2.1.3",
      status: :running
    }

    assign(socket, :app_data, app_data)
  end

  defp load_real_time_metrics(socket) do
    metrics = %{
      requests_per_second: 45.7,
      avg_response_time: 123,
      error_rate: 0.02,
      active_users: 156,
      requests_trend: :up,
      response_time_trend: :down,
      error_rate_trend: :stable,
      users_trend: :up
    }

    assign(socket, :real_time_metrics, metrics)
  end

  defp load_system_health(socket) do
    health = %{
      cpu_usage: 34,
      memory_usage: 67,
      disk_usage: 23
    }

    assign(socket, :system_health, health)
  end

  defp load_recent_events(socket) do
    events = [
      %{
        message: "High response time detected",
        metric: "response_time",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-30, :second),
        level: :warning
      },
      %{
        message: "User authentication successful",
        metric: "auth",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-60, :second),
        level: :info
      },
      %{
        message: "Database query optimized",
        metric: "database",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-90, :second),
        level: :info
      },
      %{
        message: "Memory usage threshold exceeded",
        metric: "memory",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-120, :second),
        level: :warning
      }
    ]

    assign(socket, :recent_events, events)
  end

  defp update_real_time_metrics(socket) do
    # Simulate real-time metric updates
    current_metrics = socket.assigns.real_time_metrics

    updated_metrics = %{
      current_metrics
      | requests_per_second: current_metrics.requests_per_second + (:rand.uniform() - 0.5) * 10,
        avg_response_time: max(50, current_metrics.avg_response_time + (:rand.uniform() - 0.5) * 20),
        error_rate: max(0, current_metrics.error_rate + (:rand.uniform() - 0.5) * 0.01),
        active_users: max(0, current_metrics.active_users + :rand.uniform(10) - 5)
    }

    assign(socket, :real_time_metrics, updated_metrics)
  end

  defp update_performance_data(socket), do: socket

  defp format_timestamp(datetime) do
    case DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end

  # Component Functions

  defp telemetry_metric_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <span class="text-2xl">{@icon}</span>
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                {@title}
              </dt>
              <dd class={[
                "text-lg font-medium",
                case @color do
                  "green" -> "text-green-600 dark:text-green-400"
                  "blue" -> "text-blue-600 dark:text-blue-400"
                  "purple" -> "text-purple-600 dark:text-purple-400"
                  "yellow" -> "text-yellow-600 dark:text-yellow-400"
                  "red" -> "text-red-600 dark:text-red-400"
                  _ -> "text-gray-900 dark:text-white"
                end
              ]}>
                {@value}
              </dd>
              <dd class="text-xs text-gray-500 dark:text-gray-400">
                <%= case @trend do %>
                  <% :up -> %>
                    ↗️ Trending up
                  <% :down -> %>
                    ↘️ Trending down
                  <% :stable -> %>
                    ➡️ Stable
                  <% _ -> %>
                    ➡️ No trend
                <% end %>
              </dd>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Loading Spinner
  defp loading_spinner(assigns) do
    ~H"""
    <div class="flex justify-center items-center h-64">
      <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
    </div>
    """
  end
end
