defmodule Mix.Tasks.Mcp.Load do
  @moduledoc """
  Load MCP servers manually

  ## Usage

      mix mcp.load                     # Load all enabled servers
      mix mcp.load context7            # Load specific server
      mix mcp.load --force             # Force reload all servers

  ## Examples

      $ mix mcp.load
      Loading MCP servers...
      ✓ prismatic-mcp loaded (5 tools)
      ✓ context7 loaded
      ✓ github loaded
      ⚠ slack skipped (disabled)

      Loaded 3/4 servers in 1.2s
  """

  use Mix.Task
  require Logger

  @shortdoc "Load MCP servers"

  @impl Mix.Task
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Mcp.Load.run(arg_1)
    result

    iex> Mix.Tasks.Mcp.Load.run(arg_2)
    result

    iex> Mix.Tasks.Mcp.Load.run(arg_3)
    result
  """
  def run(args) do
    Mix.Task.run("app.start")

    {opts, server_names, _} = OptionParser.parse(args,
      switches: [force: :boolean],
      aliases: [f: :force]
    )

    IO.puts("\n" <> IO.ANSI.blue() <> "Loading MCP servers..." <> IO.ANSI.reset() <> "\n")

    start_time = System.monotonic_time(:millisecond)

    result = case server_names do
      [] ->
        # Load all servers
        PrismaticClaude.McpAutoLoader.load_all(force: Keyword.get(opts, :force, false))

      [server_name] ->
        # Load specific server
        case PrismaticClaude.McpAutoLoader.load_server(server_name) do
          {:ok, data} -> {:ok, [{server_name, {:ok, data}}]}
          {:error, reason} -> {:error, reason}
        end

      multiple ->
        # Load multiple specific servers
        results = Enum.map(multiple, fn name ->
          {name, PrismaticClaude.McpAutoLoader.load_server(name)}
        end)
        {:ok, results}
    end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, servers} ->
        print_results(servers)
        print_summary(servers, duration)

      {:error, reason} ->
        Mix.shell().error("Failed to load servers: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp print_results(servers) do
    Enum.each(servers, fn
      {name, {:ok, _data}} ->
        IO.puts(IO.ANSI.green() <> "✓ " <> IO.ANSI.reset() <> "#{name} loaded")

      {name, {:error, {:missing_env_vars, vars}}} ->
        IO.puts(IO.ANSI.yellow() <> "⚠ " <> IO.ANSI.reset() <> "#{name} skipped (missing: #{Enum.join(vars, ", ")})")

      {name, {:error, :server_not_found}} ->
        IO.puts(IO.ANSI.red() <> "✗ " <> IO.ANSI.reset() <> "#{name} not found in configuration")

      {name, {:error, reason}} ->
        IO.puts(IO.ANSI.red() <> "✗ " <> IO.ANSI.reset() <> "#{name} failed: #{inspect(reason)}")
    end)
  end

  defp print_summary(servers, duration) do
    total = length(servers)
    loaded = Enum.count(servers, fn {_, result} -> match?({:ok, _}, result) end)
    failed = total - loaded

    IO.puts("\n" <> IO.ANSI.yellow() <> "Summary:" <> IO.ANSI.reset())
    IO.puts("  Loaded #{loaded}/#{total} servers in #{duration}ms")

    if failed > 0 do
      IO.puts(IO.ANSI.yellow() <> "  #{failed} server(s) failed to load" <> IO.ANSI.reset())
    end

    IO.puts("")
  end
end
