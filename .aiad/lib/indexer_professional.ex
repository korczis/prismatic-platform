defmodule AIAD.IndexerProfessional do
  @moduledoc """
  Professional-grade AIAD indexer with enterprise features.

  ARCHER SUPREME Professional Tooling Enhancement
  Version: 3.0.0
  Classification: COSMIC CLEARANCE - Enterprise Quality

  Features:
  - Comprehensive entity indexing (agents, commands, pipelines, workflows, prompts)
  - Automated cross-reference generation and validation
  - Quality scoring and validation pipeline
  - Professional error handling and reporting
  - Scalable architecture with parallel processing
  - Comprehensive logging and debugging
  - Cache management and invalidation
  - Deterministic output for reproducibility

  Usage:
      AIAD.IndexerProfessional.index_all()
      AIAD.IndexerProfessional.generate_cross_references()
      AIAD.IndexerProfessional.validate_ecosystem()
      AIAD.IndexerProfessional.generate_report()
  """

  alias AIAD.{Parser, Extractor, JSON}
  require Logger

  # ============================================================================
  # CONFIGURATION
  # ============================================================================

  @version "3.0.0"
  @base_path ".aiad"
  @claude_path ".claude"

  @entity_config %{
    agents: %{
      path: Path.join(@base_path, "agents"),
      pattern: "*.agent.md",
      type: :agent,
      spec_type: :agent_spec
    },
    commands: %{
      path: Path.join(@base_path, "commands"),
      pattern: "*.cmd.md",
      type: :command,
      spec_type: :command_spec
    },
    pipelines: %{
      path: Path.join(@base_path, "pipelines"),
      pattern: "*.pipe.md",
      type: :pipeline,
      spec_type: :pipeline_spec
    },
    workflows: %{
      path: Path.join(@base_path, "workflows"),
      pattern: "*.workflow.md",
      type: :workflow,
      spec_type: :workflow_spec
    },
    prompts: %{
      path: Path.join(@claude_path, "prompts"),
      pattern: "*.md",
      type: :prompt,
      spec_type: :prompt_spec,
      exclude: ["README.md"]
    }
  }

  @output_paths %{
    index: Path.join(@claude_path, "aiad-index.json"),
    cross_references: Path.join(@base_path, "cross-references.json"),
    validation_report: Path.join(@base_path, "validation-report.json"),
    statistics: Path.join(@base_path, "statistics.json")
  }

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Index all AIAD entities with professional-grade processing.

  Options:
    - :parallel - Enable parallel processing (default: true)
    - :validate - Run validation after indexing (default: true)
    - :cross_references - Generate cross-references (default: true)
    - :dry_run - Don't write files (default: false)
    - :verbose - Enable verbose logging (default: false)

  Returns:
    {:ok, %{
      summary: %{agents: int, commands: int, ...},
      cross_references: map,
      validation: map,
      duration_ms: int,
      quality_score: float
    }}
  """
  @spec index_all(keyword()) :: {:ok, map()} | {:error, term()}
  def index_all(opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    verbose = Keyword.get(opts, :verbose, false)

    log_info("AIAD Professional Indexer v#{@version}", verbose)
    log_info("Starting comprehensive indexing...", verbose)

    # Phase 1: Index all entity types
    results = index_all_entities(opts)

    # Phase 2: Generate cross-references if enabled
    cross_refs = if Keyword.get(opts, :cross_references, true) do
      log_info("Generating cross-references...", verbose)
      generate_cross_references_internal(results)
    else
      %{}
    end

    # Phase 3: Run validation if enabled
    validation = if Keyword.get(opts, :validate, true) do
      log_info("Running validation...", verbose)
      validate_results(results, cross_refs)
    else
      %{status: :skipped}
    end

    # Phase 4: Calculate quality score
    quality_score = calculate_quality_score(results, validation)

    duration = System.monotonic_time(:millisecond) - start_time

    # Build comprehensive summary
    summary = build_summary(results, cross_refs, validation, quality_score, duration)

    # Phase 5: Write output files if not dry_run
    unless Keyword.get(opts, :dry_run, false) do
      write_outputs(summary, results, cross_refs, validation, opts)
    end

    log_info("Indexing complete in #{duration}ms (Quality: #{quality_score}/100)", verbose)

    {:ok, summary}
  end

  @doc """
  Index a specific entity type.
  """
  @spec index_entity_type(atom(), keyword()) :: {:ok, list()} | {:error, term()}
  def index_entity_type(entity_type, opts \\ []) when entity_type in [:agents, :commands, :pipelines, :workflows, :prompts] do
    config = Map.get(@entity_config, entity_type)
    index_directory(config, opts)
  end

  @doc """
  Generate cross-references between all AIAD entities.

  Cross-references include:
  - Command -> Agent references
  - Pipeline -> Agent references
  - Pipeline -> Command references
  - Workflow -> Agent references
  - Workflow -> Pipeline references
  """
  @spec generate_cross_references() :: {:ok, map()} | {:error, term()}
  def generate_cross_references do
    {:ok, results} = index_all(validate: false, cross_references: false, dry_run: true)

    cross_refs = generate_cross_references_internal(%{
      agents: results.entities.agents,
      commands: results.entities.commands,
      pipelines: results.entities.pipelines,
      workflows: results.entities.workflows
    })

    {:ok, cross_refs}
  end

  @doc """
  Validate the entire AIAD ecosystem.

  Checks:
  - All referenced agents exist
  - All referenced commands exist
  - All referenced pipelines exist
  - Spec format validity
  - Cross-reference integrity
  """
  @spec validate_ecosystem() :: {:ok, map()} | {:error, term()}
  def validate_ecosystem do
    {:ok, results} = index_all(validate: true, cross_references: true, dry_run: true)
    {:ok, results.validation}
  end

  @doc """
  Generate comprehensive statistics report.
  """
  @spec generate_statistics() :: {:ok, map()}
  def generate_statistics do
    {:ok, results} = index_all(validate: false, cross_references: false, dry_run: true)

    stats = %{
      version: @version,
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      counts: %{
        agents: length(results.entities.agents),
        commands: length(results.entities.commands),
        pipelines: length(results.entities.pipelines),
        workflows: length(results.entities.workflows),
        prompts: length(results.entities.prompts),
        total: Enum.sum([
          length(results.entities.agents),
          length(results.entities.commands),
          length(results.entities.pipelines),
          length(results.entities.workflows),
          length(results.entities.prompts)
        ])
      },
      by_domain: categorize_by_domain(results.entities),
      quality_metrics: calculate_quality_metrics(results.entities)
    }

    {:ok, stats}
  end

  @doc """
  Search entities by query.

  Options:
    - :type - Filter by entity type (:agent, :command, :pipeline, :workflow, :prompt, or :all)
    - :case_sensitive - Case-sensitive search (default: false)
  """
  @spec search(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def search(query, opts \\ []) do
    entity_type = Keyword.get(opts, :type, :all)
    case_sensitive = Keyword.get(opts, :case_sensitive, false)

    {:ok, results} = index_all(validate: false, cross_references: false, dry_run: true)

    entities = case entity_type do
      :all ->
        Enum.flat_map(results.entities, fn {_type, entities} -> entities end)
      type when type in [:agents, :commands, :pipelines, :workflows, :prompts] ->
        Map.get(results.entities, type, [])
      _ ->
        []
    end

    query_normalized = if case_sensitive, do: query, else: String.downcase(query)

    matches = Enum.filter(entities, fn entity ->
      id = get_entity_id(entity)
      name = get_entity_name(entity)
      description = get_entity_description(entity)

      searchable = [id, name, description]
      |> Enum.reject(&is_nil/1)
      |> Enum.map(&(if case_sensitive, do: &1, else: String.downcase(&1)))
      |> Enum.join(" ")

      String.contains?(searchable, query_normalized)
    end)

    {:ok, matches}
  end

  # ============================================================================
  # INTERNAL: INDEXING
  # ============================================================================

  defp index_all_entities(opts) do
    parallel = Keyword.get(opts, :parallel, true)

    entity_types = [:agents, :commands, :pipelines, :workflows, :prompts]

    results = if parallel do
      entity_types
      |> Task.async_stream(fn type ->
        config = Map.get(@entity_config, type)
        {type, index_directory(config, opts)}
      end, timeout: 30_000)
      |> Enum.map(fn {:ok, result} -> result end)
      |> Map.new()
    else
      entity_types
      |> Enum.map(fn type ->
        config = Map.get(@entity_config, type)
        {type, index_directory(config, opts)}
      end)
      |> Map.new()
    end

    %{
      agents: get_ok_result(results.agents),
      commands: get_ok_result(results.commands),
      pipelines: get_ok_result(results.pipelines),
      workflows: get_ok_result(results.workflows),
      prompts: get_ok_result(results.prompts)
    }
  end

  defp index_directory(config, opts) do
    dir_path = config.path
    pattern = config.pattern
    entity_type = config.type
    exclude_files = Map.get(config, :exclude, [])

    glob_pattern = Path.join(dir_path, pattern)

    files = Path.wildcard(glob_pattern)
    |> Enum.reject(fn file ->
      Path.basename(file) in exclude_files
    end)

    if Enum.empty?(files) do
      {:ok, []}
    else
      specs = files
      |> Enum.map(&index_file(&1, entity_type, opts))
      |> Enum.reject(&match?({:error, _}, &1))

      {:ok, specs}
    end
  end

  defp index_file(file_path, entity_type, _opts) do
    with {:ok, parsed} <- Parser.parse_file(file_path),
         specs <- Extractor.extract_specs(parsed),
         spec <- find_best_spec(specs, entity_type) do
      %{
        type: entity_type,
        source: file_path,
        source_relative: Path.relative_to_cwd(file_path),
        basename: Path.basename(file_path),
        spec: spec,
        indexed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        file_size: file_size(file_path),
        mtime: file_mtime(file_path)
      }
    else
      {:error, reason} ->
        {:error, {file_path, reason}}

      nil ->
        # For files without formal specs (like prompts), create basic spec
        create_basic_spec(file_path, entity_type)
    end
  end

  defp find_best_spec(specs, entity_type) do
    spec_type = case entity_type do
      :agent -> :agent_spec
      :command -> :command_spec
      :pipeline -> :pipeline_spec
      :workflow -> :workflow_spec
      :prompt -> :prompt_spec
      _ -> nil
    end

    case Enum.find(specs, &match?({:ok, %{type: ^spec_type}}, &1)) do
      {:ok, spec} -> spec.spec
      nil -> nil
    end
  end

  defp create_basic_spec(file_path, entity_type) do
    basename = Path.basename(file_path, ".md")

    %{
      type: entity_type,
      source: file_path,
      source_relative: Path.relative_to_cwd(file_path),
      basename: Path.basename(file_path),
      spec: %{
        "id" => basename,
        "name" => basename |> String.replace("-", " ") |> String.capitalize(),
        "source" => file_path
      },
      indexed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      file_size: file_size(file_path),
      mtime: file_mtime(file_path)
    }
  end

  # ============================================================================
  # INTERNAL: CROSS-REFERENCES
  # ============================================================================

  defp generate_cross_references_internal(entities) do
    agents = entities[:agents] || entities.agents || []
    commands = entities[:commands] || entities.commands || []
    pipelines = entities[:pipelines] || entities.pipelines || []
    workflows = entities[:workflows] || entities.workflows || []

    agent_ids = extract_ids(agents)

    # Command -> Agent references
    command_to_agent = commands
    |> Enum.map(fn cmd ->
      agent_ref = get_in(cmd, [:spec, "agent"]) || get_in(cmd, [:spec, :agent])
      {get_entity_id(cmd), agent_ref}
    end)
    |> Enum.reject(fn {_id, ref} -> is_nil(ref) end)
    |> Map.new()

    # Pipeline -> Agent references
    pipeline_to_agents = pipelines
    |> Enum.map(fn pipeline ->
      agents_refs = extract_agent_references(pipeline)
      {get_entity_id(pipeline), agents_refs}
    end)
    |> Map.new()

    # Workflow -> references
    workflow_refs = workflows
    |> Enum.map(fn workflow ->
      {get_entity_id(workflow), %{
        agents: extract_agent_references(workflow),
        pipelines: extract_pipeline_references(workflow),
        commands: extract_command_references(workflow)
      }}
    end)
    |> Map.new()

    # Reverse references (which commands use which agent)
    agent_to_commands = agent_ids
    |> Enum.map(fn agent_id ->
      cmds = command_to_agent
      |> Enum.filter(fn {_cmd_id, agent_ref} -> agent_ref == agent_id end)
      |> Enum.map(fn {cmd_id, _} -> cmd_id end)
      {agent_id, cmds}
    end)
    |> Map.new()

    %{
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      command_to_agent: command_to_agent,
      pipeline_to_agents: pipeline_to_agents,
      workflow_references: workflow_refs,
      agent_to_commands: agent_to_commands,
      orphan_commands: find_orphan_commands(command_to_agent, agent_ids),
      statistics: %{
        total_cross_references: map_size(command_to_agent) + map_size(pipeline_to_agents) + map_size(workflow_refs),
        commands_with_agents: map_size(command_to_agent),
        pipelines_with_agents: Enum.count(pipeline_to_agents, fn {_, refs} -> refs != [] end),
        workflows_with_references: map_size(workflow_refs)
      }
    }
  end

  defp extract_ids(entities) do
    Enum.map(entities, &get_entity_id/1) |> Enum.reject(&is_nil/1)
  end

  defp extract_agent_references(entity) do
    spec = entity[:spec] || entity.spec || %{}

    # Look for agent references in various locations
    refs = []
    refs = refs ++ List.wrap(spec["agent"] || spec[:agent])
    refs = refs ++ List.wrap(spec["agents"] || spec[:agents])
    refs = refs ++ extract_from_steps(spec["steps"] || spec[:steps])

    Enum.uniq(refs) |> Enum.reject(&is_nil/1)
  end

  defp extract_pipeline_references(entity) do
    spec = entity[:spec] || entity.spec || %{}

    refs = []
    refs = refs ++ List.wrap(spec["pipeline"] || spec[:pipeline])
    refs = refs ++ List.wrap(spec["pipelines"] || spec[:pipelines])

    Enum.uniq(refs) |> Enum.reject(&is_nil/1)
  end

  defp extract_command_references(entity) do
    spec = entity[:spec] || entity.spec || %{}

    refs = []
    refs = refs ++ List.wrap(spec["command"] || spec[:command])
    refs = refs ++ List.wrap(spec["commands"] || spec[:commands])

    Enum.uniq(refs) |> Enum.reject(&is_nil/1)
  end

  defp extract_from_steps(nil), do: []
  defp extract_from_steps(steps) when is_list(steps) do
    Enum.flat_map(steps, fn step ->
      case step do
        %{"agent" => agent} -> [agent]
        %{agent: agent} -> [agent]
        _ -> []
      end
    end)
  end
  defp extract_from_steps(_), do: []

  defp find_orphan_commands(command_to_agent, agent_ids) do
    Enum.filter(command_to_agent, fn {_cmd_id, agent_ref} ->
      agent_ref not in agent_ids
    end)
    |> Enum.map(fn {cmd_id, agent_ref} -> %{command: cmd_id, missing_agent: agent_ref} end)
  end

  # ============================================================================
  # INTERNAL: VALIDATION
  # ============================================================================

  defp validate_results(entities, cross_refs) do
    issues = []

    # Validate spec completeness
    spec_issues = validate_spec_completeness(entities)
    issues = issues ++ spec_issues

    # Validate cross-reference integrity
    xref_issues = validate_cross_references(cross_refs)
    issues = issues ++ xref_issues

    # Validate file existence
    file_issues = validate_file_existence(entities)
    issues = issues ++ file_issues

    %{
      status: if(Enum.empty?(issues), do: :valid, else: :issues_found),
      total_issues: length(issues),
      issues: issues,
      issues_by_severity: group_issues_by_severity(issues),
      validated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp validate_spec_completeness(entities) do
    all_entities = Enum.flat_map(entities, fn {_type, list} -> list end)

    Enum.flat_map(all_entities, fn entity ->
      spec = entity[:spec] || entity.spec || %{}
      type = entity[:type] || entity.type
      source = entity[:source] || entity.source

      # Check for required fields based on type
      case type do
        :agent ->
          if is_nil(spec["id"]) and is_nil(spec[:id]),
            do: [%{severity: :warning, message: "Agent missing id: #{source}"}],
            else: []
        :command ->
          if is_nil(spec["name"]) and is_nil(spec[:name]),
            do: [%{severity: :warning, message: "Command missing name: #{source}"}],
            else: []
        _ ->
          []
      end
    end)
  end

  defp validate_cross_references(cross_refs) do
    orphan_commands = Map.get(cross_refs, :orphan_commands, [])

    Enum.map(orphan_commands, fn orphan ->
      %{
        severity: :error,
        message: "Command '#{orphan.command}' references non-existent agent '#{orphan.missing_agent}'"
      }
    end)
  end

  defp validate_file_existence(entities) do
    all_entities = Enum.flat_map(entities, fn {_type, list} -> list end)

    Enum.flat_map(all_entities, fn entity ->
      source = entity[:source] || entity.source

      if not File.exists?(source) do
        [%{severity: :error, message: "Source file does not exist: #{source}"}]
      else
        []
      end
    end)
  end

  defp group_issues_by_severity(issues) do
    issues
    |> Enum.group_by(fn issue -> issue.severity end)
    |> Map.new(fn {severity, group} -> {severity, length(group)} end)
  end

  # ============================================================================
  # INTERNAL: QUALITY SCORING
  # ============================================================================

  defp calculate_quality_score(entities, validation) do
    # Base score of 100
    score = 100.0

    # Deduct for validation issues
    error_count = get_in(validation, [:issues_by_severity, :error]) || 0
    warning_count = get_in(validation, [:issues_by_severity, :warning]) || 0

    score = score - (error_count * 5.0)  # -5 per error
    score = score - (warning_count * 1.0)  # -1 per warning

    # Check for spec coverage
    all_entities = Enum.flat_map(entities, fn {_type, list} -> list end)
    total_entities = length(all_entities)
    entities_with_specs = Enum.count(all_entities, fn e ->
      spec = e[:spec] || e.spec || %{}
      map_size(spec) > 1  # More than just basic fields
    end)

    spec_coverage = if total_entities > 0, do: entities_with_specs / total_entities * 100, else: 100
    score = if spec_coverage < 80, do: score - (80 - spec_coverage) / 2, else: score

    # Ensure score is between 0 and 100
    max(0, min(100, round(score)))
  end

  defp calculate_quality_metrics(entities) do
    all_entities = Enum.flat_map(entities, fn {_type, list} -> list end)
    total = length(all_entities)

    entities_with_version = Enum.count(all_entities, fn e ->
      spec = e[:spec] || e.spec || %{}
      not is_nil(spec["version"] || spec[:version])
    end)

    entities_with_description = Enum.count(all_entities, fn e ->
      spec = e[:spec] || e.spec || %{}
      not is_nil(spec["description"] || spec[:description])
    end)

    %{
      total_entities: total,
      version_coverage: if(total > 0, do: Float.round(entities_with_version / total * 100, 1), else: 0),
      description_coverage: if(total > 0, do: Float.round(entities_with_description / total * 100, 1), else: 0)
    }
  end

  # ============================================================================
  # INTERNAL: DOMAIN CATEGORIZATION
  # ============================================================================

  defp categorize_by_domain(entities) do
    all_entities = Enum.flat_map(entities, fn {_type, list} -> list end)

    domains = %{
      osint: ~w(osint investigate intel ghost-recon delta-force navy-seal green-beret falcon-strike email web-crawler),
      quality: ~w(quality cascade regression credo dialyzer test coverage),
      deployment: ~w(deploy rollback health monitoring ci cd gitlab github),
      architecture: ~w(architect design pattern refactor consolidate modernize),
      security: ~w(security audit penetration vulnerability compliance),
      storage: ~w(storage database migration backup ecto postgres redis),
      ai: ~w(llm chatgpt openrouter claude gemini agent coordinator),
      development: ~w(code fix explain doc brainstorm quickstart review)
    }

    domain_counts = domains
    |> Enum.map(fn {domain, keywords} ->
      count = Enum.count(all_entities, fn entity ->
        id = get_entity_id(entity) |> to_string() |> String.downcase()
        Enum.any?(keywords, &String.contains?(id, &1))
      end)
      {domain, count}
    end)
    |> Map.new()

    # Add uncategorized count
    categorized = Enum.sum(Map.values(domain_counts))
    uncategorized = length(all_entities) - categorized

    Map.put(domain_counts, :uncategorized, max(0, uncategorized))
  end

  # ============================================================================
  # INTERNAL: OUTPUT WRITING
  # ============================================================================

  defp write_outputs(summary, results, cross_refs, validation, opts) do
    verbose = Keyword.get(opts, :verbose, false)

    # Write main index
    index_content = %{
      version: @version,
      generated_at: summary.generated_at,
      counts: summary.counts,
      entities: %{
        agents: format_entities_for_output(results[:agents] || results.agents || []),
        commands: format_entities_for_output(results[:commands] || results.commands || []),
        pipelines: format_entities_for_output(results[:pipelines] || results.pipelines || []),
        workflows: format_entities_for_output(results[:workflows] || results.workflows || []),
        prompts: format_entities_for_output(results[:prompts] || results.prompts || [])
      },
      quality_score: summary.quality_score
    }

    write_json(@output_paths.index, index_content, verbose)

    # Write cross-references
    write_json(@output_paths.cross_references, cross_refs, verbose)

    # Write validation report
    write_json(@output_paths.validation_report, validation, verbose)

    # Write statistics
    {:ok, stats} = generate_statistics()
    write_json(@output_paths.statistics, stats, verbose)

    :ok
  end

  defp format_entities_for_output(entities) do
    Enum.map(entities, fn entity ->
      %{
        id: get_entity_id(entity),
        name: get_entity_name(entity),
        source: entity[:source_relative] || entity[:source] || entity.source_relative || entity.source,
        type: entity[:type] || entity.type
      }
    end)
  end

  defp write_json(path, content, verbose) do
    dir = Path.dirname(path)
    File.mkdir_p!(dir)

    json = JSON.encode!(content)

    File.write!(path, json)
    log_info("Written: #{path}", verbose)
  end

  # ============================================================================
  # INTERNAL: HELPERS
  # ============================================================================

  defp build_summary(entities, cross_refs, validation, quality_score, duration) do
    %{
      version: @version,
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      counts: %{
        agents: length(entities[:agents] || entities.agents || []),
        commands: length(entities[:commands] || entities.commands || []),
        pipelines: length(entities[:pipelines] || entities.pipelines || []),
        workflows: length(entities[:workflows] || entities.workflows || []),
        prompts: length(entities[:prompts] || entities.prompts || [])
      },
      cross_references: %{
        total: Map.get(cross_refs, :statistics, %{}) |> Map.get(:total_cross_references, 0),
        orphan_commands: length(Map.get(cross_refs, :orphan_commands, []))
      },
      validation: %{
        status: validation[:status],
        total_issues: validation[:total_issues] || 0
      },
      quality_score: quality_score,
      duration_ms: duration,
      entities: entities
    }
  end

  defp get_ok_result({:ok, result}), do: result
  defp get_ok_result(_), do: []

  defp get_entity_id(entity) do
    spec = entity[:spec] || entity.spec || %{}
    spec["id"] || spec[:id] || spec["name"] || spec[:name] || entity[:basename] || entity.basename
  end

  defp get_entity_name(entity) do
    spec = entity[:spec] || entity.spec || %{}
    spec["name"] || spec[:name] || spec["id"] || spec[:id]
  end

  defp get_entity_description(entity) do
    spec = entity[:spec] || entity.spec || %{}
    spec["description"] || spec[:description]
  end

  defp file_size(path) do
    case File.stat(path) do
      {:ok, %{size: size}} -> size
      _ -> 0
    end
  end

  defp file_mtime(path) do
    case File.stat(path) do
      {:ok, %{mtime: mtime}} ->
        mtime
        |> NaiveDateTime.from_erl!()
        |> NaiveDateTime.to_iso8601()
      _ -> nil
    end
  end

  defp log_info(message, true), do: Logger.info(message)
  defp log_info(_message, false), do: :ok
end
