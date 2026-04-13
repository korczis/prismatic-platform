# TACH:EXEMPT - Mix task, no unit test needed
# DOCS:NO_DOCTEST_OK - Mix task requires running application
defmodule Mix.Tasks.Mcp.Tools do
  @shortdoc "List all registered MCP tools with metadata"
  @moduledoc """
  Lists all MCP tools available through the canonical Executor.

  Includes Foundation 12 tools and all legacy tool modules.

  ## Usage

      mix mcp.tools                    # List all tools
      mix mcp.tools --category platform # Filter by category
      mix mcp.tools --read-only        # Show only read-only tools
      mix mcp.tools --mutating         # Show only mutating tools
      mix mcp.tools --json             # Output as JSON
      mix mcp.tools --verbose          # Show full schemas

  ## Examples

      $ mix mcp.tools
      MCP Tool Registry (72 tools)
      ═══════════════════════════════

      FOUNDATION (12 tools)
        platform.describe    Return platform identity, version, transports...
        runtime.health       Return runtime health summary: services status...
        ...

      $ mix mcp.tools --category development
      Development Tools (6 tools)
        app.list             List umbrella apps with status, module count...
        compile.check        Run mix compile and return structured warnings...
        ...

  """

  use Mix.Task

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _rest, _invalid} =
      OptionParser.parse(args,
        switches: [
          category: :string,
          read_only: :boolean,
          mutating: :boolean,
          json: :boolean,
          verbose: :boolean
        ],
        aliases: [c: :category, j: :json, v: :verbose]
      )

    filter_opts = build_filter_opts(opts)
    tools = Prismatic.MCP.Executor.list_tools(filter_opts)

    if opts[:json] do
      print_json(tools)
    else
      print_table(tools, opts)
    end

    :ok
  end

  defp build_filter_opts(opts) do
    filter = []

    filter =
      if opts[:category] do
        category = String.to_existing_atom(opts[:category])
        Keyword.put(filter, :category, category)
      else
        filter
      end

    filter =
      cond do
        opts[:read_only] -> Keyword.put(filter, :read_only, true)
        opts[:mutating] -> Keyword.put(filter, :read_only, false)
        true -> filter
      end

    filter
  rescue
    ArgumentError -> []
  end

  defp print_json(tools) do
    tools
    |> Jason.encode!(pretty: true)
    |> IO.puts()
  end

  defp print_table(tools, opts) do
    verbose = opts[:verbose] || false
    total = length(tools)
    label = if opts[:category], do: "#{opts[:category]} tools", else: "MCP Tool Registry"

    IO.puts("")
    IO.puts("#{IO.ANSI.cyan()}#{label} (#{total} tools)#{IO.ANSI.reset()}")
    IO.puts(String.duplicate("═", 60))

    # Group by category prefix
    grouped =
      tools
      |> Enum.group_by(fn tool ->
        name = tool["name"] || ""

        case String.split(name, ".", parts: 2) do
          [prefix, _] -> prefix
          _ -> "other"
        end
      end)
      |> Enum.sort_by(fn {cat, _} -> cat end)

    for {category, cat_tools} <- grouped do
      IO.puts("")

      IO.puts(
        "#{IO.ANSI.yellow()}#{String.upcase(category)}#{IO.ANSI.reset()} (#{length(cat_tools)} tools)"
      )

      for tool <- Enum.sort_by(cat_tools, & &1["name"]) do
        name = tool["name"] || ""
        desc = tool["description"] || ""

        truncated =
          if String.length(desc) > 55, do: String.slice(desc, 0, 52) <> "...", else: desc

        IO.puts(
          "  #{IO.ANSI.green()}#{String.pad_trailing(name, 25)}#{IO.ANSI.reset()} #{truncated}"
        )

        if verbose do
          schema = tool["inputSchema"] || %{}
          props = Map.get(schema, "properties", %{})
          required = Map.get(schema, "required", [])

          if map_size(props) > 0 do
            for {param, param_schema} <- Enum.sort(props) do
              type = Map.get(param_schema, "type", "any")
              param_desc = Map.get(param_schema, "description", "")
              req_marker = if param in required, do: "*", else: " "
              IO.puts("    #{req_marker}#{param} (#{type}): #{param_desc}")
            end
          end
        end
      end
    end

    IO.puts("")
    IO.puts("#{total} tools total. Run 'mix mcp.exec TOOL' to execute.")
    IO.puts("")
  end
end
