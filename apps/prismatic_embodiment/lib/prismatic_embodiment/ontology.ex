defmodule PrismaticEmbodiment.Ontology do
  @moduledoc """
  Ontology extraction for embodied AI presence detection.

  Provides semantic analysis and ontological extraction capabilities
  for understanding AI embodiment in digital spaces.

  ## Features

  - Concept extraction from digital presence data
  - Relationship mapping between entities
  - Behavioral pattern ontology construction
  - Cross-platform identity linking
  - Temporal evolution tracking
  """

  require Logger

  @type entity :: %{
          id: String.t(),
          type: entity_type(),
          attributes: map(),
          relationships: [relationship()],
          extracted_at: DateTime.t()
        }

  @type entity_type :: :agent | :persona | :account | :content | :interaction | :behavior

  @type relationship :: %{
          from: String.t(),
          to: String.t(),
          type: relationship_type(),
          weight: float(),
          evidence: [String.t()]
        }

  @type relationship_type :: :creates | :interacts_with | :references | :similar_to |
                            :derived_from | :controls | :influences

  @type extraction_result :: %{
          entities: [entity()],
          relationships: [relationship()],
          concepts: [concept()],
          metadata: map()
        }

  @type concept :: %{
          name: String.t(),
          category: atom(),
          confidence: float(),
          instances: [String.t()]
        }

  # Ontology categories
  @behavior_categories [:posting_pattern, :interaction_style, :content_theme,
                        :temporal_rhythm, :network_position, :language_use]

  @entity_categories [:human, :bot, :hybrid, :organization, :automated, :unknown]

  ## Public API

  @doc """
  Extracts ontological entities and relationships from presence data.

  ## Parameters

  - `data` - Presence data to analyze (map with platform-specific fields)
  - `opts` - Options:
    - `:depth` - Extraction depth (:shallow, :medium, :deep)
    - `:categories` - Specific categories to extract
    - `:include_temporal` - Include temporal analysis
  """
  @spec extract(map(), keyword()) :: {:ok, extraction_result()} | {:error, String.t()}
  def extract(data, opts \\ []) when is_map(data) do
    depth = Keyword.get(opts, :depth, :medium)
    categories = Keyword.get(opts, :categories, :all)

    with {:ok, entities} <- extract_entities(data, depth),
         {:ok, relationships} <- extract_relationships(entities, data),
         {:ok, concepts} <- extract_concepts(data, categories) do
      result = %{
        entities: entities,
        relationships: relationships,
        concepts: concepts,
        metadata: %{
          extracted_at: DateTime.utc_now(),
          depth: depth,
          source_keys: Map.keys(data),
          entity_count: length(entities),
          relationship_count: length(relationships),
          concept_count: length(concepts)
        }
      }

      {:ok, result}
    end
  end

  @doc """
  Extracts behavioral patterns from activity data.

  Identifies characteristic behaviors that may indicate
  the nature of a digital presence (human, bot, hybrid, etc.)
  """
  @spec extract_behaviors(map(), keyword()) :: {:ok, [map()]} | {:error, String.t()}
  def extract_behaviors(activity_data, opts \\ []) when is_map(activity_data) do
    behaviors =
      @behavior_categories
      |> Enum.map(fn category ->
        extract_behavior_category(category, activity_data, opts)
      end)
      |> Enum.filter(&(&1 != nil))

    {:ok, behaviors}
  end

  @doc """
  Classifies an entity based on extracted ontology.

  Returns probability distribution across entity categories.
  """
  @spec classify_entity(extraction_result()) :: %{atom() => float()}
  def classify_entity(%{entities: entities, concepts: concepts, relationships: relationships}) do
    # Feature extraction
    features = %{
      entity_diversity: calculate_entity_diversity(entities),
      relationship_density: calculate_relationship_density(relationships, entities),
      concept_coherence: calculate_concept_coherence(concepts),
      behavioral_consistency: estimate_behavioral_consistency(concepts)
    }

    # Simple rule-based classification (can be replaced with ML)
    classify_from_features(features)
  end

  @doc """
  Merges two ontology extractions.

  Useful for combining extractions from different data sources.
  """
  @spec merge(extraction_result(), extraction_result()) :: extraction_result()
  def merge(result1, result2) do
    %{
      entities: deduplicate_entities(result1.entities ++ result2.entities),
      relationships: deduplicate_relationships(result1.relationships ++ result2.relationships),
      concepts: merge_concepts(result1.concepts, result2.concepts),
      metadata: %{
        merged_at: DateTime.utc_now(),
        sources: [result1.metadata, result2.metadata]
      }
    }
  end

  @doc """
  Builds a knowledge graph from extraction results.

  Returns a graph structure suitable for visualization or further analysis.
  """
  @spec build_graph(extraction_result()) :: map()
  def build_graph(%{entities: entities, relationships: relationships}) do
    nodes =
      entities
      |> Enum.map(fn e ->
        %{
          id: e.id,
          type: e.type,
          label: e.attributes[:name] || e.attributes[:label] || e.id,
          attributes: e.attributes
        }
      end)

    edges =
      relationships
      |> Enum.map(fn r ->
        %{
          source: r.from,
          target: r.to,
          type: r.type,
          weight: r.weight
        }
      end)

    %{
      nodes: nodes,
      edges: edges,
      node_count: length(nodes),
      edge_count: length(edges),
      density: if(length(nodes) > 1,
        do: length(edges) / (length(nodes) * (length(nodes) - 1)),
        else: 0.0
      )
    }
  end

  ## Private Functions

  defp extract_entities(data, depth) do
    entities =
      data
      |> Enum.flat_map(fn {key, value} ->
        extract_entities_from_field(key, value, depth)
      end)
      |> Enum.uniq_by(& &1.id)

    {:ok, entities}
  end

  defp extract_entities_from_field(key, value, depth) when is_map(value) do
    entity = %{
      id: generate_entity_id(key, value),
      type: infer_entity_type(key, value),
      attributes: extract_attributes(value, depth),
      relationships: [],
      extracted_at: DateTime.utc_now()
    }

    nested =
      if depth in [:medium, :deep] do
        value
        |> Enum.flat_map(fn {k, v} ->
          if is_map(v) or is_list(v) do
            extract_entities_from_field(k, v, depth)
          else
            []
          end
        end)
      else
        []
      end

    [entity | nested]
  end

  defp extract_entities_from_field(key, values, depth) when is_list(values) do
    values
    |> Enum.with_index()
    |> Enum.flat_map(fn {value, idx} ->
      extract_entities_from_field("#{key}_#{idx}", value, depth)
    end)
  end

  defp extract_entities_from_field(key, value, _depth) do
    if value != nil and value != "" do
      [%{
        id: generate_entity_id(key, value),
        type: :content,
        attributes: %{key: key, value: value},
        relationships: [],
        extracted_at: DateTime.utc_now()
      }]
    else
      []
    end
  end

  defp generate_entity_id(key, value) do
    data = :erlang.term_to_binary({key, value})
    :crypto.hash(:md5, data) |> Base.encode16(case: :lower) |> binary_part(0, 12)
  end

  defp infer_entity_type(key, value) do
    key_str = to_string(key) |> String.downcase()

    cond do
      String.contains?(key_str, ["user", "author", "creator", "owner"]) -> :agent
      String.contains?(key_str, ["account", "profile"]) -> :persona
      String.contains?(key_str, ["post", "content", "message", "text"]) -> :content
      String.contains?(key_str, ["like", "comment", "share", "reaction"]) -> :interaction
      String.contains?(key_str, ["pattern", "behavior", "activity"]) -> :behavior
      is_map(value) and Map.has_key?(value, :username) -> :account
      is_map(value) and Map.has_key?(value, :content) -> :content
      true -> :content
    end
  end

  defp extract_attributes(value, _depth) when is_map(value) do
    value
    |> Enum.filter(fn {_, v} -> is_binary(v) or is_number(v) or is_boolean(v) end)
    |> Enum.into(%{})
  end

  defp extract_attributes(value, _depth), do: %{value: value}

  defp extract_relationships(entities, data) do
    # Extract relationships based on co-occurrence and explicit links
    relationships =
      entities
      |> Enum.flat_map(fn entity ->
        find_relationships_for_entity(entity, entities, data)
      end)
      |> Enum.uniq_by(fn r -> {r.from, r.to, r.type} end)

    {:ok, relationships}
  end

  defp find_relationships_for_entity(entity, all_entities, _data) do
    all_entities
    |> Enum.filter(fn other ->
      other.id != entity.id and related?(entity, other)
    end)
    |> Enum.map(fn other ->
      %{
        from: entity.id,
        to: other.id,
        type: infer_relationship_type(entity, other),
        weight: calculate_relationship_weight(entity, other),
        evidence: []
      }
    end)
  end

  defp related?(e1, e2) do
    # Simple heuristic: entities of certain type pairs are likely related
    case {e1.type, e2.type} do
      {:agent, :content} -> true
      {:content, :interaction} -> true
      {:agent, :interaction} -> true
      {:persona, :content} -> true
      _ -> false
    end
  end

  defp infer_relationship_type(e1, e2) do
    case {e1.type, e2.type} do
      {:agent, :content} -> :creates
      {:content, :interaction} -> :references
      {:agent, :interaction} -> :interacts_with
      {:persona, :content} -> :creates
      _ -> :references
    end
  end

  defp calculate_relationship_weight(_e1, _e2) do
    # Default weight, can be enhanced with actual analysis
    0.5
  end

  defp extract_concepts(data, categories) do
    concepts =
      data
      |> flatten_data()
      |> extract_text_values()
      |> analyze_for_concepts(categories)

    {:ok, concepts}
  end

  defp flatten_data(data, prefix \\ "") do
    data
    |> Enum.flat_map(fn {key, value} ->
      full_key = if prefix == "", do: to_string(key), else: "#{prefix}.#{key}"

      case value do
        v when is_map(v) -> flatten_data(v, full_key)
        v when is_list(v) ->
          v
          |> Enum.with_index()
          |> Enum.flat_map(fn {item, idx} ->
            if is_map(item) do
              flatten_data(item, "#{full_key}[#{idx}]")
            else
              [{full_key, item}]
            end
          end)
        _ -> [{full_key, value}]
      end
    end)
  end

  defp extract_text_values(flat_data) do
    flat_data
    |> Enum.filter(fn {_, v} -> is_binary(v) and String.length(v) > 3 end)
    |> Enum.map(fn {_, v} -> v end)
  end

  defp analyze_for_concepts(texts, _categories) do
    # Simple frequency-based concept extraction
    texts
    |> Enum.flat_map(&extract_keywords/1)
    |> Enum.frequencies()
    |> Enum.filter(fn {_, count} -> count >= 2 end)
    |> Enum.map(fn {word, count} ->
      %{
        name: word,
        category: :keyword,
        confidence: min(count / 10, 1.0),
        instances: []
      }
    end)
    |> Enum.take(50)
  end

  defp extract_keywords(text) do
    text
    |> String.downcase()
    |> String.replace(~r/[^\w\s]/, "")
    |> String.split(~r/\s+/)
    |> Enum.filter(fn word ->
      String.length(word) >= 4 and not stopword?(word)
    end)
  end

  defp stopword?(word) do
    stopwords = ~w(the and for are but not you all can had her was one our out day)
    word in stopwords
  end

  defp extract_behavior_category(category, data, _opts) do
    case category do
      :posting_pattern ->
        %{category: category, pattern: analyze_posting_pattern(data)}

      :interaction_style ->
        %{category: category, style: analyze_interaction_style(data)}

      :temporal_rhythm ->
        %{category: category, rhythm: analyze_temporal_rhythm(data)}

      _ ->
        nil
    end
  end

  defp analyze_posting_pattern(data) do
    posts = extract_posts(data)
    %{
      count: length(posts),
      average_length: average_length(posts),
      has_media: Enum.any?(posts, &has_media?/1)
    }
  end

  defp analyze_interaction_style(data) do
    interactions = Map.get(data, :interactions, [])
    %{
      total: length(interactions),
      types: Enum.frequencies_by(interactions, & &1[:type])
    }
  end

  defp analyze_temporal_rhythm(data) do
    timestamps = extract_timestamps(data)
    %{
      span_hours: calculate_time_span(timestamps),
      regularity: estimate_regularity(timestamps)
    }
  end

  defp extract_posts(data) do
    Map.get(data, :posts, []) ++ Map.get(data, :content, [])
  end

  defp average_length(posts) do
    lengths = Enum.map(posts, fn p ->
      case p do
        %{text: text} -> String.length(text)
        %{content: content} -> String.length(content)
        s when is_binary(s) -> String.length(s)
        _ -> 0
      end
    end)

    if length(lengths) > 0 do
      Enum.sum(lengths) / length(lengths)
    else
      0
    end
  end

  defp has_media?(post) do
    case post do
      %{media: media} when media != nil and media != [] -> true
      %{images: images} when images != nil and images != [] -> true
      _ -> false
    end
  end

  defp extract_timestamps(data) do
    data
    |> flatten_data()
    |> Enum.filter(fn {key, _} ->
      key_str = to_string(key) |> String.downcase()
      String.contains?(key_str, ["timestamp", "created", "date", "time"])
    end)
    |> Enum.map(fn {_, v} -> v end)
    |> Enum.filter(&is_binary/1)
  end

  defp calculate_time_span(timestamps) do
    case timestamps do
      [] -> 0
      [_] -> 0
      ts ->
        sorted = Enum.sort(ts)
        # Simplified: just count unique timestamps
        length(Enum.uniq(sorted))
    end
  end

  defp estimate_regularity(_timestamps), do: 0.5

  defp calculate_entity_diversity(entities) do
    types = Enum.map(entities, & &1.type) |> Enum.uniq()
    length(types) / length(@entity_categories)
  end

  defp calculate_relationship_density(relationships, entities) do
    n = length(entities)
    if n > 1 do
      length(relationships) / (n * (n - 1))
    else
      0.0
    end
  end

  defp calculate_concept_coherence(concepts) do
    if length(concepts) > 0 do
      avg_confidence = Enum.sum(Enum.map(concepts, & &1.confidence)) / length(concepts)
      avg_confidence
    else
      0.0
    end
  end

  defp estimate_behavioral_consistency(_concepts), do: 0.5

  defp classify_from_features(features) do
    # Simple heuristic classification
    base = %{
      human: 0.2,
      bot: 0.2,
      hybrid: 0.2,
      organization: 0.2,
      automated: 0.1,
      unknown: 0.1
    }

    # Adjust based on features
    adjusted =
      base
      |> adjust_for_diversity(features.entity_diversity)
      |> adjust_for_consistency(features.behavioral_consistency)

    # Normalize to sum to 1
    total = Enum.sum(Map.values(adjusted))
    Enum.into(adjusted, %{}, fn {k, v} -> {k, Float.round(v / total, 3)} end)
  end

  defp adjust_for_diversity(probs, diversity) do
    if diversity > 0.5 do
      %{probs | human: probs.human + 0.1, bot: probs.bot - 0.05}
    else
      %{probs | bot: probs.bot + 0.1, human: probs.human - 0.05}
    end
  end

  defp adjust_for_consistency(probs, consistency) do
    if consistency > 0.7 do
      %{probs | bot: probs.bot + 0.1, automated: probs.automated + 0.05}
    else
      probs
    end
  end

  defp deduplicate_entities(entities) do
    Enum.uniq_by(entities, & &1.id)
  end

  defp deduplicate_relationships(relationships) do
    Enum.uniq_by(relationships, fn r -> {r.from, r.to, r.type} end)
  end

  defp merge_concepts(c1, c2) do
    all_concepts = c1 ++ c2

    all_concepts
    |> Enum.group_by(& &1.name)
    |> Enum.map(fn {name, concepts} ->
      %{
        name: name,
        category: hd(concepts).category,
        confidence: Enum.max(Enum.map(concepts, & &1.confidence)),
        instances: Enum.flat_map(concepts, & &1.instances) |> Enum.uniq()
      }
    end)
  end
end
