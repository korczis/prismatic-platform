defmodule AIAD.Bridge.Validator do
  @moduledoc """
  Validate sync state between AIAD and AGENT_REGISTRY.md.

  Provides comprehensive validation checks for bidirectional sync:
  - ID consistency
  - Metadata completeness
  - Version compatibility
  - Content hash validation

  ## Examples

      # Validate sync state
      {:ok, report} = AIAD.Bridge.Validator.validate_sync(context, ".claude/AGENT_REGISTRY.md")

      # Detect inconsistencies
      issues = AIAD.Bridge.Validator.detect_inconsistencies(aiad_agents, registry_agents)
  """

  @required_fields [:id, :version, :roles]

  @doc """
  Validate sync state between AIAD context and registry file.

  Returns comprehensive validation report with:
  - Overall status (:valid, :warning, :invalid)
  - Individual check results
  - Recommendations for fixing issues

  ## Options

  - `:strict` - Fail on warnings (default: false)
  - `:checks` - List of checks to run (default: all)

  ## Returns

  - `{:ok, report}` - Validation report
  - `{:error, reason}` - Validation failed
  """
  @spec validate_sync(context :: map(), registry_path :: String.t(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def validate_sync(context, registry_path, opts \\ []) do
    strict = Keyword.get(opts, :strict, false)

    try do
      # Load registry
      {:ok, registry_agents} = load_registry_agents(registry_path)

      # Extract AIAD agents
      aiad_agents = extract_aiad_agents(context)

      # Run validation checks
      checks = %{
        id_consistency: check_id_consistency(aiad_agents, registry_agents),
        completeness: check_completeness(aiad_agents),
        version_compatibility: check_version_compatibility(aiad_agents, registry_agents),
        content_hash: check_content_hash(aiad_agents, registry_agents)
      }

      # Determine overall status
      statuses = checks |> Map.values() |> Enum.map(& &1.status)

      overall_status =
        cond do
          Enum.any?(statuses, fn s -> s == :invalid end) -> :invalid
          Enum.any?(statuses, fn s -> s == :warning end) and strict -> :invalid
          Enum.any?(statuses, fn s -> s == :warning end) -> :warning
          true -> :valid
        end

      # Count issues
      error_count = Enum.count(statuses, fn s -> s == :invalid end)
      warning_count = Enum.count(statuses, fn s -> s == :warning end)

      # Generate recommendations
      recommendations = generate_recommendations(checks)

      report = %{
        status: overall_status,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        checks: checks,
        summary: %{
          total_agents: length(aiad_agents),
          errors: error_count,
          warnings: warning_count
        },
        recommendations: recommendations
      }

      {:ok, report}
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  @doc """
  Detect inconsistencies between AIAD and registry agents.

  Returns list of inconsistency descriptions.
  """
  @spec detect_inconsistencies(aiad_agents :: list(), registry_agents :: list()) :: list()
  def detect_inconsistencies(aiad_agents, registry_agents) do
    aiad_ids = Enum.map(aiad_agents, fn a -> get_id(a) end) |> MapSet.new()
    registry_ids = Enum.map(registry_agents, fn a -> get_id(a) end) |> MapSet.new()

    issues = []

    # Missing in registry
    missing_in_registry = MapSet.difference(aiad_ids, registry_ids) |> MapSet.to_list()

    issues =
      if missing_in_registry != [] do
        [{:missing_in_registry, missing_in_registry} | issues]
      else
        issues
      end

    # Extra in registry
    extra_in_registry = MapSet.difference(registry_ids, aiad_ids) |> MapSet.to_list()

    issues =
      if extra_in_registry != [] do
        [{:extra_in_registry, extra_in_registry} | issues]
      else
        issues
      end

    # Version mismatches
    common_ids = MapSet.intersection(aiad_ids, registry_ids) |> MapSet.to_list()

    version_mismatches =
      Enum.flat_map(common_ids, fn id ->
        aiad_agent = Enum.find(aiad_agents, fn a -> get_id(a) == id end)
        registry_agent = Enum.find(registry_agents, fn a -> get_id(a) == id end)

        aiad_version = get_version(aiad_agent)
        registry_version = get_version(registry_agent)

        if aiad_version != registry_version do
          [{:version_mismatch, id, aiad_version, registry_version}]
        else
          []
        end
      end)

    issues =
      if version_mismatches != [] do
        [{:version_mismatches, version_mismatches} | issues]
      else
        issues
      end

    issues
  end

  # Private functions

  defp load_registry_agents(registry_path) do
    if File.exists?(registry_path) do
      # Use bridge parser to load registry
      AIAD.Bridge.Parser.parse_agent_registry(registry_path)
    else
      {:ok, []}
    end
  end

  defp extract_aiad_agents(context) do
    agents = Map.get(context, :agents) || Map.get(context, "agents") || %{}

    Enum.map(agents, fn {id, agent} ->
      agent
      |> Map.put("id", id)
      |> Map.put(:id, id)
    end)
  end

  defp check_id_consistency(aiad_agents, registry_agents) do
    aiad_ids = Enum.map(aiad_agents, fn a -> get_id(a) end) |> Enum.sort()
    registry_ids = Enum.map(registry_agents, fn a -> get_id(a) end) |> Enum.sort()

    missing = aiad_ids -- registry_ids
    extra = registry_ids -- aiad_ids

    status =
      cond do
        missing != [] or extra != [] -> :warning
        true -> :valid
      end

    %{
      status: status,
      message: "ID consistency check",
      details: %{
        aiad_count: length(aiad_ids),
        registry_count: length(registry_ids),
        missing_in_registry: missing,
        extra_in_registry: extra
      }
    }
  end

  defp check_completeness(aiad_agents) do
    incomplete =
      Enum.filter(aiad_agents, fn agent ->
        not agent_complete?(agent)
      end)

    status = if incomplete == [], do: :valid, else: :warning

    %{
      status: status,
      message: "Agent completeness check",
      details: %{
        total: length(aiad_agents),
        complete: length(aiad_agents) - length(incomplete),
        incomplete: length(incomplete),
        incomplete_ids: Enum.map(incomplete, fn a -> get_id(a) end)
      }
    }
  end

  defp check_version_compatibility(aiad_agents, registry_agents) do
    # Build registry version map
    registry_versions =
      Enum.into(registry_agents, %{}, fn agent ->
        {get_id(agent), get_version(agent)}
      end)

    # Check each AIAD agent
    results =
      Enum.map(aiad_agents, fn agent ->
        id = get_id(agent)
        aiad_version = get_version(agent)
        registry_version = Map.get(registry_versions, id)

        cond do
          is_nil(registry_version) ->
            {:ok, :not_in_registry, id}

          aiad_version == registry_version ->
            {:ok, :identical, id}

          version_newer?(aiad_version, registry_version) ->
            {:ok, :aiad_newer, id, aiad_version, registry_version}

          true ->
            {:warning, :registry_newer, id, aiad_version, registry_version}
        end
      end)

    warnings =
      Enum.filter(results, fn
        {:warning, _, _, _, _} -> true
        _ -> false
      end)

    status = if warnings == [], do: :valid, else: :warning

    %{
      status: status,
      message: "Version compatibility check",
      details: %{
        total: length(results),
        identical: Enum.count(results, fn r -> elem(r, 1) == :identical end),
        aiad_newer: Enum.count(results, fn r -> elem(r, 1) == :aiad_newer end),
        registry_newer: length(warnings),
        warnings: warnings
      }
    }
  end

  defp check_content_hash(aiad_agents, registry_agents) do
    # Build registry hash map
    registry_hashes =
      Enum.into(registry_agents, %{}, fn agent ->
        {get_id(agent), compute_content_hash(agent)}
      end)

    # Check each AIAD agent
    diverged =
      Enum.filter(aiad_agents, fn agent ->
        id = get_id(agent)
        aiad_hash = compute_content_hash(agent)
        registry_hash = Map.get(registry_hashes, id)

        not is_nil(registry_hash) and aiad_hash != registry_hash
      end)

    status = if diverged == [], do: :valid, else: :warning

    %{
      status: status,
      message: "Content hash validation",
      details: %{
        total: length(aiad_agents),
        identical: length(aiad_agents) - length(diverged),
        diverged: length(diverged),
        diverged_ids: Enum.map(diverged, fn a -> get_id(a) end)
      }
    }
  end

  defp agent_complete?(agent) do
    Enum.all?(@required_fields, fn field ->
      value = Map.get(agent, field) || Map.get(agent, to_string(field))
      not is_nil(value) and value != []
    end)
  end

  defp version_newer?(v1, v2) when is_binary(v1) and is_binary(v2) do
    case {Version.parse(v1), Version.parse(v2)} do
      {{:ok, version1}, {:ok, version2}} ->
        Version.compare(version1, version2) == :gt

      _ ->
        # Fallback to string comparison
        v1 > v2
    end
  end

  defp version_newer?(_, _), do: false

  defp compute_content_hash(agent) do
    # Create stable representation for hashing
    stable_repr = %{
      id: get_id(agent),
      version: get_version(agent),
      roles: get_roles(agent) |> Enum.sort(),
      capabilities: get_capabilities(agent) |> Enum.sort(),
      description: get_description(agent)
    }

    :erlang.phash2(stable_repr)
  end

  defp generate_recommendations(checks) do
    recommendations = []

    # ID consistency recommendations
    recommendations =
      case checks.id_consistency.details do
        %{missing_in_registry: missing} when missing != [] ->
          ["Sync #{length(missing)} new agents to registry" | recommendations]

        _ ->
          recommendations
      end

    # Completeness recommendations
    recommendations =
      case checks.completeness.details do
        %{incomplete: count, incomplete_ids: ids} when count > 0 ->
          ["Complete required fields for: #{Enum.join(ids, ", ")}" | recommendations]

        _ ->
          recommendations
      end

    # Version recommendations
    recommendations =
      case checks.version_compatibility.details do
        %{registry_newer: count} when count > 0 ->
          ["Review #{count} agents with newer registry versions" | recommendations]

        %{aiad_newer: count} when count > 0 ->
          ["Sync #{count} agents with updated versions" | recommendations]

        _ ->
          recommendations
      end

    # Content hash recommendations
    recommendations =
      case checks.content_hash.details do
        %{diverged: count} when count > 0 ->
          ["Sync #{count} agents with diverged content" | recommendations]

        _ ->
          recommendations
      end

    if recommendations == [] do
      ["No issues detected - sync state is valid"]
    else
      recommendations
    end
  end

  # Helper functions for field extraction

  defp get_id(agent) do
    Map.get(agent, "id") || Map.get(agent, :id) || "unknown"
  end

  defp get_version(agent) do
    Map.get(agent, "version") || Map.get(agent, :version) || "0.0.0"
  end

  defp get_roles(agent) do
    Map.get(agent, "roles") || Map.get(agent, :roles) || []
  end

  defp get_capabilities(agent) do
    Map.get(agent, "capabilities") || Map.get(agent, :capabilities) || []
  end

  defp get_description(agent) do
    Map.get(agent, "description") || Map.get(agent, :description) || ""
  end
end
