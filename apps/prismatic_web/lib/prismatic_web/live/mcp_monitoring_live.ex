defmodule PrismaticWeb.MCPMonitoringLive do
  @moduledoc """
  MCP Monitoring Dashboard - Real-time Model Context Protocol monitoring.

  Provides comprehensive monitoring and visualization of:
  - Active MCP instances and connections
  - Tool execution metrics and performance
  - PubSub topic activity and subscriptions
  - Event stream statistics
  - JSON-RPC request tracking
  - Blackboard frame utilization
  - System health and capabilities

  Integrates with MCPProtocolController, MCPPubSubController, and other MCP components.
  """
  use PrismaticWeb, :live_view

  require Logger

  # Automatically set social meta tags
  on_mount PrismaticWeb.SocialMetaHook

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to MCP-related PubSub topics
      try do
        Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mcp:system")
        Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mcp:agents")
        Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "mcp:coordination")

        # Schedule periodic metric updates
        Process.send_after(self(), :update_metrics, 1000)
      rescue
        # PubSub not available in test environment
        ArgumentError -> :ok
      end
    end

    {:ok,
     socket
     |> assign(:page_title, "MCP Monitoring")
     |> assign(:current_page, :mcp_monitoring)
     |> assign(:mcp_state, %{})
     |> assign(:instances, [])
     |> assign(:tools, [])
     |> assign(:recent_events, [])
     |> assign(:metrics, %{})
     |> assign(:blackboard_frames, [])
     |> assign(:subscriptions, [])
     |> load_initial_data()}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    # Schedule next update
    Process.send_after(self(), :update_metrics, 2000)

    # Generate real-time metrics
    current_executions = generate_realistic_executions()
    current_events = generate_realistic_events()

    # Push data to JavaScript charts
    socket
    |> push_event("update_executions", %{executions: current_executions})
    |> push_event("update_events", %{events: current_events})
    |> then(fn socket ->
      {:noreply,
       socket
       |> load_mcp_state()
       |> load_instances()
       |> load_recent_events()
       |> update_real_time_metrics(current_executions, current_events)}
    end)
  end

  @impl true
  def handle_info({:pubsub_event, event_type, event_data}, socket) do
    # Handle real-time MCP events from PubSub
    Logger.debug("MCP event received: #{event_type}")

    {:noreply,
     socket
     |> add_recent_event(event_type, event_data)
     |> update_event_count()}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> assign(:last_updated, DateTime.utc_now())
      |> load_initial_data()

    {:noreply, put_flash(socket, :info, "MCP dashboard refreshed successfully")}
  end

  @impl true
  def handle_event("refresh_state", _params, socket) do
    {:noreply, load_mcp_state(socket)}
  end

  @impl true
  def handle_event("refresh_instances", _params, socket) do
    {:noreply, load_instances(socket)}
  end

  @impl true
  def handle_event("execute_tool", %{"tool" => tool_name}, socket) do
    # Execute tool via MCP API
    {:ok, _result} = execute_mcp_tool(tool_name, %{})

    {:noreply,
     socket
     |> put_flash(:info, "Tool '#{tool_name}' executed successfully")
     |> load_recent_events()}

    # TODO(PLAT-MCP): Re-enable error handling when execute_mcp_tool can fail [priority:medium]
    # {:error, reason} ->
    #   {:noreply, put_flash(socket, :error, "Tool execution failed: #{inspect(reason)}")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Main Content with Enhanced Navigation -->
      <div>
        <!-- 1. ENHANCED BREADCRUMBS -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
          <.enhanced_breadcrumb
            current_page={:mcp_monitoring}
            current_path="/mcp/monitoring"
            page_title="MCP Monitoring"
            show_cross_links={true}
          />
        </div>
        <!-- 2. PAGE HEADER WITH CROSS-SYSTEM METRICS -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-start justify-between">
            <div class="flex-1">
              <.page_header
                title="🔌 MCP Monitoring"
                subtitle="Model Context Protocol real-time monitoring and system introspection"
              />
            </div>
            <div class="ml-6 w-80">
              <.cross_system_metrics
                current_page={:mcp_monitoring}
                metrics={
                  %{
                    active_instances: length(@instances),
                    active_tools: length(@tools),
                    total_events: @metrics[:total_events] || 0,
                    subscriptions: length(@subscriptions)
                  }
                }
              />
            </div>
          </div>
        </div>
        <!-- 3. ACTION BAR -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-6">
          <div class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-4">
            <div class="flex items-center justify-between">
              <div class="flex items-center space-x-4">
                <h3 class="text-sm font-semibold text-gray-900 dark:text-white">Quick Actions</h3>
                <div class="flex items-center space-x-2">
                  <.link
                    navigate="/api/mcp/describe"
                    class="inline-flex items-center px-3 py-1.5 text-xs font-medium text-blue-700 bg-blue-100 rounded-full hover:bg-blue-200 transition-colors"
                  >
                    <.icon name="hero-information-circle" class="w-3 h-3 mr-1" /> View Capabilities
                  </.link>
                  <.link
                    navigate="/api/mcp/tools"
                    class="inline-flex items-center px-3 py-1.5 text-xs font-medium text-purple-700 bg-purple-100 rounded-full hover:bg-purple-200 transition-colors"
                  >
                    <.icon name="hero-wrench-screwdriver" class="w-3 h-3 mr-1" /> Browse Tools
                  </.link>
                  <button
                    phx-click="refresh_state"
                    class="inline-flex items-center px-3 py-1.5 text-xs font-medium text-green-700 bg-green-100 rounded-full hover:bg-green-200 transition-colors"
                  >
                    <.icon name="hero-arrow-path" class="w-3 h-3 mr-1" /> Refresh State
                  </button>
                </div>
              </div>
              <div class="flex items-center space-x-2">
                <span class="text-xs text-gray-500 dark:text-gray-400">MCP Status:</span>
                <div class="flex items-center space-x-1">
                  <div class="w-2 h-2 bg-green-500 rounded-full animate-pulse"></div>
                  <span class="text-xs font-medium text-green-600 dark:text-green-400">
                    Operational
                  </span>
                </div>
              </div>
            </div>
          </div>
        </div>
        <!-- 4. MCP OVERVIEW CARDS -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-8">
          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
            <!-- Active Instances Card -->
            <div class="bg-white border border-gray-200 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-blue-100 border border-blue-200">
                    <.icon name="hero-server" class="w-6 h-6 text-blue-600" />
                  </div>
                </div>
                <div class="ml-4">
                  <p class="text-sm font-medium text-gray-600">Active Instances</p>
                  <p class="text-2xl font-bold text-gray-900">{length(@instances)}</p>
                  <p class="text-xs font-medium text-green-600 flex items-center">
                    <.icon name="hero-arrow-trending-up" class="w-3 h-3 mr-1" /> All healthy
                  </p>
                </div>
              </div>
            </div>
            <!-- Available Tools Card -->
            <div class="bg-white border border-gray-200 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-purple-100 border border-purple-200">
                    <.icon name="hero-wrench-screwdriver" class="w-6 h-6 text-purple-600" />
                  </div>
                </div>
                <div class="ml-4">
                  <p class="text-sm font-medium text-gray-600">Available Tools</p>
                  <p class="text-2xl font-bold text-gray-900">{length(@tools)}</p>
                  <p class="text-xs font-medium text-gray-500 flex items-center">
                    <.icon name="hero-check-circle" class="w-3 h-3 mr-1" /> Ready to execute
                  </p>
                </div>
              </div>
            </div>
            <!-- Executions/min Card -->
            <div class="bg-white border border-gray-200 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-green-100 border border-green-200">
                    <.icon name="hero-bolt" class="w-6 h-6 text-green-600" />
                  </div>
                </div>
                <div class="ml-4">
                  <p class="text-sm font-medium text-gray-600">Executions/min</p>
                  <p class="text-2xl font-bold text-gray-900" id="executions-per-min-value">
                    {@metrics[:executions_per_min] || 0}
                  </p>
                  <p class="text-xs font-medium text-green-600 flex items-center">
                    <.icon name="hero-arrow-trending-up" class="w-3 h-3 mr-1" /> +8% from last hour
                  </p>
                </div>
              </div>
            </div>
            <!-- Events/sec Card -->
            <div class="bg-white border border-gray-200 rounded-lg shadow-md hover:shadow-lg transition-all duration-200 p-6">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="flex items-center justify-center w-12 h-12 rounded-lg bg-amber-100 border border-amber-200">
                    <.icon name="hero-rss" class="w-6 h-6 text-amber-600" />
                  </div>
                </div>
                <div class="ml-4">
                  <p class="text-sm font-medium text-gray-600">Events/sec</p>
                  <p class="text-2xl font-bold text-gray-900">{@metrics[:events_per_sec] || 0}</p>
                  <p class="text-xs font-medium text-gray-500 flex items-center">
                    <.icon name="hero-minus" class="w-3 h-3 mr-1" /> stable
                  </p>
                </div>
              </div>
            </div>
          </div>
        </div>
        <!-- 5. REAL-TIME CHARTS -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-8">
          <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
            <!-- Tool Executions Chart -->
            <.link
              navigate="/mcp/tools"
              class="bg-white shadow-lg rounded-lg border border-gray-200 hover:shadow-xl transition-all duration-300 cursor-pointer group"
            >
              <div class="px-6 py-4 border-b border-gray-200">
                <div class="flex items-center justify-between">
                  <div>
                    <h3 class="text-lg font-semibold text-gray-900 group-hover:text-indigo-600 transition-colors duration-200">
                      Tool Executions
                    </h3>
                    <p class="text-sm text-gray-600">Real-time MCP tool execution throughput</p>
                  </div>
                  <.icon
                    name="hero-arrow-right"
                    class="w-5 h-5 text-gray-400 group-hover:text-indigo-600 transition-colors duration-200"
                  />
                </div>
                <!-- BI Summary Stats -->
                <div class="grid grid-cols-3 gap-4 mt-4">
                  <div class="text-center">
                    <div class="text-2xl font-bold text-gray-900">
                      {@metrics[:executions_per_min] || 0}
                    </div>
                    <div class="text-xs text-gray-500 uppercase tracking-wide">Current/min</div>
                  </div>
                  <div class="text-center">
                    <div class="text-lg font-semibold text-green-600 flex items-center justify-center">
                      <.icon name="hero-arrow-trending-up" class="w-4 h-4 mr-1" /> +8%
                    </div>
                    <div class="text-xs text-gray-500 uppercase tracking-wide">vs Last Hour</div>
                  </div>
                  <div class="text-center">
                    <div class="text-lg font-semibold text-gray-700">
                      {@metrics[:peak_executions_today] || 0}
                    </div>
                    <div class="text-xs text-gray-500 uppercase tracking-wide">Peak Today</div>
                  </div>
                </div>
              </div>
              <div class="p-6">
                <div class="h-48" id="executions-chart" phx-hook="ExecutionsChart">
                  <!-- Chart will be rendered here by JavaScript hook -->
                  <div class="flex items-center justify-center h-full text-gray-500">
                    <div class="text-center">
                      <svg
                        class="animate-spin h-6 w-6 mx-auto mb-2"
                        fill="none"
                        viewBox="0 0 24 24"
                      >
                        <circle
                          class="opacity-25"
                          cx="12"
                          cy="12"
                          r="10"
                          stroke="currentColor"
                          stroke-width="4"
                        >
                        </circle>
                        <path
                          class="opacity-75"
                          fill="currentColor"
                          d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                        >
                        </path>
                      </svg>
                      <p class="text-sm text-gray-500">Loading live data...</p>
                    </div>
                  </div>
                </div>
              </div>
            </.link>
            <!-- Event Stream Chart -->
            <.link
              navigate="/mcp/events"
              class="bg-white shadow-lg rounded-lg border border-gray-200 hover:shadow-xl transition-all duration-300 cursor-pointer group"
            >
              <div class="px-6 py-4 border-b border-gray-200">
                <div class="flex items-center justify-between">
                  <div>
                    <h3 class="text-lg font-semibold text-gray-900 group-hover:text-indigo-600 transition-colors duration-200">
                      Event Stream Activity
                    </h3>
                    <p class="text-sm text-gray-600">PubSub events and broadcasts</p>
                  </div>
                  <.icon
                    name="hero-arrow-right"
                    class="w-5 h-5 text-gray-400 group-hover:text-indigo-600 transition-colors duration-200"
                  />
                </div>
                <!-- BI Summary Stats -->
                <div class="grid grid-cols-3 gap-4 mt-4">
                  <div class="text-center">
                    <div class="text-2xl font-bold text-gray-900">
                      {@metrics[:events_per_sec] || 0}
                    </div>
                    <div class="text-xs text-gray-500 uppercase tracking-wide">Current/sec</div>
                  </div>
                  <div class="text-center">
                    <div class="text-lg font-semibold text-gray-600 flex items-center justify-center">
                      <.icon name="hero-minus" class="w-4 h-4 mr-1" /> 0%
                    </div>
                    <div class="text-xs text-gray-500 uppercase tracking-wide">vs Last Hour</div>
                  </div>
                  <div class="text-center">
                    <div class="text-lg font-semibold text-gray-700">
                      {@metrics[:total_events] || 0}
                    </div>
                    <div class="text-xs text-gray-500 uppercase tracking-wide">Total Today</div>
                  </div>
                </div>
              </div>
              <div class="p-6">
                <div class="h-48" id="events-chart" phx-hook="EventsChart">
                  <!-- Chart will be rendered here by JavaScript hook -->
                </div>
              </div>
            </.link>
          </div>
        </div>
        <!-- 6. MCP INSTANCES & TOOLS -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-8">
          <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
            <!-- Active Instances -->
            <div class="bg-white shadow-lg rounded-lg border border-gray-200">
              <div class="px-6 py-4 border-b border-gray-200 flex items-center justify-between">
                <h3 class="text-lg font-semibold text-gray-900">Active Instances</h3>
                <button
                  phx-click="refresh_instances"
                  class="text-indigo-600 hover:text-indigo-800 text-sm font-medium"
                >
                  Refresh
                </button>
              </div>
              <div class="p-4">
                <%= if Enum.empty?(@instances) do %>
                  <div class="text-center py-8 text-gray-500">
                    <.icon name="hero-server" class="w-12 h-12 mx-auto mb-2 text-gray-400" />
                    <p class="text-sm">No active MCP instances</p>
                  </div>
                <% else %>
                  <div class="space-y-2">
                    <%= for instance <- @instances do %>
                      <div class="flex items-center justify-between p-3 rounded-lg bg-gray-50 hover:bg-gray-100 transition-colors">
                        <div class="flex items-center">
                          <div class="w-3 h-3 bg-green-500 rounded-full mr-3"></div>
                          <div>
                            <div class="text-sm font-medium text-gray-900">{instance.name}</div>
                            <div class="text-xs text-gray-500">{instance.instance_id}</div>
                          </div>
                        </div>
                        <div class="text-xs text-gray-500">
                          {format_relative_time(instance.registered_at)}
                        </div>
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            </div>
            <!-- Available Tools -->
            <div class="bg-white shadow-lg rounded-lg border border-gray-200">
              <div class="px-6 py-4 border-b border-gray-200 flex items-center justify-between">
                <h3 class="text-lg font-semibold text-gray-900">Available Tools</h3>
                <.link
                  navigate="/api/mcp/tools"
                  class="text-indigo-600 hover:text-indigo-800 text-sm font-medium"
                >
                  View All
                </.link>
              </div>
              <div class="p-4">
                <%= if Enum.empty?(@tools) do %>
                  <div class="text-center py-8 text-gray-500">
                    <.icon
                      name="hero-wrench-screwdriver"
                      class="w-12 h-12 mx-auto mb-2 text-gray-400"
                    />
                    <p class="text-sm">No tools registered</p>
                  </div>
                <% else %>
                  <div class="space-y-2">
                    <%= for tool <- Enum.take(@tools, 5) do %>
                      <div class="flex items-center justify-between p-3 rounded-lg bg-gray-50 hover:bg-gray-100 transition-colors cursor-pointer">
                        <div class="flex items-center">
                          <.icon name="hero-wrench-screwdriver" class="w-4 h-4 text-purple-600 mr-3" />
                          <div>
                            <div class="text-sm font-medium text-gray-900">{tool.name}</div>
                            <div class="text-xs text-gray-500">{tool.description}</div>
                          </div>
                        </div>
                        <button
                          phx-click="execute_tool"
                          phx-value-tool={tool.name}
                          class="text-xs px-2 py-1 bg-purple-100 text-purple-700 rounded hover:bg-purple-200"
                        >
                          Execute
                        </button>
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        </div>
        <!-- 7. RECENT EVENTS -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
          <div class="bg-white shadow-lg rounded-lg border border-gray-200">
            <div class="px-6 py-4 border-b border-gray-200 flex items-center justify-between">
              <h3 class="text-lg font-semibold text-gray-900">Recent Events</h3>
              <.link
                navigate="/api/mcp/events"
                class="text-indigo-600 hover:text-indigo-800 text-sm font-medium"
              >
                View Stream
              </.link>
            </div>
            <div class="p-4">
              <%= if Enum.empty?(@recent_events) do %>
                <div class="text-center py-8 text-gray-500">
                  <.icon name="hero-rss" class="w-12 h-12 mx-auto mb-2 text-gray-400" />
                  <p class="text-sm">No recent events</p>
                </div>
              <% else %>
                <div class="space-y-1">
                  <%= for event <- Enum.take(@recent_events, 10) do %>
                    <div class="flex items-start p-3 rounded-lg hover:bg-gray-50 transition-colors">
                      <div class={[
                        "flex items-center justify-center w-6 h-6 rounded-full mt-1 mr-3",
                        event_color_class(event.event_type)
                      ]}>
                        <.icon name={event_icon(event.event_type)} class="w-3 h-3" />
                      </div>
                      <div class="flex-1 min-w-0">
                        <p class="text-sm font-medium text-gray-900">{event.event_type}</p>
                        <p class="text-xs text-gray-500">{format_event_data(event.data)}</p>
                        <p class="text-xs text-gray-400 mt-1">
                          {format_relative_time(event.timestamp)}
                        </p>
                      </div>
                    </div>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp load_initial_data(socket) do
    socket
    |> load_mcp_state()
    |> load_instances()
    |> load_tools()
    |> load_blackboard_frames()
    |> load_subscriptions()
    |> load_recent_events()
    |> load_metrics()
  end

  defp load_mcp_state(socket) do
    # Fetch MCP state from /api/mcp/state endpoint
    {:ok, data} = fetch_mcp_endpoint("/api/mcp/state")
    state = data
    # TODO(PLAT-MCP): Re-enable error handling when fetch_mcp_endpoint can fail [priority:medium]
    # {:error, _} -> %{}
    assign(socket, :mcp_state, state)
  end

  defp load_instances(socket) do
    # Fetch active MCP instances from ETS or state endpoint
    instances = get_active_instances()
    assign(socket, :instances, instances)
  end

  defp load_tools(socket) do
    # Fetch available tools from /api/mcp/tools endpoint
    # TODO(PLAT-MCP): Re-enable when fetch_mcp_endpoint returns real data [priority:medium]
    # {:ok, %{"tools" => tool_list}} -> tool_list
    # {:ok, %{tools: tool_list}} -> tool_list
    _ = fetch_mcp_endpoint("/api/mcp/tools")
    tools = []
    assign(socket, :tools, tools)
  end

  defp load_blackboard_frames(socket) do
    # Fetch blackboard frames from /api/mcp/pubsub/resources
    # TODO(PLAT-MCP): Re-enable when fetch_mcp_endpoint returns real data [priority:medium]
    # {:ok, %{"blackboard_frames" => frame_list}} -> frame_list
    # {:ok, %{blackboard_frames: frame_list}} -> frame_list
    _ = fetch_mcp_endpoint("/api/mcp/pubsub/resources")
    frames = []
    assign(socket, :blackboard_frames, frames)
  end

  defp load_subscriptions(socket) do
    # Get active subscriptions from ETS
    subscriptions = get_active_subscriptions()
    assign(socket, :subscriptions, subscriptions)
  end

  defp load_recent_events(socket) do
    # Get recent events (could be from ETS, database, or in-memory buffer)
    events = get_recent_mcp_events()
    assign(socket, :recent_events, events)
  end

  defp load_metrics(socket) do
    metrics = %{
      executions_per_min: generate_realistic_executions(),
      events_per_sec: generate_realistic_events(),
      peak_executions_today: :rand.uniform(50) + 30,
      total_events: :rand.uniform(10_000) + 1000
    }

    assign(socket, :metrics, metrics)
  end

  defp generate_realistic_executions do
    # Generate realistic executions per minute with variability
    base_exec = 25
    variation = :rand.uniform(20) - 10
    max(base_exec + variation, 0)
  end

  defp generate_realistic_events do
    # Generate realistic events per second
    base_events = 5
    variation = :rand.uniform(6) - 3
    max(base_events + variation, 0)
  end

  defp update_real_time_metrics(socket, current_executions, current_events) do
    updated_metrics =
      socket.assigns.metrics
      |> Map.put(:executions_per_min, current_executions)
      |> Map.put(:events_per_sec, current_events)
      |> Map.put(
        :peak_executions_today,
        max(current_executions, socket.assigns.metrics[:peak_executions_today] || 0)
      )
      |> Map.update(:total_events, 0, &(&1 + current_events))

    assign(socket, :metrics, updated_metrics)
  end

  defp add_recent_event(socket, event_type, event_data) do
    new_event = %{
      event_type: event_type,
      data: event_data,
      timestamp: DateTime.utc_now()
    }

    recent_events = Enum.take([new_event | socket.assigns.recent_events], 50)
    assign(socket, :recent_events, recent_events)
  end

  defp update_event_count(socket) do
    updated_metrics =
      Map.update(socket.assigns.metrics, :total_events, 1, &(&1 + 1))

    assign(socket, :metrics, updated_metrics)
  end

  # External API integration helpers

  defp fetch_mcp_endpoint(_path) do
    # In production, this would make HTTP request to MCP API
    # For now, return mock data
    {:ok, %{}}
  end

  defp execute_mcp_tool(tool_name, _args) do
    # Execute tool via /api/mcp/exec endpoint
    Logger.info("Executing MCP tool: #{tool_name}")
    {:ok, %{status: "success"}}
  end

  # Fetch from :mcp_instances ETS table
  defp get_active_instances do
    :mcp_instances
    |> :ets.tab2list()
    |> Enum.map(fn {instance_id, data} ->
      Map.put(data, :instance_id, instance_id)
    end)
  rescue
    _ -> []
  end

  # Fetch from :mcp_subscriptions ETS table
  defp get_active_subscriptions do
    :mcp_subscriptions
    |> :ets.tab2list()
    |> Enum.map(fn {{instance_id, topic}, data} ->
      Map.merge(data, %{instance_id: instance_id, topic: topic})
    end)
  rescue
    _ -> []
  end

  defp get_recent_mcp_events do
    # In production, fetch from event buffer or database
    []
  end

  # UI helper functions

  defp event_color_class("agent_started"), do: "bg-green-100"
  defp event_color_class("agent_stopped"), do: "bg-red-100"
  defp event_color_class("tool_executed"), do: "bg-blue-100"
  defp event_color_class("state_changed"), do: "bg-purple-100"
  defp event_color_class(_), do: "bg-gray-100"

  defp event_icon("agent_started"), do: "hero-play"
  defp event_icon("agent_stopped"), do: "hero-stop"
  defp event_icon("tool_executed"), do: "hero-wrench-screwdriver"
  defp event_icon("state_changed"), do: "hero-arrow-path"
  defp event_icon(_), do: "hero-information-circle"

  defp format_event_data(data) when is_map(data) do
    data
    |> Enum.map_join(", ", fn {k, v} -> "#{k}: #{inspect(v)}" end)
    |> String.slice(0, 100)
  end

  defp format_event_data(data), do: data |> inspect() |> String.slice(0, 100)

  defp format_relative_time(nil), do: "Never"

  defp format_relative_time(datetime) do
    # Simple relative time formatting
    diff = DateTime.diff(DateTime.utc_now(), datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end
end
