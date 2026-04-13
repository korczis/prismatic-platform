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

    # Execute via canonical Executor pipeline
    executor_opts = [source: :internal, dry_run: dry_run]

    case Prismatic.MCP.Executor.execute(tool_name, args, executor_opts) do
      {:ok, envelope} ->
        print_success_result(envelope, dry_run)

      {:error, envelope} ->
        error_msg =
          case envelope do
            %{errors: [%{message: msg} | _]} -> msg
            _ -> "Unknown error"
          end

        print_error_result(error_msg)
        exit({:shutdown, 1})
    end
  end

  defp print_success_result(envelope, dry_run) do
    IO.puts(IO.ANSI.green() <> "✓ Success" <> IO.ANSI.reset() <> "\n")

    if dry_run do
      IO.puts(IO.ANSI.yellow() <> "Dry Run — validation passed" <> IO.ANSI.reset())
      IO.puts("  Tool:      #{envelope.tool}")
      IO.puts("  Audit ID:  #{envelope.audit_id}")
    else
      IO.puts("Duration:    #{envelope.duration_ms}ms")
      IO.puts("Audit ID:    #{envelope.audit_id}")
      IO.puts("Tool:        #{envelope.tool}")
      IO.puts("")
      IO.puts(IO.ANSI.yellow() <> "Result:" <> IO.ANSI.reset())
      # credo:disable-for-next-line Credo.Check.Warning.IoInspect
      IO.inspect(envelope.data, pretty: true, width: 80, limit: :infinity)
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

    # Canonical: use Executor.list_tools which includes Foundation 12 + all legacy tools
    tools = Prismatic.MCP.Executor.list_tools()

    for tool <- tools do
      name = tool["name"] || ""
      desc = tool["description"] || ""
      truncated = if String.length(desc) > 50, do: String.slice(desc, 0, 47) <> "...", else: desc
      IO.puts("  #{name}")
      IO.puts("    #{truncated}")
    end

    IO.puts("\nRun 'mix mcp.tools' for detailed tool information.")
  end
end
