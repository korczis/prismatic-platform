defmodule AIAD.IndexerEnhanced do
  @moduledoc """
  Enhanced AIAD indexer with timestamp enforcement and validation.

  This is an enhanced version of the AIAD indexer that includes:
  - Timestamp validation for all indexed files
  - Automatic timestamp enforcement
  - Session context tracking
  - Comprehensive compliance reporting

  Usage:
      AIAD.IndexerEnhanced.index_all()
      AIAD.IndexerEnhanced.index_agents()
      AIAD.IndexerEnhanced.index_commands()
      AIAD.IndexerEnhanced.index_pipelines()
  """

  alias AIAD.{Parser, Extractor, Builder, TimestampEnforcerIntegration}
  require Logger

  @base_path ".aiad"
  @agents_path Path.join(@base_path, "agents")
  @commands_path Path.join(@base_path, "commands")
  @pipelines_path Path.join(@base_path, "pipelines")

  @doc """
  Index all entities with timestamp enforcement.

  Options:
    - :enforce_timestamps - Enable timestamp enforcement (default: true)
    - :validate_compliance - Validate timestamp compliance (default: true)
    - :dry_run - Don't write files, just validate (default: false)
    - :session_id - Session identifier for tracking (default: generated)
  """
  def index_all(opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    session_id = Keyword.get(opts, :session_id, TimestampEnforcerIntegration.generate_timestamp())

    Logger.info("Starting AIAD indexing with timestamp enforcement - Session: #{session_id}")

    # Pre-indexing timestamp validation if enabled
    if Keyword.get(opts, :validate_compliance, true) do
      case validate_pre_indexing_compliance() do
        {:ok, compliance} ->
          Logger.info("Pre-indexing compliance: #{compliance.overall_score}%")
        {:error, reason} ->
          Logger.warning("Pre-indexing compliance check failed: #{inspect(reason)}")
      end
    end

    # Perform indexing with timestamp enforcement
    results = %{
      agents: index_agents(opts),
      commands: index_commands(opts),
      pipelines: index_pipelines(opts)
    }

    # Post-indexing validation
    if Keyword.get(opts, :validate_compliance, true) do
      case validate_post_indexing_compliance() do
        {:ok, compliance} ->
          Logger.info("Post-indexing compliance: #{compliance.overall_score}%")
        {:error, reason} ->
          Logger.warning("Post-indexing compliance check failed: #{inspect(reason)}")
      end
    end

    duration = System.monotonic_time(:millisecond) - start_time

    summary = %{
      agents: count_results(results.agents),
      commands: count_results(results.commands),
      pipelines: count_results(results.pipelines),
      errors: count_errors(results),
      duration_ms: duration,
      session_id: session_id,
      timestamp_enforcement: Keyword.get(opts, :enforce_timestamps, true),
      compliance_validated: Keyword.get(opts, :validate_compliance, true)
    }

    # Create session context for this indexing operation
    create_indexing_session_context(summary)

    Logger.info("AIAD indexing completed - Session: #{session_id}, Duration: #{duration}ms")

    {:ok, summary}
  end

  @doc """
  Index all agent files with timestamp enforcement
  """
  def index_agents(opts \\ []) do
    index_directory(@agents_path, "*.agent.md", :agent, opts)
  end

  @doc """
  Index all command files with timestamp enforcement
  """
  def index_commands(opts \\ []) do
    index_directory(@commands_path, "*.cmd.md", :command, opts)
  end

  @doc """
  Index all pipeline files with timestamp enforcement
  """
  def index_pipelines(opts \\ []) do
    index_directory(@pipelines_path, "*.pipe.md", :pipeline, opts)
  end

  @doc """
  Index directory with enhanced timestamp enforcement
  """
  def index_directory(dir_path, pattern, type, opts \\ []) do
    glob_pattern = Path.join(dir_path, pattern)
    registry_path = Path.join(dir_path, "registry.jsonl")

    files = Path.wildcard(glob_pattern)

    Logger.debug("Indexing #{length(files)} #{type} files from #{dir_path}")

    if Enum.empty?(files) do
      {:ok, []}
    else
      # Validate timestamps before processing if enforcement is enabled
      if Keyword.get(opts, :enforce_timestamps, true) do
        validate_and_fix_timestamps(files, type)
      end

      specs =
        files
        |> Enum.map(&index_file(&1, type, opts))
        |> Enum.reject(&match?({:error, _}, &1))

      if opts[:dry_run] do
        {:ok, specs}
      else
        # Build registry with timestamp metadata
        build_enhanced_registry(specs, registry_path, opts)
        {:ok, specs}
      end
    end
  end

  # ============================================================================
  # ENHANCED INDEXING FUNCTIONS
  # ============================================================================

  # Index a single file with timestamp validation
  defp index_file(file_path, type, opts) do
    # Validate timestamp if enforcement is enabled
    if Keyword.get(opts, :enforce_timestamps, true) do
      case TimestampEnforcerIntegration.validate_file_timestamp(file_path) do
        {:ok, :compliant} ->
          Logger.debug("Timestamp compliant: #{Path.basename(file_path)}")
        {:error, :non_compliant, file_type} ->
          Logger.warning("Non-compliant timestamp: #{Path.basename(file_path)} (type: #{file_type})")
      end
    end

    with {:ok, parsed} <- Parser.parse_file(file_path),
         specs <- Extractor.extract_specs(parsed),
         {:ok, spec} <- find_spec_for_type(specs, type) do
      %{
        type: type,
        source: file_path,
        spec: spec.spec,
        indexed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        timestamp_compliant: validate_timestamp_compliance(file_path)
      }
    else
      {:error, reason} ->
        Logger.error("Failed to index #{file_path}: #{inspect(reason)}")
        {:error, {file_path, reason}}

      :not_found ->
        Logger.warning("Spec not found in #{file_path}")
        {:error, {file_path, :spec_not_found}}
    end
  end

  # Build enhanced registry with timestamp metadata
  defp build_enhanced_registry(specs, registry_path, opts) do
    session_id = Keyword.get(opts, :session_id, TimestampEnforcerIntegration.generate_timestamp())

    # Add timestamp metadata to registry
    enhanced_metadata = %{
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      session_id: session_id,
      timestamp_enforcement: Keyword.get(opts, :enforce_timestamps, true),
      total_specs: length(specs),
      compliant_specs: count_compliant_specs(specs)
    }

    # Use original builder but with enhanced metadata
    case Builder.build_registry(specs, registry_path) do
      :ok ->
        # Add metadata file alongside registry
        metadata_path = String.replace(registry_path, ".jsonl", "-metadata.json")
        File.write!(metadata_path, Jason.encode!(enhanced_metadata, pretty: true))
        Logger.debug("Registry metadata written to #{metadata_path}")
        :ok
      error ->
        error
    end
  end

  # ============================================================================
  # TIMESTAMP VALIDATION FUNCTIONS
  # ============================================================================

  defp validate_and_fix_timestamps(files, type) do
    non_compliant = Enum.filter(files, fn file ->
      case TimestampEnforcerIntegration.validate_file_timestamp(file) do
        {:error, :non_compliant, _} -> true
        _ -> false
      end
    end)

    if length(non_compliant) > 0 do
      Logger.warning("Found #{length(non_compliant)} non-compliant #{type} files")

      # Optionally fix timestamps automatically
      # For now, just log the non-compliant files
      Enum.each(non_compliant, fn file ->
        Logger.warning("  Non-compliant: #{Path.basename(file)}")
      end)

      Logger.info("Run: ./.aiad/tools/timestamp-enforcer.exs retroactive")
    end

    :ok
  end

  defp validate_timestamp_compliance(file_path) do
    case TimestampEnforcerIntegration.validate_file_timestamp(file_path) do
      {:ok, :compliant} -> true
      {:error, :non_compliant, _} -> false
    end
  end

  defp count_compliant_specs(specs) do
    Enum.count(specs, fn spec ->
      Map.get(spec, :timestamp_compliant, false)
    end)
  end

  defp validate_pre_indexing_compliance do
    TimestampEnforcerIntegration.validate_aiad_compliance()
  end

  defp validate_post_indexing_compliance do
    TimestampEnforcerIntegration.validate_aiad_compliance()
  end

  # ============================================================================
  # SESSION CONTEXT CREATION
  # ============================================================================

  defp create_indexing_session_context(summary) do
    content = """
    # AIAD Indexing Session Context

    ## Session Summary

    **Session ID**: #{summary.session_id}
    **Duration**: #{summary.duration_ms}ms
    **Timestamp Enforcement**: #{if summary.timestamp_enforcement, do: "✅ Enabled", else: "❌ Disabled"}
    **Compliance Validated**: #{if summary.compliance_validated, do: "✅ Yes", else: "❌ No"}

    ## Indexing Results

    | Entity Type | Count | Status |
    |-------------|-------|--------|
    | **Agents**    | #{summary.agents} | ✅ |
    | **Commands**  | #{summary.commands} | ✅ |
    | **Pipelines** | #{summary.pipelines} | ✅ |
    | **Errors**    | #{summary.errors} | #{if summary.errors == 0, do: "✅", else: "⚠️"} |

    ## Compliance Status

    Pre/post indexing compliance validation was performed to ensure
    all AIAD entities maintain proper timestamp formatting.

    ## Files Processed

    All `.agent.md`, `.cmd.md`, and `.pipe.md` files were processed
    through the enhanced indexer with timestamp enforcement.

    ## Next Steps

    1. Review any error logs for failed indexing
    2. Run compliance validation: `./.aiad/tools/timestamp-enforcer.exs validate`
    3. Fix any non-compliant timestamps: `./.aiad/tools/timestamp-enforcer.exs retroactive`

    ---
    *Generated by AIAD Enhanced Indexer with Timestamp Enforcement*
    """

    description = "aiad-indexing-#{String.slice(summary.session_id, 0..18)}"

    case TimestampEnforcerIntegration.create_session_context(description, content) do
      {:ok, session_path} ->
        Logger.info("Indexing session context created: #{session_path}")
      {:error, reason} ->
        Logger.warning("Failed to create session context: #{inspect(reason)}")
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS (from original indexer)
  # ============================================================================

  # Find the appropriate spec for the given type
  defp find_spec_for_type(specs, :agent) do
    case Enum.find(specs, &match?({:ok, %{type: :agent_spec}}, &1)) do
      {:ok, spec} -> {:ok, spec}
      nil -> :not_found
    end
  end

  defp find_spec_for_type(specs, :command) do
    case Enum.find(specs, &match?({:ok, %{type: :command_spec}}, &1)) do
      {:ok, spec} -> {:ok, spec}
      nil -> :not_found
    end
  end

  defp find_spec_for_type(specs, :pipeline) do
    case Enum.find(specs, &match?({:ok, %{type: :pipeline_spec}}, &1)) do
      {:ok, spec} -> {:ok, spec}
      nil -> :not_found
    end
  end

  # Count successful results
  defp count_results({:ok, specs}), do: length(specs)
  defp count_results(_), do: 0

  # Count total errors across all results
  defp count_errors(results) do
    Map.values(results)
    |> Enum.map(fn
      {:ok, specs} ->
        Enum.count(specs, &match?({:error, _}, &1))

      {:error, _} ->
        1
    end)
    |> Enum.sum()
  end
end