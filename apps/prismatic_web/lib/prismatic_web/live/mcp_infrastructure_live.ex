defmodule PrismaticWeb.McpInfrastructureLive do
  @moduledoc """
  LiveView dashboard for real-time MCP infrastructure monitoring.

  Displays comprehensive status of:
  - Auto-Boot Orchestrator phase and progress
  - All 25+ MCP servers with health status
  - Daemon subsystem health
  - System resource utilization
  - Recovery recommendations
  - Real-time health metrics

  ## Features

  - **Real-time Updates**: Auto-refreshes every 5 seconds
  - **Interactive Controls**: Start/stop/restart servers directly from UI
  - **Health Visualization**: Color-coded status indicators and charts
  - **Recovery Actions**: One-click recovery for failed servers
  - **Detailed Drill-down**: Click any server for detailed information
  - **Export Capabilities**: Download status reports and logs

  ## URL Structure

      /mcp/infrastructure              # Main dashboard
      /mcp/infrastructure/server/:name  # Individual server detail

  ## Real-time Events

  Subscribes to Phoenix PubSub topics for live updates:
  - `mcp:orchestrator` - Orchestrator phase changes
  - `mcp:servers` - Server status changes
  - `mcp:health` - Health check results
  """

  use PrismaticWeb, :live_view
  require Logger

  alias Prismatic.MCP.{AutoBootOrchestrator, HealthAggregator, ServerManager}

  @refresh_interval 5_000  # 5 seconds
  @health_check_interval 30_000  # 30 seconds

  # =============================================================================
  # LiveView Callbacks
  # =============================================================================

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to real-time updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:orchestrator")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:servers")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:health")

      # Schedule periodic updates
      Process.send_after(self(), :refresh_status, @refresh_interval)
      Process.send_after(self(), :health_check, @health_check_interval)
    end

    # Load initial data
    socket = socket
    |> assign(:page_title, "MCP Infrastructure")
    |> assign(:loading, true)
    |> assign(:error, nil)
    |> assign(:selected_server, nil)
    |> assign(:show_recovery_modal, false)
    |> load_initial_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"server" => server_name}, _url, socket) do
    socket = assign(socket, :selected_server, server_name)
    {:noreply, socket}
  end

  def handle_params(_params, _url, socket) do
    socket = assign(socket, :selected_server, nil)
    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    socket = load_infrastructure_data(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_event("start_orchestrator", _params, socket) do
    socket = case AutoBootOrchestrator.start_all_servers() do
      :ok ->
        put_flash(socket, :info, "Orchestrator startup initiated")
      {:error, reason} ->
        put_flash(socket, :error, "Failed to start orchestrator: #{inspect(reason)}")
    end

    {:noreply, socket}
  end

  @impl true
  def handle_event("stop_orchestrator", _params, socket) do
    socket = case AutoBootOrchestrator.stop_all_servers() do
      :ok ->
        put_flash(socket, :info, "Orchestrator shutdown initiated")
      {:error, reason} ->
        put_flash(socket, :error, "Failed to stop orchestrator: #{inspect(reason)}")
    end

    {:noreply, socket}
  end

  @impl true
  def handle_event("restart_server", %{"server" => server_name}, socket) do
    socket = case ServerManager.restart_server(server_name) do
      :ok ->
        put_flash(socket, :info, "Server #{server_name} restart initiated")
      {:error, reason} ->
        put_flash(socket, :error, "Failed to restart #{server_name}: #{inspect(reason)}")
    end

    {:noreply, socket}
  end

  @impl true
  def handle_event("recover_all", _params, socket) do
    socket = case AutoBootOrchestrator.recover_failed_servers() do
      :ok ->
        put_flash(socket, :info, "Recovery process initiated for all failed servers")
      {:error, reason} ->
        put_flash(socket, :error, "Failed to initiate recovery: #{inspect(reason)}")
    end

    {:noreply, socket}
  end

  @impl true
  def handle_event("show_recovery_modal", _params, socket) do
    {:noreply, assign(socket, :show_recovery_modal, true)}
  end

  @impl true
  def handle_event("hide_recovery_modal", _params, socket) do
    {:noreply, assign(socket, :show_recovery_modal, false)}
  end

  @impl true
  def handle_event("select_server", %{"server" => server_name}, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp/infrastructure/server/#{server_name}")}
  end

  @impl true
  def handle_event("deselect_server", _params, socket) do
    {:noreply, push_patch(socket, to: ~p"/mcp/infrastructure")}
  end

  @impl true
  def handle_info(:refresh_status, socket) do
    socket = load_infrastructure_data(socket)

    # Schedule next refresh
    Process.send_after(self(), :refresh_status, @refresh_interval)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:health_check, socket) do
    # Trigger a health check and update data
    spawn(fn ->
      case HealthAggregator.force_health_check() do
        {:ok, _health} ->
          Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:health", {:health_updated})
        {:error, reason} ->
          Logger.warning("Health check failed: #{inspect(reason)}")
      end
    end)

    # Schedule next health check
    Process.send_after(self(), :health_check, @health_check_interval)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:health_updated}, socket) do
    socket = load_health_data(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:orchestrator_status_changed, status}, socket) do
    socket = assign(socket, :orchestrator_status, status)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:server_status_changed, server_name, status}, socket) do
    servers = Map.get(socket.assigns, :servers, %{})
    updated_servers = Map.put(servers, server_name, status)
    socket = assign(socket, :servers, updated_servers)
    {:noreply, socket}
  end

  # =============================================================================
  # Template
  # =============================================================================

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50">
      <!-- Header -->
      <div class="bg-white shadow-sm border-b border-gray-200">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center py-4">
            <div class="flex items-center space-x-4">
              <h1 class="text-2xl font-bold text-gray-900">MCP Infrastructure</h1>
              <.orchestrator_status_badge status={@orchestrator_status} />
            </div>

            <div class="flex items-center space-x-3">
              <button
                type="button"
                phx-click="refresh"
                class="inline-flex items-center px-3 py-2 border border-gray-300 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <.icon name="hero-arrow-path" class="h-4 w-4 mr-2" />
                Refresh
              </button>

              <button
                type="button"
                phx-click="show_recovery_modal"
                class="inline-flex items-center px-3 py-2 border border-transparent text-sm leading-4 font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <.icon name="hero-wrench-screwdriver" class="h-4 w-4 mr-2" />
                Recovery Actions
              </button>
            </div>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <!-- Error Message -->
        <.error_banner :if={@error} message={@error} />

        <!-- Loading State -->
        <div :if={@loading} class="text-center py-12">
          <div class="inline-block animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600"></div>
          <p class="mt-2 text-sm text-gray-600">Loading MCP infrastructure status...</p>
        </div>

        <!-- Main Dashboard -->
        <div :if={!@loading and !@error} class="space-y-6">
          <!-- Overview Cards -->
          <.overview_cards
            orchestrator={@orchestrator_status}
            health={@health_overview}
            servers={@servers}
          />

          <!-- Server Detail Modal -->
          <.server_detail_modal
            :if={@selected_server}
            server_name={@selected_server}
            server_data={Map.get(@servers, @selected_server, %{})}
          />

          <!-- Recovery Modal -->
          <.recovery_modal
            :if={@show_recovery_modal}
            recommendations={Map.get(@health_overview, :recommendations, [])}
          />

          <!-- Servers Grid -->
          <.servers_grid servers={@servers} health={@health_overview} />

          <!-- Health Chart -->
          <.health_chart health={@health_overview} />

          <!-- System Resources -->
          <.system_resources_panel system={Map.get(@health_overview, :system, %{})} />
        </div>
      </div>
    </div>
    """
  end

  # =============================================================================
  # Components
  # =============================================================================

  defp orchestrator_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      orchestrator_badge_class(@status)
    ]}>
      <%= format_orchestrator_status(@status) %>
    </span>
    """
  end

  defp overview_cards(assigns) do
    ~H"""
    <div class="grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-4">
      <!-- Orchestrator Status -->
      <div class="bg-white overflow-hidden shadow rounded-lg">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <.icon name="hero-cog-6-tooth" class="h-8 w-8 text-blue-600" />
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 truncate">Orchestrator</dt>
                <dd class="text-lg font-medium text-gray-900">
                  <%= format_orchestrator_status(@orchestrator) %>
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>

      <!-- Health Score -->
      <div class="bg-white overflow-hidden shadow rounded-lg">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <.icon name="hero-heart" class="h-8 w-8 text-green-600" />
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 truncate">Health Score</dt>
                <dd class="text-lg font-medium text-gray-900">
                  <%= Map.get(@health, :overall, %{}) |> Map.get(:score, 0) %>/100
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>

      <!-- Active Servers -->
      <div class="bg-white overflow-hidden shadow rounded-lg">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <.icon name="hero-server" class="h-8 w-8 text-purple-600" />
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 truncate">Active Servers</dt>
                <dd class="text-lg font-medium text-gray-900">
                  <%= count_active_servers(@servers) %> / <%= map_size(@servers) %>
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>

      <!-- Failed Servers -->
      <div class="bg-white overflow-hidden shadow rounded-lg">
        <div class="p-5">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <.icon name="hero-exclamation-triangle" class="h-8 w-8 text-red-600" />
            </div>
            <div class="ml-5 w-0 flex-1">
              <dl>
                <dt class="text-sm font-medium text-gray-500 truncate">Failed Servers</dt>
                <dd class="text-lg font-medium text-gray-900">
                  <%= count_failed_servers(@servers) %>
                </dd>
              </dl>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp servers_grid(assigns) do
    ~H"""
    <div class="bg-white shadow overflow-hidden sm:rounded-md">
      <div class="px-4 py-5 sm:px-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900">MCP Servers</h3>
        <p class="mt-1 max-w-2xl text-sm text-gray-500">
          Real-time status of all configured MCP servers
        </p>
      </div>
      <ul class="divide-y divide-gray-200">
        <%= for {name, server} <- @servers do %>
          <li>
            <div class="px-4 py-4 flex items-center justify-between hover:bg-gray-50">
              <div class="flex items-center">
                <.server_status_indicator status={Map.get(server, :status, :unknown)} />
                <div class="ml-4">
                  <button
                    type="button"
                    phx-click="select_server"
                    phx-value-server={name}
                    class="text-sm font-medium text-blue-600 hover:text-blue-500"
                  >
                    <%= name %>
                  </button>
                  <p class="text-sm text-gray-500">
                    <%= format_server_type(Map.get(server, :type, :unknown)) %>
                    • Priority: <%= Map.get(server, :priority, "N/A") %>
                  </p>
                </div>
              </div>

              <div class="flex items-center space-x-3">
                <span class="text-xs text-gray-500">
                  <%= format_uptime(Map.get(server, :uptime_seconds, 0)) %>
                </span>

                <button
                  :if={Map.get(server, :status) in [:failed, :stopped]}
                  type="button"
                  phx-click="restart_server"
                  phx-value-server={name}
                  class="inline-flex items-center px-2.5 py-1.5 border border-transparent text-xs font-medium rounded text-white bg-blue-600 hover:bg-blue-700"
                >
                  Restart
                </button>
              </div>
            </div>
          </li>
        <% end %>
      </ul>
    </div>
    """
  end

  defp server_detail_modal(assigns) do
    ~H"""
    <div class="fixed inset-0 bg-gray-600 bg-opacity-50 overflow-y-auto h-full w-full z-50">
      <div class="relative top-20 mx-auto p-5 border w-96 shadow-lg rounded-md bg-white">
        <div class="flex justify-between items-center mb-4">
          <h3 class="text-lg font-medium text-gray-900">Server Details: <%= @server_name %></h3>
          <button
            type="button"
            phx-click="deselect_server"
            class="text-gray-400 hover:text-gray-600"
          >
            <.icon name="hero-x-mark" class="h-6 w-6" />
          </button>
        </div>

        <div class="space-y-4">
          <div>
            <label class="block text-sm font-medium text-gray-700">Status</label>
            <div class="mt-1 flex items-center">
              <.server_status_indicator status={Map.get(@server_data, :status, :unknown)} />
              <span class="ml-2 text-sm text-gray-900">
                <%= format_server_status(Map.get(@server_data, :status, :unknown)) %>
              </span>
            </div>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700">Type</label>
            <p class="mt-1 text-sm text-gray-900">
              <%= format_server_type(Map.get(@server_data, :type, :unknown)) %>
            </p>
          </div>

          <div>
            <label class="block text-sm font-medium text-gray-700">Uptime</label>
            <p class="mt-1 text-sm text-gray-900">
              <%= format_uptime(Map.get(@server_data, :uptime_seconds, 0)) %>
            </p>
          </div>

          <div :if={Map.get(@server_data, :last_health_check)}>
            <label class="block text-sm font-medium text-gray-700">Last Health Check</label>
            <p class="mt-1 text-sm text-gray-900">
              <%= format_datetime(Map.get(@server_data, :last_health_check)) %>
            </p>
          </div>
        </div>

        <div class="mt-6 flex space-x-3">
          <button
            type="button"
            phx-click="restart_server"
            phx-value-server={@server_name}
            class="inline-flex justify-center py-2 px-4 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700"
          >
            Restart Server
          </button>
          <button
            type="button"
            phx-click="deselect_server"
            class="inline-flex justify-center py-2 px-4 border border-gray-300 shadow-sm text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50"
          >
            Close
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp recovery_modal(assigns) do
    ~H"""
    <div class="fixed inset-0 bg-gray-600 bg-opacity-50 overflow-y-auto h-full w-full z-50">
      <div class="relative top-10 mx-auto p-5 border max-w-2xl shadow-lg rounded-md bg-white">
        <div class="flex justify-between items-center mb-4">
          <h3 class="text-lg font-medium text-gray-900">Recovery Actions</h3>
          <button
            type="button"
            phx-click="hide_recovery_modal"
            class="text-gray-400 hover:text-gray-600"
          >
            <.icon name="hero-x-mark" class="h-6 w-6" />
          </button>
        </div>

        <div class="mb-6">
          <h4 class="text-md font-medium text-gray-900 mb-2">Quick Actions</h4>
          <div class="space-y-2">
            <button
              type="button"
              phx-click="recover_all"
              class="w-full inline-flex justify-center py-2 px-4 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700"
            >
              Recover All Failed Servers
            </button>
            <button
              type="button"
              phx-click="start_orchestrator"
              class="w-full inline-flex justify-center py-2 px-4 border border-transparent shadow-sm text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700"
            >
              Start Orchestrator
            </button>
          </div>
        </div>

        <div :if={length(@recommendations) > 0}>
          <h4 class="text-md font-medium text-gray-900 mb-2">Recommendations</h4>
          <div class="space-y-3">
            <%= for rec <- @recommendations do %>
              <div class="border rounded-md p-3">
                <div class="flex items-center justify-between">
                  <span class={[
                    "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                    priority_badge_class(Map.get(rec, :priority, :medium))
                  ]}>
                    <%= String.upcase(to_string(Map.get(rec, :priority, :medium))) %>
                  </span>
                </div>
                <p class="mt-2 text-sm text-gray-700"><%= Map.get(rec, :description, "") %></p>
              </div>
            <% end %>
          </div>
        </div>

        <div class="mt-6 flex justify-end">
          <button
            type="button"
            phx-click="hide_recovery_modal"
            class="inline-flex justify-center py-2 px-4 border border-gray-300 shadow-sm text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50"
          >
            Close
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp health_chart(assigns) do
    ~H"""
    <div class="bg-white shadow overflow-hidden sm:rounded-lg">
      <div class="px-4 py-5 sm:px-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900">Health Overview</h3>
        <p class="mt-1 max-w-2xl text-sm text-gray-500">
          Overall infrastructure health status
        </p>
      </div>
      <div class="px-4 py-5">
        <dl class="grid grid-cols-1 gap-x-4 gap-y-6 sm:grid-cols-2">
          <div>
            <dt class="text-sm font-medium text-gray-500">Overall Level</dt>
            <dd class="mt-1 text-sm text-gray-900">
              <span class={[
                "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                health_level_class(Map.get(@health, :overall, %{}) |> Map.get(:level, :unknown))
              ]}>
                <%= format_health_level(Map.get(@health, :overall, %{}) |> Map.get(:level, :unknown)) %>
              </span>
            </dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500">Health Score</dt>
            <dd class="mt-1 text-sm text-gray-900">
              <%= Map.get(@health, :overall, %{}) |> Map.get(:score, 0) %> / 100
            </dd>
          </div>
        </dl>
      </div>
    </div>
    """
  end

  defp system_resources_panel(assigns) do
    ~H"""
    <div class="bg-white shadow overflow-hidden sm:rounded-lg">
      <div class="px-4 py-5 sm:px-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900">System Resources</h3>
      </div>
      <div class="px-4 py-5">
        <dl class="grid grid-cols-1 gap-x-4 gap-y-6 sm:grid-cols-3">
          <div>
            <dt class="text-sm font-medium text-gray-500">CPU Usage</dt>
            <dd class="mt-1 text-sm text-gray-900">
              <%= Map.get(@system, :cpu_usage, 0) %>%
            </dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500">Memory Usage</dt>
            <dd class="mt-1 text-sm text-gray-900">
              <%= Map.get(@system, :memory_usage, 0) %>MB
            </dd>
          </div>
          <div>
            <dt class="text-sm font-medium text-gray-500">Network Status</dt>
            <dd class="mt-1 text-sm text-gray-900">
              <%= format_network_status(Map.get(@system, :network_status, :unknown)) %>
            </dd>
          </div>
        </dl>
      </div>
    </div>
    """
  end

  defp server_status_indicator(assigns) do
    ~H"""
    <div class={[
      "flex-shrink-0 w-2.5 h-2.5 rounded-full",
      status_indicator_class(@status)
    ]}>
    </div>
    """
  end

  defp error_banner(assigns) do
    ~H"""
    <div class="rounded-md bg-red-50 p-4 mb-6">
      <div class="flex">
        <div class="flex-shrink-0">
          <.icon name="hero-x-circle" class="h-5 w-5 text-red-400" />
        </div>
        <div class="ml-3">
          <h3 class="text-sm font-medium text-red-800">Error</h3>
          <div class="mt-2 text-sm text-red-700">
            <p><%= @message %></p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # =============================================================================
  # Helper Functions
  # =============================================================================

  defp load_initial_data(socket) do
    socket = load_infrastructure_data(socket)
    assign(socket, :loading, false)
  end

  defp load_infrastructure_data(socket) do
    try do
      orchestrator_status = get_orchestrator_status()
      servers = get_servers_data()
      health_overview = get_health_overview()

      socket
      |> assign(:orchestrator_status, orchestrator_status)
      |> assign(:servers, servers)
      |> assign(:health_overview, health_overview)
      |> assign(:error, nil)
    rescue
      error ->
        Logger.error("Failed to load infrastructure data: #{inspect(error)}")
        assign(socket, :error, "Failed to load data: #{Exception.message(error)}")
    end
  end

  defp load_health_data(socket) do
    try do
      health_overview = get_health_overview()
      assign(socket, :health_overview, health_overview)
    rescue
      error ->
        Logger.warning("Failed to load health data: #{inspect(error)}")
        socket
    end
  end

  defp get_orchestrator_status do
    case AutoBootOrchestrator.get_status() do
      %{} = status -> status
      {:error, _} -> %{phase: :unknown, errors: ["Orchestrator not available"]}
    end
  rescue
    _ -> %{phase: :unknown, errors: ["Orchestrator not available"]}
  end

  defp get_servers_data do
    case ServerManager.list_servers() do
      servers when is_list(servers) ->
        servers
        |> Enum.map(fn server ->
          {server.name, server}
        end)
        |> Map.new()

      _ ->
        %{}
    end
  rescue
    _ -> %{}
  end

  defp get_health_overview do
    case HealthAggregator.get_health_overview() do
      {:ok, health} -> health
      {:error, _} -> %{overall: %{level: :unknown, score: 0}}
    end
  rescue
    _ -> %{overall: %{level: :unknown, score: 0}}
  end

  # Formatting and styling helper functions
  defp orchestrator_badge_class(%{phase: :ready}), do: "bg-green-100 text-green-800"
  defp orchestrator_badge_class(%{phase: :error}), do: "bg-red-100 text-red-800"
  defp orchestrator_badge_class(_), do: "bg-yellow-100 text-yellow-800"

  defp status_indicator_class(:running), do: "bg-green-400"
  defp status_indicator_class(:failed), do: "bg-red-400"
  defp status_indicator_class(:starting), do: "bg-yellow-400"
  defp status_indicator_class(:stopping), do: "bg-yellow-400"
  defp status_indicator_class(_), do: "bg-gray-400"

  defp health_level_class(:healthy), do: "bg-green-100 text-green-800"
  defp health_level_class(:warning), do: "bg-yellow-100 text-yellow-800"
  defp health_level_class(:degraded), do: "bg-orange-100 text-orange-800"
  defp health_level_class(:critical), do: "bg-red-100 text-red-800"
  defp health_level_class(_), do: "bg-gray-100 text-gray-800"

  defp priority_badge_class(:critical), do: "bg-red-100 text-red-800"
  defp priority_badge_class(:high), do: "bg-orange-100 text-orange-800"
  defp priority_badge_class(:medium), do: "bg-yellow-100 text-yellow-800"
  defp priority_badge_class(_), do: "bg-gray-100 text-gray-800"

  defp format_orchestrator_status(%{phase: phase}), do: String.upcase(to_string(phase))
  defp format_orchestrator_status(_), do: "UNKNOWN"

  defp format_server_status(status), do: String.upcase(to_string(status))
  defp format_server_type(type), do: String.upcase(to_string(type))
  defp format_health_level(level), do: String.upcase(to_string(level))
  defp format_network_status(status), do: String.upcase(to_string(status))

  defp format_uptime(0), do: "Not started"
  defp format_uptime(seconds) when seconds < 60, do: "#{seconds}s"
  defp format_uptime(seconds) when seconds < 3600 do
    minutes = div(seconds, 60)
    secs = rem(seconds, 60)
    "#{minutes}m #{secs}s"
  end
  defp format_uptime(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    "#{hours}h #{minutes}m"
  end

  defp format_datetime(nil), do: "Never"
  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S")
  end

  defp count_active_servers(servers) do
    Enum.count(servers, fn {_, server} ->
      Map.get(server, :status) == :running
    end)
  end

  defp count_failed_servers(servers) do
    Enum.count(servers, fn {_, server} ->
      Map.get(server, :status) in [:failed, :stopped]
    end)
  end
end