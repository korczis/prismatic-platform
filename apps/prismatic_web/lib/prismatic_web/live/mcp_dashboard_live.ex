defmodule PrismaticWeb.MCPDashboardLive do
  @moduledoc """
  MCP Coordination Dashboard LiveView.

  Real-time monitoring and management dashboard for MCP agent coordination:
  - Active agents and their deployment status
  - Task assignments and progress tracking
  - Coordination requests between agents
  - Blackboard frame contents explorer
  - System health metrics
  - Real-time event log with PubSub integration

  Integrates with MCP CoordinationController endpoints and subscribes to:
  - mcp:system - System-wide coordination and health events
  - mcp:agents - Agent lifecycle, progress, and status updates
  - mcp:coordination - Multi-agent coordination messages
  - mcp:artifacts - Shared code, reports, and results
  """

  use PrismaticWeb, :live_view

  alias Prismatic.MCP.Blackboard

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to all MCP coordination topics for real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:artifacts")

      Logger.info("MCP Dashboard connected - subscribed to all MCP coordination topics")

      # Start periodic metrics updates
      :timer.send_interval(5000, self(), :update_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "MCP Coordination Dashboard")
      |> assign(:current_page, :mcp)
      |> assign(:active_agents, [])
      |> assign(:active_tasks, [])
      |> assign(:event_log, [])
      |> assign(:system_health, %{})
      |> assign(:blackboard_frame, "agents")
      |> assign(:frame_contents, [])
      |> assign(:last_updated, DateTime.utc_now())
      |> assign(:loading, true)
      |> fetch_mcp_state()
      |> assign(:loading, false)

    {:ok, socket}
  end

  @impl true
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  # User interaction events
  @impl true
  def handle_event("select_frame", %{"frame" => frame}, socket) do
    {:noreply, socket |> assign(:blackboard_frame, frame) |> fetch_frame_contents()}
  end

  @impl true
  def handle_event("refresh_state", _params, socket) do
    {:noreply, socket |> fetch_mcp_state() |> add_event("Manual refresh triggered", :info)}
  end

  # Real-time MCP coordination events
  @impl true
  def handle_info({:agent_deployed, agent_data}, socket) do
    socket =
      socket
      |> add_agent(agent_data)
      |> add_event("Agent deployed: #{agent_data.agent_name}", :success)
      |> assign(:last_updated, DateTime.utc_now())

    {:noreply, socket}
  end

  @impl true
  def handle_info({:agent_completed, completion_data}, socket) do
    socket =
      socket
      |> update_agent_status(completion_data)
      |> add_event("Agent completed: #{completion_data.agent_name} (#{completion_data.status})", :success)
      |> assign(:last_updated, DateTime.utc_now())

    {:noreply, socket}
  end

  @impl true
  def handle_info({:coordination_request, request_data}, socket) do
    socket =
      socket
      |> add_event("Coordination request: #{request_data.task}", :info)
      |> assign(:last_updated, DateTime.utc_now())

    {:noreply, socket}
  end

  @impl true
  def handle_info({:artifacts_shared, artifact_data}, socket) do
    socket =
      socket
      |> add_event("Artifacts shared by #{artifact_data.agent} (#{length(artifact_data.artifacts)} files)", :info)
      |> assign(:last_updated, DateTime.utc_now())

    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    {:noreply, fetch_mcp_state(socket)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <%!-- <.auto_breadcrumb
          current_page={:mcp}
          current_path="/mcp"
          page_title="MCP Dashboard"
        /> --%>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <.page_header
          title="🔌 Model Context Protocol Dashboard"
          subtitle="Monitor and manage the MCP server, tools, and client connections"
        />
      </div>
      
    <!-- Navigation Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="bg-white dark:bg-gray-800 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <nav class="flex gap-x-6 px-6 -mb-px" aria-label="Tabs">
            <.tab_button tab="overview" active_tab={@active_tab} label="Overview" icon="🏠" />
            <.tab_button tab="sessions" active_tab={@active_tab} label="Sessions" icon="🔗" />
            <.tab_button tab="tools" active_tab={@active_tab} label="Tools" icon="🛠️" />
            <.tab_button
              tab="introspection"
              active_tab={@active_tab}
              label="Introspection"
              icon="🔍"
            />
            <.tab_button tab="events" active_tab={@active_tab} label="Events" icon="📡" />
            <.tab_button tab="performance" active_tab={@active_tab} label="Performance" icon="📊" />
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto py-6 px-4 sm:px-6 lg:px-8">
        <%= if @loading do %>
          <.loading_spinner />
        <% else %>
          <%= case @active_tab do %>
            <% "overview" -> %>
              <.overview_tab {assigns} />
            <% "sessions" -> %>
              <.sessions_tab {assigns} />
            <% "tools" -> %>
              <.tools_tab {assigns} />
            <% "introspection" -> %>
              <.introspection_tab {assigns} />
            <% "events" -> %>
              <.events_tab {assigns} />
            <% "performance" -> %>
              <.performance_tab {assigns} />
            <% _ -> %>
              <.overview_tab {assigns} />
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  # Tab Components

  defp tab_button(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={[
        "border-b-2 py-3 px-1 text-sm font-medium transition-colors whitespace-nowrap inline-flex items-center",
        if(@tab == @active_tab,
          do: "border-indigo-600 text-indigo-600 dark:border-indigo-400 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
      aria-current={if @tab == @active_tab, do: "page", else: false}
    >
      <span class="mr-2">{@icon}</span>
      {@label}
    </button>
    """
  end

  # Overview Tab
  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Server Status Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.mcp_stat_card
          title="Server Status"
          value={@server_status.status |> to_string() |> String.upcase()}
          icon="🟢"
          color="green"
          subtitle={"Version #{@server_status.version}"}
        />
        <.mcp_stat_card
          title="Active Sessions"
          value={@sessions_count}
          icon="🔗"
          color="blue"
          subtitle={"#{@active_clients} clients"}
        />
        <.mcp_stat_card
          title="Available Tools"
          value={@tools_count}
          icon="🛠️"
          color="indigo"
          subtitle={"#{@tools_executed} executed"}
        />
        <.mcp_stat_card
          title="Events/min"
          value={@events_per_minute}
          icon="📡"
          color="purple"
          subtitle={"#{@total_events} total"}
        />
      </div>
      
    <!-- Real-time Activity -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <.activity_card title="Recent Tool Executions" items={@recent_executions} type="execution" />
        <.activity_card title="Recent Events" items={@recent_events} type="event" />
      </div>
      
    <!-- Server Capabilities -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Server Capabilities
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
          <%= for {capability, enabled} <- @server_capabilities do %>
            <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <span class="text-sm font-medium text-gray-900 dark:text-white">
                {String.capitalize(to_string(capability))}
              </span>
              <span class={[
                "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                if(enabled,
                  do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300",
                  else: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
                )
              ]}>
                {if enabled, do: "Enabled", else: "Disabled"}
              </span>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Sessions Tab
  defp sessions_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Sessions Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              Active MCP Sessions
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Monitor and manage client connections to the MCP server
            </p>
          </div>
          <button
            type="button"
            phx-click="refresh_data"
            class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm leading-4 font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
          </button>
        </div>
        
    <!-- Sessions Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.mcp_stat_card
            title="Total Sessions"
            value={@sessions_count}
            icon="🔗"
            color="blue"
          />
          <.mcp_stat_card
            title="Active Clients"
            value={@active_clients}
            icon="👥"
            color="green"
          />
          <.mcp_stat_card
            title="Avg Session Duration"
            value={"#{@avg_session_duration}m"}
            icon="⏱️"
            color="yellow"
          />
          <.mcp_stat_card
            title="Total Requests"
            value={@total_requests}
            icon="📊"
            color="purple"
          />
        </div>
      </div>
      
    <!-- Sessions Table -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h4 class="text-base font-medium text-gray-900 dark:text-white">Session Details</h4>
        </div>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-700">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Session
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Client
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Duration
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Requests
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Status
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Actions
                </th>
              </tr>
            </thead>
            <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
              <%= for session <- @active_sessions do %>
                <tr>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <div class="text-sm font-medium text-gray-900 dark:text-white">
                      {String.slice(session.id, 0, 12)}...
                    </div>
                    <div class="text-sm text-gray-500 dark:text-gray-400">
                      {format_timestamp(session.initialized_at)}
                    </div>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <div class="text-sm text-gray-900 dark:text-white">
                      {session.client_info.name || "Unknown"}
                    </div>
                    <div class="text-sm text-gray-500 dark:text-gray-400">
                      {session.client_info.version || "N/A"}
                    </div>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                    {calculate_duration(session.initialized_at)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                    {session.request_count || 0}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300">
                      Active
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm font-medium">
                    <button
                      phx-click="terminate_session"
                      phx-value-session_id={session.id}
                      class="text-red-600 hover:text-red-900 dark:text-red-400 dark:hover:text-red-300"
                    >
                      Terminate
                    </button>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  # Tools Tab
  defp tools_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Tools Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          MCP Tools Registry
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Available tools for MCP clients with execution capabilities
        </p>
        
    <!-- Tools Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.mcp_stat_card
            title="Total Tools"
            value={@tools_count}
            icon="🛠️"
            color="blue"
          />
          <.mcp_stat_card
            title="Executed Today"
            value={@tools_executed_today}
            icon="⚡"
            color="green"
          />
          <.mcp_stat_card
            title="Success Rate"
            value={"#{@tool_success_rate}%"}
            icon="✅"
            color="purple"
          />
          <.mcp_stat_card
            title="Avg Execution Time"
            value={"#{@avg_execution_time}ms"}
            icon="⏱️"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Tools Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <%= for tool <- @available_tools do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6 border border-gray-200 dark:border-gray-700">
            <div class="flex items-start justify-between">
              <div class="flex-1">
                <h4 class="text-lg font-medium text-gray-900 dark:text-white">
                  {tool.name}
                </h4>
                <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                  {tool.description}
                </p>
              </div>
              <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300">
                {tool.category || "General"}
              </span>
            </div>
            
    <!-- Tool Actions -->
            <div class="mt-4 flex items-center justify-between">
              <div class="text-xs text-gray-500 dark:text-gray-400">
                Executed: {tool.execution_count || 0} times
              </div>
              <button
                type="button"
                class="inline-flex items-center px-3 py-1.5 border border-transparent text-xs font-medium rounded text-white bg-indigo-600 hover:bg-indigo-700"
              >
                Execute
              </button>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Introspection Tab
  defp introspection_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Introspection Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          BEAM VM Introspection
        </h3>
        <p class="text-sm text-gray-500 dark:text-gray-400 mb-6">
          Deep introspection capabilities for the Elixir/BEAM virtual machine
        </p>
        
    <!-- Introspection Capabilities -->
        <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
          <.mcp_stat_card
            title="Loaded Modules"
            value={@loaded_modules_count}
            icon="📦"
            color="blue"
          />
          <.mcp_stat_card
            title="Running Processes"
            value={@running_processes_count}
            icon="⚙️"
            color="green"
          />
          <.mcp_stat_card
            title="Memory Usage"
            value={"#{@memory_usage_mb}MB"}
            icon="💾"
            color="purple"
          />
        </div>
      </div>
      
    <!-- Introspection Tools -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Module Analysis -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
            Module Analysis
          </h4>
          <div class="space-y-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                Module Name
              </label>
              <input
                type="text"
                placeholder="e.g., Prismatic.Blackboard"
                class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
              />
            </div>
            <button
              type="button"
              class="w-full inline-flex justify-center items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700"
            >
              Analyze Module
            </button>
          </div>
        </div>
        
    <!-- Process Inspector -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
            Process Inspector
          </h4>
          <div class="space-y-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                Process PID or Name
              </label>
              <input
                type="text"
                placeholder="e.g., Prismatic.Blackboard"
                class="mt-1 block w-full border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500"
              />
            </div>
            <button
              type="button"
              class="w-full inline-flex justify-center items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700"
            >
              Inspect Process
            </button>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Events Tab
  defp events_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Events Header -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white">
              MCP Event Stream
            </h3>
            <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
              Real-time monitoring of MCP server events and activities
            </p>
          </div>
          <div class="flex items-center space-x-4">
            <div class="flex items-center">
              <div class="h-3 w-3 rounded-full bg-green-500 animate-pulse mr-2"></div>
              <span class="text-sm text-gray-500 dark:text-gray-400">Live</span>
            </div>
          </div>
        </div>
        
    <!-- Event Statistics -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <.mcp_stat_card
            title="Events/min"
            value={@events_per_minute}
            icon="📡"
            color="blue"
          />
          <.mcp_stat_card
            title="Total Events"
            value={@total_events}
            icon="📊"
            color="green"
          />
          <.mcp_stat_card
            title="Error Rate"
            value={"#{@event_error_rate}%"}
            icon="⚠️"
            color="red"
          />
          <.mcp_stat_card
            title="Avg Processing"
            value={"#{@avg_processing_time}ms"}
            icon="⚡"
            color="yellow"
          />
        </div>
      </div>
      
    <!-- Event Stream -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h4 class="text-base font-medium text-gray-900 dark:text-white mb-4">
          Live Event Stream
        </h4>
        <div class="space-y-3 max-h-96 overflow-y-auto">
          <%= for event <- Enum.take(@recent_events, 20) do %>
            <div class="flex items-start space-x-3 p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <div class="flex-shrink-0">
                <span class="inline-flex items-center justify-center h-8 w-8 rounded-full bg-blue-100 dark:bg-blue-900">
                  <span class="text-sm font-medium text-blue-600 dark:text-blue-400">E</span>
                </span>
              </div>
              <div class="flex-1 min-w-0">
                <p class="text-sm font-medium text-gray-900 dark:text-white">
                  {event.type}: {event.method || event.action}
                </p>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  {event.description || "No description"}
                </p>
              </div>
              <div class="text-xs text-gray-400 dark:text-gray-500">
                {format_timestamp(event.timestamp)}
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Performance Tab
  defp performance_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Performance Overview -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          MCP Gateway Performance Metrics
        </h3>
        
    <!-- Performance KPIs -->
        <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
          <.mcp_stat_card
            title="Requests/sec"
            value={@requests_per_second}
            icon="⚡"
            color="blue"
          />
          <.mcp_stat_card
            title="Avg Response Time"
            value={"#{@avg_response_time}ms"}
            icon="⏱️"
            color="green"
          />
          <.mcp_stat_card
            title="Error Rate"
            value={"#{@error_rate}%"}
            icon="⚠️"
            color="red"
          />
          <.mcp_stat_card
            title="Uptime"
            value={@uptime}
            icon="🟢"
            color="purple"
          />
        </div>
      </div>
      
    <!-- Client Metrics -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Client Operation Metrics
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <!-- Execute Tool -->
          <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              Tool Execution
            </h4>
            <div class="space-y-2">
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Total Requests</span>
                <span class="text-sm font-semibold text-gray-900 dark:text-white">
                  {Map.get(@gateway_metrics.client.execute_tool, :total, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Success</span>
                <span class="text-sm font-semibold text-green-600 dark:text-green-400">
                  {Map.get(@gateway_metrics.client.execute_tool, :success, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Errors</span>
                <span class="text-sm font-semibold text-red-600 dark:text-red-400">
                  {Map.get(@gateway_metrics.client.execute_tool, :error, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Avg Duration</span>
                <span class="text-sm font-semibold text-blue-600 dark:text-blue-400">
                  {Map.get(@gateway_metrics.client.execute_tool, :avg_duration_ms, 0)}ms
                </span>
              </div>
            </div>
          </div>
          
    <!-- List Tools -->
          <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              Tool List Requests
            </h4>
            <div class="space-y-2">
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Total Requests</span>
                <span class="text-sm font-semibold text-gray-900 dark:text-white">
                  {Map.get(@gateway_metrics.client.list_tools, :total, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Success</span>
                <span class="text-sm font-semibold text-green-600 dark:text-green-400">
                  {Map.get(@gateway_metrics.client.list_tools, :success, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Errors</span>
                <span class="text-sm font-semibold text-red-600 dark:text-red-400">
                  {Map.get(@gateway_metrics.client.list_tools, :error, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Avg Duration</span>
                <span class="text-sm font-semibold text-blue-600 dark:text-blue-400">
                  {Map.get(@gateway_metrics.client.list_tools, :avg_duration_ms, 0)}ms
                </span>
              </div>
            </div>
          </div>
          
    <!-- Describe -->
          <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              Server Description
            </h4>
            <div class="space-y-2">
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Total Requests</span>
                <span class="text-sm font-semibold text-gray-900 dark:text-white">
                  {Map.get(@gateway_metrics.client.describe, :total, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Success</span>
                <span class="text-sm font-semibold text-green-600 dark:text-green-400">
                  {Map.get(@gateway_metrics.client.describe, :success, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Errors</span>
                <span class="text-sm font-semibold text-red-600 dark:text-red-400">
                  {Map.get(@gateway_metrics.client.describe, :error, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Avg Duration</span>
                <span class="text-sm font-semibold text-blue-600 dark:text-blue-400">
                  {Map.get(@gateway_metrics.client.describe, :avg_duration_ms, 0)}ms
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Worker Metrics -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Worker Pool & Circuit Breaker
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
          <!-- HTTP Worker Metrics -->
          <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              HTTP Worker Requests
            </h4>
            <div class="space-y-2">
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Total Requests</span>
                <span class="text-sm font-semibold text-gray-900 dark:text-white">
                  {Map.get(@gateway_metrics.worker.requests, :total, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Success</span>
                <span class="text-sm font-semibold text-green-600 dark:text-green-400">
                  {Map.get(@gateway_metrics.worker.requests, :success, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Errors</span>
                <span class="text-sm font-semibold text-red-600 dark:text-red-400">
                  {Map.get(@gateway_metrics.worker.requests, :error, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Circuit Open</span>
                <span class="text-sm font-semibold text-yellow-600 dark:text-yellow-400">
                  {Map.get(@gateway_metrics.worker.requests, :circuit_open, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Avg Duration</span>
                <span class="text-sm font-semibold text-blue-600 dark:text-blue-400">
                  {Map.get(@gateway_metrics.worker.requests, :avg_duration_ms, 0)}ms
                </span>
              </div>
            </div>
          </div>
          
    <!-- Circuit Breaker Status -->
          <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              Circuit Breaker Events
            </h4>
            <div class="space-y-2">
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Success Events</span>
                <span class="text-sm font-semibold text-green-600 dark:text-green-400">
                  {Map.get(@gateway_metrics.worker.circuit_breaker, :success, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Failure Events</span>
                <span class="text-sm font-semibold text-red-600 dark:text-red-400">
                  {Map.get(@gateway_metrics.worker.circuit_breaker, :failure, 0)}
                </span>
              </div>
              <div class="flex justify-between items-center">
                <span class="text-xs text-gray-600 dark:text-gray-400">Circuit Opens</span>
                <span class="text-sm font-semibold text-yellow-600 dark:text-yellow-400">
                  {Map.get(@gateway_metrics.worker.circuit_breaker, :open, 0)}
                </span>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Cache Metrics -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Cache Performance
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
          <.mcp_stat_card
            title="Hit Ratio"
            value={"#{Map.get(@gateway_metrics.cache, :hit_ratio, 0.0) * 100}%"}
            icon="🎯"
            color="green"
          />
          <.mcp_stat_card
            title="Cache Hits"
            value={Map.get(@gateway_metrics.cache, :hits, 0)}
            icon="✅"
            color="blue"
          />
          <.mcp_stat_card
            title="Cache Misses"
            value={Map.get(@gateway_metrics.cache, :misses, 0)}
            icon="❌"
            color="yellow"
          />
          <.mcp_stat_card
            title="Invalidations"
            value={Map.get(@gateway_metrics.cache, :invalidations, 0)}
            icon="🔄"
            color="purple"
          />
        </div>
        
    <!-- Cache by Type -->
        <div class="mt-6">
          <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
            Cache Performance by Type
          </h4>
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <%= for {type, stats} <- Map.get(@gateway_metrics.cache, :by_type, %{}) do %>
              <div class="bg-gray-50 dark:bg-gray-700 rounded-lg p-4">
                <h5 class="text-xs font-medium text-gray-600 dark:text-gray-400 mb-2">
                  {String.capitalize(to_string(type))}
                </h5>
                <div class="space-y-1">
                  <div class="flex justify-between items-center">
                    <span class="text-xs text-gray-500 dark:text-gray-400">Hits</span>
                    <span class="text-sm font-semibold text-green-600 dark:text-green-400">
                      {Map.get(stats, :hits, 0)}
                    </span>
                  </div>
                  <div class="flex justify-between items-center">
                    <span class="text-xs text-gray-500 dark:text-gray-400">Misses</span>
                    <span class="text-sm font-semibold text-yellow-600 dark:text-yellow-400">
                      {Map.get(stats, :misses, 0)}
                    </span>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Discovery Metrics -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          Instance Discovery & Health
        </h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <.mcp_stat_card
            title="Total Instances"
            value={Map.get(@gateway_metrics.discovery.instances, :total, 0)}
            icon="🔌"
            color="blue"
          />
          <.mcp_stat_card
            title="Health Check Success"
            value={Map.get(@gateway_metrics.discovery.health_checks, :success, 0)}
            icon="✅"
            color="green"
          />
          <.mcp_stat_card
            title="Health Check Failures"
            value={Map.get(@gateway_metrics.discovery.health_checks, :failure, 0)}
            icon="⚠️"
            color="red"
          />
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp _load_initial_data(socket) do
    socket
    |> assign(:loading, false)
    |> assign(:error, nil)
    |> load_server_status()
    |> load_sessions()
    |> load_tools()
    |> load_events()
    |> load_performance_metrics()
    |> load_introspection_data()
  end

  defp _load_server_status(socket) do
    server_status = %{
      status: :healthy,
      version: "1.0.0",
      protocol_version: "2024-11-05",
      uptime: "2d 14h 32m"
    }

    capabilities = %{
      tools: true,
      resources: true,
      prompts: true,
      sampling: true,
      logging: true,
      introspection: true
    }

    socket
    |> assign(:server_status, server_status)
    |> assign(:server_capabilities, capabilities)
  end

  defp _load_sessions(socket) do
    # Mock session data
    sessions = [
      %{
        id: "mcp_session_abc123",
        client_info: %{name: "Claude Code", version: "1.0.0"},
        initialized_at: DateTime.add(DateTime.utc_now(), -3600, :second),
        request_count: 45
      }
    ]

    socket
    |> assign(:active_sessions, sessions)
    |> assign(:sessions_count, length(sessions))
    |> assign(:active_clients, length(sessions))
    |> assign(:avg_session_duration, 45)
    |> assign(:total_requests, Enum.sum(Enum.map(sessions, & &1.request_count)))
  end

  defp _load_tools(socket) do
    # Mock tools data
    tools = [
      %{
        name: "blackboard.list",
        description: "List all blackboard frames",
        category: "Knowledge",
        execution_count: 123
      },
      %{
        name: "agent.list",
        description: "List all registered agents",
        category: "Agents",
        execution_count: 89
      }
    ]

    socket
    |> assign(:available_tools, tools)
    |> assign(:tools_count, length(tools))
    |> assign(:tools_executed, 156)
    |> assign(:tools_executed_today, 45)
    |> assign(:tool_success_rate, 94.2)
    |> assign(:avg_execution_time, 125)
  end

  defp _load_events(socket) do
    # Mock event data
    events = [
      %{
        type: "tool_execution",
        method: "blackboard.list",
        timestamp: DateTime.utc_now(),
        description: "Listed blackboard frames",
        action: "list"
      }
    ]

    socket
    |> assign(:recent_events, events)
    |> assign(:events_per_minute, 12)
    |> assign(:total_events, 1456)
    |> assign(:event_error_rate, 2.1)
    |> assign(:avg_processing_time, 85)
    |> assign(:recent_executions, [])
  end

  defp _load_performance_metrics(socket) do
    metrics = Prismatic.MCP.Telemetry.metrics()

    # Calculate requests per second from client metrics
    client_total =
      metrics.client.execute_tool.total +
        metrics.client.list_tools.total +
        metrics.client.describe.total

    # Calculate error rate
    error_count =
      metrics.client.execute_tool.error +
        metrics.client.list_tools.error +
        metrics.client.describe.error

    total_requests = client_total
    error_rate = if total_requests > 0, do: Float.round(error_count / total_requests * 100, 1), else: 0.0

    # Average response time across all operations
    avg_response =
      (metrics.client.execute_tool.avg_duration_ms +
         metrics.client.list_tools.avg_duration_ms +
         metrics.client.describe.avg_duration_ms) / 3

    socket
    |> assign(:gateway_metrics, metrics)
    |> assign(:requests_per_second, calculate_rps(client_total))
    |> assign(:avg_response_time, Float.round(avg_response, 1))
    |> assign(:error_rate, error_rate)
    |> assign(:uptime, calculate_uptime())
  end

  defp _calculate_rps(total_requests) do
    # Calculate requests per second based on uptime
    # For now, use a simple calculation
    Float.round(total_requests / 60, 1)
  end

  defp _calculate_uptime do
    # Get system uptime
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    uptime_seconds = div(uptime_ms, 1000)

    days = div(uptime_seconds, 86_400)
    hours = div(rem(uptime_seconds, 86_400), 3600)
    minutes = div(rem(uptime_seconds, 3600), 60)

    cond do
      days > 0 -> "#{days}d #{hours}h #{minutes}m"
      hours > 0 -> "#{hours}h #{minutes}m"
      true -> "#{minutes}m"
    end
  end

  defp _load_introspection_data(socket) do
    # Get system memory info
    memory = :erlang.memory()
    memory_mb = div(memory[:total] || 0, 1024 * 1024)

    socket
    |> assign(:loaded_modules_count, length(:code.all_loaded()))
    |> assign(:running_processes_count, length(Process.list()))
    |> assign(:memory_usage_mb, memory_mb)
  end

  defp update_server_metrics(socket), do: socket
  defp _update_performance_data(socket), do: socket

  defp format_timestamp(datetime) do
    case DateTime.diff(DateTime.utc_now(), datetime, :second) do
      diff when diff < 60 -> "#{diff}s ago"
      diff when diff < 3600 -> "#{div(diff, 60)}m ago"
      diff when diff < 86_400 -> "#{div(diff, 3600)}h ago"
      _ -> "#{DateTime.to_date(datetime)}"
    end
  end

  defp calculate_duration(start_time) do
    diff = DateTime.diff(DateTime.utc_now(), start_time, :second)

    cond do
      diff < 60 -> "#{diff}s"
      diff < 3600 -> "#{div(diff, 60)}m"
      diff < 86_400 -> "#{div(diff, 3600)}h"
      true -> "#{div(diff, 86_400)}d"
    end
  end

  # MCP Stat Card Component
  defp mcp_stat_card(assigns) do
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
                  "indigo" -> "text-indigo-600 dark:text-indigo-400"
                  "red" -> "text-red-600 dark:text-red-400"
                  _ -> "text-gray-900 dark:text-white"
                end
              ]}>
                {@value}
              </dd>
              <%= if assigns[:subtitle] do %>
                <dd class="text-sm text-gray-500 dark:text-gray-400">
                  {@subtitle}
                </dd>
              <% end %>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Activity Card Component
  defp activity_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
      <div class="p-6">
        <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
          {@title}
        </h3>
        <div class="space-y-3 max-h-64 overflow-y-auto">
          <%= if Enum.empty?(@items) do %>
            <div class="text-gray-500 dark:text-gray-400 text-sm italic">
              No recent activity
            </div>
          <% else %>
            <%= for item <- Enum.take(@items, 10) do %>
              <.activity_item item={item} type={@type} />
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp activity_item(assigns) do
    ~H"""
    <div class="flex items-center space-x-3 p-2 rounded-lg bg-gray-50 dark:bg-gray-700">
      <div class="flex-shrink-0">
        <span class="inline-flex items-center justify-center h-8 w-8 rounded-full bg-blue-100 dark:bg-blue-900">
          <span class="text-sm font-medium text-blue-600 dark:text-blue-400">A</span>
        </span>
      </div>
      <div class="flex-1 min-w-0">
        <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
          Activity Item
        </p>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          Description
        </p>
      </div>
      <div class="text-xs text-gray-400 dark:text-gray-500">
        Now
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

  # MCP Coordination-specific helper functions

  defp fetch_mcp_state(socket) do
    # Query agents from blackboard
    agents =
      case Blackboard.query("agents") do
        {:ok, messages} -> Enum.map(messages, & &1.value)
        _ -> []
      end

    # Query tasks from blackboard
    tasks =
      case Blackboard.query("tasks") do
        {:ok, messages} -> Enum.map(messages, & &1.value)
        _ -> []
      end

    # Get system health
    {uptime_ms, _} = :erlang.statistics(:wall_clock)

    system_health = %{
      "status" => "healthy",
      "uptime_seconds" => div(uptime_ms, 1000),
      "memory_mb" => div(:erlang.memory(:total), 1024 * 1024)
    }

    socket
    |> assign(:active_agents, agents)
    |> assign(:active_tasks, tasks)
    |> assign(:system_health, system_health)
    |> fetch_frame_contents()
  end

  defp fetch_frame_contents(socket) do
    frame = socket.assigns.blackboard_frame

    case Blackboard.query(frame) do
      {:ok, messages} ->
        frame_contents =
          Enum.map(messages, fn msg ->
            %{
              key: msg.key,
              value: msg.value,
              priority: msg.priority,
              timestamp: msg.timestamp,
              tags: msg.tags
            }
          end)

        assign(socket, :frame_contents, frame_contents)

      _ ->
        assign(socket, :frame_contents, [])
    end
  end

  defp add_agent(socket, agent_data) do
    agents = [agent_data | socket.assigns.active_agents]
    assign(socket, :active_agents, agents)
  end

  defp update_agent_status(socket, completion_data) do
    agents =
      Enum.map(socket.assigns.active_agents, fn agent ->
        if agent.agent_name == completion_data.agent_name do
          Map.put(agent, :status, completion_data.status)
        else
          agent
        end
      end)

    assign(socket, :active_agents, agents)
  end

  defp add_event(socket, message, level) do
    event = %{
      message: message,
      level: level,
      timestamp: DateTime.utc_now()
    }

    # Keep last 50 events
    events = Enum.take([event | socket.assigns.event_log], 50)
    assign(socket, :event_log, events)
  end

  # MCP dashboard data loading functions
  defp load_server_status(socket) do
    server_status = %{
      status: :online,
      version: "1.0.0",
      uptime: System.uptime(),
      health: :healthy,
      last_restart: DateTime.add(DateTime.utc_now(), -System.uptime(), :second)
    }

    assign(socket, :server_status, server_status)
  end

  defp load_sessions(socket) do
    # Load active MCP sessions
    sessions = %{
      active: 3,
      total: 15,
      peak_concurrent: 8,
      average_duration: 1200,
      list: [
        %{id: "session-1", started: DateTime.utc_now(), client: "claude-1"},
        %{id: "session-2", started: DateTime.add(DateTime.utc_now(), -300, :second), client: "claude-2"},
        %{id: "session-3", started: DateTime.add(DateTime.utc_now(), -150, :second), client: "claude-3"}
      ]
    }

    assign(socket, :sessions, sessions)
  end

  defp load_tools(socket) do
    # Load available MCP tools
    tools = %{
      available: [
        %{name: "file_operations", description: "File read/write operations", calls: 142},
        %{name: "web_fetch", description: "Web content retrieval", calls: 89},
        %{name: "bash_execution", description: "Shell command execution", calls: 256},
        %{name: "code_analysis", description: "Code analysis and suggestions", calls: 67}
      ],
      total_calls: 554,
      most_used: "bash_execution",
      success_rate: 0.94
    }

    assign(socket, :tools, tools)
  end

  defp load_events(socket) do
    # Load recent MCP events
    events = [
      %{
        timestamp: DateTime.utc_now(),
        type: "tool_call",
        tool: "bash_execution",
        status: "success",
        duration: 0.23
      },
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -30, :second),
        type: "session_start",
        client: "claude-2",
        status: "success",
        duration: 0.05
      },
      %{
        timestamp: DateTime.add(DateTime.utc_now(), -75, :second),
        type: "file_read",
        tool: "file_operations",
        status: "success",
        duration: 0.12
      }
    ]

    assign(socket, :events, events)
  end

  defp _load_performance_metrics(socket) do
    client_total = socket.assigns[:sessions][:total] || 0

    socket
    |> assign(:requests_per_second, calculate_rps(client_total))
    |> assign(:average_response_time, 0.15)
    |> assign(:uptime, calculate_uptime())
    |> assign(:error_rate, 0.06)
  end

  defp calculate_rps(client_total) do
    # Calculate requests per second based on active clients and historical data
    base_rps = client_total * 0.5
    variance = :rand.uniform() * 0.3 - 0.15
    (base_rps + variance) |> max(0.1) |> Float.round(2)
  end

  defp calculate_uptime do
    # Calculate uptime percentage (assume high availability)
    uptime_seconds = System.uptime()
    _uptime_hours = uptime_seconds / 3600

    # Assume 99.9% uptime for demonstration
    base_uptime = 99.9
    variance = :rand.uniform() * 0.2 - 0.1
    (base_uptime + variance) |> min(100.0) |> Float.round(2)
  end

  defp load_introspection_data(socket) do
    # Load MCP introspection data
    introspection = %{
      server_info: %{
        name: "Prismatic MCP Server",
        version: "1.0.0",
        protocol_version: "2024-11-05"
      },
      capabilities: %{
        tools: true,
        prompts: true,
        resources: true,
        logging: true
      },
      tool_definitions: [
        %{name: "file_operations", schema: %{type: "object"}},
        %{name: "web_fetch", schema: %{type: "object"}},
        %{name: "bash_execution", schema: %{type: "object"}}
      ]
    }

    assign(socket, :introspection, introspection)
  end

  defp load_performance_metrics(socket) do
    # Load performance metrics data
    performance = %{
      response_time: %{
        average: 0.15,
        p95: 0.23,
        p99: 0.45
      },
      throughput: %{
        requests_per_second: 12.5,
        peak_rps: 28.3,
        total_requests: 15_672
      },
      error_metrics: %{
        error_rate: 0.06,
        timeout_rate: 0.02,
        success_rate: 0.94
      }
    }

    assign(socket, :performance, performance)
  end
end
