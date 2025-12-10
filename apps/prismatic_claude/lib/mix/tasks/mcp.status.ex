defmodule Mix.Tasks.Mcp.Status do
  @moduledoc """
  Display status of all MCP servers and connections

  ## Usage

      mix mcp.status
      mix mcp.status --detailed
      mix mcp.status --json

  ## Examples

      # Quick status overview
      $ mix mcp.status
      ✓ prismatic-mcp    [healthy]     5 tools available
      ✓ context7         [healthy]     Documentation provider
      ✓ github           [healthy]     Repository: prismatic-platform
      ⚠ slack            [not loaded]  Missing: SLACK_BOT_TOKEN
      ✗ linear           [unhealthy]   Connection timeout

      # Detailed status
      $ mix mcp.status --detailed

      # JSON output for scripting
      $ mix mcp.status --json
  """

  use Mix.Task
  require Logger

  @shortdoc "Show MCP server status"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _, _} = OptionParser.parse(args,
      switches: [detailed: :boolean, json: :boolean],
      aliases: [d: :detailed, j: :json]
    )

    status_data = gather_status_data()

    if Keyword.get(opts, :json) do
      print_json(status_data)
    else
      print_status(status_data, Keyword.get(opts, :detailed, false))
    end
  end

  defp gather_status_data do
    # Get loaded servers from McpAutoLoader
    loaded_servers = case Process.whereis(PrismaticClaude.McpAutoLoader) do
      nil ->
        %{}
      _pid ->
        case PrismaticClaude.McpAutoLoader.get_config() do
          {:ok, config} when is_map(config) ->
            Map.get(config, "mcpServers", %{})
          _ ->
            %{}
        end
    end

    # Get health status
    health_status = case Process.whereis(PrismaticClaude.McpAutoLoader) do
      nil -> %{}
      _pid -> PrismaticClaude.McpAutoLoader.health_status()
    end

    # Get connector status (with cross-app safety)
    connector_status = if Code.ensure_loaded?(PrismaticClaude.Bridges.McpConnector) do
      case Process.whereis(PrismaticClaude.Bridges.McpConnector) do
        nil ->
          %{connected: false, error: :not_running}
        _pid ->
          apply(PrismaticClaude.Bridges.McpConnector, :status, [])
      end
    else
      %{connected: false, error: :module_not_available}
    end

    %{
      loaded_servers: loaded_servers,
      health_status: health_status,
      connector_status: connector_status,
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp print_status(data, detailed) do
    IO.puts("\n" <> IO.ANSI.blue() <> "═══════════════════════════════════════════════════════════════════" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.blue() <> "  Prismatic Platform - MCP Server Status" <> IO.ANSI.reset())
    IO.puts(IO.ANSI.blue() <> "═══════════════════════════════════════════════════════════════════" <> IO.ANSI.reset() <> "\n")

    # Connector Status
    print_connector_status(data.connector_status)

    IO.puts("\n" <> IO.ANSI.yellow() <> "MCP Servers:" <> IO.ANSI.reset() <> "\n")

    # Print each server
    data.loaded_servers
    |> Enum.sort_by(fn {_name, config} -> Map.get(config, "priority", 999) end)
    |> Enum.each(fn {name, config} ->
      health = Map.get(data.health_status, name, :unknown)
      print_server_status(name, config, health, detailed)
    end)

    # Summary
    print_summary(data)
  end

  defp print_connector_status(%{connected: true} = status) do
    IO.puts(IO.ANSI.green() <> "✓ MCP Connector: Connected" <> IO.ANSI.reset())
    IO.puts("  Base URL: http://localhost:4000/api/mcp")
    IO.puts("  Tools: #{status.tools_count}")
    IO.puts("  Capabilities: #{Enum.join(status.capabilities, ", ")}")
    IO.puts("  Requests: #{status.stats.requests} | Errors: #{status.stats.errors}")
  end

  defp print_connector_status(%{connected: false}) do
    IO.puts(IO.ANSI.red() <> "✗ MCP Connector: Not Connected" <> IO.ANSI.reset())
    IO.puts("  Run: mix phx.server (to start Prismatic MCP server)")
  end

  defp print_server_status(name, config, health, detailed) do
    {icon, color} = case health do
      :healthy -> {"✓", IO.ANSI.green()}
      :degraded -> {"⚠", IO.ANSI.yellow()}
      :unhealthy -> {"✗", IO.ANSI.red()}
      :not_loaded -> {"○", IO.ANSI.light_black()}
      _ -> {"?", IO.ANSI.light_black()}
    end

    enabled = Map.get(config, "enabled", false)
    auto_load = Map.get(config, "autoLoad", false)
    description = Map.get(config, "description", "No description")

    status_text = case health do
      :healthy -> "healthy"
      :degraded -> "degraded"
      :unhealthy -> "unhealthy"
      :not_loaded -> if enabled, do: "not loaded", else: "disabled"
      _ -> "unknown"
    end

    IO.puts("#{color}#{icon}#{IO.ANSI.reset()} #{String.pad_trailing(name, 20)} [#{status_text}]")

    if detailed do
      IO.puts("  Description: #{description}")
      IO.puts("  Enabled: #{enabled} | Auto-load: #{auto_load}")
      IO.puts("  Type: #{Map.get(config, "type", "unknown")}")
      IO.puts("  Capabilities: #{Enum.join(Map.get(config, "capabilities", []), ", ")}")

      # Check missing env vars
      case check_missing_env_vars(config) do
        [] -> :ok
        missing ->
          IO.puts(IO.ANSI.yellow() <> "  Missing env vars: #{Enum.join(missing, ", ")}" <> IO.ANSI.reset())
      end

      IO.puts("")
    end
  end

  defp print_summary(data) do
    total = map_size(data.loaded_servers)
    healthy = Enum.count(data.health_status, fn {_, status} -> status == :healthy end)
    degraded = Enum.count(data.health_status, fn {_, status} -> status == :degraded end)
    unhealthy = Enum.count(data.health_status, fn {_, status} -> status == :unhealthy end)

    IO.puts("\n" <> IO.ANSI.yellow() <> "Summary:" <> IO.ANSI.reset())
    IO.puts("  Total servers: #{total}")
    IO.puts("  " <> IO.ANSI.green() <> "Healthy: #{healthy}" <> IO.ANSI.reset())
    if degraded > 0, do: IO.puts("  " <> IO.ANSI.yellow() <> "Degraded: #{degraded}" <> IO.ANSI.reset())
    if unhealthy > 0, do: IO.puts("  " <> IO.ANSI.red() <> "Unhealthy: #{unhealthy}" <> IO.ANSI.reset())

    IO.puts("")
  end

  defp print_json(data) do
    json = %{
      connector: data.connector_status,
      servers: Enum.map(data.loaded_servers, fn {name, config} ->
        %{
          name: name,
          config: config,
          health: Map.get(data.health_status, name, :unknown)
        }
      end),
      timestamp: data.timestamp
    }

    case Jason.encode(json, pretty: true) do
      {:ok, output} -> IO.puts(output)
      {:error, reason} -> Mix.shell().error("Failed to encode JSON: #{inspect(reason)}")
    end
  end

  defp check_missing_env_vars(config) do
    env_vars = Map.get(config, "env", %{})

    env_vars
    |> Enum.filter(fn {_key, value} ->
      case Regex.run(~r/\$\{([^}]+)\}/, value) do
        [_, var_name] -> System.get_env(var_name) == nil
        nil -> false
      end
    end)
    |> Enum.map(fn {_key, value} ->
      [_, var_name] = Regex.run(~r/\$\{([^}]+)\}/, value)
      var_name
    end)
  end
end
