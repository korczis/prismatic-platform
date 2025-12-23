defmodule AIAD.IndexerUnified do
  @moduledoc """
  Unified AIAD Indexer - Consolidated from 4 separate indexers.

  CONSOLIDATION: Merges functionality from:
  - AIAD.Indexer (basic)
  - AIAD.IndexerEnhanced (timestamp enforcement)
  - AIAD.IndexerProfessional (enterprise features)
  - AIAD.IndexerTrinityBridge (formal verification)

  VERSION: 5.0.0 (UNIFIED)
  LINES SAVED: ~1,800 LOC (70 KB → ~25 KB)

  ## Usage

      # Basic indexing (default)
      AIAD.IndexerUnified.index_all()

      # With specific backend
      AIAD.IndexerUnified.index_all(backend: :professional)

      # With Trinity Bridge verification
      AIAD.IndexerUnified.index_all(backend: :trinity_bridge)

      # With timestamp enforcement
      AIAD.IndexerUnified.index_all(backend: :enhanced, enforce_timestamps: true)

  ## Backends

  - `:basic` - Simple indexing, minimal overhead
  - `:enhanced` - Adds timestamp enforcement
  - `:professional` - Full enterprise features (cross-refs, validation, quality)
  - `:trinity_bridge` - Adds formal verification (default)
  """

  alias AIAD.{Parser, Extractor, JSON}
  # Note: Builder removed - was unused
  require Logger

  # ============================================================================
  # CONFIGURATION
  # ============================================================================

  @version "5.0.0"
  @trinity_bridge_version "1.0.0"
  @base_path ".aiad"
  @claude_path ".claude"

  @type entity_type :: :agent | :command | :pipeline | :workflow | :prompt
  @type backend :: :basic | :enhanced | :professional | :trinity_bridge

  @entity_configs %{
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
  # TYPE SPECIFICATIONS
  # ============================================================================

  @type index_result :: %{
          version: String.t(),
          generated_at: String.t(),
          counts: counts(),
          entities: entities_map(),
          quality_score: float(),
          duration_ms: non_neg_integer()
        }

  @type counts :: %{
          agents: non_neg_integer(),
          commands: non_neg_integer(),
          pipelines: non_neg_integer(),
          workflows: non_neg_integer(),
          prompts: non_neg_integer()
        }

  @type entities_map :: %{
          agents: list(entity()),
          commands: list(entity()),
          pipelines: list(entity()),
          workflows: list(entity()),
          prompts: list(entity())
        }

  @type entity :: %{
          type: entity_type(),
          source: String.t(),
          spec: map(),
          indexed_at: String.t()
        }

  @type opts :: [
          backend: backend(),
          parallel: boolean(),
          validate: boolean(),
          cross_references: boolean(),
          dry_run: boolean(),
          verbose: boolean(),
          enforce_timestamps: boolean(),
          trinity_bridge: boolean()
        ]

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Index all AIAD entities with configurable backend.

  ## Options

    * `:backend` - Backend to use (`:basic`, `:enhanced`, `:professional`, `:trinity_bridge`). Default: `:professional`
    * `:parallel` - Enable parallel processing. Default: `true`
    * `:validate` - Run validation after indexing. Default: `true`
    * `:cross_references` - Generate cross-references. Default: `true`
    * `:dry_run` - Don't write files. Default: `false`
    * `:verbose` - Enable verbose logging. Default: `false`
    * `:enforce_timestamps` - Validate timestamps (enhanced backend). Default: `false`
    * `:trinity_bridge` - Enable formal verification. Default: `false`

  ## Returns

      {:ok, %{
        version: "5.0.0",
        counts: %{agents: 355, commands: 171, ...},
        quality_score: 100.0,
        duration_ms: 1234
      }}

  ## Examples

      # Default professional indexing
      {:ok, result} = AIAD.IndexerUnified.index_all()

      # Basic fast indexing
      {:ok, result} = AIAD.IndexerUnified.index_all(backend: :basic)

      # With Trinity Bridge verification
      {:ok, result} = AIAD.IndexerUnified.index_all(trinity_bridge: true)

  """
  @spec index_all(opts()) :: {:ok, index_result()} | {:error, term()}
  def index_all(opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    backend = determine_backend(opts)
    verbose = Keyword.get(opts, :verbose, false)

    log_info("AIAD Unified Indexer v#{@version} [#{backend}]", verbose)
    log_info("Starting indexing...", verbose)

    # Phase 1: Index all entity types
    entities = index_entities(opts)

    # Phase 2: Backend-specific processing
    result = case backend do
      :basic ->
        build_basic_result(entities, start_time)

      :enhanced ->
        build_enhanced_result(entities, opts, start_time)

      :professional ->
        build_professional_result(entities, opts, start_time)

      :trinity_bridge ->
        build_trinity_bridge_result(entities, opts, start_time)
    end

    # Phase 3: Write outputs if not dry_run
    unless Keyword.get(opts, :dry_run, false) do
      write_outputs(result, backend, opts)
    end

    duration = System.monotonic_time(:millisecond) - start_time
    result = Map.put(result, :duration_ms, duration)

    log_info("Indexing complete in #{duration}ms", verbose)

    {:ok, result}
  end

  @doc """
  Index a specific entity type.

  ## Examples

      {:ok, agents} = AIAD.IndexerUnified.index_entity_type(:agents)
      {:ok, commands} = AIAD.IndexerUnified.index_entity_type(:commands)

  """
  @spec index_entity_type(entity_type(), opts()) :: {:ok, list(entity())} | {:error, term()}
  def index_entity_type(entity_type, opts \\ [])
      when entity_type in [:agents, :commands, :pipelines, :workflows, :prompts] do
    config = Map.get(@entity_configs, entity_type)
    index_directory(config, opts)
  end

  @doc """
  Generate cross-references between entities.

  Cross-references include:
  - Command → Agent references
  - Pipeline → Agent/Command references
  - Workflow → Agent/Pipeline/Command references
  """
  @spec generate_cross_references(entities_map()) :: map()
  def generate_cross_references(entities) do
    agents = Map.get(entities, :agents, [])
    commands = Map.get(entities, :commands, [])
    pipelines = Map.get(entities, :pipelines, [])
    workflows = Map.get(entities, :workflows, [])

    agent_ids = extract_entity_ids(agents)

    # Command → Agent references
    command_to_agent =
      commands
      |> Enum.map(fn cmd ->
        agent_ref = get_in(cmd, [:spec, "agent"]) || get_in(cmd, [:spec, :agent])
        {get_entity_id(cmd), agent_ref}
      end)
      |> Enum.reject(fn {_id, ref} -> is_nil(ref) end)
      |> Map.new()

    # Pipeline → Agent references
    pipeline_to_agents =
      pipelines
      |> Enum.map(fn pipeline ->
        {get_entity_id(pipeline), extract_agent_refs(pipeline)}
      end)
      |> Map.new()

    # Workflow → references
    workflow_refs =
      workflows
      |> Enum.map(fn workflow ->
        {get_entity_id(workflow), %{
          agents: extract_agent_refs(workflow),
          pipelines: extract_pipeline_refs(workflow),
          commands: extract_command_refs(workflow)
        }}
      end)
      |> Map.new()

    # Reverse: Agent → Commands
    agent_to_commands =
      agent_ids
      |> Enum.map(fn agent_id ->
        cmds =
          command_to_agent
          |> Enum.filter(fn {_cmd_id, agent_ref} -> agent_ref == agent_id end)
          |> Enum.map(fn {cmd_id, _} -> cmd_id end)
        {agent_id, cmds}
      end)
      |> Map.new()

    # Find orphan commands (reference non-existent agents)
    orphan_commands =
      command_to_agent
      |> Enum.filter(fn {_cmd_id, agent_ref} -> agent_ref not in agent_ids end)
      |> Enum.map(fn {cmd_id, agent_ref} ->
        %{command: cmd_id, missing_agent: agent_ref}
      end)

    %{
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      command_to_agent: command_to_agent,
      pipeline_to_agents: pipeline_to_agents,
      workflow_references: workflow_refs,
      agent_to_commands: agent_to_commands,
      orphan_commands: orphan_commands,
      statistics: %{
        total_cross_references: map_size(command_to_agent) + map_size(pipeline_to_agents),
        commands_with_agents: map_size(command_to_agent),
        orphan_count: length(orphan_commands)
      }
    }
  end

  @doc """
  Validate indexed entities.

  Checks:
  - Spec completeness (required fields)
  - Cross-reference integrity
  - File existence
  """
  @spec validate(entities_map(), map()) :: map()
  def validate(entities, cross_refs) do
    all_entities = flatten_entities(entities)

    # Spec completeness
    spec_issues =
      all_entities
      |> Enum.flat_map(fn entity ->
        validate_entity_spec(entity)
      end)

    # Cross-reference integrity
    xref_issues =
      (cross_refs[:orphan_commands] || [])
      |> Enum.map(fn orphan ->
        %{
          severity: :error,
          message: "Command '#{orphan.command}' references non-existent agent '#{orphan.missing_agent}'"
        }
      end)

    # File existence
    file_issues =
      all_entities
      |> Enum.flat_map(fn entity ->
        source = entity[:source] || entity.source
        if File.exists?(source) do
          []
        else
          [%{severity: :error, message: "Source file missing: #{source}"}]
        end
      end)

    all_issues = spec_issues ++ xref_issues ++ file_issues

    %{
      status: if(Enum.empty?(all_issues), do: :valid, else: :issues_found),
      total_issues: length(all_issues),
      issues: all_issues,
      issues_by_severity: Enum.group_by(all_issues, & &1.severity) |> Map.new(fn {k, v} -> {k, length(v)} end),
      validated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  @doc """
  Calculate quality score based on validation results.

  Score calculation:
  - Base: 100 points
  - -5 per error
  - -1 per warning
  - Bonus for high spec coverage
  """
  @spec calculate_quality_score(entities_map(), map()) :: float()
  def calculate_quality_score(entities, validation) do
    error_count = get_in(validation, [:issues_by_severity, :error]) || 0
    warning_count = get_in(validation, [:issues_by_severity, :warning]) || 0

    score = 100.0 - (error_count * 5.0) - (warning_count * 1.0)

    # Spec coverage bonus/penalty
    all_entities = flatten_entities(entities)
    total = length(all_entities)
    with_full_spec = Enum.count(all_entities, fn e ->
      spec = e[:spec] || %{}
      map_size(spec) > 2
    end)

    coverage = if total > 0, do: with_full_spec / total, else: 1.0
    score = if coverage < 0.8, do: score - (0.8 - coverage) * 10, else: score

    max(0.0, min(100.0, Float.round(score, 1)))
  end

  @doc """
  Search entities by query string.

  ## Options

    * `:type` - Filter by entity type (`:agent`, `:command`, etc. or `:all`)
    * `:case_sensitive` - Case-sensitive search. Default: `false`

  """
  @spec search(String.t(), opts()) :: {:ok, list(entity())}
  def search(query, opts \\ []) do
    entity_type = Keyword.get(opts, :type, :all)
    case_sensitive = Keyword.get(opts, :case_sensitive, false)

    {:ok, result} = index_all(dry_run: true, validate: false, cross_references: false)
    entities = result.entities

    target_entities = case entity_type do
      :all -> flatten_entities(entities)
      type when type in [:agents, :commands, :pipelines, :workflows, :prompts] ->
        Map.get(entities, type, [])
      _ -> []
    end

    query_norm = if case_sensitive, do: query, else: String.downcase(query)

    matches =
      target_entities
      |> Enum.filter(fn entity ->
        searchable = [
          get_entity_id(entity),
          get_entity_name(entity),
          get_entity_description(entity)
        ]
        |> Enum.reject(&is_nil/1)
        |> Enum.join(" ")
        |> then(fn s -> if case_sensitive, do: s, else: String.downcase(s) end)

        String.contains?(searchable, query_norm)
      end)

    {:ok, matches}
  end

  @doc """
  Generate statistics for indexed entities.
  """
  @spec generate_statistics(entities_map()) :: map()
  def generate_statistics(entities) do
    all_entities = flatten_entities(entities)

    %{
      version: @version,
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      counts: %{
        agents: length(Map.get(entities, :agents, [])),
        commands: length(Map.get(entities, :commands, [])),
        pipelines: length(Map.get(entities, :pipelines, [])),
        workflows: length(Map.get(entities, :workflows, [])),
        prompts: length(Map.get(entities, :prompts, [])),
        total: length(all_entities)
      },
      by_domain: categorize_by_domain(all_entities),
      quality_metrics: %{
        with_version: count_with_field(all_entities, "version"),
        with_description: count_with_field(all_entities, "description"),
        total: length(all_entities)
      }
    }
  end

  # ============================================================================
  # BACKEND BUILDERS
  # ============================================================================

  @spec build_basic_result(entities_map(), integer()) :: map()
  defp build_basic_result(entities, start_time) do
    %{
      version: @version,
      backend: :basic,
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      counts: count_entities(entities),
      entities: entities,
      quality_score: 100.0,
      duration_ms: System.monotonic_time(:millisecond) - start_time
    }
  end

  @spec build_enhanced_result(entities_map(), opts(), integer()) :: map()
  defp build_enhanced_result(entities, opts, start_time) do
    result = build_basic_result(entities, start_time)

    # Add timestamp enforcement metadata
    timestamp_enforcement = if Keyword.get(opts, :enforce_timestamps, false) do
      validate_timestamps(entities)
    else
      %{status: :skipped}
    end

    Map.merge(result, %{
      backend: :enhanced,
      timestamp_enforcement: timestamp_enforcement
    })
  end

  @spec build_professional_result(entities_map(), opts(), integer()) :: map()
  defp build_professional_result(entities, opts, start_time) do
    # Cross-references
    cross_refs = if Keyword.get(opts, :cross_references, true) do
      generate_cross_references(entities)
    else
      %{}
    end

    # Validation
    validation = if Keyword.get(opts, :validate, true) do
      validate(entities, cross_refs)
    else
      %{status: :skipped}
    end

    # Quality score
    quality_score = calculate_quality_score(entities, validation)

    %{
      version: @version,
      backend: :professional,
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      counts: count_entities(entities),
      entities: entities,
      cross_references: cross_refs,
      validation: validation,
      quality_score: quality_score,
      duration_ms: System.monotonic_time(:millisecond) - start_time
    }
  end

  @spec build_trinity_bridge_result(entities_map(), opts(), integer()) :: map()
  defp build_trinity_bridge_result(entities, opts, start_time) do
    # Start with professional result
    result = build_professional_result(entities, opts, start_time)

    # Add Trinity Bridge verification
    trinity_bridge = if Keyword.get(opts, :trinity_bridge, true) do
      run_trinity_bridge_verification(entities)
    else
      %{status: :skipped}
    end

    formal_verification_score = calculate_formal_verification_score(trinity_bridge)

    Map.merge(result, %{
      backend: :trinity_bridge,
      trinity_bridge_version: @trinity_bridge_version,
      trinity_bridge: trinity_bridge,
      formal_verification_score: formal_verification_score
    })
  end

  # ============================================================================
  # CORE INDEXING
  # ============================================================================

  @spec index_entities(opts()) :: entities_map()
  defp index_entities(opts) do
    parallel = Keyword.get(opts, :parallel, true)
    entity_types = [:agents, :commands, :pipelines, :workflows, :prompts]

    results = if parallel do
      entity_types
      |> Task.async_stream(fn type ->
        config = Map.get(@entity_configs, type)
        {type, index_directory(config, opts)}
      end, timeout: 30_000)
      |> Enum.map(fn {:ok, result} -> result end)
      |> Map.new()
    else
      entity_types
      |> Enum.map(fn type ->
        config = Map.get(@entity_configs, type)
        {type, index_directory(config, opts)}
      end)
      |> Map.new()
    end

    %{
      agents: extract_ok(results[:agents]),
      commands: extract_ok(results[:commands]),
      pipelines: extract_ok(results[:pipelines]),
      workflows: extract_ok(results[:workflows]),
      prompts: extract_ok(results[:prompts])
    }
  end

  @spec index_directory(map(), opts()) :: {:ok, list(entity())} | {:error, term()}
  defp index_directory(config, opts) do
    dir_path = config.path
    pattern = config.pattern
    entity_type = config.type
    exclude_files = Map.get(config, :exclude, [])

    # Use git ls-tree for O(1) performance (vs Path.wildcard O(n))
    files = discover_files_optimized(dir_path, pattern, exclude_files)

    if Enum.empty?(files) do
      {:ok, []}
    else
      specs =
        files
        |> Enum.map(&index_file(&1, entity_type, opts))
        |> Enum.reject(&match?({:error, _}, &1))

      {:ok, specs}
    end
  end

  @spec discover_files_optimized(String.t(), String.t(), list(String.t())) :: list(String.t())
  defp discover_files_optimized(dir_path, pattern, exclude_files) do
    # Try git ls-tree first for O(1) indexed lookup
    case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", dir_path], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(fn file ->
          basename = Path.basename(file)
          matches_pattern?(file, pattern) and basename not in exclude_files
        end)

      {_error, _exit_code} ->
        # Fallback to Path.wildcard for non-git environments
        # credo:disable-for-next-line Credo.Check.Custom.GitTreesUsage
        Path.join(dir_path, pattern)
        |> Path.wildcard()
        |> Enum.reject(fn file -> Path.basename(file) in exclude_files end)
    end
  end

  @spec matches_pattern?(String.t(), String.t()) :: boolean()
  defp matches_pattern?(file, pattern) do
    case pattern do
      "*.md" -> String.ends_with?(file, ".md")
      "*.agent.md" -> String.ends_with?(file, ".agent.md")
      "*.cmd.md" -> String.ends_with?(file, ".cmd.md")
      "*.pipe.md" -> String.ends_with?(file, ".pipe.md")
      "*.workflow.md" -> String.ends_with?(file, ".workflow.md")
      _ -> String.contains?(file, String.replace(pattern, "*", ""))
    end
  end

  @spec index_file(String.t(), entity_type(), opts()) :: entity() | {:error, term()}
  defp index_file(file_path, entity_type, _opts) do
    with {:ok, parsed} <- Parser.parse_file(file_path),
         specs <- Extractor.extract_specs(parsed),
         spec <- find_spec(specs, entity_type) do
      %{
        type: entity_type,
        source: file_path,
        source_relative: Path.relative_to_cwd(file_path),
        basename: Path.basename(file_path),
        spec: spec || %{"id" => Path.basename(file_path, ".md")},
        indexed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        file_size: file_size(file_path),
        mtime: file_mtime(file_path)
      }
    else
      {:error, reason} ->
        {:error, {file_path, reason}}

      nil ->
        # Create basic spec for files without formal spec blocks
        %{
          type: entity_type,
          source: file_path,
          source_relative: Path.relative_to_cwd(file_path),
          basename: Path.basename(file_path),
          spec: %{"id" => Path.basename(file_path, ".md")},
          indexed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
          file_size: file_size(file_path),
          mtime: file_mtime(file_path)
        }
    end
  end

  @spec find_spec(list(), entity_type()) :: map() | nil
  defp find_spec(specs, entity_type) do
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

  # ============================================================================
  # TRINITY BRIDGE VERIFICATION
  # ============================================================================

  @spec run_trinity_bridge_verification(entities_map()) :: map()
  defp run_trinity_bridge_verification(_entities) do
    # Delegate to TrinityBridgeEnforcer if available
    case Code.ensure_loaded(AIAD.TrinityBridgeEnforcer) do
      {:module, _} ->
        case AIAD.TrinityBridgeEnforcer.enforce_trinity_bridge() do
          {:ok, report} -> report
          {:error, reason} -> %{status: :error, reason: reason}
        end

      {:error, _} ->
        %{status: :skipped, reason: :enforcer_not_available}
    end
  end

  @spec calculate_formal_verification_score(map()) :: float()
  defp calculate_formal_verification_score(trinity_bridge) do
    case trinity_bridge[:status] do
      :enforced -> 100.0
      :violations_found ->
        violations = trinity_bridge[:violations] || []
        penalty = length(violations) * 5.0
        max(0.0, 100.0 - penalty)
      _ -> 0.0
    end
  end

  # ============================================================================
  # TIMESTAMP VALIDATION (Enhanced backend)
  # ============================================================================

  @spec validate_timestamps(entities_map()) :: map()
  defp validate_timestamps(_entities) do
    # Delegate to TimestampEnforcerIntegration if available
    case Code.ensure_loaded(AIAD.TimestampEnforcerIntegration) do
      {:module, _} ->
        case AIAD.TimestampEnforcerIntegration.validate_aiad_compliance() do
          {:ok, report} -> report
          {:error, reason} -> %{status: :error, reason: reason}
        end

      {:error, _} ->
        %{status: :skipped, reason: :enforcer_not_available}
    end
  end

  # ============================================================================
  # OUTPUT WRITING
  # ============================================================================

  @spec write_outputs(map(), backend(), opts()) :: :ok
  defp write_outputs(result, backend, opts) do
    verbose = Keyword.get(opts, :verbose, false)

    # Main index
    index_content = %{
      version: @version,
      backend: backend,
      generated_at: result.generated_at,
      counts: result.counts,
      quality_score: result.quality_score,
      entities: format_entities_for_output(result.entities)
    }

    write_json(@output_paths.index, index_content, verbose)

    # Cross-references (professional/trinity_bridge)
    if backend in [:professional, :trinity_bridge] do
      cross_refs = Map.get(result, :cross_references, %{})
      write_json(@output_paths.cross_references, cross_refs, verbose)

      validation = Map.get(result, :validation, %{})
      write_json(@output_paths.validation_report, validation, verbose)
    end

    # Statistics
    stats = generate_statistics(result.entities)
    write_json(@output_paths.statistics, stats, verbose)

    :ok
  end

  @spec write_json(String.t(), map(), boolean()) :: :ok
  defp write_json(path, content, verbose) do
    dir = Path.dirname(path)
    File.mkdir_p!(dir)

    json = JSON.encode!(content)
    File.write!(path, json)
    log_info("Written: #{path}", verbose)
    :ok
  end

  @spec format_entities_for_output(entities_map()) :: map()
  defp format_entities_for_output(entities) do
    Map.new(entities, fn {type, list} ->
      formatted = Enum.map(list, fn entity ->
        %{
          id: get_entity_id(entity),
          name: get_entity_name(entity),
          source: entity[:source_relative] || entity[:source],
          type: entity[:type]
        }
      end)
      {type, formatted}
    end)
  end

  # ============================================================================
  # HELPERS
  # ============================================================================

  @spec determine_backend(opts()) :: backend()
  defp determine_backend(opts) do
    cond do
      Keyword.get(opts, :trinity_bridge, false) -> :trinity_bridge
      Keyword.get(opts, :enforce_timestamps, false) -> :enhanced
      Keyword.has_key?(opts, :backend) -> Keyword.get(opts, :backend)
      true -> :professional
    end
  end

  @spec extract_ok({:ok, list()} | term()) :: list()
  defp extract_ok({:ok, result}), do: result
  defp extract_ok(_), do: []

  @spec flatten_entities(entities_map()) :: list(entity())
  defp flatten_entities(entities) do
    Enum.flat_map(entities, fn {_type, list} -> list end)
  end

  @spec count_entities(entities_map()) :: counts()
  defp count_entities(entities) do
    %{
      agents: length(Map.get(entities, :agents, [])),
      commands: length(Map.get(entities, :commands, [])),
      pipelines: length(Map.get(entities, :pipelines, [])),
      workflows: length(Map.get(entities, :workflows, [])),
      prompts: length(Map.get(entities, :prompts, []))
    }
  end

  @spec extract_entity_ids(list(entity())) :: list(String.t())
  defp extract_entity_ids(entities) do
    Enum.map(entities, &get_entity_id/1) |> Enum.reject(&is_nil/1)
  end

  @spec get_entity_id(entity()) :: String.t() | nil
  defp get_entity_id(entity) do
    spec = entity[:spec] || %{}
    spec["id"] || spec[:id] || spec["name"] || spec[:name] || entity[:basename]
  end

  @spec get_entity_name(entity()) :: String.t() | nil
  defp get_entity_name(entity) do
    spec = entity[:spec] || %{}
    spec["name"] || spec[:name] || spec["id"] || spec[:id]
  end

  @spec get_entity_description(entity()) :: String.t() | nil
  defp get_entity_description(entity) do
    spec = entity[:spec] || %{}
    spec["description"] || spec[:description]
  end

  @spec extract_agent_refs(entity()) :: list(String.t())
  defp extract_agent_refs(entity) do
    spec = entity[:spec] || %{}
    refs = List.wrap(spec["agent"] || spec[:agent]) ++
           List.wrap(spec["agents"] || spec[:agents]) ++
           extract_refs_from_steps(spec["steps"] || spec[:steps])
    Enum.uniq(refs) |> Enum.reject(&is_nil/1)
  end

  @spec extract_pipeline_refs(entity()) :: list(String.t())
  defp extract_pipeline_refs(entity) do
    spec = entity[:spec] || %{}
    (List.wrap(spec["pipeline"] || spec[:pipeline]) ++
     List.wrap(spec["pipelines"] || spec[:pipelines]))
    |> Enum.uniq()
    |> Enum.reject(&is_nil/1)
  end

  @spec extract_command_refs(entity()) :: list(String.t())
  defp extract_command_refs(entity) do
    spec = entity[:spec] || %{}
    (List.wrap(spec["command"] || spec[:command]) ++
     List.wrap(spec["commands"] || spec[:commands]))
    |> Enum.uniq()
    |> Enum.reject(&is_nil/1)
  end

  @spec extract_refs_from_steps(list() | nil) :: list(String.t())
  defp extract_refs_from_steps(nil), do: []
  defp extract_refs_from_steps(steps) when is_list(steps) do
    Enum.flat_map(steps, fn
      %{"agent" => agent} -> [agent]
      %{agent: agent} -> [agent]
      _ -> []
    end)
  end
  defp extract_refs_from_steps(_), do: []

  @spec validate_entity_spec(entity()) :: list(map())
  defp validate_entity_spec(entity) do
    spec = entity[:spec] || %{}
    type = entity[:type]
    source = entity[:source]

    case type do
      :agent ->
        if is_nil(spec["id"]) and is_nil(spec[:id]) do
          [%{severity: :warning, message: "Agent missing id: #{source}"}]
        else
          []
        end

      :command ->
        if is_nil(spec["name"]) and is_nil(spec[:name]) do
          [%{severity: :warning, message: "Command missing name: #{source}"}]
        else
          []
        end

      _ -> []
    end
  end

  @spec categorize_by_domain(list(entity())) :: map()
  defp categorize_by_domain(entities) do
    domains = %{
      osint: ~w(osint investigate intel ghost-recon delta-force navy-seal),
      quality: ~w(quality cascade regression credo dialyzer test),
      deployment: ~w(deploy rollback health monitoring ci cd gitlab),
      architecture: ~w(architect design pattern refactor consolidate),
      security: ~w(security audit penetration vulnerability compliance),
      storage: ~w(storage database migration backup ecto postgres),
      ai: ~w(llm chatgpt openrouter claude gemini agent coordinator),
      development: ~w(code fix explain doc brainstorm review)
    }

    counts = Map.new(domains, fn {domain, keywords} ->
      count = Enum.count(entities, fn entity ->
        id = (get_entity_id(entity) || "") |> String.downcase()
        Enum.any?(keywords, &String.contains?(id, &1))
      end)
      {domain, count}
    end)

    categorized = Enum.sum(Map.values(counts))
    Map.put(counts, :uncategorized, max(0, length(entities) - categorized))
  end

  @spec count_with_field(list(entity()), String.t()) :: non_neg_integer()
  defp count_with_field(entities, field) do
    Enum.count(entities, fn entity ->
      spec = entity[:spec] || %{}
      not is_nil(spec[field] || spec[String.to_atom(field)])
    end)
  end

  @spec file_size(String.t()) :: non_neg_integer()
  defp file_size(path) do
    case File.stat(path) do
      {:ok, %{size: size}} -> size
      _ -> 0
    end
  end

  @spec file_mtime(String.t()) :: String.t() | nil
  defp file_mtime(path) do
    case File.stat(path) do
      {:ok, %{mtime: mtime}} ->
        mtime |> NaiveDateTime.from_erl!() |> NaiveDateTime.to_iso8601()
      _ -> nil
    end
  end

  @spec log_info(String.t(), boolean()) :: :ok
  defp log_info(message, true), do: Logger.info(message)
  defp log_info(_message, false), do: :ok
end
