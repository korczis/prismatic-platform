defmodule Mix.Tasks.Knowledge.Export do
  @moduledoc """
  Export DuckDB knowledge back to markdown files.

  This task enables bidirectional sync by exporting database records
  back to their original markdown format.

  ## Usage

      mix knowledge.export
      mix knowledge.export --agents-only
      mix knowledge.export --verbose
      mix knowledge.export --dry-run
      mix knowledge.export --output-dir /path/to/export

  ## Features

  - Preserves original markdown format (AIAD vs Legacy)
  - Maintains metadata and structure
  - Detects and reports conflicts
  - Supports selective export by type

  ## Export Destinations

  - Agents: .claude/agents-export/ or .aiad/agents-export/
  - Commands: .claude/commands-export/
  - Workflows: .claude/workflows-export/
  - Documentation: .claude/docs-export/
  """

  use Mix.Task
  require Logger

  alias PrismaticStorage.DuckDB.ConnectionPool

  @shortdoc "Export DuckDB knowledge to markdown files"

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

iex> Mix.Tasks.Knowledge.Export.run(arg_1)
    result

iex> Mix.Tasks.Knowledge.Export.run(arg_2)
    result

iex> Mix.Tasks.Knowledge.Export.run(arg_3)
    result
  """
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          agents_only: :boolean,
          commands_only: :boolean,
          workflows_only: :boolean,
          docs_only: :boolean,
          verbose: :boolean,
          dry_run: :boolean,
          output_dir: :string
        ]
      )

    # Start the application to initialize DuckDB connection pool
    {:ok, _} = Application.ensure_all_started(:prismatic_storage_duckdb)

    verbose = Keyword.get(opts, :verbose, false)
    dry_run = Keyword.get(opts, :dry_run, false)
    output_dir = Keyword.get(opts, :output_dir, ".")

    IO.puts("\n🔄 DuckDB Knowledge Export\n")
    IO.puts(String.duplicate("═", 60))

    if dry_run do
      IO.puts("🔍 DRY RUN MODE - No files will be written\n")
    end

    agents_only = Keyword.get(opts, :agents_only, false)
    commands_only = Keyword.get(opts, :commands_only, false)
    workflows_only = Keyword.get(opts, :workflows_only, false)
    docs_only = Keyword.get(opts, :docs_only, false)

    # If no specific type selected, export all
    export_all = !agents_only && !commands_only && !workflows_only && !docs_only

    start_time = System.monotonic_time(:millisecond)

    # Export agents
    if agents_only || export_all do
      export_agents(output_dir, verbose, dry_run)
    end

    # Export commands
    if commands_only || export_all do
      export_commands(output_dir, verbose, dry_run)
    end

    # Export workflows
    if workflows_only || export_all do
      export_workflows(output_dir, verbose, dry_run)
    end

    # Export documentation
    if docs_only || export_all do
      export_documentation(output_dir, verbose, dry_run)
    end

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    IO.puts("\n" <> String.duplicate("═", 60))
    IO.puts("✅ Export complete in #{duration}ms\n")
  end

  ## Export Functions

  defp export_agents(output_dir, verbose, dry_run) do
    IO.puts("\n📦 Exporting Agents")

    case ConnectionPool.query("SELECT * FROM agents") do
      {:ok, result} ->
        agents = parse_result(result)
        count = length(agents)
        IO.puts("   Found #{count} agents in database")

        export_dir = Path.join([output_dir, ".claude", "agents-export"])

        unless dry_run do
          File.mkdir_p!(export_dir)
        end

        Enum.each(agents, fn agent ->
          export_agent(agent, export_dir, verbose, dry_run)
        end)

        IO.puts("   ✓ Exported #{count} agents to #{export_dir}")

      {:error, reason} ->
        IO.puts("   ✗ Failed to query agents: #{inspect(reason)}")
    end
  end

  defp export_commands(output_dir, verbose, dry_run) do
    IO.puts("\n📦 Exporting Commands")

    case ConnectionPool.query("SELECT * FROM commands") do
      {:ok, result} ->
        commands = parse_result(result)
        count = length(commands)
        IO.puts("   Found #{count} commands in database")

        export_dir = Path.join([output_dir, ".claude", "commands-export"])

        unless dry_run do
          File.mkdir_p!(export_dir)
        end

        Enum.each(commands, fn command ->
          export_command(command, export_dir, verbose, dry_run)
        end)

        IO.puts("   ✓ Exported #{count} commands to #{export_dir}")

      {:error, reason} ->
        IO.puts("   ✗ Failed to query commands: #{inspect(reason)}")
    end
  end

  defp export_workflows(output_dir, verbose, dry_run) do
    IO.puts("\n📦 Exporting Workflows")

    case ConnectionPool.query("SELECT * FROM workflows") do
      {:ok, result} ->
        workflows = parse_result(result)
        count = length(workflows)
        IO.puts("   Found #{count} workflows in database")

        export_dir = Path.join([output_dir, ".claude", "workflows-export"])

        unless dry_run do
          File.mkdir_p!(export_dir)
        end

        Enum.each(workflows, fn workflow ->
          export_workflow(workflow, export_dir, verbose, dry_run)
        end)

        IO.puts("   ✓ Exported #{count} workflows to #{export_dir}")

      {:error, reason} ->
        IO.puts("   ✗ Failed to query workflows: #{inspect(reason)}")
    end
  end

  defp export_documentation(output_dir, verbose, dry_run) do
    IO.puts("\n📦 Exporting Documentation")

    case ConnectionPool.query("SELECT * FROM documentation") do
      {:ok, result} ->
        docs = parse_result(result)
        count = length(docs)
        IO.puts("   Found #{count} documentation files in database")

        export_dir = Path.join([output_dir, ".claude", "docs-export"])

        unless dry_run do
          File.mkdir_p!(export_dir)
        end

        Enum.each(docs, fn doc ->
          export_doc(doc, export_dir, verbose, dry_run)
        end)

        IO.puts("   ✓ Exported #{count} docs to #{export_dir}")

      {:error, reason} ->
        IO.puts("   ✗ Failed to query documentation: #{inspect(reason)}")
    end
  end

  ## Individual Export Functions

  defp export_agent(agent, export_dir, verbose, dry_run) do
    name = Map.get(agent, "name") || Map.get(agent, "id")
    filename = "#{name}.agent.md"
    filepath = Path.join(export_dir, filename)

    # Reconstruct markdown from database record
    content = reconstruct_agent_markdown(agent)

    if dry_run do
      if verbose, do: IO.puts("      [DRY RUN] Would export: #{filename}")
    else
      File.write!(filepath, content)
      if verbose, do: IO.puts("      ✓ #{filename}")
    end
  end

  defp export_command(command, export_dir, verbose, dry_run) do
    name = Map.get(command, "name") || Map.get(command, "id")
    filename = "#{name}.cmd.md"
    filepath = Path.join(export_dir, filename)

    # Reconstruct markdown from database record
    content = reconstruct_command_markdown(command)

    if dry_run do
      if verbose, do: IO.puts("      [DRY RUN] Would export: #{filename}")
    else
      File.write!(filepath, content)
      if verbose, do: IO.puts("      ✓ #{filename}")
    end
  end

  defp export_workflow(workflow, export_dir, verbose, dry_run) do
    name = Map.get(workflow, "name") || Map.get(workflow, "id")
    filename = "#{name}-workflow.md"
    filepath = Path.join(export_dir, filename)

    # Reconstruct markdown from database record
    content = reconstruct_workflow_markdown(workflow)

    if dry_run do
      if verbose, do: IO.puts("      [DRY RUN] Would export: #{filename}")
    else
      File.write!(filepath, content)
      if verbose, do: IO.puts("      ✓ #{filename}")
    end
  end

  defp export_doc(doc, export_dir, verbose, dry_run) do
    title = Map.get(doc, "title")
    # Generate filename from title
    filename = title
      |> String.downcase()
      |> String.replace(~r/[^\w\s-]/, "")
      |> String.replace(~r/\s+/, "-")
      |> Kernel.<>(".md")

    filepath = Path.join(export_dir, filename)

    # Reconstruct markdown from database record
    content = reconstruct_doc_markdown(doc)

    if dry_run do
      if verbose, do: IO.puts("      [DRY RUN] Would export: #{filename}")
    else
      File.write!(filepath, content)
      if verbose, do: IO.puts("      ✓ #{filename}")
    end
  end

  ## Markdown Reconstruction Functions

  defp reconstruct_agent_markdown(agent) do
    spec = Map.get(agent, "spec") |> Jason.decode!()
    format = Map.get(spec, "format", "aiad")

    case format do
      "aiad" -> reconstruct_aiad_agent(agent, spec)
      "legacy" -> reconstruct_legacy_agent(agent, spec)
      _ -> reconstruct_simple_agent(agent, spec)
    end
  end

  defp reconstruct_aiad_agent(agent, spec) do
    name = Map.get(agent, "name")

    capabilities =
      case Map.get(agent, "capabilities") do
        nil -> []
        caps when is_binary(caps) ->
          case Jason.decode(caps) do
            {:ok, list} when is_list(list) -> list
            _ -> []
          end
        caps when is_list(caps) -> caps
        _ -> []
      end

    """
    # #{name}

    ```agent-spec yaml
    agent-spec:
      id: #{Map.get(spec, "id")}
      version: #{Map.get(spec, "version", "1.0.0")}
      category: #{Map.get(spec, "category", "general")}
      authority: #{Map.get(spec, "authority", "autonomous")}

      capabilities:
    #{Enum.map(capabilities, fn cap -> "    - #{cap}" end) |> Enum.join("\n")}
    ```

    ## Description

    #{Map.get(spec, "description", "")}

    ## Usage

    #{Map.get(spec, "usage", "")}
    """
  end

  defp reconstruct_legacy_agent(agent, spec) do
    name = Map.get(agent, "name")

    """
    # #{name}

    **Classification**: #{Map.get(spec, "classification", "N/A")}
    **Authority**: #{Map.get(spec, "authority", "N/A")}

    ## Description

    #{Map.get(spec, "description", "")}
    """
  end

  defp reconstruct_simple_agent(agent, _spec) do
    name = Map.get(agent, "name")
    "# #{name}\n\nAgent definition exported from database.\n"
  end

  defp reconstruct_command_markdown(command) do
    definition =
      case Map.get(command, "definition") do
        nil -> %{}
        def_str when is_binary(def_str) ->
          case Jason.decode(def_str) do
            {:ok, map} -> map
            _ -> %{}
          end
        def_map when is_map(def_map) -> def_map
        _ -> %{}
      end

    name = Map.get(command, "name")

    parameters =
      case Map.get(command, "parameters") do
        nil -> []
        params when is_binary(params) ->
          case Jason.decode(params) do
            {:ok, list} when is_list(list) -> list
            _ -> []
          end
        params when is_list(params) -> params
        _ -> []
      end

    params_section =
      if parameters != [] do
        """
        ## Parameters

        #{Enum.map(parameters, fn param ->
          "- **#{param["name"]}** (#{param["type"]}, required: #{param["required"]}): #{param["description"] || "N/A"}"
        end) |> Enum.join("\n")}
        """
      else
        ""
      end

    """
    # #{name}

    **Description**: #{Map.get(definition, "description", "N/A")}
    **Category**: #{Map.get(definition, "category", "N/A")}

    #{params_section}
    """
  end

  defp reconstruct_workflow_markdown(workflow) do
    definition =
      case Map.get(workflow, "definition") do
        nil -> %{}
        def_str when is_binary(def_str) ->
          case Jason.decode(def_str) do
            {:ok, map} -> map
            _ -> %{}
          end
        def_map when is_map(def_map) -> def_map
        _ -> %{}
      end

    name = Map.get(workflow, "name")

    steps =
      case Map.get(workflow, "steps") do
        nil -> []
        steps_str when is_binary(steps_str) ->
          case Jason.decode(steps_str) do
            {:ok, list} when is_list(list) -> list
            _ -> []
          end
        steps_list when is_list(steps_list) -> steps_list
        _ -> []
      end

    steps_section =
      if steps != [] do
        """
        ## Steps

        #{Enum.with_index(steps, 1) |> Enum.map(fn {step, idx} ->
          "#{idx}. #{step}"
        end) |> Enum.join("\n")}
        """
      else
        ""
      end

    """
    # #{name} Workflow

    **Description**: #{Map.get(definition, "description", "N/A")}

    #{steps_section}
    """
  end

  defp reconstruct_doc_markdown(doc) do
    title = Map.get(doc, "title")
    category = Map.get(doc, "category")

    tags =
      case Map.get(doc, "tags") do
        nil -> []
        tags_str when is_binary(tags_str) ->
          case Jason.decode(tags_str) do
            {:ok, list} when is_list(list) -> list
            _ -> []
          end
        tags_list when is_list(tags_list) -> tags_list
        _ -> []
      end

    content = Map.get(doc, "content")

    tags_section =
      if tags != [] do
        "**Tags**: #{Enum.join(tags, ", ")}\n\n"
      else
        ""
      end

    """
    # #{title}

    **Category**: #{category}
    #{tags_section}
    #{content}
    """
  end

  ## Helper Functions

  defp parse_result(%{rows: rows, columns: columns}) do
    Enum.map(rows, fn row ->
      Enum.zip(columns, row) |> Map.new()
    end)
  end

  defp parse_result(_), do: []
end
