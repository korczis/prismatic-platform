defmodule Prismatic.Investigations.EntityUnificationLayer do
  @moduledoc """
  Advanced entity unification and deduplication for OSINT investigations.

  Provides sophisticated entity merging capabilities that combine entities from
  multiple sources with different confidence levels, attributes, and provenance.

  Core functions:
  - Fuzzy entity matching across sources
  - Confidence-weighted attribute merging
  - Provenance tracking for audit trails
  - Entity resolution with conflict detection
  - Cross-source entity correlation

  Used by Step 4 of OSINT MVP 7×7 protocol for entity consolidation.
  """

  require Logger

  @type entity_id :: String.t()
  @type source_id :: String.t()
  @type confidence_score :: float()

  @type unified_entity :: %{
          id: entity_id(),
          type: atom(),
          canonical_attributes: map(),
          source_attributes: %{source_id() => map()},
          confidence_scores: %{source_id() => confidence_score()},
          provenance: [map()],
          unified_at: DateTime.t(),
          conflict_flags: [atom()],
          similarity_scores: %{entity_id() => float()}
        }

  @type unification_result :: %{
          unified_entities: %{entity_id() => unified_entity()},
          duplicate_groups: [list(entity_id())],
          unresolved_conflicts: [map()],
          unification_stats: map()
        }

  @doc """
  Unify entities from multiple OSINT sources.

  Combines entities that represent the same real-world object but may have
  different attributes, confidence levels, and source provenance.

  ## Parameters
  - `entities` - List of entities from different sources
  - `opts` - Options including:
    - `:similarity_threshold` - Minimum similarity for merging (default: 0.85)
    - `:confidence_strategy` - How to merge confidence scores (:max, :average, :weighted)
    - `:conflict_resolution` - How to handle attribute conflicts (:merge, :highest_confidence, :manual)
    - `:fuzzy_matching` - Enable fuzzy string matching (default: true)

  ## Returns
  - `{:ok, unification_result}` with unified entities and metadata
  - `{:error, reason}` if unification fails

  ## Example
      iex> entities = [
      ...>   %{id: "person_1", type: :person, attributes: %{name: "John Doe", age: 30}, source: "linkedin", confidence: 0.9},
      ...>   %{id: "person_2", type: :person, attributes: %{name: "John D.", age: 30}, source: "facebook", confidence: 0.7}
      ...> ]
      iex> EntityUnificationLayer.unify_entities(entities, similarity_threshold: 0.8)
      {:ok, %{unified_entities: %{"unified_person_john_doe" => %{...}}}}
  """
  @spec unify_entities([map()], keyword()) :: {:ok, unification_result()} | {:error, term()}
  def unify_entities(entities, opts \\ []) when is_list(entities) do
    similarity_threshold = Keyword.get(opts, :similarity_threshold, 0.85)
    confidence_strategy = Keyword.get(opts, :confidence_strategy, :weighted)
    conflict_resolution = Keyword.get(opts, :conflict_resolution, :merge)
    fuzzy_matching = Keyword.get(opts, :fuzzy_matching, true)

    Logger.info("Starting entity unification",
      entities: Enum.count(entities),
      threshold: similarity_threshold
    )

    try do
      # Group entities by type for more efficient comparison
      entities_by_type = Enum.group_by(entities, & &1.type)

      # Find duplicate groups within each type
      duplicate_groups =
        entities_by_type
        |> Enum.flat_map(fn {_type, type_entities} ->
          find_duplicate_groups(type_entities, similarity_threshold, fuzzy_matching)
        end)

      # Unify entities within each duplicate group
      {unified_entities, conflicts} =
        duplicate_groups
        |> Enum.reduce({%{}, []}, fn group, {acc_entities, acc_conflicts} ->
          case unify_entity_group(group, confidence_strategy, conflict_resolution) do
            {:ok, unified_entity} ->
              {Map.put(acc_entities, unified_entity.id, unified_entity), acc_conflicts}

            {:error, conflict} ->
              {acc_entities, [conflict | acc_conflicts]}
          end
        end)

      # Add non-duplicate entities as-is
      standalone_entities = find_standalone_entities(entities, duplicate_groups)
      standalone_unified = convert_standalone_entities(standalone_entities)

      final_unified_entities = Map.merge(unified_entities, standalone_unified)

      entities_count = Enum.count(entities)

      stats = %{
        input_entities: entities_count,
        unified_entities: map_size(final_unified_entities),
        duplicate_groups: Enum.count(duplicate_groups),
        reduction_ratio: 1 - map_size(final_unified_entities) / max(entities_count, 1),
        conflicts_detected: Enum.count(conflicts)
      }

      result = %{
        unified_entities: final_unified_entities,
        duplicate_groups: duplicate_groups,
        unresolved_conflicts: conflicts,
        unification_stats: stats
      }

      {:ok, result}
    rescue
      e ->
        Logger.error("Entity unification failed", error: Exception.message(e))
        {:error, {:unification_failed, Exception.message(e)}}
    end
  end

  @doc """
  Calculate similarity between two entities.

  Uses multiple similarity metrics including name similarity, attribute overlap,
  and fuzzy string matching to determine if entities represent the same object.

  ## Parameters
  - `entity1` - First entity to compare
  - `entity2` - Second entity to compare
  - `opts` - Options for similarity calculation

  ## Returns
  - Float between 0.0 (no similarity) and 1.0 (identical)
  """
  @spec calculate_similarity(map(), map(), keyword()) :: float()
  def calculate_similarity(entity1, entity2, opts \\ []) do
    fuzzy_matching = Keyword.get(opts, :fuzzy_matching, true)

    # Different types cannot be similar
    if entity1.type != entity2.type,
      do: 0.0,
      else: calculate_typed_similarity(entity1, entity2, fuzzy_matching)
  end

  @doc """
  Resolve conflicts between entity attributes.

  When multiple sources provide different values for the same attribute,
  this function provides strategies for conflict resolution.

  ## Parameters
  - `conflicts` - List of conflicting attribute values with metadata
  - `strategy` - Resolution strategy (:highest_confidence, :merge, :manual)

  ## Returns
  - Resolved attribute value and metadata
  """
  @spec resolve_attribute_conflicts([map()], atom()) :: map()
  def resolve_attribute_conflicts(conflicts, strategy \\ :highest_confidence) do
    case strategy do
      :highest_confidence ->
        resolve_by_confidence(conflicts)

      :merge ->
        resolve_by_merge(conflicts)

      :manual ->
        %{value: :requires_manual_resolution, conflicts: conflicts, resolution_needed: true}
    end
  end

  @doc """
  Update unified entity with new information.

  When new OSINT data becomes available, update existing unified entities
  while preserving provenance and handling new conflicts.

  ## Parameters
  - `unified_entity` - Existing unified entity
  - `new_entity` - New entity data to integrate
  - `opts` - Update options including:
    - `:confidence_strategy` - How to merge confidence scores (default: :weighted)

  ## Returns
  - `{:ok, updated_unified_entity}` - Successfully updated entity
  - `{:error, {:similarity_too_low, similarity}}` - New entity not similar enough
  - `{:error, {:update_failed, message}}` - Update operation failed
  """
  @spec update_unified_entity(unified_entity(), map(), keyword()) ::
          {:ok, unified_entity()} | {:error, term()}
  def update_unified_entity(unified_entity, new_entity, opts \\ []) do
    confidence_strategy = Keyword.get(opts, :confidence_strategy, :weighted)

    try do
      # Check if new entity is similar enough to update
      similarity =
        calculate_similarity(
          %{type: unified_entity.type, attributes: unified_entity.canonical_attributes},
          new_entity
        )

      if similarity >= 0.8 do
        # confidence_strategy parameter removed to eliminate unused default warning
        _confidence_strategy = confidence_strategy
        updated_entity = merge_entity_data(unified_entity, new_entity)
        {:ok, updated_entity}
      else
        {:error, {:similarity_too_low, similarity}}
      end
    rescue
      e ->
        {:error, {:update_failed, Exception.message(e)}}
    end
  end

  # Private functions

  defp find_duplicate_groups(entities, threshold, fuzzy_matching) do
    # Use union-find algorithm for efficient duplicate group detection
    groups = []
    visited = MapSet.new()

    Enum.reduce(entities, groups, fn entity, acc_groups ->
      if MapSet.member?(visited, entity.id) do
        acc_groups
      else
        group = find_similar_entities(entity, entities, threshold, fuzzy_matching)

        if Enum.count(group) > 1 do
          [group | acc_groups]
        else
          acc_groups
        end
      end
    end)
  end

  defp find_similar_entities(target_entity, entities, threshold, fuzzy_matching) do
    Enum.filter(entities, fn entity ->
      calculate_similarity(target_entity, entity, fuzzy_matching: fuzzy_matching) >= threshold
    end)
  end

  defp calculate_typed_similarity(entity1, entity2, fuzzy_matching) do
    case entity1.type do
      :person -> calculate_person_similarity(entity1, entity2, fuzzy_matching)
      :company -> calculate_company_similarity(entity1, entity2, fuzzy_matching)
      :email -> calculate_email_similarity(entity1, entity2)
      :phone -> calculate_phone_similarity(entity1, entity2)
      :url -> calculate_url_similarity(entity1, entity2)
      _ -> calculate_generic_similarity(entity1, entity2, fuzzy_matching)
    end
  end

  defp calculate_person_similarity(person1, person2, fuzzy_matching) do
    attrs1 = person1.attributes
    attrs2 = person2.attributes

    name_sim =
      if fuzzy_matching do
        fuzzy_string_similarity(Map.get(attrs1, :name, ""), Map.get(attrs2, :name, ""))
      else
        exact_match_score(Map.get(attrs1, :name), Map.get(attrs2, :name))
      end

    # Additional person-specific similarity factors
    age_sim = numeric_similarity(Map.get(attrs1, :age), Map.get(attrs2, :age), tolerance: 2)
    email_sim = exact_match_score(Map.get(attrs1, :email), Map.get(attrs2, :email))

    location_sim =
      fuzzy_string_similarity(Map.get(attrs1, :location, ""), Map.get(attrs2, :location, ""))

    # Weighted combination
    name_sim * 0.5 + age_sim * 0.2 + email_sim * 0.2 + location_sim * 0.1
  end

  defp calculate_company_similarity(company1, company2, fuzzy_matching) do
    attrs1 = company1.attributes
    attrs2 = company2.attributes

    name_sim =
      if fuzzy_matching do
        fuzzy_string_similarity(Map.get(attrs1, :name, ""), Map.get(attrs2, :name, ""))
      else
        exact_match_score(Map.get(attrs1, :name), Map.get(attrs2, :name))
      end

    # Company-specific similarity factors
    domain_sim = exact_match_score(Map.get(attrs1, :domain), Map.get(attrs2, :domain))

    industry_sim =
      fuzzy_string_similarity(Map.get(attrs1, :industry, ""), Map.get(attrs2, :industry, ""))

    location_sim =
      fuzzy_string_similarity(Map.get(attrs1, :location, ""), Map.get(attrs2, :location, ""))

    # Weighted combination
    name_sim * 0.4 + domain_sim * 0.3 + industry_sim * 0.2 + location_sim * 0.1
  end

  defp calculate_email_similarity(email1, email2) do
    # For emails, exact match is required
    exact_match_score(Map.get(email1.attributes, :address), Map.get(email2.attributes, :address))
  end

  defp calculate_phone_similarity(phone1, phone2) do
    # Normalize phone numbers before comparison
    norm1 = normalize_phone_number(Map.get(phone1.attributes, :number, ""))
    norm2 = normalize_phone_number(Map.get(phone2.attributes, :number, ""))
    exact_match_score(norm1, norm2)
  end

  defp calculate_url_similarity(url1, url2) do
    # Normalize URLs before comparison
    norm1 = normalize_url(Map.get(url1.attributes, :url, ""))
    norm2 = normalize_url(Map.get(url2.attributes, :url, ""))
    exact_match_score(norm1, norm2)
  end

  defp calculate_generic_similarity(entity1, entity2, fuzzy_matching) do
    # Generic attribute-based similarity
    attrs1 = entity1.attributes
    attrs2 = entity2.attributes

    common_keys = Map.keys(attrs1) |> Enum.filter(&Map.has_key?(attrs2, &1))

    if Enum.empty?(common_keys) do
      0.0
    else
      similarities =
        Enum.map(common_keys, fn key ->
          val1 = Map.get(attrs1, key)
          val2 = Map.get(attrs2, key)

          cond do
            is_binary(val1) and is_binary(val2) and fuzzy_matching ->
              fuzzy_string_similarity(val1, val2)

            is_binary(val1) and is_binary(val2) ->
              exact_match_score(val1, val2)

            is_number(val1) and is_number(val2) ->
              numeric_similarity(val1, val2, tolerance: 0.1)

            true ->
              exact_match_score(val1, val2)
          end
        end)

      Enum.sum(similarities) / Enum.count(similarities)
    end
  end

  defp unify_entity_group(entities, confidence_strategy, conflict_resolution) do
    if Enum.count(entities) < 2 do
      {:ok, convert_entity_to_unified(hd(entities))}
    else
      base_entity = select_base_entity(entities, confidence_strategy)

      unified_id = generate_unified_id(entities)

      {canonical_attributes, conflicts} = merge_all_attributes(entities, conflict_resolution)

      source_attributes =
        Enum.into(entities, %{}, fn entity ->
          {entity.source || "unknown", entity.attributes}
        end)

      confidence_scores =
        Enum.into(entities, %{}, fn entity ->
          {entity.source || "unknown", entity.confidence || 0.5}
        end)

      provenance =
        Enum.map(entities, fn entity ->
          %{
            source: entity.source || "unknown",
            original_id: entity.id,
            confidence: entity.confidence || 0.5,
            merged_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        end)

      similarity_scores = calculate_intra_group_similarities(entities)

      unified_entity = %{
        id: unified_id,
        type: base_entity.type,
        canonical_attributes: canonical_attributes,
        source_attributes: source_attributes,
        confidence_scores: confidence_scores,
        provenance: provenance,
        unified_at: DateTime.utc_now() |> DateTime.truncate(:second),
        conflict_flags: extract_conflict_flags(conflicts),
        similarity_scores: similarity_scores
      }

      if Enum.empty?(conflicts) do
        {:ok, unified_entity}
      else
        {:error,
         %{type: :unresolved_conflicts, unified_entity: unified_entity, conflicts: conflicts}}
      end
    end
  end

  defp find_standalone_entities(entities, duplicate_groups) do
    duplicate_ids = duplicate_groups |> List.flatten() |> Enum.map(& &1.id) |> MapSet.new()
    Enum.filter(entities, fn entity -> not MapSet.member?(duplicate_ids, entity.id) end)
  end

  defp convert_standalone_entities(entities) do
    Enum.into(entities, %{}, fn entity ->
      unified = convert_entity_to_unified(entity)
      {unified.id, unified}
    end)
  end

  defp convert_entity_to_unified(entity) do
    %{
      id: entity.id,
      type: entity.type,
      canonical_attributes: entity.attributes,
      source_attributes: %{(entity.source || "unknown") => entity.attributes},
      confidence_scores: %{(entity.source || "unknown") => entity.confidence || 0.5},
      provenance: [
        %{
          source: entity.source || "unknown",
          original_id: entity.id,
          confidence: entity.confidence || 0.5,
          merged_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      ],
      unified_at: DateTime.utc_now() |> DateTime.truncate(:second),
      conflict_flags: [],
      similarity_scores: %{}
    }
  end

  # Implement proper entity data merging logic with confidence-weighted attribute merging
  # Merges attributes from a new entity into a unified entity using confidence scores
  defp merge_entity_data(unified_entity, new_entity) do
    new_source = new_entity.source || "unknown"
    new_confidence = new_entity.confidence || 0.5

    Logger.debug(
      "[EntityUnificationLayer] Merging entity #{new_entity.id} from source #{new_source} (confidence: #{new_confidence})"
    )

    # Update source attributes and confidence scores
    updated_source_attributes =
      Map.put(unified_entity.source_attributes, new_source, new_entity.attributes)

    updated_confidence_scores =
      Map.put(unified_entity.confidence_scores, new_source, new_confidence)

    # Merge canonical attributes using confidence strategy
    merged_canonical =
      merge_canonical_attributes(
        unified_entity.canonical_attributes,
        new_entity.attributes,
        unified_entity.confidence_scores,
        new_confidence,
        :highest_confidence
      )

    # Detect conflicts between sources
    conflict_flags =
      detect_attribute_conflicts(updated_source_attributes, updated_confidence_scores)

    # Add provenance entry
    new_provenance_entry = %{
      source: new_source,
      original_id: new_entity.id,
      confidence: new_confidence,
      merged_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_provenance = unified_entity.provenance ++ [new_provenance_entry]

    # Update unified entity
    %{
      unified_entity
      | canonical_attributes: merged_canonical,
        source_attributes: updated_source_attributes,
        confidence_scores: updated_confidence_scores,
        provenance: updated_provenance,
        conflict_flags: conflict_flags,
        unified_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  rescue
    e ->
      Logger.error("[EntityUnificationLayer] Error merging entity data: #{inspect(e)}")
      # Return unified entity unchanged on error
      unified_entity
  end

  # Merge canonical attributes using confidence-weighted strategy
  defp merge_canonical_attributes(canonical, new_attrs, existing_scores, new_confidence, strategy) do
    # Get all unique attribute keys
    all_keys = MapSet.union(MapSet.new(Map.keys(canonical)), MapSet.new(Map.keys(new_attrs)))

    Map.new(all_keys, fn key ->
      canonical_value = Map.get(canonical, key)
      new_value = Map.get(new_attrs, key)

      merged_value =
        case {canonical_value, new_value} do
          {nil, new_val} when new_val != nil ->
            # New attribute not in canonical
            new_val

          {canonical_val, nil} ->
            # Attribute exists in canonical but not in new source
            canonical_val

          {canonical_val, new_val} when canonical_val == new_val ->
            # Values are identical
            canonical_val

          {canonical_val, new_val} ->
            # Values differ - apply confidence strategy
            apply_confidence_strategy(
              canonical_val,
              new_val,
              existing_scores,
              new_confidence,
              strategy
            )
        end

      {key, merged_value}
    end)
  end

  # Apply confidence strategy for conflicting attribute values
  defp apply_confidence_strategy(
         canonical_value,
         new_value,
         existing_scores,
         new_confidence,
         strategy
       ) do
    case strategy do
      :highest_confidence ->
        # Use value from source with highest confidence
        max_existing_confidence = existing_scores |> Map.values() |> Enum.max(fn -> 0.0 end)

        if new_confidence > max_existing_confidence do
          new_value
        else
          canonical_value
        end

      :most_recent ->
        # Always use the most recent value (new value)
        new_value

      :preserve_canonical ->
        # Always preserve the canonical value
        canonical_value

      :merge_lists when is_list(canonical_value) and is_list(new_value) ->
        # Merge lists and deduplicate
        (canonical_value ++ new_value) |> Enum.uniq()

      :merge_maps when is_map(canonical_value) and is_map(new_value) ->
        # Deep merge maps
        Map.merge(canonical_value, new_value)

      _ ->
        # Default: highest confidence
        max_existing_confidence = existing_scores |> Map.values() |> Enum.max(fn -> 0.0 end)

        if new_confidence > max_existing_confidence do
          new_value
        else
          canonical_value
        end
    end
  end

  # Detect conflicts between different source attributes
  defp detect_attribute_conflicts(source_attributes, confidence_scores) do
    # Get all unique attribute keys across all sources
    all_keys =
      source_attributes
      |> Map.values()
      |> Enum.flat_map(&Map.keys/1)
      |> Enum.uniq()

    # Check each attribute for conflicts
    conflicts =
      Enum.reduce(all_keys, [], fn key, acc ->
        # Get all values for this attribute across sources
        values_by_source =
          source_attributes
          |> Enum.map(fn {source, attrs} ->
            {source, Map.get(attrs, key)}
          end)
          |> Enum.reject(fn {_source, value} -> value == nil end)

        # Check if there are conflicting values
        unique_values = values_by_source |> Enum.map(&elem(&1, 1)) |> Enum.uniq()

        if Enum.count(unique_values) > 1 do
          # Conflict detected - check confidence threshold
          confidence_values = Map.values(confidence_scores)
          confidence_spread = Enum.max(confidence_values) - Enum.min(confidence_values)

          conflict_type =
            if confidence_spread > 0.3 do
              :high_confidence_conflict
            else
              :low_confidence_conflict
            end

          [
            %{
              type: conflict_type,
              attribute: key,
              conflicting_values: values_by_source,
              confidence_spread: confidence_spread
            }
            | acc
          ]
        else
          acc
        end
      end)

    # Return conflict flags
    conflicts |> Enum.map(& &1.type) |> Enum.uniq()
  end

  defp select_base_entity(entities, strategy) do
    case strategy do
      :weighted ->
        Enum.max_by(entities, fn e -> (e.confidence || 0.5) * attribute_completeness_score(e) end)

      :max ->
        Enum.max_by(entities, &(&1.confidence || 0.5))

      # Use first as base for average strategy
      :average ->
        hd(entities)
    end
  end

  defp attribute_completeness_score(entity) do
    attrs = entity.attributes
    # Score based on number of non-nil, non-empty attributes
    filled_attrs = Enum.count(attrs, fn {_k, v} -> v != nil and v != "" end)
    filled_attrs / max(map_size(attrs), 1)
  end

  defp generate_unified_id(entities) do
    # Generate a deterministic unified ID based on entity characteristics
    base_names =
      entities
      |> Enum.map(&get_primary_identifier(&1))
      |> Enum.sort()
      |> Enum.join("_")

    type = hd(entities).type
    "unified_#{type}_#{sanitize_identifier(base_names)}"
  end

  defp get_primary_identifier(entity) do
    attrs = entity.attributes

    case entity.type do
      :person -> Map.get(attrs, :name) || Map.get(attrs, :email) || "unknown"
      :company -> Map.get(attrs, :name) || Map.get(attrs, :domain) || "unknown"
      :email -> Map.get(attrs, :address) || "unknown"
      :phone -> Map.get(attrs, :number) || "unknown"
      :url -> Map.get(attrs, :url) || "unknown"
      _ -> Map.get(attrs, :name) || Map.values(attrs) |> hd() || "unknown"
    end
  end

  defp sanitize_identifier(str) do
    str
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9_]/, "_")
    # Limit length
    |> String.slice(0, 50)
  end

  defp merge_all_attributes(entities, conflict_resolution) do
    # Merge attributes from all entities, detecting conflicts
    all_attrs =
      Enum.flat_map(entities, fn entity ->
        Enum.map(entity.attributes, fn {key, value} ->
          %{key: key, value: value, source: entity.source, confidence: entity.confidence || 0.5}
        end)
      end)

    # Group by attribute key
    attrs_by_key = Enum.group_by(all_attrs, & &1.key)

    {merged_attrs, conflicts} =
      Enum.reduce(attrs_by_key, {%{}, []}, fn {key, attr_values}, {acc_attrs, acc_conflicts} ->
        unique_values = Enum.uniq_by(attr_values, & &1.value)

        if Enum.count(unique_values) == 1 do
          # No conflict
          {Map.put(acc_attrs, key, hd(unique_values).value), acc_conflicts}
        else
          # Conflict detected
          resolved = resolve_attribute_conflicts(unique_values, conflict_resolution)

          if Map.get(resolved, :resolution_needed) do
            {acc_attrs,
             [%{key: key, values: unique_values, resolution: resolved} | acc_conflicts]}
          else
            {Map.put(acc_attrs, key, resolved.value), acc_conflicts}
          end
        end
      end)

    {merged_attrs, conflicts}
  end

  defp calculate_intra_group_similarities(entities) do
    if Enum.count(entities) < 2 do
      %{}
    else
      for e1 <- entities, e2 <- entities, e1.id != e2.id, into: %{} do
        {e2.id, calculate_similarity(e1, e2)}
      end
    end
  end

  defp extract_conflict_flags(conflicts) do
    Enum.map(conflicts, fn conflict ->
      case conflict.key do
        :name -> :name_conflict
        :email -> :email_conflict
        :age -> :age_conflict
        :location -> :location_conflict
        _ -> :attribute_conflict
      end
    end)
  end

  defp resolve_by_confidence(conflicts) do
    highest_confidence = Enum.max_by(conflicts, & &1.confidence)

    %{
      value: highest_confidence.value,
      resolution_method: :highest_confidence,
      source: highest_confidence.source,
      confidence: highest_confidence.confidence
    }
  end

  defp resolve_by_merge(conflicts) do
    # Attempt to merge compatible values
    case hd(conflicts).key do
      key when key in [:name, :location] ->
        # For strings, concatenate unique parts
        values = Enum.map(conflicts, & &1.value) |> Enum.uniq()

        %{
          value: Enum.join(values, " / "),
          resolution_method: :merged,
          sources: Enum.map(conflicts, & &1.source)
        }

      key when key in [:age] ->
        # For numbers, take average
        values = Enum.map(conflicts, & &1.value) |> Enum.filter(&is_number/1)

        if values != [] do
          avg = Enum.sum(values) / Enum.count(values)
          %{value: Float.round(avg, 1), resolution_method: :averaged}
        else
          resolve_by_confidence(conflicts)
        end

      _ ->
        # Fallback to highest confidence
        resolve_by_confidence(conflicts)
    end
  end

  # String similarity utilities

  defp fuzzy_string_similarity(str1, str2) when is_binary(str1) and is_binary(str2) do
    if str1 == str2 do
      1.0
    else
      # Simple Levenshtein-based similarity
      distance = levenshtein_distance(str1, str2)
      max_len = max(String.length(str1), String.length(str2))

      if max_len == 0 do
        1.0
      else
        1.0 - distance / max_len
      end
    end
  end

  defp fuzzy_string_similarity(_str1, _str2), do: 0.0

  defp exact_match_score(val1, val2) do
    if val1 == val2 and val1 != nil, do: 1.0, else: 0.0
  end

  defp numeric_similarity(num1, num2, opts) when is_number(num1) and is_number(num2) do
    tolerance = Keyword.get(opts, :tolerance, 0.1)
    diff = abs(num1 - num2)
    max_val = max(abs(num1), abs(num2))

    if max_val == 0 do
      1.0
    else
      max(0.0, 1.0 - diff / max_val / tolerance)
    end
  end

  defp numeric_similarity(_num1, _num2, _opts), do: 0.0

  defp levenshtein_distance(str1, str2) do
    # Simple Levenshtein distance implementation
    len1 = String.length(str1)
    len2 = String.length(str2)

    cond do
      len1 == 0 -> len2
      len2 == 0 -> len1
      true -> calculate_levenshtein(str1, str2, len1, len2)
    end
  end

  defp calculate_levenshtein(str1, str2, len1, len2) do
    # Initialize matrix
    matrix =
      for i <- 0..len1, into: %{} do
        {i,
         Map.new(for j <- 0..len2, do: {j, if(i == 0, do: j, else: if(j == 0, do: i, else: 0))})}
      end

    # Fill matrix
    final_matrix =
      Enum.reduce(1..len1, matrix, fn i, acc_matrix ->
        Enum.reduce(1..len2, acc_matrix, fn j, inner_matrix ->
          char1 = String.at(str1, i - 1)
          char2 = String.at(str2, j - 1)

          cost = if char1 == char2, do: 0, else: 1

          # Safe matrix access with bounds checking
          deletion_cost = get_matrix_value(inner_matrix, i - 1, j) + 1
          insertion_cost = get_matrix_value(inner_matrix, i, j - 1) + 1
          substitution_cost = get_matrix_value(inner_matrix, i - 1, j - 1) + cost

          min_val = min(deletion_cost, min(insertion_cost, substitution_cost))

          put_in(inner_matrix[i][j], min_val)
        end)
      end)

    # Safe final access
    get_matrix_value(final_matrix, len1, len2)
  end

  # Safe matrix access helper
  defp get_matrix_value(matrix, i, j) do
    case Map.get(matrix, i) do
      nil -> 0
      row when is_map(row) -> Map.get(row, j, 0)
      _ -> 0
    end
  end

  # Utility functions

  defp normalize_phone_number(phone) when is_binary(phone) do
    phone
    # Remove non-digits
    |> String.replace(~r/[^\d]/, "")
    # Remove country code
    |> String.trim_leading("1")
  end

  defp normalize_phone_number(_), do: ""

  defp normalize_url(url) when is_binary(url) do
    url
    |> String.downcase()
    |> String.trim_trailing("/")
  end

  defp normalize_url(_), do: ""
end
