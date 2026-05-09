defmodule PrismaticClaude.Application do
  @moduledoc """
  Lightweight supervisor pro .claude bridge. Nezávislé na Prismatic.*.

  ## MCP Integration

  This application includes MCP (Model Context Protocol) auto-loading and bridge components:

  - `PrismaticClaude.McpAutoLoader` - Automatic MCP server discovery and loading
  - `PrismaticClaude.Bridges.McpConnector` - Bidirectional bridge to Prismatic MCP server

  ## Infrastructure Components

  - `PrismaticClaude.Launcher` - Agent run lifecycle management with ETS tracking
  - `PrismaticClaude.RuntimeAdapter` - Unified runtime execution interface
  - `PrismaticClaude.Replay.Aggregator` - Analytics and reporting for agent executions

  ## Usage

      # Check MCP status
      mix mcp.status

      # Load MCP servers
      mix mcp.load

      # Validate configuration
      mix mcp.config --validate

      # Manage agent runs
      {:ok, run_id} = PrismaticClaude.Launcher.start_run(%{agent_id: "agent-123"})
      {:ok, status} = PrismaticClaude.Launcher.get_run_status(run_id)
  """
  use Application
  require Logger

  @spec start(term(), term()) :: term()
  @impl true
  def start(_type, _args) do
    if auto_start_enabled?() do
      start_supervised()
    else
      Logger.info(
        "[PrismaticClaude] Skipping auto-start (set START_PRISMATIC_CLAUDE=true or " <>
          "config :prismatic_claude, :auto_start, true to enable)"
      )

      Supervisor.start_link([], strategy: :one_for_one, name: __MODULE__)
    end
  end

  defp auto_start_enabled? do
    System.get_env("START_PRISMATIC_CLAUDE") == "true" or
      Application.get_env(:prismatic_claude, :auto_start, true) == true
  end

  defp start_supervised do
    children = [
      {Task.Supervisor, name: PrismaticClaude.TaskSup},
      {Finch, name: PrismaticClaude.Finch},
      PrismaticClaude.Blackboard,
      # Launcher: Agent run lifecycle management (depends on TaskSup)
      PrismaticClaude.Launcher,
      # Stack-Based Conversation Mode: P0 ABSOLUTE ENFORCEMENT
      PrismaticClaude.StackConversation,
      # Session Lifecycle: Universal Autonomous Evolution Protocol
      PrismaticClaude.SessionLifecycle,
      # MCP Auto-Loader: Automatic MCP server discovery and loading
      PrismaticClaude.McpAutoLoader,
      # MCP Connector: Bidirectional bridge to Prismatic MCP server
      PrismaticClaude.Bridges.McpConnector,
      # AIAD Hot-Reload: Zero-downtime ecosystem reload capability
      PrismaticClaude.AiadHotReload,
      # Resource Registry: Dynamic .claude/.aiad loading with ETS storage
      PrismaticClaude.ResourceRegistry,
      # Biological Systems - Mycelial Organism
      PrismaticClaude.NutrientFlow,
      PrismaticClaude.Energy,
      PrismaticClaude.Symbiosis
    ]

    result = Supervisor.start_link(children, strategy: :one_for_one, name: __MODULE__)

    # Attach Mendel telemetry handler
    PrismaticClaude.Mendel.TelemetryHandler.attach!()

    # Attach MCP telemetry handler
    attach_mcp_telemetry()

    # Attach Launcher telemetry handler
    attach_launcher_telemetry()

    # Attach Session Lifecycle telemetry handler
    attach_session_lifecycle_telemetry()

    # Attach Resource Registry telemetry handler
    attach_resource_registry_telemetry()

    result
  end

  defp attach_mcp_telemetry do
    events = [
      [:prismatic_claude, :mcp_auto_loader, :servers_loaded],
      [:prismatic_claude, :mcp_auto_loader, :server_loaded],
      [:prismatic_claude, :mcp_auto_loader, :server_failed],
      [:prismatic_claude, :mcp_connector, :connected],
      [:prismatic_claude, :mcp_connector, :tool_executed],
      [:prismatic_claude, :mcp_connector, :tool_failed]
    ]

    :telemetry.attach_many(
      "prismatic-claude-mcp-handler",
      events,
      &__MODULE__.handle_mcp_event/4,
      nil
    )
  end

  @spec handle_mcp_event(list(atom()), term(), term(), term()) :: :ok
  def handle_mcp_event([:prismatic_claude, :mcp_auto_loader, :servers_loaded], measurements, metadata, _config) do
    require Logger
    Logger.info("[MCP] Loaded #{metadata.count} MCP servers in #{Map.get(measurements, :timestamp)}ms")
  end

  def handle_mcp_event([:prismatic_claude, :mcp_auto_loader, :server_loaded], _measurements, metadata, _config) do
    require Logger
    Logger.info("[MCP] ✓ Server loaded: #{metadata.server}")
  end

  def handle_mcp_event([:prismatic_claude, :mcp_auto_loader, :server_failed], _measurements, metadata, _config) do
    require Logger
    Logger.warning("[MCP] ✗ Server failed: #{metadata.server} - #{inspect(metadata.reason)}")
  end

  def handle_mcp_event([:prismatic_claude, :mcp_connector, :connected], _measurements, _metadata, _config) do
    require Logger
    Logger.info("[MCP] Connected to Prismatic MCP server")
  end

  def handle_mcp_event([:prismatic_claude, :mcp_connector, :tool_executed], _measurements, metadata, _config) do
    require Logger
    Logger.debug("[MCP] Executed tool: #{metadata.tool}")
  end

  def handle_mcp_event([:prismatic_claude, :mcp_connector, :tool_failed], _measurements, metadata, _config) do
    require Logger
    Logger.warning("[MCP] Tool execution failed: #{metadata.tool} - #{inspect(metadata.reason)}")
  end

  def handle_mcp_event(_event, _measurements, _metadata, _config) do
    # NMND_IMPLEMENTATION_REQUIRED: Implement proper function logic
  :ok
  end

  defp attach_launcher_telemetry do
    events = [
      [:prismatic_claude, :launcher, :run_started],
      [:prismatic_claude, :launcher, :run_completed],
      [:prismatic_claude, :launcher, :run_failed],
      [:prismatic_claude, :launcher, :run_cancelled]
    ]

    :telemetry.attach_many(
      "prismatic-claude-launcher-handler",
      events,
      &__MODULE__.handle_launcher_event/4,
      nil
    )
  end

  @spec handle_launcher_event(list(atom()), term(), term(), term()) :: :ok
  def handle_launcher_event([:prismatic_claude, :launcher, :run_started], _measurements, metadata, _config) do
    require Logger
    Logger.info("[Launcher] ▶ Run started: #{metadata.run_id} (agent: #{Map.get(metadata, :agent_id)})")
  end

  def handle_launcher_event([:prismatic_claude, :launcher, :run_completed], measurements, metadata, _config) do
    require Logger
    duration_ms = Map.get(measurements, :duration_ms, 0)
    Logger.info("[Launcher] ✓ Run completed: #{metadata.run_id} (#{duration_ms}ms)")
  end

  def handle_launcher_event([:prismatic_claude, :launcher, :run_failed], _measurements, metadata, _config) do
    require Logger
    Logger.warning("[Launcher] ✗ Run failed: #{metadata.run_id} - #{inspect(Map.get(metadata, :error))}")
  end

  def handle_launcher_event([:prismatic_claude, :launcher, :run_cancelled], _measurements, metadata, _config) do
    require Logger
    Logger.info("[Launcher] ⊗ Run cancelled: #{metadata.run_id}")
  end

  def handle_launcher_event(_event, _measurements, _metadata, _config) do
    # NMND_IMPLEMENTATION_REQUIRED: Implement proper function logic
  :ok
  end

  defp attach_session_lifecycle_telemetry do
    events = [
      [:prismatic_claude, :session_lifecycle, :started],
      [:prismatic_claude, :session_lifecycle, :hook, :start],
      [:prismatic_claude, :session_lifecycle, :hook, :stop],
      [:prismatic_claude, :session_lifecycle, :hook, :exception],
      [:prismatic_claude, :session_lifecycle, :event, :triggered],
      [:prismatic_claude, :session_lifecycle, :circuit_breaker, :opened],
      [:prismatic_claude, :session_lifecycle, :circuit_breaker, :closed],
      [:prismatic_claude, :session_lifecycle, :circuit_breaker, :half_open]
    ]

    :telemetry.attach_many(
      "prismatic-claude-session-lifecycle-handler",
      events,
      &__MODULE__.handle_session_lifecycle_event/4,
      nil
    )
  end

  @spec handle_session_lifecycle_event(list(atom()), term(), term(), term()) :: :ok
  def handle_session_lifecycle_event(
        [:prismatic_claude, :session_lifecycle, :started],
        _measurements,
        metadata,
        _config
      ) do
    require Logger
    Logger.info("[SessionLifecycle] Session started: #{Map.get(metadata, :session_id, "unknown")}")
  end

  def handle_session_lifecycle_event(
        [:prismatic_claude, :session_lifecycle, :hook, :start],
        _measurements,
        metadata,
        _config
      ) do
    require Logger
    Logger.debug("[SessionLifecycle] Hook #{metadata.hook_id} starting for #{metadata.event}")
  end

  def handle_session_lifecycle_event(
        [:prismatic_claude, :session_lifecycle, :hook, :stop],
        measurements,
        metadata,
        _config
      ) do
    require Logger
    duration = Map.get(measurements, :duration_ms, 0)
    Logger.debug("[SessionLifecycle] Hook #{metadata.hook_id} completed in #{duration}ms")
  end

  def handle_session_lifecycle_event(
        [:prismatic_claude, :session_lifecycle, :hook, :exception],
        _measurements,
        metadata,
        _config
      ) do
    require Logger
    Logger.warning("[SessionLifecycle] Hook #{metadata.hook_id} failed: #{metadata.error}")
  end

  def handle_session_lifecycle_event(
        [:prismatic_claude, :session_lifecycle, :event, :triggered],
        _measurements,
        metadata,
        _config
      ) do
    require Logger
    Logger.debug("[SessionLifecycle] Event #{metadata.event} triggered for session #{metadata.session_id}")
  end

  def handle_session_lifecycle_event(
        [:prismatic_claude, :session_lifecycle, :circuit_breaker, :opened],
        _measurements,
        metadata,
        _config
      ) do
    require Logger
    Logger.warning("[SessionLifecycle] Circuit breaker OPENED for hook #{metadata.hook_id}")
  end

  def handle_session_lifecycle_event(
        [:prismatic_claude, :session_lifecycle, :circuit_breaker, :closed],
        _measurements,
        metadata,
        _config
      ) do
    require Logger
    Logger.info("[SessionLifecycle] Circuit breaker closed for hook #{metadata.hook_id}")
  end

  def handle_session_lifecycle_event(
        [:prismatic_claude, :session_lifecycle, :circuit_breaker, :half_open],
        _measurements,
        metadata,
        _config
      ) do
    require Logger
    Logger.debug("[SessionLifecycle] Circuit breaker half-open for hook #{metadata.hook_id}")
  end

  def handle_session_lifecycle_event(_event, _measurements, _metadata, _config) do
    # NMND_IMPLEMENTATION_REQUIRED: Implement proper function logic
  :ok
  end

  defp attach_resource_registry_telemetry do
    events = [
      [:prismatic_claude, :resource_registry, :scan_complete]
    ]

    :telemetry.attach_many(
      "prismatic-claude-resource-registry-handler",
      events,
      &__MODULE__.handle_resource_registry_event/4,
      nil
    )
  end

  @spec handle_resource_registry_event(list(atom()), term(), term(), term()) :: :ok
  def handle_resource_registry_event(
        [:prismatic_claude, :resource_registry, :scan_complete],
        measurements,
        metadata,
        _config
      ) do
    require Logger
    duration_ms = Map.get(measurements, :duration_ms, 0)
    total_loaded = Map.get(measurements, :total_loaded, 0)
    total_errors = Map.get(measurements, :total_errors, 0)

    agents_count = Map.get(metadata, :agents_count, 0)
    commands_count = Map.get(metadata, :commands_count, 0)
    policies_count = Map.get(metadata, :policies_count, 0)
    workflows_count = Map.get(metadata, :workflows_count, 0)
    sessions_count = Map.get(metadata, :sessions_count, 0)
    metadata_count = Map.get(metadata, :metadata_count, 0)

    Logger.info("[ResourceRegistry] Scan completed: #{total_loaded} resources loaded (#{agents_count} agents, #{commands_count} commands, #{policies_count} policies, #{workflows_count} workflows, #{sessions_count} sessions, #{metadata_count} metadata) in #{duration_ms}ms, #{total_errors} errors")
  end

  def handle_resource_registry_event(_event, _measurements, _metadata, _config) do
    # NMND_IMPLEMENTATION_REQUIRED: Implement proper function logic
  :ok
  end

end
