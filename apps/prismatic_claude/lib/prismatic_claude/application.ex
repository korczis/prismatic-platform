defmodule PrismaticClaude.Application do
  @moduledoc """
  Lightweight supervisor pro .claude bridge. Nezávislé na Prismatic.*.

  ## MCP Integration

  This application includes MCP (Model Context Protocol) auto-loading and bridge components:

  - `PrismaticClaude.McpAutoLoader` - Automatic MCP server discovery and loading
  - `PrismaticClaude.Bridges.McpConnector` - Bidirectional bridge to Prismatic MCP server

  ## Usage

      # Check MCP status
      mix mcp.status

      # Load MCP servers
      mix mcp.load

      # Validate configuration
      mix mcp.config --validate
  """
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Task.Supervisor, name: PrismaticClaude.TaskSup},
      {Finch, name: PrismaticClaude.Finch},
      # Telemetry metrics aggregation GenServer
      PrismaticClaude.Telemetry.Metrics
      # MCP Auto-Loader: Temporarily disabled due to function clause error
      # PrismaticClaude.McpAutoLoader
      # MCP Connector: Bidirectional bridge to Prismatic MCP server (temporarily disabled)
      # PrismaticClaude.Bridges.McpConnector
    ]

    result = Supervisor.start_link(children, strategy: :one_for_one, name: __MODULE__)

    # Attach Mendel telemetry handler
    PrismaticClaude.Mendel.TelemetryHandler.attach!()

    # Attach MCP telemetry handler
    attach_mcp_telemetry()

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

  def handle_mcp_event([:prismatic_claude, :mcp_auto_loader, :servers_loaded], measurements, metadata, _config) do
    require Logger
    Logger.info("[MCP] Loaded #{metadata.count} MCP servers in #{measurements[:timestamp]}ms")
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
    :ok
  end
end
