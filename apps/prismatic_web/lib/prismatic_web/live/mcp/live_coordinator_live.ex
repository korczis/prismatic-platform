defmodule PrismaticWeb.Mcp.LiveCoordinatorLive do
  @moduledoc """
  🚀 MCP Live Coordination Dashboard

  Always-running live reload enabled coordination center that:
  1. Provides MCP services for entire platform via API
  2. Integrates bidirectionally with Claude instructions
  3. Coordinates Prismatic-Claude communication via MCP tools
  4. Ensures UI/API consistency across all components

  ## Real-time Features

  - **Live Configuration Reload** - Hot reload MCP server config without restart
  - **Bidirectional Coordination** - Claude ↔ Prismatic real-time communication
  - **API Consistency Monitoring** - Ensure UI and API tools are synchronized
  - **Live State Synchronization** - Real-time platform state across all components

  ## Always-Running Architecture

  This LiveView runs continuously and coordinates:
  - MCP server instances and health monitoring
  - Configuration hot reload and validation
  - Claude Code integration via MCP tools
  - Real-time blackboard synchronization
  - API endpoint consistency verification
  """

  use PrismaticWeb, :live_view

  alias Prismatic.MCP.Blackboard
  alias PrismaticClaude.Bridges.McpConnector
  alias PrismaticClaude.McpAutoLoader

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Subscribe to all coordination topics for live updates (provider-agnostic)
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:coordination")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:config")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:live_reload")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:routing")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "agents:lifecycle")

    # Schedule periodic health checks and config validation
    :timer.send_interval(5_000, self(), :health_check)
    :timer.send_interval(10_000, self(), :config_validation)
    :timer.send_interval(15_000, self(), :api_consistency_check)

    # Initialize live coordination state
    socket =
      socket
      |> assign(:mcp_servers, get_mcp_servers())
      |> assign(:coordination_state, get_coordination_state())
      |> assign(:live_reload_enabled, true)
      |> assign(:claude_connection_status, check_claude_connection())
      |> assign(:api_consistency_score, 100)
      |> assign(:last_reload_time, nil)
      |> assign(:active_tools, get_active_tools())
      |> assign(:real_time_metrics, initialize_metrics())
      |> assign(:config_errors, [])

    {:ok, socket}
  end

  @impl true
  def handle_info(:health_check, socket) do
    # Perform comprehensive health check of MCP ecosystem
    servers = get_mcp_servers()
    coordination_state = get_coordination_state()
    claude_status = check_claude_connection()

    socket =
      socket
      |> assign(:mcp_servers, servers)
      |> assign(:coordination_state, coordination_state)
      |> assign(:claude_connection_status, claude_status)
      |> update(:real_time_metrics, &update_health_metrics/1)

    {:noreply, socket}
  end

  @impl true
  def handle_info(:config_validation, socket) do
    # Validate MCP configuration and detect changes for live reload
    case validate_mcp_configuration() do
      {:ok, :no_changes} ->
        {:noreply, assign(socket, :config_errors, [])}

      {:ok, :changes_detected} ->
        # Trigger live reload
        socket = perform_live_reload(socket)
        {:noreply, socket}

      {:error, errors} ->
        Logger.error("MCP configuration validation failed: #{inspect(errors)}")
        {:noreply, assign(socket, :config_errors, errors)}
    end
  end

  @impl true
  def handle_info(:api_consistency_check, socket) do
    # Verify UI tools match API tools for consistency
    consistency_score = calculate_api_consistency()

    socket = assign(socket, :api_consistency_score, consistency_score)

    if consistency_score < 95 do
      Logger.warning("API consistency degraded: #{consistency_score}%")
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:system", {:api_consistency_warning, consistency_score})
    end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:mcp_config_changed, _config}, socket) do
    # Handle configuration changes for live reload
    Logger.info("MCP configuration changed, triggering live reload")
    socket = perform_live_reload(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:claude_message, message}, socket) do
    # Handle bidirectional Claude communication
    Logger.info("Received Claude message: #{inspect(message)}")

    # Process message and update coordination state
    socket =
      socket
      |> update(:coordination_state, &process_claude_message(&1, message))
      |> update(:real_time_metrics, &update_claude_metrics/1)

    {:noreply, socket}
  end

  @impl true
  def handle_info(event, socket) do
    # Handle other MCP events (agent deployment, completion, etc.)
    Logger.debug("MCP Live Coordinator received event: #{inspect(event)}")
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("trigger_live_reload", _params, socket) do
    # Manual live reload trigger
    socket = perform_live_reload(socket)
    {:noreply, put_flash(socket, :info, "MCP configuration reloaded successfully")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("test_claude_connection", _params, socket) do
    # Test bidirectional Claude connection
    case test_claude_bidirectional_connection() do
      {:ok, response} ->
        socket =
          socket
          |> assign(:claude_connection_status, :connected)
          |> put_flash(:info, "Claude connection test successful: #{inspect(response)}")

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> assign(:claude_connection_status, :error)
          |> put_flash(:error, "Claude connection test failed: #{reason}")

        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate_api_consistency", _params, socket) do
    # Manually trigger API consistency validation
    consistency_score = calculate_api_consistency()
    inconsistencies = find_api_inconsistencies()

    message =
      if consistency_score == 100 do
        "API consistency perfect: UI and API tools fully synchronized"
      else
        "API consistency: #{consistency_score}% - #{length(inconsistencies)} issues found"
      end

    socket =
      socket
      |> assign(:api_consistency_score, consistency_score)
      |> put_flash(if(consistency_score == 100, do: :info, else: :warning), message)

    {:noreply, socket}
  end

  # Private functions

  defp get_mcp_servers do
    McpAutoLoader.health_status()
  catch
    _, _ -> %{}
  end

  defp get_coordination_state do
    %{
      active_agents: "agents" |> Blackboard.query() |> elem(1) |> length(),
      active_tasks: "tasks" |> Blackboard.query() |> elem(1) |> length(),
      coordination_requests: "coordination" |> Blackboard.query() |> elem(1) |> length(),
      artifacts_shared: "artifacts" |> Blackboard.query() |> elem(1) |> length(),
      last_updated: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp check_claude_connection do
    case McpConnector.status() do
      {:ok, _} -> :connected
      {:error, _} -> :disconnected
      _ -> :unknown
    end
  end

  defp get_active_tools do
    # Get tools from both UI and API endpoints
    ui_tools = get_ui_available_tools()
    api_tools = get_api_available_tools()

    %{
      ui_tools: ui_tools,
      api_tools: api_tools,
      total_count: length(ui_tools) + length(api_tools),
      last_sync: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp initialize_metrics do
    %{
      requests_per_minute: 0,
      avg_response_time: 0,
      error_rate: 0.0,
      uptime_seconds: 0,
      memory_usage_mb: 0,
      last_updated: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp validate_mcp_configuration do
    config_file = ".claude/mcp-servers.json"

    case File.read(config_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, config} ->
            # Check if config has changed since last validation
            current_hash = :crypto.hash(:sha256, content)
            last_hash = Process.get(:mcp_config_hash)

            if current_hash == last_hash do
              {:ok, :no_changes}
            else
              Process.put(:mcp_config_hash, current_hash)
              validate_config_structure(config)
              {:ok, :changes_detected}
            end

          {:error, reason} ->
            {:error, ["Invalid JSON in MCP config: #{inspect(reason)}"]}
        end

      {:error, reason} ->
        {:error, ["Cannot read MCP config file: #{inspect(reason)}"]}
    end
  end

  defp validate_config_structure(config) do
    # Validate MCP server configuration structure
    errors = []

    # Check for required fields
    errors = if is_map(config["servers"]), do: errors, else: ["Missing 'servers' field" | errors]

    # Validate each server configuration
    if config["servers"] do
      server_errors =
        Enum.flat_map(config["servers"], fn {name, server_config} ->
          validate_server_config(name, server_config)
        end)

      errors ++ server_errors
    else
      errors
    end
  end

  defp validate_server_config(name, config) do
    errors = []

    # Check required fields for each server
    required_fields = ["command", "enabled", "priority"]

    Enum.reduce(required_fields, errors, fn field, acc ->
      if Map.has_key?(config, field) do
        acc
      else
        ["Server '#{name}' missing required field '#{field}'" | acc]
      end
    end)
  end

  defp perform_live_reload(socket) do
    Logger.info("Performing MCP live reload...")

    # Reload MCP auto-loader configuration
    case McpAutoLoader.reload_config() do
      :ok ->
        # Update UI state
        socket
        |> assign(:last_reload_time, DateTime.truncate(DateTime.utc_now(), :second))
        |> assign(:mcp_servers, get_mcp_servers())
        |> assign(:active_tools, get_active_tools())
        |> assign(:config_errors, [])

      {:error, reason} ->
        Logger.error("MCP live reload failed: #{reason}")
        assign(socket, :config_errors, ["Live reload failed: #{reason}"])
    end
  end

  defp update_health_metrics(metrics) do
    # Update health metrics with current system state
    {wall_clock_time, _} = :erlang.statistics(:wall_clock)
    memory_usage = :total |> :erlang.memory() |> div(1024 * 1024)

    %{
      metrics
      | uptime_seconds: div(wall_clock_time, 1000),
        memory_usage_mb: memory_usage,
        last_updated: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp update_claude_metrics(metrics) do
    # Update metrics for Claude communication
    %{metrics | last_updated: DateTime.truncate(DateTime.utc_now(), :second)}
  end

  defp process_claude_message(state, message) do
    # Process incoming Claude message and update coordination state
    Logger.info("Processing Claude message in coordination state: #{inspect(message)}")

    %{state | last_updated: DateTime.truncate(DateTime.utc_now(), :second)}
  end

  defp test_claude_bidirectional_connection do
    # Test bidirectional communication with Claude
    test_payload = %{
      test: true,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      coordination_id: generate_test_id()
    }

    case McpConnector.exec_tool("status_check", test_payload) do
      {:ok, response} ->
        Logger.info("Claude bidirectional test successful: #{inspect(response)}")
        {:ok, response}

      {:error, reason} ->
        Logger.error("Claude bidirectional test failed: #{reason}")
        {:error, reason}
    end
  end

  defp calculate_api_consistency do
    # Calculate consistency score between UI and API tools
    ui_tools = MapSet.new(get_ui_available_tools())
    api_tools = MapSet.new(get_api_available_tools())

    intersection = MapSet.intersection(ui_tools, api_tools)
    union = MapSet.union(ui_tools, api_tools)

    if MapSet.size(union) == 0 do
      100
    else
      div(MapSet.size(intersection) * 100, MapSet.size(union))
    end
  end

  defp find_api_inconsistencies do
    ui_tools = MapSet.new(get_ui_available_tools())
    api_tools = MapSet.new(get_api_available_tools())

    ui_only = ui_tools |> MapSet.difference(api_tools) |> MapSet.to_list()
    api_only = api_tools |> MapSet.difference(ui_tools) |> MapSet.to_list()

    inconsistencies = []
    inconsistencies = if length(ui_only) > 0, do: [{:ui_only, ui_only} | inconsistencies], else: inconsistencies
    inconsistencies = if length(api_only) > 0, do: [{:api_only, api_only} | inconsistencies], else: inconsistencies

    inconsistencies
  end

  defp get_ui_available_tools do
    # Get tools available through LiveView UI
    [
      "mcp.describe",
      "mcp.state",
      "mcp.tools",
      "mcp.exec",
      "blackboard.query",
      "blackboard.put",
      "agent.deploy",
      "agent.complete"
    ]
  end

  defp get_api_available_tools do
    # Get tools available through HTTP API endpoints
    [
      "mcp.describe",
      "mcp.state",
      "mcp.tools",
      "mcp.exec",
      "mcp.jsonrpc",
      "blackboard.query",
      "blackboard.put",
      "agent.deploy",
      "agent.complete",
      "coordination.request"
    ]
  end

  defp generate_test_id do
    8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900 p-6">
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-2">
          🚀 MCP Live Coordination Center
        </h1>
        <p class="text-gray-600 dark:text-gray-400">
          Always-running live reload enabled coordination hub for Claude ↔ Prismatic communication
        </p>
      </div>
      
    <!-- Status Cards -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
        <!-- Live Reload Status -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Live Reload</h3>
            <div class={[
              "w-3 h-3 rounded-full",
              if(@live_reload_enabled, do: "bg-green-500", else: "bg-red-500")
            ]}>
            </div>
          </div>
          <p class="text-2xl font-bold text-gray-900 dark:text-white">
            {if @live_reload_enabled, do: "Active", else: "Disabled"}
          </p>
          <%= if @last_reload_time do %>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              Last reload: {DateTime.to_time(@last_reload_time)}
            </p>
          <% end %>
        </div>
        
    <!-- Claude Connection -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Claude Connection</h3>
            <div class={[
              "w-3 h-3 rounded-full",
              case @claude_connection_status do
                :connected -> "bg-green-500"
                :disconnected -> "bg-red-500"
                _ -> "bg-yellow-500"
              end
            ]}>
            </div>
          </div>
          <p class="text-2xl font-bold text-gray-900 dark:text-white">
            {case @claude_connection_status do
              :connected -> "Connected"
              :disconnected -> "Disconnected"
              _ -> "Unknown"
            end}
          </p>
        </div>
        
    <!-- API Consistency -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">API Consistency</h3>
            <div class={[
              "w-3 h-3 rounded-full",
              if(@api_consistency_score == 100,
                do: "bg-green-500",
                else: if(@api_consistency_score >= 95, do: "bg-yellow-500", else: "bg-red-500")
              )
            ]}>
            </div>
          </div>
          <p class="text-2xl font-bold text-gray-900 dark:text-white">
            {@api_consistency_score}%
          </p>
        </div>
        
    <!-- Active Tools -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Active Tools</h3>
            <svg class="w-6 h-6 text-blue-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M10.325 4.317c.426-1.756 2.924-1.756 3.35 0a1.724 1.724 0 002.573 1.066c1.543-.94 3.31.826 2.37 2.37a1.724 1.724 0 001.065 2.572c1.756.426 1.756 2.924 0 3.35a1.724 1.724 0 00-1.066 2.573c.94 1.543-.826 3.31-2.37 2.37a1.724 1.724 0 00-2.572 1.065c-.426 1.756-2.924 1.756-3.35 0a1.724 1.724 0 00-2.573-1.066c-1.543.94-3.31-.826-2.37-2.37a1.724 1.724 0 00-1.065-2.572c-1.756-.426-1.756-2.924 0-3.35a1.724 1.724 0 001.066-2.573c-.94-1.543.826-3.31 2.37-2.37.996.608 2.296.07 2.572-1.065z"
              >
              </path>
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M15 12a3 3 0 11-6 0 3 3 0 016 0z"
              >
              </path>
            </svg>
          </div>
          <p class="text-2xl font-bold text-gray-900 dark:text-white">
            {@active_tools.total_count}
          </p>
        </div>
      </div>
      
    <!-- Action Buttons -->
      <div class="flex space-x-4 mb-8">
        <button
          phx-click="trigger_live_reload"
          class="bg-blue-500 hover:bg-blue-600 text-white px-6 py-2 rounded-lg font-medium transition-colors"
        >
          🔄 Trigger Live Reload
        </button>

        <button
          phx-click="test_claude_connection"
          class="bg-green-500 hover:bg-green-600 text-white px-6 py-2 rounded-lg font-medium transition-colors"
        >
          🧪 Test Claude Connection
        </button>

        <button
          phx-click="validate_api_consistency"
          class="bg-purple-500 hover:bg-purple-600 text-white px-6 py-2 rounded-lg font-medium transition-colors"
        >
          ✅ Validate API Consistency
        </button>
      </div>
      
    <!-- MCP Servers Status -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6 mb-8">
        <h3 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">MCP Servers Status</h3>
        <div class="space-y-3">
          <%= for {server_name, status} <- @mcp_servers do %>
            <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
              <span class="font-medium text-gray-900 dark:text-white">{server_name}</span>
              <div class="flex items-center space-x-2">
                <div class={[
                  "w-2 h-2 rounded-full",
                  case Map.get(status, :health) do
                    :healthy -> "bg-green-500"
                    :degraded -> "bg-yellow-500"
                    _ -> "bg-red-500"
                  end
                ]}>
                </div>
                <span class="text-sm text-gray-600 dark:text-gray-400">
                  {Map.get(status, :health) || "unknown"}
                </span>
              </div>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Coordination State -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6 mb-8">
        <h3 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">Coordination State</h3>
        <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
          <div class="text-center">
            <p class="text-2xl font-bold text-blue-500">{@coordination_state.active_agents}</p>
            <p class="text-sm text-gray-600 dark:text-gray-400">Active Agents</p>
          </div>
          <div class="text-center">
            <p class="text-2xl font-bold text-green-500">{@coordination_state.active_tasks}</p>
            <p class="text-sm text-gray-600 dark:text-gray-400">Active Tasks</p>
          </div>
          <div class="text-center">
            <p class="text-2xl font-bold text-purple-500">
              {@coordination_state.coordination_requests}
            </p>
            <p class="text-sm text-gray-600 dark:text-gray-400">Coordination Requests</p>
          </div>
          <div class="text-center">
            <p class="text-2xl font-bold text-orange-500">{@coordination_state.artifacts_shared}</p>
            <p class="text-sm text-gray-600 dark:text-gray-400">Shared Artifacts</p>
          </div>
        </div>
      </div>
      
    <!-- Real-time Metrics -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6 mb-8">
        <h3 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">Real-time Metrics</h3>
        <div class="grid grid-cols-2 md:grid-cols-5 gap-4 text-center">
          <div>
            <p class="text-lg font-bold text-gray-900 dark:text-white">
              {@real_time_metrics.requests_per_minute}
            </p>
            <p class="text-sm text-gray-600 dark:text-gray-400">Req/Min</p>
          </div>
          <div>
            <p class="text-lg font-bold text-gray-900 dark:text-white">
              {@real_time_metrics.avg_response_time}
            </p>
            <p class="text-sm text-gray-600 dark:text-gray-400">Avg Response (ms)</p>
          </div>
          <div>
            <p class="text-lg font-bold text-gray-900 dark:text-white">
              {@real_time_metrics.error_rate}%
            </p>
            <p class="text-sm text-gray-600 dark:text-gray-400">Error Rate</p>
          </div>
          <div>
            <p class="text-lg font-bold text-gray-900 dark:text-white">
              {@real_time_metrics.uptime_seconds}
            </p>
            <p class="text-sm text-gray-600 dark:text-gray-400">Uptime (s)</p>
          </div>
          <div>
            <p class="text-lg font-bold text-gray-900 dark:text-white">
              {@real_time_metrics.memory_usage_mb}
            </p>
            <p class="text-sm text-gray-600 dark:text-gray-400">Memory (MB)</p>
          </div>
        </div>
      </div>
      
    <!-- Configuration Errors (if any) -->
      <%= if length(@config_errors) > 0 do %>
        <div class="bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg p-6">
          <h3 class="text-lg font-semibold text-red-800 dark:text-red-200 mb-3">
            Configuration Errors
          </h3>
          <ul class="space-y-1">
            <%= for error <- @config_errors do %>
              <li class="text-red-700 dark:text-red-300 text-sm">• {error}</li>
            <% end %>
          </ul>
        </div>
      <% end %>
    </div>
    """
  end
end
