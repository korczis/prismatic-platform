defmodule AIAD.Bridge.Merger do
  @moduledoc """
  Merge AIAD entities with existing agent documentation.

  Implements priority-based merge strategy:
  1. AIAD Explicit (Highest) - Entities defined in .aiad/
  2. AGENT_REGISTRY (High) - Detailed agent specifications
  3. AGENTS.md (Medium) - Project-level guidelines
  4. Auto-detected (Low) - Inferred from codebase

  ## Examples

      # Merge AIAD with registry agents
      {:ok, merged} = AIAD.Bridge.Merger.merge(aiad_context, parsed_agents)

      # Generate merge report
      report = AIAD.Bridge.Merger.merge_report(aiad_context, parsed_agents)

      # Resolve conflicts interactively
      {:ok, resolutions} = AIAD.Bridge.Merger.resolve_conflicts(conflicts, :auto)
  """

  @doc """
  Merge AIAD context with parsed agents.

  Options:
    * :strategy - :aiad_wins (default), :registry_wins, :manual
    * :include_guidelines - Include AGENTS.md guidelines (default: true)
    * :auto_resolve - Auto-resolve conflicts (default: true)

  Returns:
    {:ok, merged_context}
  """
  @spec merge(aiad_context :: map(), parsed_agents :: map(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def merge(aiad_context, parsed_agents, opts \\ []) do
    strategy = Keyword.get(opts, :strategy, :aiad_wins)
    include_guidelines = Keyword.get(opts, :include_guidelines, true)
    auto_resolve = Keyword.get(opts, :auto_resolve, true)

    try do
      # Extract agents from parsed data
      registry_agents = Map.get(parsed_agents, "agents", [])
      guidelines = if include_guidelines, do: Map.get(parsed_agents, "guidelines", []), else: []

      # Merge agents based on strategy
      merged_agents = merge_agents(aiad_context, registry_agents, strategy, auto_resolve)

      # Build merged context (handle both atom and string keys)
      metadata = get_key(aiad_context, "metadata") || get_key(aiad_context, :metadata) || %{}

      merged_metadata =
        Map.merge(metadata, %{
          "merged_at" =>
            DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
          "merge_strategy" => to_string(strategy),
          "registry_agents_count" => length(registry_agents),
          "total_agents_count" => map_size(merged_agents)
        })

      merged_context =
        aiad_context
        |> put_key(:agents, merged_agents)
        |> put_key(:guidelines, guidelines)
        |> put_key(:metadata, merged_metadata)

      {:ok, merged_context}
    rescue
      e -> {:error, {:merge_failed, Exception.message(e)}}
    end
  end

  # Helper to get value with either string or atom key
  defp get_key(map, key) when is_binary(key) do
    Map.get(map, key) || Map.get(map, String.to_existing_atom(key))
  rescue
    ArgumentError -> Map.get(map, key)
  end

  defp get_key(map, key) when is_atom(key) do
    Map.get(map, key) || Map.get(map, Atom.to_string(key))
  end

  # Helper to put value with appropriate key type
  defp put_key(map, key, value) when is_atom(key) do
    Map.put(map, key, value)
  end

  defp put_key(map, key, value) when is_binary(key) do
    Map.put(map, key, value)
  end

  @doc """
  Generate merge report showing changes.

  Returns map with:
    - added: Agents added from AIAD
    - removed: Agents removed
    - modified: Agents with changes
    - conflicts: Unresolved conflicts
  """
  @spec merge_report(aiad_context :: map(), parsed_agents :: map()) :: map()
  def merge_report(aiad_context, parsed_agents) do
    aiad_agents = get_key(aiad_context, :agents) || %{}
    registry_agents = Map.get(parsed_agents, "agents", [])

    # Convert registry agents to map by ID for comparison
    registry_map =
      registry_agents
      |> Enum.map(fn agent ->
        # Normalize ID to AIAD format
        id = normalize_agent_id(Map.get(agent, "id", "unknown"))
        {id, agent}
      end)
      |> Enum.into(%{})

    aiad_ids = MapSet.new(Map.keys(aiad_agents))
    registry_ids = MapSet.new(Map.keys(registry_map))

    added = MapSet.difference(aiad_ids, registry_ids) |> MapSet.to_list()
    existing = MapSet.intersection(aiad_ids, registry_ids) |> MapSet.to_list()
    registry_only = MapSet.difference(registry_ids, aiad_ids) |> MapSet.to_list()

    # Find conflicts in overlapping agents
    conflicts =
      existing
      |> Enum.map(fn id ->
        aiad_agent = Map.get(aiad_agents, id)
        registry_agent = Map.get(registry_map, id)
        detect_conflicts(id, aiad_agent, registry_agent)
      end)
      |> Enum.reject(&is_nil/1)

    %{
      "added" => added,
      "existing" => existing,
      "registry_only" => registry_only,
      "modified" => length(conflicts),
      "conflicts" => conflicts,
      "totals" => %{
        "aiad_agents" => map_size(aiad_agents),
        "registry_agents" => length(registry_agents),
        "merged_total" => map_size(aiad_agents) + length(registry_only)
      }
    }
  end

  @doc """
  Resolve conflicts interactively or automatically.

  Presents conflicts to user for manual resolution or applies auto-resolution rules.
  """
  @spec resolve_conflicts(conflicts :: list(), mode :: :interactive | :auto) ::
          {:ok, resolutions :: list()}
  def resolve_conflicts(conflicts, mode \\ :auto)

  def resolve_conflicts([], _mode), do: {:ok, []}

  def resolve_conflicts(conflicts, :auto) do
    resolutions = Enum.map(conflicts, &auto_resolve_conflict/1)
    {:ok, resolutions}
  end

  def resolve_conflicts(conflicts, :interactive) do
    # Interactive mode would prompt user - for now, fall back to auto
    # In a real implementation, this would use IO.gets or similar
    resolve_conflicts(conflicts, :auto)
  end

  # Private functions

  defp merge_agents(aiad_context, registry_agents, strategy, auto_resolve) do
    aiad_agents = get_key(aiad_context, :agents) || %{}

    # Convert registry agents to AIAD format
    registry_aiad =
      registry_agents
      |> Enum.map(&AIAD.Bridge.Parser.to_aiad_format/1)
      |> Enum.map(fn agent ->
        {Map.get(agent, "id", "unknown"), agent}
      end)
      |> Enum.into(%{})

    case strategy do
      :aiad_wins -> merge_aiad_wins(aiad_agents, registry_aiad, auto_resolve)
      :registry_wins -> merge_registry_wins(aiad_agents, registry_aiad, auto_resolve)
      :manual -> merge_manual(aiad_agents, registry_aiad)
    end
  end

  defp merge_aiad_wins(aiad_agents, registry_agents, auto_resolve) do
    # AIAD agents take precedence
    # For agents in both: AIAD wins, but enrich with registry metadata
    # For agents only in registry: add them

    registry_agents
    |> Enum.reduce(aiad_agents, fn {id, registry_agent}, acc ->
      case Map.get(acc, id) do
        nil ->
          # Agent only in registry - add it
          Map.put(acc, id, registry_agent)

        aiad_agent ->
          # Agent in both - AIAD wins, but enrich
          if auto_resolve do
            enriched = enrich_agent(aiad_agent, registry_agent)
            Map.put(acc, id, enriched)
          else
            # Keep AIAD version unchanged
            acc
          end
      end
    end)
  end

  defp merge_registry_wins(aiad_agents, registry_agents, auto_resolve) do
    # Registry agents take precedence
    # For agents in both: Registry wins, but enrich with AIAD metadata
    # For agents only in AIAD: add them

    aiad_agents
    |> Enum.reduce(registry_agents, fn {id, aiad_agent}, acc ->
      case Map.get(acc, id) do
        nil ->
          # Agent only in AIAD - add it
          Map.put(acc, id, aiad_agent)

        registry_agent ->
          # Agent in both - Registry wins, but enrich
          if auto_resolve do
            enriched = enrich_agent(registry_agent, aiad_agent)
            Map.put(acc, id, enriched)
          else
            # Keep registry version unchanged
            acc
          end
      end
    end)
  end

  defp merge_manual(aiad_agents, registry_agents) do
    # Keep both separate, no automatic merging
    # User must manually resolve conflicts
    Map.merge(registry_agents, aiad_agents)
  end

  defp enrich_agent(primary_agent, secondary_agent) do
    # Enrich primary agent with non-conflicting fields from secondary
    # Rules:
    # 1. Keep primary's core fields (id, version, roles, capabilities)
    # 2. Add secondary's metadata if primary doesn't have it
    # 3. Merge descriptions (append secondary to primary)
    # 4. Union of tags
    # 5. Merge metadata maps

    primary_agent
    |> merge_field("description", secondary_agent, &merge_descriptions/2)
    |> merge_field("tags", secondary_agent, &merge_lists/2)
    |> merge_field("metadata", secondary_agent, &merge_maps/2)
    |> add_missing_fields(secondary_agent, ["author", "policies", "entrypoint"])
  end

  defp merge_field(agent, field_name, secondary_agent, merge_fn) do
    primary_value = Map.get(agent, field_name)
    secondary_value = Map.get(secondary_agent, field_name)

    case {primary_value, secondary_value} do
      {nil, nil} ->
        agent

      {_val, nil} ->
        agent

      {nil, val} ->
        Map.put(agent, field_name, val)

      {primary, secondary} ->
        merged = merge_fn.(primary, secondary)
        Map.put(agent, field_name, merged)
    end
  end

  defp add_missing_fields(agent, secondary_agent, field_names) do
    Enum.reduce(field_names, agent, fn field, acc ->
      if Map.has_key?(acc, field) do
        acc
      else
        case Map.get(secondary_agent, field) do
          nil -> acc
          value -> Map.put(acc, field, value)
        end
      end
    end)
  end

  defp merge_descriptions(primary, secondary) do
    cond do
      String.trim(primary) == "" -> secondary
      String.trim(secondary) == "" -> primary
      String.contains?(primary, secondary) -> primary
      true -> "#{primary}\n\n#{secondary}"
    end
  end

  defp merge_lists(primary, secondary) when is_list(primary) and is_list(secondary) do
    (primary ++ secondary)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp merge_lists(primary, _secondary), do: primary

  defp merge_maps(primary, secondary) when is_map(primary) and is_map(secondary) do
    # primary wins on conflicts
    Map.merge(secondary, primary)
  end

  defp merge_maps(primary, _secondary), do: primary

  defp detect_conflicts(id, aiad_agent, registry_agent) do
    conflicts = []

    aiad_version = Map.get(aiad_agent, "version")
    registry_version = Map.get(registry_agent, "version")

    # Check version conflict
    conflicts =
      if aiad_version != registry_version do
        [{:version, aiad_version, registry_version} | conflicts]
      else
        conflicts
      end

    # Check role conflicts
    aiad_roles = MapSet.new(Map.get(aiad_agent, "roles") || [])
    registry_roles = MapSet.new(Map.get(registry_agent, "roles") || [])

    conflicts =
      if MapSet.size(aiad_roles) > 0 and MapSet.size(registry_roles) > 0 and
           MapSet.intersection(aiad_roles, registry_roles) != aiad_roles do
        [{:roles, Map.get(aiad_agent, "roles"), Map.get(registry_agent, "roles")} | conflicts]
      else
        conflicts
      end

    # Check capability conflicts
    aiad_caps = MapSet.new(Map.get(aiad_agent, "capabilities") || [])
    registry_caps = MapSet.new(Map.get(registry_agent, "capabilities") || [])

    conflicts =
      if MapSet.size(aiad_caps) > 0 and MapSet.size(registry_caps) > 0 and
           MapSet.intersection(aiad_caps, registry_caps) != aiad_caps do
        [
          {:capabilities, Map.get(aiad_agent, "capabilities"),
           Map.get(registry_agent, "capabilities")}
          | conflicts
        ]
      else
        conflicts
      end

    if conflicts == [] do
      nil
    else
      %{
        "agent_id" => id,
        "conflicts" => conflicts
      }
    end
  end

  defp auto_resolve_conflict(conflict) do
    agent_id = Map.get(conflict, "agent_id")
    conflict_types = Map.get(conflict, "conflicts", [])

    resolutions =
      Enum.map(conflict_types, fn
        {:version, aiad_ver, registry_ver} ->
          # Use higher version
          resolved =
            if compare_versions(aiad_ver, registry_ver) >= 0, do: aiad_ver, else: registry_ver

          {:version, resolved}

        {:roles, aiad_roles, registry_roles} ->
          # Union of roles
          {:roles, Enum.uniq(aiad_roles ++ registry_roles)}

        {:capabilities, aiad_caps, registry_caps} ->
          # Union of capabilities
          {:capabilities, Enum.uniq(aiad_caps ++ registry_caps)}

        other ->
          # Default: keep first value
          other
      end)

    %{
      "agent_id" => agent_id,
      "resolutions" => resolutions
    }
  end

  defp compare_versions(v1, v2) do
    parse_version(v1) |> compare_version_tuples(parse_version(v2))
  end

  defp parse_version(version) when is_binary(version) do
    version
    |> String.split(".")
    |> Enum.map(fn part ->
      case Integer.parse(part) do
        {num, _} -> num
        :error -> 0
      end
    end)
    |> List.to_tuple()
  end

  defp parse_version(_), do: {0, 0, 0}

  defp compare_version_tuples({major1, minor1, patch1}, {major2, minor2, patch2}) do
    cond do
      major1 > major2 -> 1
      major1 < major2 -> -1
      minor1 > minor2 -> 1
      minor1 < minor2 -> -1
      patch1 > patch2 -> 1
      patch1 < patch2 -> -1
      true -> 0
    end
  end

  defp normalize_agent_id(id) do
    # Ensure ID has version suffix
    if String.contains?(id, ".v") do
      id
    else
      "#{id}.v1"
    end
  end
end
