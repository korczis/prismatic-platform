defmodule PrismaticNexus.Resolution.Conflict do
  @moduledoc """
  Conflict resolution engine for disagreeing data sources.

  When multiple OSINT sources provide conflicting information about the same
  entity, the Conflict module determines which value to use based on:

  - Source reliability ranking
  - Evidence recency
  - Confidence scores
  - Plurality (majority rules with confidence weighting)
  - Field-specific resolution strategies

  ## Conflict Types

  - **Value Conflict**: Same field, different values from different sources
  - **Type Conflict**: Sources disagree on entity type
  - **Status Conflict**: Sources disagree on entity status (active/inactive)
  - **Relationship Conflict**: Sources disagree on entity relationships

  ## Resolution Strategies

  - `:prefer_higher_confidence` - Use value from highest-confidence source
  - `:prefer_newer` - Use most recently retrieved value
  - `:prefer_official` - Prefer official registry sources
  - `:plurality_weighted` - Weighted vote across all sources
  - `:preserve_all` - Keep all values with provenance
  """

  alias PrismaticNexus.Entity.Evidence

  @type conflict :: %{
          field: atom(),
          values: [%{value: term(), source: String.t(), confidence: float(), timestamp: DateTime.t()}],
          conflict_type: :value | :type | :status | :relationship
        }

  @type resolution :: %{
          field: atom(),
          resolved_value: term(),
          strategy_used: atom(),
          confidence: float(),
          source: String.t(),
          alternatives: [%{value: term(), source: String.t(), confidence: float()}]
        }

  @official_categories [:czech, :sanctions, :eu, :uk, :us]

  # -- Public API --

  @doc """
  Detects conflicts between two entities.

  Compares the attributes and identifiers of two entities to find
  fields where the values disagree.
  """
  @spec detect_conflicts(map(), map()) :: [conflict()]
  def detect_conflicts(entity_a, entity_b) do
    attr_conflicts = detect_attribute_conflicts(entity_a, entity_b)
    id_conflicts = detect_identifier_conflicts(entity_a, entity_b)
    type_conflicts = detect_type_conflicts(entity_a, entity_b)

    attr_conflicts ++ id_conflicts ++ type_conflicts
  end

  @doc """
  Resolves a single conflict using the specified strategy.
  """
  @spec resolve(conflict(), atom()) :: resolution()
  def resolve(conflict, strategy \\ :prefer_higher_confidence)

  def resolve(%{values: values} = conflict, :prefer_higher_confidence) do
    sorted = Enum.sort_by(values, & &1.confidence, :desc)
    winner = List.first(sorted)
    alternatives = Enum.drop(sorted, 1)

    %{
      field: conflict.field,
      resolved_value: winner.value,
      strategy_used: :prefer_higher_confidence,
      confidence: winner.confidence,
      source: winner.source,
      alternatives: Enum.map(alternatives, &Map.take(&1, [:value, :source, :confidence]))
    }
  end

  def resolve(%{values: values} = conflict, :prefer_newer) do
    sorted = Enum.sort_by(values, & &1.timestamp, {:desc, DateTime})
    winner = List.first(sorted)
    alternatives = Enum.drop(sorted, 1)

    %{
      field: conflict.field,
      resolved_value: winner.value,
      strategy_used: :prefer_newer,
      confidence: winner.confidence,
      source: winner.source,
      alternatives: Enum.map(alternatives, &Map.take(&1, [:value, :source, :confidence]))
    }
  end

  def resolve(%{values: values} = conflict, :prefer_official) do
    {official, non_official} =
      Enum.split_with(values, fn v ->
        category = extract_category(v.source)
        category in @official_categories
      end)

    winner =
      case Enum.sort_by(official, & &1.confidence, :desc) do
        [best | _] -> best
        [] -> List.first(Enum.sort_by(non_official, & &1.confidence, :desc))
      end

    alternatives = Enum.reject(values, fn v -> v == winner end)

    %{
      field: conflict.field,
      resolved_value: winner.value,
      strategy_used: :prefer_official,
      confidence: winner.confidence,
      source: winner.source,
      alternatives: Enum.map(alternatives, &Map.take(&1, [:value, :source, :confidence]))
    }
  end

  def resolve(%{values: values} = conflict, :plurality_weighted) do
    # Group by value, sum confidence-weighted votes
    grouped =
      values
      |> Enum.group_by(fn v -> normalize_value(v.value) end)
      |> Enum.map(fn {_key, group} ->
        total_weight = Enum.sum(Enum.map(group, & &1.confidence))
        best = Enum.max_by(group, & &1.confidence)
        {best, total_weight, length(group)}
      end)
      |> Enum.sort_by(fn {_best, weight, count} -> {weight, count} end, :desc)

    {winner, _weight, _count} = List.first(grouped)
    alternatives = values |> Enum.reject(fn v -> v == winner end)

    %{
      field: conflict.field,
      resolved_value: winner.value,
      strategy_used: :plurality_weighted,
      confidence: winner.confidence,
      source: winner.source,
      alternatives: Enum.map(alternatives, &Map.take(&1, [:value, :source, :confidence]))
    }
  end

  def resolve(%{values: values} = conflict, :preserve_all) do
    %{
      field: conflict.field,
      resolved_value: Enum.map(values, & &1.value),
      strategy_used: :preserve_all,
      confidence: Enum.max(Enum.map(values, & &1.confidence)),
      source: "multiple",
      alternatives: []
    }
  end

  @doc """
  Resolves all conflicts for a merge operation.

  Returns a map of field -> resolved_value pairs plus metadata.
  """
  @spec resolve_all([conflict()], atom()) :: %{
          resolved_fields: map(),
          resolutions: [resolution()],
          conflict_count: non_neg_integer()
        }
  def resolve_all(conflicts, strategy \\ :prefer_higher_confidence) when is_list(conflicts) do
    resolutions = Enum.map(conflicts, fn conflict -> resolve(conflict, strategy) end)

    resolved_fields =
      resolutions
      |> Enum.map(fn r -> {r.field, r.resolved_value} end)
      |> Map.new()

    %{
      resolved_fields: resolved_fields,
      resolutions: resolutions,
      conflict_count: length(conflicts)
    }
  end

  @doc """
  Merges two entities using conflict resolution.

  Detects conflicts, resolves them, and produces a merged entity map.
  """
  @spec merge_with_resolution(map(), map(), atom()) :: {:ok, map(), [resolution()]}
  def merge_with_resolution(entity_a, entity_b, strategy \\ :prefer_higher_confidence) do
    conflicts = detect_conflicts(entity_a, entity_b)
    %{resolved_fields: resolved, resolutions: resolutions} = resolve_all(conflicts, strategy)

    # Start with the higher-confidence entity as base
    confidence_a = Map.get(entity_a, :confidence, 0.0)
    confidence_b = Map.get(entity_b, :confidence, 0.0)
    {base, supplement} = if confidence_a >= confidence_b, do: {entity_a, entity_b}, else: {entity_b, entity_a}

    # Merge attributes
    base_attrs = Map.get(base, :attributes, %{})
    supplement_attrs = Map.get(supplement, :attributes, %{})
    merged_attrs = Map.merge(supplement_attrs, base_attrs) |> Map.merge(resolved)

    # Merge identifiers
    base_ids = Map.get(base, :identifiers, %{})
    supplement_ids = Map.get(supplement, :identifiers, %{})
    merged_ids = Map.merge(supplement_ids, base_ids)

    # Merge evidence chains
    base_evidence = Map.get(base, :evidence_chain, [])
    supplement_evidence = Map.get(supplement, :evidence_chain, [])
    merged_evidence = deduplicate_evidence(base_evidence ++ supplement_evidence)

    # Merge tags
    base_tags = Map.get(base, :tags, MapSet.new())
    supplement_tags = Map.get(supplement, :tags, MapSet.new())
    merged_tags = MapSet.union(base_tags, supplement_tags)

    merged =
      base
      |> Map.put(:attributes, merged_attrs)
      |> Map.put(:identifiers, merged_ids)
      |> Map.put(:evidence_chain, merged_evidence)
      |> Map.put(:source_count, count_unique_sources(merged_evidence))
      |> Map.put(:tags, merged_tags)
      |> Map.put(:last_seen, DateTime.utc_now())

    {:ok, merged, resolutions}
  end

  # -- Private Functions --

  @spec detect_attribute_conflicts(map(), map()) :: [conflict()]
  defp detect_attribute_conflicts(entity_a, entity_b) do
    attrs_a = Map.get(entity_a, :attributes, %{})
    attrs_b = Map.get(entity_b, :attributes, %{})

    common_keys =
      MapSet.intersection(
        MapSet.new(Map.keys(attrs_a)),
        MapSet.new(Map.keys(attrs_b))
      )

    common_keys
    |> Enum.filter(fn key ->
      normalize_value(Map.get(attrs_a, key)) != normalize_value(Map.get(attrs_b, key))
    end)
    |> Enum.map(fn key ->
      %{
        field: key,
        values: [
          build_conflict_value(Map.get(attrs_a, key), entity_a),
          build_conflict_value(Map.get(attrs_b, key), entity_b)
        ],
        conflict_type: :value
      }
    end)
  end

  @spec detect_identifier_conflicts(map(), map()) :: [conflict()]
  defp detect_identifier_conflicts(entity_a, entity_b) do
    ids_a = Map.get(entity_a, :identifiers, %{})
    ids_b = Map.get(entity_b, :identifiers, %{})

    common_keys =
      MapSet.intersection(
        MapSet.new(Map.keys(ids_a)),
        MapSet.new(Map.keys(ids_b))
      )

    common_keys
    |> Enum.filter(fn key ->
      normalize_value(Map.get(ids_a, key)) != normalize_value(Map.get(ids_b, key))
    end)
    |> Enum.map(fn key ->
      %{
        field: key,
        values: [
          build_conflict_value(Map.get(ids_a, key), entity_a),
          build_conflict_value(Map.get(ids_b, key), entity_b)
        ],
        conflict_type: :value
      }
    end)
  end

  @spec detect_type_conflicts(map(), map()) :: [conflict()]
  defp detect_type_conflicts(entity_a, entity_b) do
    type_a = Map.get(entity_a, :type)
    type_b = Map.get(entity_b, :type)

    if type_a != nil and type_b != nil and type_a != type_b do
      [
        %{
          field: :type,
          values: [
            build_conflict_value(type_a, entity_a),
            build_conflict_value(type_b, entity_b)
          ],
          conflict_type: :type
        }
      ]
    else
      []
    end
  end

  @spec build_conflict_value(term(), map()) :: map()
  defp build_conflict_value(value, entity) do
    evidence = Map.get(entity, :evidence_chain, [])
    latest = List.first(evidence)

    %{
      value: value,
      source: if(latest, do: Map.get(latest, :source_adapter, "unknown"), else: "unknown"),
      confidence: Map.get(entity, :confidence, 0.0),
      timestamp: if(latest, do: Map.get(latest, :retrieved_at, DateTime.utc_now()), else: DateTime.utc_now())
    }
  end

  @spec normalize_value(term()) :: String.t()
  defp normalize_value(value) when is_binary(value), do: String.downcase(String.trim(value))
  defp normalize_value(value) when is_atom(value), do: Atom.to_string(value)
  defp normalize_value(value), do: inspect(value)

  @spec extract_category(String.t()) :: atom()
  defp extract_category(source) when is_binary(source) do
    case String.split(source, "_", parts: 2) do
      [category | _] -> String.to_existing_atom(category)
      _ -> :unknown
    end
  rescue
    _ -> :unknown
  end

  defp extract_category(_), do: :unknown

  @spec deduplicate_evidence([Evidence.t() | map()]) :: [Evidence.t() | map()]
  defp deduplicate_evidence(evidence_chain) do
    evidence_chain
    |> Enum.uniq_by(fn
      %Evidence{id: id} -> id
      %{id: id} -> id
      other -> :erlang.phash2(other)
    end)
  end

  @spec count_unique_sources([Evidence.t() | map()]) :: non_neg_integer()
  defp count_unique_sources(evidence_chain) do
    evidence_chain
    |> Enum.map(fn
      %Evidence{source_adapter: adapter} -> adapter
      %{source_adapter: adapter} -> adapter
      _ -> nil
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> length()
  end
end
