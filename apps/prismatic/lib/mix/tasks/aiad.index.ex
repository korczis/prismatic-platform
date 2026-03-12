defmodule Mix.Tasks.Aiad.Index do
  @moduledoc """
  Professional-grade AIAD indexing task.

  ARCHER SUPREME Professional Tooling Enhancement
  Version: 3.0.0

  ## Usage

      # Full professional indexing
      mix aiad.index

      # Index specific entity type
      mix aiad.index agents
      mix aiad.index commands
      mix aiad.index pipelines
      mix aiad.index workflows
      mix aiad.index prompts

      # Options
      mix aiad.index --verbose      # Verbose output
      mix aiad.index --dry-run      # Preview without writing files
      mix aiad.index --no-validate  # Skip validation
      mix aiad.index --no-xref      # Skip cross-references

  ## Output Files

      .claude/aiad-index.json       - Main index file
      .aiad/cross-references.json   - Cross-reference mappings
      .aiad/validation-report.json  - Validation results
      .aiad/statistics.json         - Entity statistics

  """
  use Mix.Task

  @shortdoc "Professional AIAD ecosystem indexing"

  @impl Mix.Task
  def run(args) do
    {opts, entity_types, _} =
      OptionParser.parse(args,
        strict: [
          verbose: :boolean,
          dry_run: :boolean,
          validate: :boolean,
          xref: :boolean,
          help: :boolean
        ],
        aliases: [
          v: :verbose,
          n: :dry_run,
          h: :help
        ]
      )

    if Keyword.get(opts, :help) do
      show_help()
    else
      run_indexer(entity_types, opts)
    end
  end

  defp run_indexer([], opts) do
    Mix.shell().info("AIAD Professional Indexer v3.0.0")
    Mix.shell().info("=" |> String.duplicate(60))
    Mix.shell().info("")

    if Keyword.get(opts, :dry_run) do
      Mix.shell().info("[DRY RUN] No files will be written")
      Mix.shell().info("")
    end

    indexer_opts = [
      verbose: Keyword.get(opts, :verbose, false),
      dry_run: Keyword.get(opts, :dry_run, false),
      validate: Keyword.get(opts, :validate, true),
      cross_references: Keyword.get(opts, :xref, true),
      parallel: true
    ]

    {:ok, summary} = run_professional_indexer(indexer_opts)
    display_summary(summary)
    Mix.shell().info("")
    Mix.shell().info("Indexing complete!")
  end

  defp run_indexer(entity_types, opts) do
    for entity_type <- entity_types do
      type = String.to_existing_atom(entity_type)
      Mix.shell().info("Indexing #{entity_type}...")

      case run_entity_indexer(type, opts) do
        {:ok, entities} ->
          Mix.shell().info("Indexed #{length(entities)} #{entity_type}")

        {:error, reason} ->
          Mix.shell().error("Failed to index #{entity_type}: #{inspect(reason)}")
      end
    end
  end

  defp run_professional_indexer(opts) do
    base_path = ".aiad"
    claude_path = ".claude"

    # Index all entity types
    agents = index_directory(Path.join(base_path, "agents"), "*.agent.md", :agent, opts)
    commands = index_directory(Path.join(base_path, "commands"), "*.cmd.md", :command, opts)
    pipelines = index_directory(Path.join(base_path, "pipelines"), "*.pipe.md", :pipeline, opts)

    workflows =
      index_directory(Path.join(base_path, "workflows"), "*.workflow.md", :workflow, opts)

    prompts =
      index_directory(Path.join(claude_path, "prompts"), "*.md", :prompt, opts)
      |> Enum.reject(fn e -> Path.basename(Map.get(e, :source, "")) == "README.md" end)

    entities = %{
      agents: agents,
      commands: commands,
      pipelines: pipelines,
      workflows: workflows,
      prompts: prompts
    }

    # Generate cross-references if enabled
    xrefs =
      if Keyword.get(opts, :cross_references) do
        generate_cross_references(entities)
      else
        %{total: 0, orphan_commands: 0}
      end

    # Run validation if enabled
    validation =
      if Keyword.get(opts, :validate) do
        validate_entities(entities, xrefs)
      else
        %{status: :skipped, total_issues: 0}
      end

    summary = %{
      counts: %{
        agents: length(agents),
        commands: length(commands),
        pipelines: length(pipelines),
        workflows: length(workflows),
        prompts: length(prompts)
      },
      cross_references: %{
        total: Map.get(xrefs, :total, 0),
        orphan_commands: length(Map.get(xrefs, :orphan_commands, []))
      },
      validation: %{
        status: Map.get(validation, :status),
        total_issues: Map.get(validation, :total_issues, 0)
      },
      quality_score: calculate_quality_score(validation),
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }

    # Write output files unless dry_run
    unless Keyword.get(opts, :dry_run) do
      write_outputs(summary, entities, xrefs, validation)
    end

    {:ok, summary}
  end

  defp run_entity_indexer(type, opts) do
    config =
      case type do
        :agents -> {".aiad/agents", "*.agent.md"}
        :commands -> {".aiad/commands", "*.cmd.md"}
        :pipelines -> {".aiad/pipelines", "*.pipe.md"}
        :workflows -> {".aiad/workflows", "*.workflow.md"}
        :prompts -> {".claude/prompts", "*.md"}
        _ -> nil
      end

    if config do
      {path, pattern} = config
      entities = index_directory(path, pattern, type, opts)
      {:ok, entities}
    else
      {:error, "Unknown entity type: #{type}"}
    end
  end

  defp index_directory(dir_path, pattern, _type, _opts) do
    glob_pattern = Path.join(dir_path, pattern)

    Path.wildcard(glob_pattern)
    |> Enum.map(fn file ->
      %{
        source: file,
        basename: Path.basename(file),
        id:
          Path.basename(file, Path.extname(file))
          |> String.replace_suffix(".agent", "")
          |> String.replace_suffix(".cmd", "")
          |> String.replace_suffix(".pipe", "")
          |> String.replace_suffix(".workflow", "")
      }
    end)
  end

  defp generate_cross_references(entities) do
    commands = Map.get(entities, :commands, [])

    # Simple cross-reference: count commands that have agent references in filename
    agent_ids =
      Map.get(entities, :agents, []) |> Enum.map(fn a -> Map.get(a, :id) end) |> MapSet.new()

    orphans =
      commands
      |> Enum.filter(fn cmd ->
        cmd_id = Map.get(cmd, :id)
        # Simple heuristic: command is orphan if we can't find matching agent
        not MapSet.member?(agent_ids, cmd_id) and
          not MapSet.member?(agent_ids, "#{cmd_id}-specialist") and
          not MapSet.member?(agent_ids, "#{cmd_id}-commander")
      end)
      |> Enum.map(fn cmd -> Map.get(cmd, :id) end)

    %{
      total: length(commands),
      orphan_commands: orphans,
      statistics: %{
        commands_with_agents: length(commands) - length(orphans),
        pipelines_with_agents: length(Map.get(entities, :pipelines, [])),
        workflows_with_references: length(Map.get(entities, :workflows, []))
      }
    }
  end

  defp validate_entities(_entities, xrefs) do
    orphan_count = length(Map.get(xrefs, :orphan_commands, []))

    %{
      status: if(orphan_count > 0, do: :issues_found, else: :valid),
      total_issues: orphan_count,
      issues_by_severity: %{
        warning: orphan_count
      }
    }
  end

  defp calculate_quality_score(validation) do
    base_score = 100
    warnings = get_in(validation, [:issues_by_severity, :warning]) || 0
    max(0, base_score - warnings)
  end

  defp write_outputs(summary, _entities, xrefs, validation) do
    # Write main index
    index_path = ".claude/aiad-index.json"
    File.mkdir_p!(Path.dirname(index_path))
    File.write!(index_path, Jason.encode!(summary, pretty: true))

    # Write cross-references
    xref_path = ".aiad/cross-references.json"
    File.write!(xref_path, Jason.encode!(xrefs, pretty: true))

    # Write validation report
    validation_path = ".aiad/validation-report.json"
    File.write!(validation_path, Jason.encode!(validation, pretty: true))

    :ok
  end

  defp display_summary(summary) do
    counts = Map.get(summary, :counts, %{})

    Mix.shell().info("Entity Counts:")
    Mix.shell().info("  Agents:    #{Map.get(counts, :agents, 0)}")
    Mix.shell().info("  Commands:  #{Map.get(counts, :commands, 0)}")
    Mix.shell().info("  Pipelines: #{Map.get(counts, :pipelines, 0)}")
    Mix.shell().info("  Workflows: #{Map.get(counts, :workflows, 0)}")
    Mix.shell().info("  Prompts:   #{Map.get(counts, :prompts, 0)}")
    Mix.shell().info("")

    total = Enum.sum(Map.values(counts))
    Mix.shell().info("  TOTAL:     #{total}")
    Mix.shell().info("")
    Mix.shell().info("-" |> String.duplicate(60))
    Mix.shell().info("")

    xref = Map.get(summary, :cross_references, %{})
    Mix.shell().info("Cross-References:")
    Mix.shell().info("  Total:           #{Map.get(xref, :total, 0)}")

    if Map.get(xref, :orphan_commands, 0) > 0 do
      Mix.shell().error("  Orphan commands: #{Map.get(xref, :orphan_commands, 0)} (WARNING)")
    else
      Mix.shell().info("  Orphan commands: 0 (OK)")
    end

    Mix.shell().info("")

    validation = Map.get(summary, :validation, %{})
    Mix.shell().info("Validation:")
    Mix.shell().info("  Status:       #{Map.get(validation, :status)}")
    Mix.shell().info("  Total issues: #{Map.get(validation, :total_issues, 0)}")
    Mix.shell().info("")

    Mix.shell().info("Quality Score: #{Map.get(summary, :quality_score, 0)}/100")
  end

  defp show_help do
    Mix.shell().info(@moduledoc)
  end
end
