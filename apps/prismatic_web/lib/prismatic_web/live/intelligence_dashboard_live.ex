defmodule PrismaticWeb.IntelligenceDashboardLive do
  @moduledoc """
  Real-time Intelligence Dashboard with Flowbite UI integration.

  Displays live intelligence frames from the RealtimeIntelligenceGenerator:
  - System Health Intelligence (health percentages, application counts)
  - Application Registry Intelligence (total registered, by category)
  - Telemetry Intelligence (throughput metrics, system load)
  - Blackboard Intelligence (frame counts, activity summaries)
  - MCP Intelligence (server status, uptime, operational state)
  - Agent Intelligence (registered agents, active sessions, coordination status)

  Updates every 3 seconds via Phoenix PubSub subscriptions.
  """

  use PrismaticWeb, :live_view

  # Automatically set social meta tags
  on_mount PrismaticWeb.SocialMetaHook

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to all intelligence channels
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:frames")

      # Initial data fetch
      Process.send_after(self(), :fetch_initial_data, 100)
    end

    {:ok,
     socket
     |> assign(:page_title, "Real-time Intelligence Dashboard")
     |> assign(:current_page, :intelligence)
     |> assign(:system_health, %{
       total_applications: 0,
       healthy: 0,
       degraded: 0,
       unhealthy: 0,
       health_percentage: 100.0
     })
     |> assign(:application_registry, %{
       total_registered: 0,
       applications: []
     })
     |> assign(:telemetry_metrics, %{
       throughput_per_second: 0.0,
       measurement_window: "last_60_seconds",
       system_load: 0
     })
     |> assign(:blackboard_activity, %{
       total_frames: 0,
       frame_types: %{},
       knowledge_sources: 0,
       activation_counts: %{}
     })
     |> assign(:mcp_status, %{
       server_running: false,
       pid: nil,
       uptime_seconds: 0
     })
     |> assign(:agent_coordination, %{
       registered_agents: 0,
       active_sessions: 0,
       coordination_status: "initializing"
     })
     |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
     |> assign(:recent_events, [])}
  end

  @impl true
  def handle_info(:fetch_initial_data, socket) do
    # Fetch initial state from various sources
    socket =
      socket
      |> fetch_system_health()
      |> fetch_application_registry()
      |> fetch_blackboard_stats()

    {:noreply, socket}
  end

  # System Health Intelligence
  @impl true
  def handle_info({:pubsub_event, "system.health", data}, socket) do
    socket =
      socket
      |> assign(:system_health, data)
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> add_event("System Health", "Health check completed: #{data.health_percentage}%")

    {:noreply, socket}
  end

  # Application Registry Intelligence
  @impl true
  def handle_info({:pubsub_event, "applications.status", data}, socket) do
    socket =
      socket
      |> assign(:application_registry, data)
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> add_event("Application Registry", "#{data.total_registered} applications registered")

    {:noreply, socket}
  end

  # System Alerts
  @impl true
  def handle_info({:pubsub_event, "system.alert", alert}, socket) do
    socket =
      socket
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> add_event(
        "System Alert",
        "#{alert.application} changed from #{alert.old_status} to #{alert.new_status}",
        alert.severity
      )

    {:noreply, socket}
  end

  # Agent Progress
  @impl true
  def handle_info({:agent_progress, data}, socket) do
    socket =
      socket
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> add_event("Agent Progress", "#{data.agent_name}: #{data.current_step}")

    {:noreply, socket}
  end

  # Coordination Messages
  @impl true
  def handle_info({:coordination_message, message}, socket) do
    socket =
      socket
      |> update(:agent_coordination, fn coord ->
        Map.put(coord, :coordination_status, "operational")
      end)
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> add_event("Coordination", "#{message.from} → #{message.to}: #{message.message}")

    {:noreply, socket}
  end

  # Blackboard Frame Created
  @impl true
  def handle_info({:frame_created, frame}, socket) do
    socket =
      socket
      |> update(:blackboard_activity, fn activity ->
        %{
          activity
          | total_frames: activity.total_frames + 1,
            frame_types: Map.update(activity.frame_types, frame.type, 1, &(&1 + 1))
        }
      end)
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> add_event("Blackboard", "New #{frame.type} frame created")

    {:noreply, socket}
  end

  # Refresh Event
  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> fetch_system_health()
      |> fetch_application_registry()
      |> fetch_blackboard_stats()
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> put_flash(:info, "Dashboard refreshed successfully")

    {:noreply, socket}
  end

  # Private Functions

  defp fetch_system_health(socket) do
    case Prismatic.HealthMonitor.get_health_status() do
      {:ok, statuses} ->
        total = statuses.total
        healthy = statuses.healthy
        degraded = statuses.degraded
        unhealthy = statuses.unhealthy + statuses.unknown

        health_data = %{
          total_applications: total,
          healthy: healthy,
          degraded: degraded,
          unhealthy: unhealthy,
          health_percentage: if(total > 0, do: Float.round(healthy / total * 100, 1), else: 100.0)
        }

        assign(socket, :system_health, health_data)

      {:error, _reason} ->
        socket
    end
  rescue
    _ -> socket
  end

  defp fetch_application_registry(socket) do
    # list_applications always returns {:ok, applications}
    {:ok, applications} = Prismatic.ApplicationRegistry.list_applications()

    app_data = %{
      total_registered: length(applications),
      applications: applications |> Enum.take(5) |> Enum.map(fn {name, _module} -> name end)
    }

    assign(socket, :application_registry, app_data)
  rescue
    _ -> socket
  end

  defp fetch_blackboard_stats(socket) do
    stats = Prismatic.Blackboard.get_stats()

    activity_data = %{
      total_frames: stats.total_frames,
      frame_types: stats.frame_types,
      knowledge_sources: stats.knowledge_sources_count,
      activation_counts: stats.activation_counts
    }

    assign(socket, :blackboard_activity, activity_data)
  rescue
    _ -> socket
  end

  defp add_event(socket, category, message, severity \\ :normal) do
    event = %{
      id: :erlang.unique_integer([:positive]),
      category: category,
      message: message,
      severity: severity,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    recent_events = Enum.take([event | socket.assigns.recent_events], 20)
    assign(socket, :recent_events, recent_events)
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Page Header -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="px-6 py-8">
          <div class="flex items-center justify-between mb-4">
            <div class="flex items-center space-x-4">
              <div class="p-3 bg-indigo-100 dark:bg-indigo-900 rounded-lg">
                <.icon name="hero-chart-bar" class="w-8 h-8 text-indigo-600 dark:text-indigo-400" />
              </div>
              <div>
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                  Real-time Intelligence Dashboard
                </h1>
                <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                  Live system intelligence broadcasting every 3 seconds
                </p>
              </div>
            </div>

            <button
              phx-click="refresh"
              class="inline-flex items-center px-4 py-2 bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-medium rounded-lg shadow-sm transition-colors duration-200 focus:ring-4 focus:ring-indigo-300 dark:focus:ring-indigo-800"
            >
              <.icon name="hero-arrow-path" class="w-5 h-5 mr-2" /> Refresh
            </button>
          </div>
          
    <!-- Last Update Indicator -->
          <div class="flex items-center space-x-2 text-sm text-gray-500 dark:text-gray-400">
            <div class="flex items-center space-x-2">
              <span class="relative flex h-3 w-3">
                <span class="animate-ping absolute inline-flex h-full w-full rounded-full bg-emerald-400 opacity-75"></span>
                <span class="relative inline-flex rounded-full h-3 w-3 bg-emerald-500"></span>
              </span>
              <span>Live</span>
            </div>
            <span class="text-gray-300 dark:text-gray-600">•</span>
            <span>
              Last update: {Calendar.strftime(@last_update, "%H:%M:%S")}
            </span>
          </div>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="px-6 py-8">
        <!-- Top Row: System Health & Application Registry -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
          <!-- System Health Card -->
          <.system_health_card health={@system_health} />
          
    <!-- Application Registry Card -->
          <.application_registry_card registry={@application_registry} />
        </div>
        
    <!-- Middle Row: Telemetry & Blackboard -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
          <!-- Telemetry Metrics Card -->
          <.telemetry_metrics_card metrics={@telemetry_metrics} />
          
    <!-- Blackboard Activity Card -->
          <.blackboard_activity_card activity={@blackboard_activity} />
        </div>
        
    <!-- Bottom Row: MCP & Agent Coordination -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
          <!-- MCP Status Card -->
          <.mcp_status_card status={@mcp_status} />
          
    <!-- Agent Coordination Card -->
          <.agent_coordination_card coordination={@agent_coordination} />
        </div>
        
    <!-- Recent Events -->
        <.recent_events_card events={@recent_events} />
      </div>
    </div>
    """
  end

  # Component: System Health Card
  defp system_health_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6 transition-all duration-300 hover:shadow-xl">
      <div class="flex items-center justify-between mb-6">
        <div class="flex items-center space-x-3">
          <div class="p-2 bg-emerald-100 dark:bg-emerald-900 rounded-lg">
            <.icon name="hero-heart" class="w-6 h-6 text-emerald-600 dark:text-emerald-400" />
          </div>
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">System Health</h2>
        </div>
        <div class="px-3 py-1 bg-emerald-100 dark:bg-emerald-900 text-emerald-800 dark:text-emerald-200 text-sm font-medium rounded-full">
          {@health.health_percentage}%
        </div>
      </div>

      <div class="space-y-4">
        <!-- Health Percentage Progress -->
        <div>
          <div class="flex items-center justify-between mb-2">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Overall Health</span>
            <span class="text-sm text-gray-500 dark:text-gray-400">
              {@health.healthy}/{@health.total_applications} healthy
            </span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3">
            <div
              class="bg-emerald-500 h-3 rounded-full transition-all duration-500"
              style={"width: #{@health.health_percentage}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Health Breakdown -->
        <div class="grid grid-cols-3 gap-4">
          <div class="text-center p-4 bg-emerald-50 dark:bg-emerald-900/20 rounded-lg">
            <div class="text-2xl font-bold text-emerald-600 dark:text-emerald-400">
              {@health.healthy}
            </div>
            <div class="text-xs text-gray-600 dark:text-gray-400 mt-1">Healthy</div>
          </div>
          <div class="text-center p-4 bg-amber-50 dark:bg-amber-900/20 rounded-lg">
            <div class="text-2xl font-bold text-amber-600 dark:text-amber-400">
              {@health.degraded}
            </div>
            <div class="text-xs text-gray-600 dark:text-gray-400 mt-1">Degraded</div>
          </div>
          <div class="text-center p-4 bg-red-50 dark:bg-red-900/20 rounded-lg">
            <div class="text-2xl font-bold text-red-600 dark:text-red-400">
              {@health.unhealthy}
            </div>
            <div class="text-xs text-gray-600 dark:text-gray-400 mt-1">Unhealthy</div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Component: Application Registry Card
  defp application_registry_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6 transition-all duration-300 hover:shadow-xl">
      <div class="flex items-center justify-between mb-6">
        <div class="flex items-center space-x-3">
          <div class="p-2 bg-indigo-100 dark:bg-indigo-900 rounded-lg">
            <.icon name="hero-squares-2x2" class="w-6 h-6 text-indigo-600 dark:text-indigo-400" />
          </div>
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Application Registry</h2>
        </div>
        <div class="px-3 py-1 bg-indigo-100 dark:bg-indigo-900 text-indigo-800 dark:text-indigo-200 text-sm font-medium rounded-full">
          {@registry.total_registered}
        </div>
      </div>

      <div class="space-y-4">
        <!-- Total Registered -->
        <div class="text-center p-6 bg-gradient-to-br from-indigo-50 to-indigo-100 dark:from-indigo-900/20 dark:to-indigo-800/20 rounded-lg">
          <div class="text-4xl font-bold text-indigo-600 dark:text-indigo-400">
            {@registry.total_registered}
          </div>
          <div class="text-sm text-gray-600 dark:text-gray-400 mt-2">
            Total Applications Registered
          </div>
        </div>
        
    <!-- Recent Applications -->
        <%= if length(@registry.applications) > 0 do %>
          <div>
            <h3 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              Recent Applications
            </h3>
            <div class="space-y-2">
              <%= for app <- @registry.applications do %>
                <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
                  <span class="text-sm text-gray-700 dark:text-gray-300 font-mono">
                    {app}
                  </span>
                  <span class="px-2 py-1 bg-emerald-100 dark:bg-emerald-900 text-emerald-800 dark:text-emerald-200 text-xs rounded-full">
                    Active
                  </span>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Component: Telemetry Metrics Card
  defp telemetry_metrics_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6 transition-all duration-300 hover:shadow-xl">
      <div class="flex items-center justify-between mb-6">
        <div class="flex items-center space-x-3">
          <div class="p-2 bg-purple-100 dark:bg-purple-900 rounded-lg">
            <.icon name="hero-chart-bar-square" class="w-6 h-6 text-purple-600 dark:text-purple-400" />
          </div>
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Telemetry Metrics</h2>
        </div>
      </div>

      <div class="space-y-6">
        <!-- Throughput -->
        <div class="text-center p-6 bg-gradient-to-br from-purple-50 to-purple-100 dark:from-purple-900/20 dark:to-purple-800/20 rounded-lg">
          <div class="text-4xl font-bold text-purple-600 dark:text-purple-400">
            {@metrics.throughput_per_second}
          </div>
          <div class="text-sm text-gray-600 dark:text-gray-400 mt-2">Events per Second</div>
          <div class="text-xs text-gray-500 dark:text-gray-500 mt-1">
            {@metrics.measurement_window}
          </div>
        </div>
        
    <!-- System Load -->
        <div>
          <div class="flex items-center justify-between mb-2">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">System Load</span>
            <span class="text-sm text-gray-500 dark:text-gray-400">{@metrics.system_load}%</span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-3">
            <div
              class={"#{load_color_class(@metrics.system_load)} h-3 rounded-full transition-all duration-500"}
              style={"width: #{@metrics.system_load}%"}
            >
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Component: Blackboard Activity Card
  defp blackboard_activity_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6 transition-all duration-300 hover:shadow-xl">
      <div class="flex items-center justify-between mb-6">
        <div class="flex items-center space-x-3">
          <div class="p-2 bg-blue-100 dark:bg-blue-900 rounded-lg">
            <.icon
              name="hero-clipboard-document-list"
              class="w-6 h-6 text-blue-600 dark:text-blue-400"
            />
          </div>
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Blackboard Activity</h2>
        </div>
        <div class="px-3 py-1 bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 text-sm font-medium rounded-full">
          {@activity.total_frames}
        </div>
      </div>

      <div class="space-y-4">
        <!-- Total Frames -->
        <div class="text-center p-6 bg-gradient-to-br from-blue-50 to-blue-100 dark:from-blue-900/20 dark:to-blue-800/20 rounded-lg">
          <div class="text-4xl font-bold text-blue-600 dark:text-blue-400">
            {@activity.total_frames}
          </div>
          <div class="text-sm text-gray-600 dark:text-gray-400 mt-2">Total Intelligence Frames</div>
        </div>
        
    <!-- Frame Types -->
        <div class="grid grid-cols-2 gap-3">
          <div class="text-center p-4 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
            <div class="text-xl font-bold text-gray-900 dark:text-white">
              {@activity.knowledge_sources}
            </div>
            <div class="text-xs text-gray-600 dark:text-gray-400 mt-1">Sources</div>
          </div>
          <div class="text-center p-4 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
            <div class="text-xl font-bold text-gray-900 dark:text-white">
              {map_size(@activity.frame_types)}
            </div>
            <div class="text-xs text-gray-600 dark:text-gray-400 mt-1">Frame Types</div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Component: MCP Status Card
  defp mcp_status_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6 transition-all duration-300 hover:shadow-xl">
      <div class="flex items-center justify-between mb-6">
        <div class="flex items-center space-x-3">
          <div class="p-2 bg-cyan-100 dark:bg-cyan-900 rounded-lg">
            <.icon name="hero-server-stack" class="w-6 h-6 text-cyan-600 dark:text-cyan-400" />
          </div>
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">MCP Server</h2>
        </div>
        <%= if @status.server_running do %>
          <span class="px-3 py-1 bg-emerald-100 dark:bg-emerald-900 text-emerald-800 dark:text-emerald-200 text-sm font-medium rounded-full">
            Operational
          </span>
        <% else %>
          <span class="px-3 py-1 bg-gray-100 dark:bg-gray-700 text-gray-800 dark:text-gray-200 text-sm font-medium rounded-full">
            Offline
          </span>
        <% end %>
      </div>

      <div class="space-y-4">
        <!-- Server Status -->
        <div class="p-4 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
          <div class="flex items-center justify-between mb-2">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Status</span>
            <span class={"text-sm font-medium #{if @status.server_running, do: "text-emerald-600 dark:text-emerald-400", else: "text-gray-500 dark:text-gray-400"}"}>
              {if @status.server_running, do: "Running", else: "Stopped"}
            </span>
          </div>
          <%= if @status.server_running do %>
            <div class="flex items-center justify-between">
              <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Uptime</span>
              <span class="text-sm text-gray-500 dark:text-gray-400">
                {format_uptime(@status.uptime_seconds)}
              </span>
            </div>
          <% end %>
        </div>
        
    <!-- PID Information -->
        <%= if @status.pid do %>
          <div class="p-4 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
            <div class="text-xs text-gray-500 dark:text-gray-400 mb-1">Process ID</div>
            <div class="text-sm font-mono text-gray-700 dark:text-gray-300">{@status.pid}</div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Component: Agent Coordination Card
  defp agent_coordination_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6 transition-all duration-300 hover:shadow-xl">
      <div class="flex items-center justify-between mb-6">
        <div class="flex items-center space-x-3">
          <div class="p-2 bg-orange-100 dark:bg-orange-900 rounded-lg">
            <.icon name="hero-users" class="w-6 h-6 text-orange-600 dark:text-orange-400" />
          </div>
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Agent Coordination</h2>
        </div>
        <span class="px-3 py-1 bg-orange-100 dark:bg-orange-900 text-orange-800 dark:text-orange-200 text-sm font-medium rounded-full">
          {String.capitalize(@coordination.coordination_status)}
        </span>
      </div>

      <div class="space-y-4">
        <!-- Coordination Stats -->
        <div class="grid grid-cols-2 gap-4">
          <div class="text-center p-6 bg-gradient-to-br from-orange-50 to-orange-100 dark:from-orange-900/20 dark:to-orange-800/20 rounded-lg">
            <div class="text-3xl font-bold text-orange-600 dark:text-orange-400">
              {@coordination.registered_agents}
            </div>
            <div class="text-xs text-gray-600 dark:text-gray-400 mt-2">Registered Agents</div>
          </div>
          <div class="text-center p-6 bg-gradient-to-br from-orange-50 to-orange-100 dark:from-orange-900/20 dark:to-orange-800/20 rounded-lg">
            <div class="text-3xl font-bold text-orange-600 dark:text-orange-400">
              {@coordination.active_sessions}
            </div>
            <div class="text-xs text-gray-600 dark:text-gray-400 mt-2">Active Sessions</div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Component: Recent Events Card
  defp recent_events_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-lg border border-gray-200 dark:border-gray-700 p-6">
      <div class="flex items-center justify-between mb-6">
        <div class="flex items-center space-x-3">
          <div class="p-2 bg-gray-100 dark:bg-gray-700 rounded-lg">
            <.icon name="hero-bell-alert" class="w-6 h-6 text-gray-600 dark:text-gray-400" />
          </div>
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Recent Events</h2>
        </div>
        <span class="text-sm text-gray-500 dark:text-gray-400">
          Last {min(length(@events), 20)} events
        </span>
      </div>

      <%= if length(@events) > 0 do %>
        <div class="space-y-2 max-h-96 overflow-y-auto">
          <%= for event <- @events do %>
            <div class="flex items-start space-x-3 p-4 bg-gray-50 dark:bg-gray-700/50 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-700 transition-colors">
              <div class={"flex-shrink-0 mt-1 w-2 h-2 rounded-full #{severity_color(event.severity)}"}></div>
              <div class="flex-1 min-w-0">
                <div class="flex items-center justify-between">
                  <span class="text-sm font-medium text-gray-900 dark:text-white">
                    {event.category}
                  </span>
                  <span class="text-xs text-gray-500 dark:text-gray-400">
                    {Calendar.strftime(event.timestamp, "%H:%M:%S")}
                  </span>
                </div>
                <p class="text-sm text-gray-600 dark:text-gray-400 mt-1">{event.message}</p>
              </div>
            </div>
          <% end %>
        </div>
      <% else %>
        <div class="text-center py-12">
          <.icon name="hero-inbox" class="w-16 h-16 text-gray-300 dark:text-gray-600 mx-auto mb-4" />
          <p class="text-gray-500 dark:text-gray-400">No events yet. Waiting for intelligence...</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Helper Functions

  defp format_uptime(seconds) do
    hours = div(seconds, 3600)
    minutes = div(rem(seconds, 3600), 60)
    secs = rem(seconds, 60)

    cond do
      hours > 0 -> "#{hours}h #{minutes}m"
      minutes > 0 -> "#{minutes}m #{secs}s"
      true -> "#{secs}s"
    end
  end

  defp load_color_class(load) when load < 50, do: "bg-emerald-500"
  defp load_color_class(load) when load < 75, do: "bg-amber-500"
  defp load_color_class(_load), do: "bg-red-500"

  defp severity_color(:critical), do: "bg-red-500"
  defp severity_color(:high), do: "bg-orange-500"
  defp severity_color(:medium), do: "bg-amber-500"
  defp severity_color(:low), do: "bg-blue-500"
  defp severity_color(_), do: "bg-gray-500"
end
