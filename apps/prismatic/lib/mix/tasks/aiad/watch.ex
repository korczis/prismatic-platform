defmodule Mix.Tasks.Aiad.Watch do
  @moduledoc """
  Watch AIAD files and auto-sync changes to configured tools.

  Monitors AIAD source files (agents, commands, pipelines) and automatically
  synchronizes changes to all configured AI development tools.

  ## Usage

      mix aiad.watch                    # Watch all tools
      mix aiad.watch --tool claude-code # Watch specific tool
      mix aiad.watch --interval 3000    # Custom check interval (ms)
      mix aiad.watch --no-auto-sync     # Detect only, no auto-sync

  ## Options

    * `--tool TOOL` - Watch specific tool (claude-code, zed, aide, generic)
    * `--interval MS` - Check interval in milliseconds (default: 5000)
    * `--auto-sync` - Auto-sync on changes (default: true)
    * `--verbose` - Detailed logging

  Leverages AIAD.Bridge.SyncProtocol file watching infrastructure.
  """

  use Mix.Task
  require Logger

  @shortdoc "Watch AIAD files and auto-sync to tools"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, [], []} =
      OptionParser.parse(args,
        strict: [
          tool: :string,
          interval: :integer,
          auto_sync: :boolean,
          verbose: :boolean
        ]
      )

    tool = parse_tool(Keyword.get(opts, :tool))
    interval = Keyword.get(opts, :interval, 5000)
    auto_sync = Keyword.get(opts, :auto_sync, true)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("\n👁️  Starting AIAD File Watcher")
    Mix.shell().info("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

    if tool do
      Mix.shell().info("Watching tool: #{tool}")
    else
      Mix.shell().info("Watching all tools")
    end

    Mix.shell().info("Check interval: #{interval}ms")
    Mix.shell().info("Auto-sync: #{auto_sync}")
    Mix.shell().info("")

    # Start watchers for requested tools
    watchers = start_watchers(tool, interval, auto_sync, verbose)

    Mix.shell().info("✅ Watchers started: #{length(watchers)}")
    Mix.shell().info("\nPress Ctrl+C to stop watching.\n")

    # ARCHER SUPREME DELTA SQUAD FIX: CLI-responsive daemon with interrupt handling
    # Replace Process.sleep(:infinity) with receive block for Ctrl+C responsiveness
    receive do
      {:stop} -> :ok
      {:EXIT, _, _reason} -> :ok
    end
  rescue
    e ->
      Mix.shell().error("\n❌ Fatal error: #{Exception.message(e)}\n")
      Mix.shell().error("Stacktrace:\n#{Exception.format_stacktrace(__STACKTRACE__)}\n")
      System.halt(1)
  end

  defp start_watchers(nil, interval, auto_sync, verbose) do
    # Watch all available tools
    tools = [:claude_code, :zed, :aide, :generic]

    Enum.flat_map(tools, fn tool ->
      case start_watcher(tool, interval, auto_sync, verbose) do
        {:ok, pid} -> [pid]
        {:error, _} -> []
      end
    end)
  end

  defp start_watchers(tool, interval, auto_sync, verbose) do
    case start_watcher(tool, interval, auto_sync, verbose) do
      {:ok, pid} ->
        [pid]

      {:error, reason} ->
        Mix.shell().error("Failed to start watcher for #{tool}: #{inspect(reason)}")
        []
    end
  end

  defp start_watcher(tool, interval, auto_sync, verbose) do
    callback = fn result ->
      if verbose do
        Mix.shell().info("\n🔄 Sync completed for #{tool}:")
        Mix.shell().info("  Changes: #{result.changes}")
        Mix.shell().info("  Duration: #{result.duration_ms}ms")
        Mix.shell().info("  Status: #{result.status}\n")
      else
        Mix.shell().info("✓ #{tool}: #{result.changes} changes synced")
      end
    end

    AIAD.Bridge.SyncProtocol.watch(tool,
      interval: interval,
      auto_sync: auto_sync,
      callback: callback
    )
  end

  defp parse_tool(nil), do: nil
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
