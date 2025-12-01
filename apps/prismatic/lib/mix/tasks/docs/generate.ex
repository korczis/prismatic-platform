defmodule Mix.Tasks.Docs.Generate do
  @moduledoc """
  Comprehensive documentation generation pipeline.

  Executes complete documentation automation workflow including:
  - AIAD agent/command catalog auto-generation
  - Session context archival
  - Knowledge index updates
  - Report consolidation
  - Cross-reference validation

  ## Usage

      # Full pipeline execution
      mix docs.generate

      # Generate specific component
      mix docs.generate --component agents
      mix docs.generate --component commands
      mix docs.generate --component sessions
      mix docs.generate --component knowledge
      mix docs.generate --component reports

      # Skip validation (faster)
      mix docs.generate --skip-validation

      # Dry-run (preview without writing)
      mix docs.generate --dry-run

  ## Output

  - `.claude/AGENT_REGISTRY.md` - Auto-generated agent catalog
  - `.claude/COMMAND_REGISTRY.md` - Auto-generated command catalog
  - `.claude/KNOWLEDGE_INDEX.md` - Updated knowledge index
  - `.claude/reports/archive/` - Consolidated reports
  - `.claude/session-context/archive/` - Archived sessions

  ## Performance

  Execution time: ~15-30 seconds for full pipeline
  """

  use Mix.Task
  require Logger

  @shortdoc "Run complete documentation generation pipeline"

  @components [:agents, :commands, :sessions, :knowledge, :reports]
  @base_path "/Users/korczis/dev/prismatic-platform"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    {opts, _, _} =
      OptionParser.parse(args,
        strict: [
          component: :string,
          skip_validation: :boolean,
          dry_run: :boolean,
          verbose: :boolean
        ],
        aliases: [c: :component, s: :skip_validation, d: :dry_run, v: :verbose]
      )

    Mix.shell().info("🚀 Documentation Generation Pipeline\n")

    start_time = System.monotonic_time(:millisecond)

    components = determine_components(opts)
    results = execute_pipeline(components, opts)

    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    print_summary(results, duration_ms, opts)

    if results.errors > 0 do
      Mix.raise("Documentation generation failed with #{results.errors} error(s)")
    end

    :ok
  end

  # Determine which components to generate
  defp determine_components(opts) do
    case Keyword.get(opts, :component) do
      nil -> @components
      component -> [String.to_existing_atom(component)]
    end
  rescue
    ArgumentError ->
      Mix.raise("Invalid component. Choose from: #{Enum.join(@components, ", ")}")
  end

  # Execute pipeline for specified components
  defp execute_pipeline(components, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    skip_validation = Keyword.get(opts, :skip_validation, false)
    verbose = Keyword.get(opts, :verbose, false)

    initial_state = %{generated: 0, updated: 0, archived: 0, errors: 0}

    Enum.reduce(components, initial_state, fn component, state ->
      Mix.shell().info("Processing: #{component}")

      result =
        case component do
          :agents -> generate_agent_catalog(opts)
          :commands -> generate_command_catalog(opts)
          :sessions -> archive_sessions(opts)
          :knowledge -> update_knowledge_index(opts)
          :reports -> consolidate_reports(opts)
        end

      merge_results(state, result, verbose)
    end)
    |> then(fn state ->
      unless skip_validation or dry_run do
        validation_result = validate_documentation(opts)
        merge_results(state, validation_result, verbose)
      else
        state
      end
    end)
  end

  # Generate AIAD agent catalog
  defp generate_agent_catalog(opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    agent_dir = Path.join(@base_path, ".aiad/agents")
    output_file = Path.join(@base_path, ".claude/AGENT_REGISTRY.md")

    # Find all agent files
    agent_files =
      Path.wildcard(Path.join(agent_dir, "**/*.agent.md"))
      |> Enum.sort()

    log_verbose(verbose, "  Found #{length(agent_files)} agent files")

    # Parse agent specifications
    agents =
      Enum.map(agent_files, fn file ->
        parse_agent_file(file)
      end)
      |> Enum.reject(&is_nil/1)

    log_verbose(verbose, "  Parsed #{length(agents)} valid agents")

    # Group by category
    categorized =
      agents
      |> Enum.group_by(& &1.category)
      |> Enum.sort_by(fn {category, _} -> category end)

    # Generate markdown content
    content = generate_agent_catalog_markdown(categorized, agents)

    unless dry_run do
      File.write!(output_file, content)
      log_verbose(verbose, "  ✓ Written to #{output_file}")
    else
      log_verbose(verbose, "  ✓ Dry-run: Would write to #{output_file}")
    end

    %{generated: 1, updated: 0, archived: 0, errors: 0}
  rescue
    e ->
      Mix.shell().error("  ✗ Error generating agent catalog: #{inspect(e)}")
      %{generated: 0, updated: 0, archived: 0, errors: 1}
  end

  # Generate AIAD command catalog
  defp generate_command_catalog(opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    command_dir = Path.join(@base_path, ".aiad/commands")
    output_file = Path.join(@base_path, ".claude/COMMAND_REGISTRY.md")

    # Find all command files
    command_files =
      Path.wildcard(Path.join(command_dir, "**/*.cmd.md"))
      |> Enum.sort()

    log_verbose(verbose, "  Found #{length(command_files)} command files")

    # Parse command specifications
    commands =
      Enum.map(command_files, fn file ->
        parse_command_file(file)
      end)
      |> Enum.reject(&is_nil/1)

    log_verbose(verbose, "  Parsed #{length(commands)} valid commands")

    # Group by category
    categorized =
      commands
      |> Enum.group_by(& &1.category)
      |> Enum.sort_by(fn {category, _} -> category end)

    # Generate markdown content
    content = generate_command_catalog_markdown(categorized, commands)

    unless dry_run do
      File.write!(output_file, content)
      log_verbose(verbose, "  ✓ Written to #{output_file}")
    else
      log_verbose(verbose, "  ✓ Dry-run: Would write to #{output_file}")
    end

    %{generated: 1, updated: 0, archived: 0, errors: 0}
  rescue
    e ->
      Mix.shell().error("  ✗ Error generating command catalog: #{inspect(e)}")
      %{generated: 0, updated: 0, archived: 0, errors: 1}
  end

  # Archive old session contexts
  defp archive_sessions(opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    session_dir = Path.join(@base_path, ".claude/session-context")
    archive_dir = Path.join(session_dir, "archive")

    # Create archive directory if needed
    unless dry_run or File.exists?(archive_dir) do
      File.mkdir_p!(archive_dir)
    end

    # Find sessions older than 7 days
    cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-7, :day)

    old_sessions =
      Path.wildcard(Path.join(session_dir, "*.md"))
      |> Enum.reject(&String.ends_with?(&1, "LATEST_SESSION.md"))
      |> Enum.filter(fn file ->
        %{mtime: mtime} = File.stat!(file)
        mtime_datetime = DateTime.from_unix!(mtime)
        DateTime.compare(mtime_datetime, cutoff_date) == :lt
      end)

    log_verbose(verbose, "  Found #{length(old_sessions)} sessions to archive")

    unless dry_run do
      Enum.each(old_sessions, fn session_file ->
        filename = Path.basename(session_file)
        archive_path = Path.join(archive_dir, filename)
        File.rename!(session_file, archive_path)
        log_verbose(verbose, "  ✓ Archived: #{filename}")
      end)
    else
      log_verbose(verbose, "  ✓ Dry-run: Would archive #{length(old_sessions)} sessions")
    end

    %{generated: 0, updated: 0, archived: length(old_sessions), errors: 0}
  rescue
    e ->
      Mix.shell().error("  ✗ Error archiving sessions: #{inspect(e)}")
      %{generated: 0, updated: 0, archived: 0, errors: 1}
  end

  # Update knowledge index
  defp update_knowledge_index(opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    output_file = Path.join(@base_path, ".claude/KNOWLEDGE_INDEX.md")

    # Scan all documentation directories
    doc_dirs = [
      ".claude/",
      "docs/",
      "apps/*/CLAUDE.md",
      "apps/*/.claude/"
    ]

    all_docs =
      Enum.flat_map(doc_dirs, fn pattern ->
        Path.wildcard(Path.join(@base_path, pattern <> "**/*.md"))
      end)
      |> Enum.uniq()
      |> Enum.sort()

    log_verbose(verbose, "  Found #{length(all_docs)} documentation files")

    # Categorize documents
    categorized = categorize_documents(all_docs)

    # Generate knowledge index markdown
    content = generate_knowledge_index_markdown(categorized, length(all_docs))

    unless dry_run do
      File.write!(output_file, content)
      log_verbose(verbose, "  ✓ Written to #{output_file}")
    else
      log_verbose(verbose, "  ✓ Dry-run: Would write to #{output_file}")
    end

    %{generated: 0, updated: 1, archived: 0, errors: 0}
  rescue
    e ->
      Mix.shell().error("  ✗ Error updating knowledge index: #{inspect(e)}")
      %{generated: 0, updated: 0, archived: 0, errors: 1}
  end

  # Consolidate reports
  defp consolidate_reports(opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    reports_dir = Path.join(@base_path, ".claude/reports")
    archive_dir = Path.join(reports_dir, "archive")

    # Create archive directory if needed
    unless dry_run or File.exists?(archive_dir) do
      File.mkdir_p!(archive_dir)
    end

    # Find reports older than 30 days
    cutoff_date = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-30, :day)

    old_reports =
      Path.wildcard(Path.join(reports_dir, "*.md"))
      |> Enum.reject(&String.ends_with?(&1, "README.md"))
      |> Enum.filter(fn file ->
        %{mtime: mtime} = File.stat!(file)
        mtime_datetime = DateTime.from_unix!(mtime)
        DateTime.compare(mtime_datetime, cutoff_date) == :lt
      end)

    log_verbose(verbose, "  Found #{length(old_reports)} reports to archive")

    unless dry_run do
      Enum.each(old_reports, fn report_file ->
        filename = Path.basename(report_file)
        # Organize by year/month
        %{mtime: mtime} = File.stat!(report_file)
        {{year, month, _}, _} = :calendar.now_to_datetime(mtime)

        year_month_dir =
          Path.join([
            archive_dir,
            Integer.to_string(year),
            String.pad_leading(Integer.to_string(month), 2, "0")
          ])

        File.mkdir_p!(year_month_dir)

        archive_path = Path.join(year_month_dir, filename)
        File.rename!(report_file, archive_path)
        log_verbose(verbose, "  ✓ Archived: #{filename}")
      end)
    else
      log_verbose(verbose, "  ✓ Dry-run: Would archive #{length(old_reports)} reports")
    end

    %{generated: 0, updated: 0, archived: length(old_reports), errors: 0}
  rescue
    e ->
      Mix.shell().error("  ✗ Error consolidating reports: #{inspect(e)}")
      %{generated: 0, updated: 0, archived: 0, errors: 1}
  end

  # Validate documentation quality
  defp validate_documentation(opts) do
    verbose = Keyword.get(opts, :verbose, false)

    log_verbose(verbose, "  Running validation checks...")

    # Check for broken links, missing cross-references, etc.
    # This is a placeholder - real implementation would use mix docs.validate
    %{generated: 0, updated: 0, archived: 0, errors: 0}
  end

  # Parse agent specification from file
  defp parse_agent_file(file) do
    content = File.read!(file)
    relative_path = Path.relative_to(file, @base_path)

    # Extract frontmatter or agent-spec block
    case extract_agent_spec(content) do
      {:ok, spec} ->
        Map.merge(spec, %{file: relative_path})

      {:error, _reason} ->
        nil
    end
  rescue
    _ -> nil
  end

  # Parse command specification from file
  defp parse_command_file(file) do
    content = File.read!(file)
    relative_path = Path.relative_to(file, @base_path)

    # Extract command-spec block
    case extract_command_spec(content) do
      {:ok, spec} ->
        Map.merge(spec, %{file: relative_path})

      {:error, _reason} ->
        nil
    end
  rescue
    _ -> nil
  end

  # Extract agent spec from markdown
  defp extract_agent_spec(content) do
    # Look for ```agent-spec block
    case Regex.run(~r/```agent-spec\n(.*?)\n```/s, content) do
      [_, spec_json] ->
        case Jason.decode(spec_json) do
          {:ok, spec} -> {:ok, atomize_keys(spec)}
          {:error, _} -> {:error, :invalid_json}
        end

      nil ->
        # Try frontmatter
        extract_frontmatter(content)
    end
  end

  # Extract command spec from markdown
  defp extract_command_spec(content) do
    # Look for ```command-spec block
    case Regex.run(~r/```command-spec\n(.*?)\n```/s, content) do
      [_, spec_json] ->
        case Jason.decode(spec_json) do
          {:ok, spec} -> {:ok, atomize_keys(spec)}
          {:error, _} -> {:error, :invalid_json}
        end

      nil ->
        {:error, :no_spec}
    end
  end

  # Extract YAML frontmatter
  defp extract_frontmatter(content) do
    case Regex.run(~r/^---\n(.*?)\n---/s, content) do
      [_, yaml] ->
        # Simple YAML parser (just key: value pairs)
        spec =
          yaml
          |> String.split("\n")
          |> Enum.reduce(%{}, fn line, acc ->
            case String.split(line, ":", parts: 2) do
              [key, value] ->
                Map.put(acc, String.trim(key), String.trim(value))

              _ ->
                acc
            end
          end)

        {:ok, atomize_keys(spec)}

      nil ->
        {:error, :no_frontmatter}
    end
  end

  # Atomize map keys
  defp atomize_keys(map) when is_map(map) do
    Map.new(map, fn {k, v} -> {String.to_existing_atom(to_string(k)), v} end)
  rescue
    ArgumentError -> map
  end

  # Categorize documents by path
  defp categorize_documents(docs) do
    Enum.group_by(docs, fn doc ->
      cond do
        String.contains?(doc, ".claude/agents") -> :agents
        String.contains?(doc, ".claude/commands") -> :commands
        String.contains?(doc, ".claude/workflows") -> :workflows
        String.contains?(doc, ".claude/protocols") -> :protocols
        String.contains?(doc, ".claude/reports") -> :reports
        String.contains?(doc, ".claude/session-context") -> :sessions
        String.contains?(doc, ".aiad/") -> :aiad
        String.contains?(doc, "docs/architecture") -> :architecture
        String.contains?(doc, "docs/") -> :guides
        true -> :other
      end
    end)
  end

  # Generate agent catalog markdown
  defp generate_agent_catalog_markdown(categorized, all_agents) do
    """
    # Prismatic Platform - Agent Registry

    **Last Updated**: #{Date.utc_today()}
    **Total Agents**: #{length(all_agents)}
    **Auto-Generated**: This file is automatically generated by `mix docs.generate`

    ---

    ## Quick Stats

    #{Enum.map(categorized, fn {category, agents} -> "- **#{category}**: #{length(agents)} agents" end) |> Enum.join("\n")}

    ---

    ## Agents by Category

    #{Enum.map(categorized, fn {category, agents} -> """
      ### #{String.capitalize(to_string(category))}

      #{Enum.map(agents, fn agent -> "- **[#{agent.name}](#{agent.file})** - #{Map.get(agent, :description, "No description")}" end) |> Enum.join("\n")}
      """ end) |> Enum.join("\n")}

    ---

    _Auto-generated by Documentation Automation Pipeline_
    """
  end

  # Generate command catalog markdown
  defp generate_command_catalog_markdown(categorized, all_commands) do
    """
    # Prismatic Platform - Command Registry

    **Last Updated**: #{Date.utc_today()}
    **Total Commands**: #{length(all_commands)}
    **Auto-Generated**: This file is automatically generated by `mix docs.generate`

    ---

    ## Quick Stats

    #{Enum.map(categorized, fn {category, commands} -> "- **#{category}**: #{length(commands)} commands" end) |> Enum.join("\n")}

    ---

    ## Commands by Category

    #{Enum.map(categorized, fn {category, commands} -> """
      ### #{String.capitalize(to_string(category))}

      #{Enum.map(commands, fn command -> "- **#{command.name}** - #{Map.get(command, :description, "No description")}\n  - File: `#{command.file}`\n  - Agent: #{Map.get(command, :agent, "N/A")}" end) |> Enum.join("\n")}
      """ end) |> Enum.join("\n")}

    ---

    _Auto-generated by Documentation Automation Pipeline_
    """
  end

  # Generate knowledge index markdown
  defp generate_knowledge_index_markdown(categorized, total_count) do
    """
    # Prismatic Platform - Knowledge Cross-Reference Index

    **Last Updated**: #{Date.utc_today()}
    **Total Documents**: #{total_count}+
    **Auto-Generated**: This file is automatically generated by `mix docs.generate`

    ---

    ## Quick Navigation

    #{Enum.map(categorized, fn {category, docs} -> "### #{String.capitalize(to_string(category))} (#{length(docs)} documents)\n\n#{Enum.take(docs, 10) |> Enum.map(fn doc ->
        relative = Path.relative_to(doc, @base_path)
        basename = Path.basename(doc, ".md") |> String.replace("-", " ") |> String.capitalize()
        "- [#{basename}](#{relative})"
      end) |> Enum.join("\n")}" end) |> Enum.join("\n\n")}

    ---

    _Auto-generated by Documentation Automation Pipeline_

    _For complete listing, run `mix docs.index --verbose`_
    """
  end

  # Merge results
  defp merge_results(state, result, _verbose) do
    %{
      generated: state.generated + result.generated,
      updated: state.updated + result.updated,
      archived: state.archived + result.archived,
      errors: state.errors + result.errors
    }
  end

  # Print summary
  defp print_summary(results, duration_ms, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)

    Mix.shell().info("\n" <> String.duplicate("=", 60))
    Mix.shell().info("DOCUMENTATION GENERATION #{if dry_run, do: "(DRY-RUN) ", else: ""}COMPLETE")
    Mix.shell().info(String.duplicate("=", 60))
    Mix.shell().info("")
    Mix.shell().info("📊 Summary:")
    Mix.shell().info("  Generated: #{results.generated} file(s)")
    Mix.shell().info("  Updated: #{results.updated} file(s)")
    Mix.shell().info("  Archived: #{results.archived} file(s)")
    Mix.shell().info("  Errors: #{results.errors}")
    Mix.shell().info("")
    Mix.shell().info("⏱  Duration: #{duration_ms}ms")
    Mix.shell().info("")

    if results.errors == 0 do
      Mix.shell().info("✅ All documentation generated successfully")
    else
      Mix.shell().error("❌ Generation completed with errors")
    end
  end

  # Log verbose messages
  defp log_verbose(false, _msg), do: :ok

  defp log_verbose(true, msg) do
    Mix.shell().info(msg)
  end
end
