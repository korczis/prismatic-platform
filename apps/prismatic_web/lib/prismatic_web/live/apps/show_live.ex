defmodule PrismaticWeb.Apps.ShowLive do
  @moduledoc """
  Apps Detail LiveView.

  Provides comprehensive interface for managing production cognitive applications including:
  - Application status and health monitoring
  - Real-time performance metrics
  - User activity and engagement tracking
  - Application configuration management
  - Deployment and scaling controls
  - Error monitoring and debugging
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => app_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to app-specific events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "apps:#{app_id}")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "apps:metrics:#{app_id}")

      # Start periodic updates
      :timer.send_interval(5000, self(), :update_app_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "App: #{app_id}")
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
  def handle_info(:update_app_metrics, socket) do
    socket =
      socket
      |> update_app_metrics()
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
          current_path={"/apps/#{@app_id}"}
          page_title={"App: #{@app_id}"}
        /> --%>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title={"📱 App: #{@app_data.name}"}
          subtitle={"#{@app_data.type} • #{@app_data.status |> to_string() |> String.capitalize()}"}
        />
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <.overview_content {assigns} />
        <% end %>
      </div>
    </div>
    """
  end

  # Content Components

  defp overview_content(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- App Metrics -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.app_stat_card
          title="Status"
          value={@app_data.status |> to_string() |> String.capitalize()}
          icon="🟢"
          color="green"
        />
        <.app_stat_card
          title="Active Users"
          value={@metrics.active_users}
          icon="👥"
          color="blue"
        />
        <.app_stat_card
          title="Requests/min"
          value={@metrics.requests_per_minute}
          icon="📈"
          color="purple"
        />
        <.app_stat_card
          title="Response Time"
          value={"#{@metrics.avg_response_time}ms"}
          icon="⚡"
          color="yellow"
        />
      </div>
      
    <!-- Performance Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Performance Overview
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div class="text-center">
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {@performance.cpu_usage}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">CPU Usage</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {@performance.memory_usage}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Memory Usage</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
              {@performance.error_rate}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Error Rate</div>
          </div>
        </div>
      </div>
      
    <!-- Quick Actions -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Quick Actions
        </h3>
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          <.link
            navigate={"/apps/#{@app_id}/settings"}
            class="inline-flex items-center justify-center px-4 py-3 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
          >
            <.icon name="hero-cog-6-tooth" class="w-4 h-4 mr-2" /> Settings
          </.link>
          <.link
            navigate={"/apps/#{@app_id}/telemetry"}
            class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-chart-bar" class="w-4 h-4 mr-2" /> Telemetry
          </.link>
          <button
            phx-click="refresh_data"
            class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
          </button>
          <button class="inline-flex items-center justify-center px-4 py-3 border border-gray-300 dark:border-gray-600 rounded-md shadow-sm text-sm font-medium text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600">
            <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Restart
          </button>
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
    |> load_app_metrics()
    |> load_performance_data()
  end

  defp load_app_data(socket) do
    # Mock app data
    app_data = %{
      id: socket.assigns.app_id,
      name: "OSINT Intelligence Platform",
      description: "Production cognitive application for OSINT analysis",
      type: "cognitive_app",
      version: "v2.1.3",
      status: :running,
      instances: 3,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-86_400 * 7, :second),
      deployment_status: :deployed
    }

    assign(socket, :app_data, app_data)
  end

  defp load_app_metrics(socket) do
    metrics = %{
      active_users: 156,
      requests_per_minute: 2340,
      avg_response_time: 45,
      total_requests: 1_234_567,
      error_count: 23
    }

    assign(socket, :metrics, metrics)
  end

  defp load_performance_data(socket) do
    performance = %{
      cpu_usage: 34,
      memory_usage: 67,
      error_rate: 0.02
    }

    assign(socket, :performance, performance)
  end

  defp update_app_metrics(socket), do: socket
  defp update_performance_data(socket), do: socket

  # Component Functions

  defp app_stat_card(assigns) do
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
