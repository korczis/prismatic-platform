defmodule Mix.Tasks.Aiad.Tools do
  @moduledoc """
  Manage AIAD tool integrations.

  Detects, configures, and monitors AI development tools integrated with AIAD.

  ## Usage

      mix aiad.tools                        # List all tools
      mix aiad.tools --list                 # List with detailed status
      mix aiad.tools --configure claude-code # Configure specific tool
      mix aiad.tools --health                # Health check all tools

  ## Options

    * `--list` - List all detected tools with status
    * `--configure TOOL` - Configure specific tool
    * `--health` - Run health check on all tools
    * `--verbose` - Detailed output

  Leverages AIAD.Bridge.ToolDetector infrastructure.
  """

  use Mix.Task
  require Logger

  @shortdoc "Manage AIAD tool integrations"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, [], []} =
      OptionParser.parse(args,
        strict: [
          list: :boolean,
          configure: :string,
          health: :boolean,
          verbose: :boolean
        ]
      )

    cond do
      opts[:list] || Enum.empty?(opts) -> list_tools(opts)
      opts[:configure] -> configure_tool(opts[:configure], opts)
      opts[:health] -> health_check(opts)
      true -> list_tools(opts)
    end
  rescue
    e ->
      Mix.shell().error("\n❌ Fatal error: #{Exception.message(e)}\n")
      Mix.shell().error("Stacktrace:\n#{Exception.format_stacktrace(__STACKTRACE__)}\n")
      System.halt(1)
  end

  defp list_tools(opts) do
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("\n🔧 AIAD Tool Integrations")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    case AIAD.Bridge.ToolDetector.detect_tools() do
      {:ok, tools} ->
        Enum.each(tools, fn tool ->
          display_tool_info(tool, verbose)
        end)

        available_count = Enum.count(tools, fn t -> t.status == :available end)
        Mix.shell().info("\nTotal tools: #{length(tools)} (#{available_count} available)\n")

      {:error, reason} ->
        Mix.shell().error("Failed to detect tools: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp display_tool_info(tool, verbose) do
    status_icon =
      case tool.status do
        :available -> "✅"
        :not_found -> "❌"
        :misconfigured -> "⚠️"
        :incompatible -> "🚫"
      end

    health_icon =
      case tool.health do
        :healthy -> "🟢"
        :degraded -> "🟡"
        :unhealthy -> "🔴"
      end

    Mix.shell().info("#{status_icon} #{format_tool_name(tool.name)}")
    Mix.shell().info("   Status: #{tool.status}")

    if tool.version do
      Mix.shell().info("   Version: #{tool.version}")
    end

    Mix.shell().info("   Health: #{health_icon} #{tool.health}")

    if verbose do
      Mix.shell().info("   Config: #{tool.config_path || "N/A"}")

      if not Enum.empty?(tool.capabilities) do
        Mix.shell().info("   Capabilities: #{Enum.join(tool.capabilities, ", ")}")
      end

      # Check compatibility
      case AIAD.Bridge.ToolDetector.validate_compatibility(tool) do
        :compatible ->
          Mix.shell().info("   Compatibility: ✓ Compatible")

        {:incompatible, issues} ->
          Mix.shell().info("   Compatibility: ✗ Issues found:")

          Enum.each(issues, fn issue ->
            Mix.shell().info("     - #{issue}")
          end)
      end
    end

    Mix.shell().info("")
  end

  defp configure_tool(tool_name, opts) do
    verbose = Keyword.get(opts, :verbose, false)
    tool = parse_tool(tool_name)

    Mix.shell().info("\n⚙️  Configuring #{format_tool_name(tool)}")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    case AIAD.Bridge.ToolDetector.get_tool_config(tool) do
      {:ok, config} ->
        if verbose do
          Mix.shell().info("Current configuration:")
          display_config(config)
        end

        # Display configuration options
        Mix.shell().info("\nConfiguration file: .aiad/adapters/#{tool_name}.yaml")
        Mix.shell().info("\nAvailable options:")
        Mix.shell().info("  - auto_sync: Enable automatic synchronization")
        Mix.shell().info("  - interval: Sync check interval (ms)")
        Mix.shell().info("  - export_path: Custom export path")
        Mix.shell().info("\nEdit the configuration file manually and run:")
        Mix.shell().info("  mix aiad.sync --tool #{tool_name}\n")

      {:error, :config_not_found} ->
        Mix.shell().error("Configuration not found for #{tool_name}")
        Mix.shell().info("\nCreate configuration at: .aiad/adapters/#{tool_name}.yaml")
        System.halt(1)

      {:error, reason} ->
        Mix.shell().error("Failed to load configuration: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp health_check(opts) do
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("\n🏥 AIAD Tools Health Check")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    tools = [:claude_code, :zed, :aide, :generic]

    results =
      Enum.map(tools, fn tool ->
        health = AIAD.Bridge.ToolDetector.health_check(tool)

        health_icon =
          case health do
            :healthy -> "🟢"
            :degraded -> "🟡"
            :unhealthy -> "🔴"
          end

        Mix.shell().info("#{health_icon} #{format_tool_name(tool)}: #{health}")

        if verbose && health != :healthy do
          # Display health issues
          case health do
            :degraded ->
              Mix.shell().info("   Warning: Tool may not be fully functional")

            :unhealthy ->
              Mix.shell().info("   Error: Tool is not available or misconfigured")

            _ ->
              :ok
          end
        end

        {tool, health}
      end)

    Mix.shell().info("")

    # Summary
    healthy_count = Enum.count(results, fn {_, h} -> h == :healthy end)
    degraded_count = Enum.count(results, fn {_, h} -> h == :degraded end)
    unhealthy_count = Enum.count(results, fn {_, h} -> h == :unhealthy end)

    Mix.shell().info("Summary:")
    Mix.shell().info("  Healthy: #{healthy_count}")
    Mix.shell().info("  Degraded: #{degraded_count}")
    Mix.shell().info("  Unhealthy: #{unhealthy_count}\n")
  end

  defp display_config(config) do
    Enum.each(config, fn {key, value} ->
      Mix.shell().info("  #{key}: #{inspect(value)}")
    end)
  end

  defp format_tool_name(:claude_code), do: "Claude Code"
  defp format_tool_name(:zed), do: "Zed Editor"
  defp format_tool_name(:aide), do: "Aide"
  defp format_tool_name(:generic), do: "Generic"
  defp format_tool_name(other), do: to_string(other)

  defp parse_tool("claude-code"), do: :claude_code
  defp parse_tool("zed"), do: :zed
  defp parse_tool("aide"), do: :aide
  defp parse_tool("generic"), do: :generic

  defp parse_tool(tool) do
    Mix.shell().error("Unknown tool: #{tool}")
    Mix.shell().error("Valid tools: claude-code, zed, aide, generic")
    System.halt(1)
  end
end
