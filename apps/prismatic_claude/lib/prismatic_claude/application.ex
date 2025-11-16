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

  @impl true
  @spec start(term(), term()) :: term()
  def start(_type, _args) do
    children = [
      {Task.Supervisor, name: PrismaticClaude.TaskSup},
      {Finch, name: PrismaticClaude.Finch},
      PrismaticClaude.Blackboard,
      # Launcher: Agent run lifecycle management (depends on TaskSup)
      PrismaticClaude.Launcher,
      # MCP Auto-Loader: Automatic MCP server discovery and loading
      PrismaticClaude.McpAutoLoader,
      # MCP Connector: Bidirectional bridge to Prismatic MCP server
      PrismaticClaude.Bridges.McpConnector,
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

  @spec handle_mcp_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_mcp_event([:prismatic_claude, :mcp_auto_loader, :servers_loaded], measurements, metadata, _config) do
    require Logger
    Logger.info("[MCP] Loaded #{metadata.count} MCP servers in #{measurements[:timestamp]}ms")
  end

  @spec handle_mcp_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_mcp_event([:prismatic_claude, :mcp_auto_loader, :server_loaded], _measurements, metadata, _config) do
    require Logger
    Logger.info("[MCP] ✓ Server loaded: #{metadata.server}")
  end

  @spec handle_mcp_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_mcp_event([:prismatic_claude, :mcp_auto_loader, :server_failed], _measurements, metadata, _config) do
    require Logger
    Logger.warning("[MCP] ✗ Server failed: #{metadata.server} - #{inspect(metadata.reason)}")
  end

  @spec handle_mcp_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_mcp_event([:prismatic_claude, :mcp_connector, :connected], _measurements, _metadata, _config) do
    require Logger
    Logger.info("[MCP] Connected to Prismatic MCP server")
  end

  @spec handle_mcp_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_mcp_event([:prismatic_claude, :mcp_connector, :tool_executed], _measurements, metadata, _config) do
    require Logger
    Logger.debug("[MCP] Executed tool: #{metadata.tool}")
  end

  @spec handle_mcp_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_mcp_event([:prismatic_claude, :mcp_connector, :tool_failed], _measurements, metadata, _config) do
    require Logger
    Logger.warning("[MCP] Tool execution failed: #{metadata.tool} - #{inspect(metadata.reason)}")
  end

  @spec handle_mcp_event(term(), term(), term(), term()) :: term()
  def handle_mcp_event(_event, _measurements, _metadata, _config) do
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

  @spec handle_launcher_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_launcher_event([:prismatic_claude, :launcher, :run_started], _measurements, metadata, _config) do
    require Logger
    Logger.info("[Launcher] ▶ Run started: #{metadata.run_id} (agent: #{metadata[:agent_id]})")
  end

  @spec handle_launcher_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_launcher_event([:prismatic_claude, :launcher, :run_completed], measurements, metadata, _config) do
    require Logger
    duration_ms = Map.get(measurements, :duration_ms, 0)
    Logger.info("[Launcher] ✓ Run completed: #{metadata.run_id} (#{duration_ms}ms)")
  end

  @spec handle_launcher_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_launcher_event([:prismatic_claude, :launcher, :run_failed], _measurements, metadata, _config) do
    require Logger
    Logger.warning("[Launcher] ✗ Run failed: #{metadata.run_id} - #{inspect(metadata[:error])}")
  end

  @spec handle_launcher_event(term(), term(), term(), term(), term(), term()) :: term()
  def handle_launcher_event([:prismatic_claude, :launcher, :run_cancelled], _measurements, metadata, _config) do
    require Logger
    Logger.info("[Launcher] ⊗ Run cancelled: #{metadata.run_id}")
  end

  @spec handle_launcher_event(term(), term(), term(), term()) :: term()
  def handle_launcher_event(_event, _measurements, _metadata, _config) do
    :ok
  end
end
