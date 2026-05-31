defmodule Mix.Tasks.Mcp.Cleanup do
  @moduledoc """
  MCP Duplicate Process Cleanup Task

  This task helps identify and clean up duplicate MCP server processes,
  particularly useful when multiple configurations conflict (e.g., project
  config vs external plugins).

  ## Usage

      # Clean up all duplicate MCP server processes
      mix mcp.cleanup

      # Clean up specific server
      mix mcp.cleanup context7

      # Show diagnostics only (dry run)
      mix mcp.cleanup --diagnose

      # Verbose output
      mix mcp.cleanup --verbose

  ## Common Scenarios

  **Context7 Duplication**: When both project config and external plugin define context7
  **GitHub Conflicts**: Multiple GitHub MCP instances from different sources
  **Development vs Production**: Different configurations loading simultaneously

  ## Examples

      # Basic cleanup
      mix mcp.cleanup
      # => Cleaned up 3 duplicates across 2 servers

      # Specific server
      mix mcp.cleanup context7
      # => Cleaned up 2 context7 duplicates

      # Diagnostics
      mix mcp.cleanup --diagnose
      # => Shows process counts and config sources for all servers
  """

  use Mix.Task

  @switches [
    verbose: :boolean,
    diagnose: :boolean,
    help: :boolean
  ]

  @aliases [
    v: :verbose,
    d: :diagnose,
    h: :help
  ]

  @requirements ["app.start"]

  @impl Mix.Task
  def run(args) do
    {opts, args} = OptionParser.parse!(args, aliases: @aliases, switches: @switches)

    cond do
      opts[:help] ->
        show_help()

      opts[:diagnose] ->
        show_diagnostics(opts)

      true ->
        server_name = List.first(args)
        run_cleanup(server_name, opts)
    end
  end

  defp show_help do
    Mix.shell().info("""
    MCP Duplicate Process Cleanup

    USAGE:
        mix mcp.cleanup [SERVER_NAME] [OPTIONS]

    OPTIONS:
        --diagnose, -d    Show diagnostics only (no cleanup)
        --verbose, -v     Verbose output
        --help, -h        Show this help

    EXAMPLES:
        mix mcp.cleanup                    # Clean all duplicates
        mix mcp.cleanup context7           # Clean specific server
        mix mcp.cleanup --diagnose         # Show diagnostics only
        mix mcp.cleanup context7 --verbose # Verbose cleanup

    DESCRIPTION:
        Identifies and cleans up duplicate MCP server processes that can occur
        when multiple configurations define the same server (e.g., project config
        vs external plugins).

        The task preserves the oldest process and terminates duplicates gracefully.
    """)
  end

  defp show_diagnostics(opts) do
    Mix.shell().info("🔍 MCP Server Process Diagnostics\n")

    case PrismaticClaude.McpAutoLoader.diagnostics() do
      {:ok, diagnostics} ->
        print_diagnostics_table(diagnostics, opts)

      {:error, reason} ->
        Mix.shell().error("❌ Failed to get diagnostics: #{inspect(reason)}")
    end
  end

  defp print_diagnostics_table(diagnostics, opts) do
    if Enum.empty?(diagnostics) do
      Mix.shell().info("No MCP servers configured.")
    else
      # Table headers
      Mix.shell().info("#{pad("SERVER", 20)} #{pad("PROCESSES", 10)} #{pad("SOURCES", 25)} #{pad("STATUS", 15)}")
      Mix.shell().info(String.duplicate("-", 75))

      diagnostics
      |> Enum.sort_by(fn {server_name, _data} -> server_name end)
      |> Enum.each(fn {server_name, data} ->
        processes = data.running_processes
        sources = Enum.join(data.config_sources, ", ")
        status = server_status(data)

        # Highlight duplicates with ANSI guard
        process_text =
          if processes > 1 and IO.ANSI.enabled?() do
            "#{IO.ANSI.red()}#{processes} (DUP)#{IO.ANSI.reset()}"
          else
            "#{processes}#{if processes > 1, do: " (DUP)", else: ""}"
          end

        Mix.shell().info("#{pad(server_name, 20)} #{pad(process_text, 10)} #{pad(sources, 25)} #{pad(status, 15)}")

        if opts[:verbose] && processes > 1 do
          warning_text =
            if IO.ANSI.enabled?() do
              "  #{IO.ANSI.yellow()}⚠️  Found #{processes} processes for #{server_name}#{IO.ANSI.reset()}"
            else
              "  ⚠️  Found #{processes} processes for #{server_name}"
            end

          Mix.shell().info(warning_text)
        end
      end)

      # Summary
      total_duplicates =
        diagnostics
        |> Enum.map(fn {_name, data} -> max(0, data.running_processes - 1) end)
        |> Enum.sum()

      affected_servers =
        diagnostics
        |> Enum.count(fn {_name, data} -> data.running_processes > 1 end)

      Mix.shell().info("\n📊 Summary:")
      Mix.shell().info("   Total servers: #{map_size(diagnostics)}")
      Mix.shell().info("   Duplicate processes: #{total_duplicates}")
      Mix.shell().info("   Servers affected: #{affected_servers}")

      if affected_servers > 0 do
        Mix.shell().info("\n💡 Run 'mix mcp.cleanup' to clean up duplicates")
      end
    end
  end

  defp run_cleanup(server_name, opts) do
    Mix.shell().info("🧹 MCP Duplicate Cleanup")

    case PrismaticClaude.McpAutoLoader.cleanup_duplicates(server_name) do
      {:ok, result} ->
        print_cleanup_results(result, server_name, opts)

      {:error, reason} ->
        Mix.shell().error("❌ Cleanup failed: #{inspect(reason)}")
    end
  end

  defp print_cleanup_results(result, server_name, opts) do
    case {server_name, result} do
      {nil, %{cleaned: cleaned_servers, summary: summary}} ->
        # Bulk cleanup
        if summary.total_duplicates > 0 do
          Mix.shell().info("✅ Cleaned up #{summary.total_duplicates} duplicate processes")
          Mix.shell().info("   Servers affected: #{summary.servers_affected}")

          if opts[:verbose] do
            Mix.shell().info("   Cleaned servers: #{Enum.join(cleaned_servers, ", ")}")
          end
        else
          Mix.shell().info("✨ No duplicates found")
        end

      {server, %{duplicates_cleaned: count}} when is_binary(server) ->
        # Single server cleanup
        if count > 0 do
          Mix.shell().info("✅ Cleaned up #{count} duplicate processes for '#{server}'")
        else
          Mix.shell().info("✨ No duplicates found for '#{server}'")
        end

      {_, _} ->
        Mix.shell().info("✨ Cleanup completed")
    end
  end

  defp server_status(data) do
    case {data.enabled, data.auto_load} do
      {true, true} -> "enabled+auto"
      {true, false} -> "enabled"
      {false, _} -> "disabled"
    end
  end

  defp pad(text, width) do
    # Remove ANSI codes for length calculation
    clean_text = Regex.replace(~r/\e\[[0-9;]*m/, to_string(text), "")
    padding = max(0, width - String.length(clean_text))
    text <> String.duplicate(" ", padding)
  end
end
