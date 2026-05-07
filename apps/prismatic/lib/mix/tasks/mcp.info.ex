# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: MCP info mix task is a diagnostic CLI emitter (descriptive stdout).
#
defmodule Mix.Tasks.Mcp.Info do
  @moduledoc """
  Display MCP endpoint configuration and status.

  ## Usage

      mix mcp.info

  ## Output

  Shows:
  - MCP configuration (enabled, auth, rate limits)
  - Available endpoints
  - Tools registry summary
  - System capabilities
  - Rate limiter statistics

  ## Examples

      # Show MCP configuration
      mix mcp.info

      # In production environment
      MIX_ENV=prod mix mcp.info
  """

  use Mix.Task

  @shortdoc "Display MCP endpoint configuration and status"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(_args) do
    Mix.Task.run("app.start")

    IO.puts(
      "\n" <> IO.ANSI.cyan() <> "═══ MCP Endpoint Information ═══" <> IO.ANSI.reset() <> "\n"
    )

    print_configuration()
    print_endpoints()
    print_tools_summary()
    print_capabilities()
    print_rate_limiter_stats()

    IO.puts("")
  end

  defp print_configuration do
    config = Application.get_env(:prismatic, :mcp, [])

    IO.puts(IO.ANSI.yellow() <> "Configuration:" <> IO.ANSI.reset())
    IO.puts("  Enabled:         #{inspect(Keyword.get(config, :enabled))}")
    IO.puts("  Require Auth:    #{inspect(Keyword.get(config, :require_auth))}")
    IO.puts("  SSE Heartbeat:   #{Keyword.get(config, :sse_heartbeat_ms)}ms")
    IO.puts("  Max Concurrent:  #{Keyword.get(config, :max_exec_concurrency)}")

    rate_limit = Keyword.get(config, :rate_limit, %{})

    IO.puts(
      "  Rate Limit:      #{Map.get(rate_limit, :max)} requests per #{div(Map.get(rate_limit, :window_ms, 60_000), 1000)}s"
    )

    IO.puts("")
  end

  defp print_endpoints do
    IO.puts(IO.ANSI.yellow() <> "Available Endpoints:" <> IO.ANSI.reset())
    IO.puts("  #{IO.ANSI.green()}GET#{IO.ANSI.reset()}  /api/mcp/describe  - System manifest")

    IO.puts(
      "  #{IO.ANSI.green()}GET#{IO.ANSI.reset()}  /api/mcp/state     - Runtime state snapshot"
    )

    IO.puts("  #{IO.ANSI.green()}GET#{IO.ANSI.reset()}  /api/mcp/tools     - Tools registry")
    IO.puts("  #{IO.ANSI.blue()}POST#{IO.ANSI.reset()} /api/mcp/exec      - Execute tools")
    IO.puts("  #{IO.ANSI.green()}GET#{IO.ANSI.reset()}  /api/mcp/events    - SSE event stream")
    IO.puts("")
  end

  defp print_tools_summary do
    tools = Prismatic.MCP.Tools.registry()

    IO.puts(IO.ANSI.yellow() <> "Tools Registry:" <> IO.ANSI.reset())
    IO.puts("  Total Tools:     #{length(tools)}")

    # Group by category
    by_category = Enum.group_by(tools, & &1.category)

    for {category, category_tools} <- by_category |> Enum.sort() do
      IO.puts(
        "  #{String.capitalize(category)}:#{String.duplicate(" ", 10 - String.length(category))}#{length(category_tools)} tools"
      )
    end

    IO.puts("")

    # List all tools
    IO.puts(IO.ANSI.yellow() <> "Tool Details:" <> IO.ANSI.reset())

    for tool <- Enum.sort_by(tools, & &1.name) do
      auth_badge = if tool.requires_auth, do: IO.ANSI.red() <> "🔒" <> IO.ANSI.reset(), else: "  "

      exec_badge =
        if tool.requires_exec_permission,
          do: IO.ANSI.magenta() <> "⚡" <> IO.ANSI.reset(),
          else: "  "

      IO.puts("  #{auth_badge}#{exec_badge} #{tool.name}")
      IO.puts("      #{IO.ANSI.faint()}#{tool.description}#{IO.ANSI.reset()}")
    end

    IO.puts("")
    IO.puts("  Legend: 🔒 = requires auth, ⚡ = requires exec permission")
    IO.puts("")
  end

  defp print_capabilities do
    manifest = Prismatic.MCP.Manifest.generate()
    capabilities = manifest.capabilities

    IO.puts(IO.ANSI.yellow() <> "System Capabilities:" <> IO.ANSI.reset())
    IO.puts("  Blackboard:      #{if capabilities.blackboard, do: "✓", else: "✗"}")
    IO.puts("  PubSub:          #{if capabilities.pubsub, do: "✓", else: "✗"}")

    IO.puts(
      "  LLM Providers:   #{length(capabilities.llm_providers)} (#{Enum.join(capabilities.llm_providers, ", ")})"
    )

    IO.puts(
      "  Storage:         #{length(capabilities.storage_adapters)} adapters (#{Enum.join(capabilities.storage_adapters, ", ")})"
    )

    IO.puts("")
  end

  defp print_rate_limiter_stats do
    case Process.whereis(Prismatic.MCP.RateLimiter) do
      nil ->
        IO.puts(IO.ANSI.yellow() <> "Rate Limiter:" <> IO.ANSI.reset())
        IO.puts("  Status:          " <> IO.ANSI.red() <> "Not Running" <> IO.ANSI.reset())
        IO.puts("")

      _pid ->
        stats = Prismatic.MCP.RateLimiter.get_stats()

        IO.puts(IO.ANSI.yellow() <> "Rate Limiter Statistics:" <> IO.ANSI.reset())
        IO.puts("  Status:          " <> IO.ANSI.green() <> "Running" <> IO.ANSI.reset())
        IO.puts("  Active IDs:      #{stats.total_identifiers}")
        IO.puts("  Tracked Reqs:    #{stats.total_requests_tracked}")
        IO.puts("  Window:          #{div(stats.window_ms, 1000)}s")
        IO.puts("  Max/Window:      #{stats.max_requests}")
        IO.puts("")
    end
  end
end
