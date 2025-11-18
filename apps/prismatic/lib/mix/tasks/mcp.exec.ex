defmodule Mix.Tasks.Mcp.Exec do
  @moduledoc """
  Execute MCP tools from the command line.

  ## Usage

      mix mcp.exec TOOL [--args JSON] [--dry-run]

  ## Arguments

    * TOOL - Tool name (e.g., "blackboard.list", "system.health")
    * --args - JSON string of tool arguments (optional)
    * --dry-run - Show execution plan without running (optional)
    * --timeout - Execution timeout in milliseconds (default: 30000)

  ## Examples

      # Execute system health check
      mix mcp.exec system.health

      # List blackboard topics with arguments
      mix mcp.exec blackboard.list --args '{"topic":"agents","limit":10}'

      # Dry run to see execution plan
      mix mcp.exec blackboard.post --args '{"topic":"test","content":{"msg":"hello"}}' --dry-run

      # Check agent status
      mix mcp.exec agent.list --args '{"status":"active"}'

      # Get system info
      mix mcp.exec system.info

      # With custom timeout
      mix mcp.exec agent.ping --args '{"agent_id":"agent_123"}' --timeout 5000
  """

  use Mix.Task

  @shortdoc "Execute MCP tools from command line"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    Mix.Task.run("app.start")

    {opts, remaining_args, _invalid} =
      OptionParser.parse(args,
        strict: [args: :string, dry_run: :boolean, timeout: :integer],
        aliases: [d: :dry_run, a: :args, t: :timeout]
      )

    case remaining_args do
      [tool_name | _] ->
        execute_tool(tool_name, opts)

      [] ->
        print_usage()
    end
  end

  defp execute_tool(tool_name, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    timeout = Keyword.get(opts, :timeout, 30_000)

    # Parse args JSON
    args =
      case Keyword.get(opts, :args) do
        nil ->
          %{}

        json_string ->
          case Jason.decode(json_string) do
            {:ok, decoded} ->
              decoded

            {:error, reason} ->
              IO.puts(
                IO.ANSI.red() <>
                  "Error: Invalid JSON arguments - #{inspect(reason)}" <> IO.ANSI.reset()
              )

              exit({:shutdown, 1})
          end
      end

    IO.puts("\n" <> IO.ANSI.cyan() <> "═══ MCP Tool Execution ═══" <> IO.ANSI.reset() <> "\n")
    IO.puts("Tool:     #{tool_name}")
    IO.puts("Args:     #{inspect(args)}")
    IO.puts("Dry Run:  #{dry_run}")
    IO.puts("Timeout:  #{timeout}ms")
    IO.puts("")

    # Execute
    exec_opts = [dry_run: dry_run, timeout: timeout]

    case Prismatic.MCP.Exec.execute(tool_name, args, exec_opts) do
      {:ok, result} ->
        print_success_result(result, dry_run)

      {:error, reason} ->
        print_error_result(reason)
        exit({:shutdown, 1})
    end
  end

  defp print_success_result(result, dry_run) do
    IO.puts(IO.ANSI.green() <> "✓ Success" <> IO.ANSI.reset() <> "\n")

    if dry_run do
      IO.puts(IO.ANSI.yellow() <> "Execution Plan:" <> IO.ANSI.reset())
      IO.puts("  Tool:            #{result.tool}")
      IO.puts("  Description:     #{result.description}")
      IO.puts("  Category:        #{result.category}")
      IO.puts("  Requires Auth:   #{result.requires_auth}")
      IO.puts("  Requires Exec:   #{result.requires_exec_permission}")
      IO.puts("  Estimated Steps: #{result.estimated_steps}")
      IO.puts("  Est. Duration:   #{result.estimated_duration_ms}ms")
      IO.puts("")
      IO.puts("Arguments:")
      # credo:disable-for-next-line Credo.Check.Warning.IoInspect
      IO.inspect(result.args, pretty: true, width: 80)
    else
      IO.puts("Execution Time:  #{result.execution_time_ms}ms")
      IO.puts("Execution ID:    #{result.execution_id}")
      IO.puts("")
      IO.puts(IO.ANSI.yellow() <> "Result:" <> IO.ANSI.reset())
      # credo:disable-for-next-line Credo.Check.Warning.IoInspect
      IO.inspect(result.data, pretty: true, width: 80, limit: :infinity)
    end

    IO.puts("")
  end

  defp print_error_result(reason) do
    IO.puts(IO.ANSI.red() <> "✗ Error: #{format_error(reason)}" <> IO.ANSI.reset() <> "\n")
  end

  defp format_error(:invalid_tool), do: "Tool not found or not whitelisted"
  defp format_error(:concurrency_limit), do: "Concurrency limit reached"
  defp format_error(:timeout), do: "Execution timed out"
  defp format_error(:blackboard_not_available), do: "Blackboard service not available"
  defp format_error(reason) when is_atom(reason), do: to_string(reason)
  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason), do: inspect(reason)

  defp print_usage do
    IO.puts("""
    #{IO.ANSI.cyan()}MCP Tool Execution#{IO.ANSI.reset()}

    Usage:
      mix mcp.exec TOOL [--args JSON] [--dry-run] [--timeout MS]

    Examples:
      mix mcp.exec system.health
      mix mcp.exec blackboard.list --args '{"limit":10}'
      mix mcp.exec system.info --dry-run

    Available tools:
    """)

    tools = Prismatic.MCP.Tools.registry()

    for tool <- Enum.sort_by(tools, & &1.name) do
      auth = if tool.requires_auth, do: "🔒", else: "  "
      IO.puts("  #{auth} #{tool.name}")
    end

    IO.puts("\nRun 'mix mcp.info' for detailed tool information.")
  end
end
